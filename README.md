# Tamil Alphabets with Kutti (குட்டியுடன் தமிழ் எழுத்துகள்)

Formerly அ ஆ பூந்தோட்டம் (A Aa Poonthottam). The app ID stays `com.dineshwaran.poonthottam`.

A Tamil letter game for children aged 3 to 7, made for families living outside Tamil Nadu.
Children learn the 247 Tamil letters, trace them with a finger, play short listening and
picture rounds, word scramble and fill-in-the-blank games, and grow a flower garden as they go.
The flowers they earn buy treats, toys and outfits for Kutti, a baby elephant who eats, plays,
laughs when tapped, recites Tamil classics (Aathichoodi, Thirukkural, Bharathiyar, proverbs) and
sings traditional rhymes. It works offline (ads load only when online), shows one family-safe,
non-personalised AdMob banner on menu screens, which a grown-up can remove with a one-time
purchase, and collects no personal data itself.

Requirements: see the "A Aa Poonthottam: product requirements" Claude Doc (written under the old name).

## What is in here

| Path | What it is |
| --- | --- |
| `lib/data/letters.dart` | All 247 letters (12 uyir, 18 mei, aytham, 216 uyirmei) with example words |
| `lib/logic/` | Progress and garden stages, trace scoring, quiz rounds, the grown-up gate. No Flutter UI code, fully unit tested |
| `lib/services/` | Saving progress on the device, voice (the phone's offline Tamil voice first, bundled clips as backup), Play billing |
| `lib/ui/` | Screens: home, learn, trace, games (letter quiz, word scramble, fill in the blank), all letters, garden, Kutti's corner, grown-ups |
| `lib/data/game_words.dart` | Words for the word games (about 1,060, with the pool below) |
| `tool/words/word_pool.txt` | The word games' pool of 1,000+ everyday Tamil words, with English and an emoji where one fits. Written for this app, no outside list copied. Edit here, then run `python3 -I tool/words/build_pool.py`, which checks every word and writes `lib/data/word_pool.dart` and `tool/words/word_pool_review.csv` |
| `lib/data/kutti_lines.dart` | Kutti's sayings with their meanings, and the rhymes Kutti sings. Only classics free to use; no film dialogues |
| `lib/data/pet_items.dart` | Kutti's 12 treats, toys and outfits, each named with a Tamil word |
| `test/` | 83 unit and widget tests, named after the acceptance criteria (AC-1 to AC-17) |
| `tool/screenshots/` | Renders real screens and the feature graphic with the bundled fonts |
| `tool/branding/make_tune.py` | Writes the soft music-box tune that plays while Kutti sings |
| `tool/branding/make_emoji_font.py` | Builds `assets/fonts/KidEmoji.ttf`, the emoji the app uses, from Noto Color Emoji |
| `tool/trace_eval/` | Checks the trace scorer on all 247 letters against real traces and scribbles |
| `tool/branding/make_icons.py` | Draws the launcher icons and the 512 px Play icon |
| `tool/audio_manifest.csv` | Every audio clip the app can use, with the Tamil to record |
| `store/` | Play icon, feature graphic and phone screenshots for the listing |
| `.github/workflows/build.yml` | Analyze, test and build a debug APK on every push |
| `.github/workflows/release.yml` | Build the signed release bundle (.aab) for Google Play, on demand |
| `PUBLISHING.md` | Step-by-step guide to signing, the Play Console forms and the closed test |

## Run it

Needs Flutter 3.50.3 (stable) and the Android SDK.

```
flutter pub get
flutter analyze
flutter test
flutter run
```

Build a debug APK:

```
flutter build apk --debug
```

The APK lands in `build/app/outputs/flutter-apk/app-debug.apk`. When the code is on GitHub,
the Build workflow does the same and attaches the APK to each run.

## Sound

Every line the app says, every word of the word games included, is a clip bundled in the app
(1,459 clips, mono Ogg Vorbis), so it works on phones with no Tamil voice installed. The clips
were made with "Jaya", a Tamil voice of AI4Bharat's Indic Parler-TTS (Apache 2.0, credited in the
grown-up area and `assets/audio/VOICE_CREDITS.md`), by the Voice clips workflow with `parler`.
It can still make them with the older IIT Madras (`iitm`) or Piper "Rasa female" (`piper`) voices.
When the phone has its own Tamil text-to-speech voice that works offline (installed, not
online-only), that voice speaks first and the clips are the backup (`lib/services/tamil_voice.dart`
picks the voice). On a phone without one, the clips speak, and any Tamil voice the phone has only
fills in a line with no clip. Grown-ups can switch to the app's own voice with "Use the phone's
Tamil voice" in the grown-up area. `test/voice_clips_test.dart` fails if a clip is missing.

