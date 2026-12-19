#!/usr/bin/env bash
# Installs the release bundle on the running emulator the way Google Play
# would (split APKs for this device), opens the app and checks it is still
# running after a while. Prints any crash as a GitHub error annotation.
# Usage: run.sh <app-release.aab> <bundletool.jar> <keystore> <label>
set -u
AAB="$1"; BT="$2"; KS="$3"; LABEL="$4"
PKG=com.dineshwaran.poonthottam
OUT="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/launch-$LABEL"
mkdir -p "$OUT"

adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done'
adb logcat -c || true

java -jar "$BT" build-apks --bundle="$AAB" --output="$OUT/app.apks" \
  --connected-device --overwrite \
  --ks="$KS" --ks-pass=pass:launchcheck --ks-key-alias=check --key-pass=pass:launchcheck
java -jar "$BT" install-apks --apks="$OUT/app.apks"

adb shell am start -W -n "$PKG/.MainActivity" | tee "$OUT/start.txt"
sleep 30
# Tap the middle of the screen, then wait again, so the first screen is used.
adb shell input tap 540 1200 || true
sleep 10

pid=$(adb shell pidof "$PKG" | tr -d '\r')
adb logcat -d -b crash > "$OUT/crash.txt" || true
adb logcat -d > "$OUT/logcat.txt" || true
adb exec-out screencap -p > "$OUT/screen.png" || true

grep -E "FATAL|AndroidRuntime|Process: $PKG|Caused by|^\s+at |E/flutter|Unhandled Exception" "$OUT/logcat.txt" | head -80 > "$OUT/summary.txt" || true
echo "----- crash buffer ($LABEL) -----"; cat "$OUT/crash.txt"
echo "----- summary ($LABEL) -----"; cat "$OUT/summary.txt"
echo "----- flutter lines ($LABEL) -----"; grep -E " flutter " "$OUT/logcat.txt" | head -60

if [ -n "$pid" ] && [ ! -s "$OUT/crash.txt" ]; then
  echo "::notice title=Launch check $LABEL::App opened and is still running (pid $pid)."
  exit 0
fi
msg=$( (cat "$OUT/crash.txt"; cat "$OUT/summary.txt") | head -40 | sed ':a;N;$!ba;s/%/%25/g;s/\r//g;s/\n/%0A/g')
echo "::error title=Launch check $LABEL failed (pid='$pid')::$msg"
exit 1
