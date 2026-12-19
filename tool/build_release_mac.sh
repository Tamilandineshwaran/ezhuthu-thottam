#!/usr/bin/env bash
# Builds the signed release bundle (.aab) for Google Play on your own Mac,
# the same way the "Release bundle" GitHub workflow does, then (if an Android
# emulator or phone is connected) installs it the way Play does and checks
# that the app opens.
#
# Run from the repo folder:
#   bash tool/build_release_mac.sh --build-number 120 --keystore ~/keys/upload-keystore.jks
#
# Options:
#   --build-number N   Play version code. Must be higher than every version code Play has seen (110 so far).
#   --keystore PATH    Your upload keystore file (.jks). Never put it in the repo.
#   --alias NAME       Key alias inside the keystore (default: upload).
#   --skip-tests       Skip `flutter test` (not recommended).
#   --skip-launch      Skip the emulator launch check.
#
# The keystore and key passwords are typed into this Terminal when asked.
# They are written to android/key.properties only while the build runs and
# that file is deleted at the end, even if the build fails. Nothing is sent
# anywhere.
#
# AdMob ids: set ADMOB_APP_ID, ADMOB_BANNER_ID and ADMOB_REWARDED_ID in this
# Terminal first if you have them. Without them the app shows no ads.
set -euo pipefail

BUILD_NUMBER=""
KEYSTORE=""
ALIAS="upload"
SKIP_TESTS=0
SKIP_LAUNCH=0
WANT_FLUTTER="3.50.3"

while [ $# -gt 0 ]; do
  case "$1" in
    --build-number) BUILD_NUMBER="$2"; shift 2 ;;
    --keystore) KEYSTORE="$2"; shift 2 ;;
    --alias) ALIAS="$2"; shift 2 ;;
    --skip-tests) SKIP_TESTS=1; shift ;;
    --skip-launch) SKIP_LAUNCH=1; shift ;;
    -h|--help) sed -n 2,26p "$0"; exit 0 ;;
    *) echo "Unknown option: $1"; exit 2 ;;
  esac
done

say() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
die() { printf '\n\033[31mStopped: %s\033[0m\n' "$*" >&2; exit 1; }

cd "$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
[ -f pubspec.yaml ] && [ -d android ] || die "Run this from the ezhuthu-thottam repo folder."

[ -n "$BUILD_NUMBER" ] || die "Give --build-number (higher than every version code Play has seen, 110 so far)."
[[ "$BUILD_NUMBER" =~ ^[0-9]+$ ]] || die "--build-number must be a whole number."
[ -n "$KEYSTORE" ] || die "Give --keystore with the path to your upload keystore (.jks)."
KEYSTORE="${KEYSTORE/#\~/$HOME}"
[ -f "$KEYSTORE" ] || die "Keystore not found at $KEYSTORE"

say "Checking tools"
command -v flutter >/dev/null || die "Flutter not found. See PUBLISHING.md, 'Building on a Mac'."
command -v java >/dev/null || die "Java not found. Install Android Studio (it includes Java), see PUBLISHING.md."
have=$(flutter --version 2>/dev/null | head -1 | awk '{print $2}')
echo "Flutter $have"
if [ "$have" != "$WANT_FLUTTER" ]; then
  echo "Note: GitHub builds use Flutter $WANT_FLUTTER. Yours is $have; that usually works."
fi

say "Getting the newest code"
git fetch origin main
git status --porcelain | grep -v '^??' >/dev/null && die "You have unsaved changes in the repo. Commit or stash them first."
git checkout main
git pull --ff-only origin main
echo "Building commit $(git rev-parse --short HEAD)"

KP=android/key.properties
cleanup() { rm -f "$KP"; }
trap cleanup EXIT INT TERM

say "Signing"
read -r -s -p "Keystore password: " STORE_PW; echo
read -r -s -p "Key password (press Enter if it's the same): " KEY_PW; echo
[ -n "$KEY_PW" ] || KEY_PW="$STORE_PW"
keytool -list -keystore "$KEYSTORE" -storepass "$STORE_PW" -alias "$ALIAS" >/dev/null 2>&1 \
  || die "Couldn't open key '$ALIAS' in $KEYSTORE with that password. Check the alias (--alias) and password."
umask 077
{
  echo "storeFile=$KEYSTORE"
  echo "storePassword=$STORE_PW"
  echo "keyPassword=$KEY_PW"
  echo "keyAlias=$ALIAS"
} > "$KP"
unset STORE_PW KEY_PW

say "Packages"
flutter pub get

if [ "$SKIP_TESTS" = 0 ]; then
  say "Tests"
  flutter test
fi

say "Building the release bundle (build $BUILD_NUMBER)"
export ADMOB_APP_ID="${ADMOB_APP_ID:-}"
flutter build appbundle --release \
  --build-number="$BUILD_NUMBER" \
  --dart-define=ADMOB_BANNER_ID="${ADMOB_BANNER_ID:-}" \
  --dart-define=ADMOB_REWARDED_ID="${ADMOB_REWARDED_ID:-}"
cleanup

AAB=build/app/outputs/bundle/release/app-release.aab
OUT="$HOME/Desktop/tamil-alphabets-build-$BUILD_NUMBER.aab"
cp "$AAB" "$OUT"
say "Bundle ready: $OUT ($(du -h "$OUT" | cut -f1))"
[ -z "${ADMOB_APP_ID}${ADMOB_BANNER_ID:-}" ] && echo "No AdMob ids were set, so this build shows no ads."

if [ "$SKIP_LAUNCH" = 1 ]; then
  echo "Launch check skipped."; exit 0
fi

say "Launch check"
ADB="$(command -v adb || echo "$HOME/Library/Android/sdk/platform-tools/adb")"
# Only an emulator: the check uninstalls the app first, which would wipe a
# real phone's garden progress.
EMU=""
[ -x "$ADB" ] && EMU="$("$ADB" devices | awk 'NR>1 && $2=="device" && $1 ~ /^emulator-/ {print $1; exit}')"
if [ -z "$EMU" ]; then
  echo "No Android emulator running, so the launch check was skipped."
  echo "To run it: in Android Studio open Device Manager, start an emulator, then run this script again."
  echo "Or test the bundle on your phone through the closed test."
  exit 0
fi
export ANDROID_SERIAL="$EMU"
export PATH="$(dirname "$ADB"):$PATH"
CACHE="$HOME/.cache/tamil-alphabets"; mkdir -p "$CACHE"
BT="$CACHE/bundletool-all-1.18.1.jar"
[ -f "$BT" ] || curl -fsSL -o "$BT" https://github.com/google/bundletool/releases/download/1.18.1/bundletool-all-1.18.1.jar
# A throwaway key, only for installing on the emulator. Not your upload key.
CK="$CACHE/launch-check.jks"
[ -f "$CK" ] || keytool -genkeypair -keystore "$CK" -storepass launchcheck -keypass launchcheck \
  -alias check -keyalg RSA -keysize 2048 -validity 3650 -dname "CN=launch check" >/dev/null 2>&1
"$ADB" uninstall com.dineshwaran.poonthottam >/dev/null 2>&1 || true
if bash tool/launch_check/run.sh "$OUT" "$BT" "$CK" mac; then
  say "Launch check passed: the app opened and kept running. Upload $OUT to the closed test."
else
  die "The app closed at launch on the emulator. Don't upload this bundle; send the lines above to Claude."
fi
