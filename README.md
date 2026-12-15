# அ ஆ பூந்தோட்டம் (A Aa Poonthottam)

A Tamil letter game for children aged 3 to 7, made for families living outside Tamil Nadu.
Children learn the 247 Tamil letters, trace them with a finger, play short listening and
picture rounds, word scramble and fill-in-the-blank games, and grow a flower garden as they go.
The flowers they earn buy treats, toys and outfits for Kutti, a baby elephant who eats, plays,
laughs when tapped, recites Tamil classics (Aathichoodi, Thirukkural, Bharathiyar, proverbs) and
sings traditional rhymes. It works fully offline, has no ads and
collects no personal data.

Requirements: see the "A Aa Poonthottam: product requirements" Claude Doc.

## What is in here

| Path | What it is |
| --- | --- |
| `lib/data/letters.dart` | All 247 letters (12 uyir, 18 mei, aytham, 216 uyirmei) with example words |
| `lib/logic/` | Progress and garden stages, trace scoring, quiz rounds, the grown-up gate. No Flutter UI code, fully unit tested |
| `lib/services/` | Saving progress on the device, voice (recorded clips first, then the phone's Tamil voice), Play billing |
| `lib/ui/` | Screens: home, learn, trace, games (letter quiz, word scramble, fill in the blank), all letters, garden, Kutti's corner, grown-ups |
| `lib/data/game_words.dart` | Picture words for the word games |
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

Version 1.0 speaks with the phone's own Tamil voice (Google text-to-speech, ta-IN). If a phone
has no Tamil voice, the grown-up sees a note explaining how to add one.

Recorded clips sound much better and are the plan before launch. Record each line of
`tool/audio_manifest.csv`, save it as OGG at the path in the `file` column, and the app plays it
instead of the phone voice. No code change is needed. The list includes every line of Kutti's
rhymes (`kind` = `sung`); a sung recording sounds far better than the phone voice, which can only
say the words in a sing-song way. Regenerate the list with
`flutter test tool/audio_manifest_test.dart`.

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
- **In-app products**: create two subscriptions in Play Console with IDs `full_garden_monthly`
  and `full_garden_yearly`. Until they exist, the grown-up area shows no plans to buy.
  The first 43 letters (all uyir, mei, aytham and the க family) are always free.
- **Families policy**: target age 3 to 5 and 6 to 8, Data safety "no data collected", host the
  privacy policy and add its link in Play Console.
- **Voice**: record the clips in `tool/audio_manifest.csv`, or ship with the phone voice.

## Fonts

Baloo Thambi 2 by Ek Type, under the SIL Open Font License (`assets/fonts/OFL-BalooThambi2.txt`).

KidEmoji is a subset of Noto Color Emoji by Google, under the SIL Open Font License
(`assets/fonts/KidEmoji-OFL.txt`). It is bundled so every phone, old ones included, shows the same emoji.