To change or add a line: run `flutter test tool/audio_manifest_test.dart` to rewrite
`tool/audio_manifest.csv`, then run the Voice clips workflow on GitHub. It pushes the new clips to
the `voice-clips` branch; listen, then merge. A real voice artist can replace any clip by saving an
OGG at the path in the `file` column; no code change is needed.

## Release build and signing

The easy route is the Release bundle workflow on GitHub: see `PUBLISHING.md`. To build on your own computer:

1. Create an upload key once and keep it safe (losing it means you can't update the app):

   ```
   keytool -genkey -v -keystore ~/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Create `android/key.properties` (it is git-ignored, never commit it):

   ```
   storePassword=...
   keyPassword=...
   keyAlias=upload
   storeFile=/full/path/to/upload-keystore.jks
   ```

3. Build the bundle for Play: `flutter build appbundle --release`
   The file is `build/app/outputs/bundle/release/app-release.aab`.

Without `key.properties`, the release build is unsigned and Play won't accept it.

## Before the first upload

- **App ID** `com.dineshwaran.poonthottam` is a placeholder. It can never change once uploaded.
- **Ads, and one purchase to remove them**: the app is free with every letter open, paid for by
  Google AdMob banners and optional bonus videos. A one-time `no_ads` product turns them off.
  See "Ads" below.
- **Families policy**: target age 3 to 5 and 6 to 8, Ads "yes", Advertising ID "no", Data
  safety as in `store/listing.md`, and the privacy policy from `store/privacy_policy.md`.
- **Voice**: bundled clips (see Sound). Swap in recorded clips any time.

## Ads

Family-safe banners from Google AdMob (`google_mobile_ads`, a Families self-certified ads SDK).
The rules are in `lib/services/ads.dart` and checked by `test/ads_test.dart`:

- One banner per screen, only on the home, games list and garden screens (`AdPlace`). Never on
  learning, tracing, the games themselves, Kutti's corner, the letter grid or the grown-up area.
- Bonus flowers: in Kutti's corner a "+" button offers a bonus flower, up to 3 a day
  (`Progress.bonusPerDay`). With ads, it shows only when a rewarded video is loaded, and a second
  screen labelled "Ad · விளம்பரம்" asks before the video plays (`AdMobBonusVideos`). The flower
  comes only when the video ends. Nothing in the app is withheld or made sad to push the child
  to watch. A grown-up can turn bonus flowers off in Settings.
- No ad at launch: ads start the first time the child opens something from home.
- The banner sits below a line and a gap, labelled "Ad · விளம்பரம்", and its space is kept
  before it loads so nothing jumps under a finger.
- Every request uses child age treatment, maximum content rating G and non-personalised ads.
- The AD_ID and Ad Services permissions are removed in `AndroidManifest.xml`; the Build
  workflow fails if the merged manifest asks for them.

IDs: debug builds always show Google's test ads. A release build shows ads only when it is
built with real IDs, from two repository variables (Settings > Secrets and variables >
Actions > Variables): `ADMOB_APP_ID` (with `~`) and `ADMOB_BANNER_ID` (with `/`). Without them
a release build shows no ads at all. Bonus videos use a third variable, `ADMOB_REWARDED_ID`
(a rewarded ad unit); without it a release build offers no bonus videos. Locally: `flutter build appbundle -PadmobAppId=...
--dart-define=ADMOB_BANNER_ID=...` (or set `ADMOB_APP_ID` in the environment).

Ad-free: `lib/services/ad_free.dart` sells one Google Play one-time product, `no_ads`, through
`in_app_purchase`. The grown-up area (behind the maths question) shows "Remove ads for
<price>, one time" with Google Play's local price, and "Restore purchase". The purchase is kept
on the phone so ads stay off offline, and checked with Google Play whenever it can be reached.
Bought, every banner and video goes away and bonus flowers are given free.

## Fonts

Baloo Thambi 2 by Ek Type, under the SIL Open Font License (`assets/fonts/OFL-BalooThambi2.txt`).

KidEmoji is a subset of Noto Color Emoji by Google, under the SIL Open Font License
(`assets/fonts/KidEmoji-OFL.txt`). It is bundled so every phone, old ones included, shows the same emoji.
