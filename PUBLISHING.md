# Publishing Tamil Alphabets with Kutti on Google Play

Everything in the code and the store kit is ready. The steps below are yours, because they
need your Google account, a payment, your signature on Google's terms, or declarations
about you and the app.

Rough timeline for a new personal developer account: identity check (a few days), then a
closed test with at least 12 testers for 14 days in a row, then Google's production review.
Plan on three to four weeks before the app is public.

## 1. Make your upload key (once, on your own computer)

You need the JDK's `keytool` (it comes with Android Studio or any Java install).

```
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Keep `upload-keystore.jks` and its passwords somewhere safe, such as a password manager.
Never put the file or the passwords in the repository or in a chat.

## 2. Give the key to GitHub as secrets

In the repository on GitHub: Settings > Secrets and variables > Actions > New repository secret.
Add four secrets:

| Name | Value |
| --- | --- |
| `UPLOAD_KEYSTORE_BASE64` | output of `base64 -i upload-keystore.jks` (macOS) or `base64 -w0 upload-keystore.jks` (Linux) |
| `UPLOAD_STORE_PASSWORD` | the keystore password |
| `UPLOAD_KEY_PASSWORD` | the key password |
| `UPLOAD_KEY_ALIAS` | `upload` |

## 3. Build the bundle

Actions tab > Release bundle > Run workflow. When it finishes, download the artifact
`poonthottam-release-aab`; inside is `app-release.aab`. If the artifact is called
`poonthottam-UNSIGNED-aab`, the secrets are missing or misspelt.

## 3a. Building on your Mac instead (when GitHub's free minutes run out)

`tool/build_release_mac.sh` makes the same signed bundle on your Mac, free.
Everything here is free. Do steps 1 to 4 once.

1. **Android Studio:** download it from https://developer.android.com/studio and open it
   once so it installs the Android SDK. In Settings > Languages & Frameworks > Android SDK >
   SDK Tools, tick **Android SDK Command-line Tools** and press OK.
2. **Flutter 3.50.3:** download
   https://storage.googleapis.com/flutter_infra_release/releases/stable/macos/flutter_macos_arm64_3.50.3-stable.zip
   (Apple silicon Mac; for an Intel Mac drop `_arm64` from the name), unzip it into a
   `development` folder in your home folder, then in Terminal:
   ```
   echo 'export PATH="$HOME/development/flutter/bin:$PATH"' >> ~/.zshrc
   source ~/.zshrc
   flutter doctor --android-licenses
   flutter doctor
   ```
   `flutter doctor` should show a tick for Android toolchain. Xcode and Chrome can stay unticked.
3. **The code:** the repo is private, so sign in with GitHub's own tool first:
   ```
   brew install gh            # or download from https://cli.github.com
   gh auth login
   gh repo clone Tamilandineshwaran/ezhuthu-thottam ~/development/ezhuthu-thottam
   ```
4. **Your upload key:** keep `upload-keystore.jks` (the file from step 1) somewhere outside
   the repo folder, for example `~/keys/upload-keystore.jks`.

Then, each time you need a bundle:

```
cd ~/development/ezhuthu-thottam
bash tool/build_release_mac.sh --build-number 120 --keystore ~/keys/upload-keystore.jks
```

- `--build-number` must be higher than every version code Play has seen. GitHub builds now use
  100 + the run number (110 on Dec 19), so pick a number above the newest one in Play Console.
- The script asks for the keystore and key passwords in Terminal. It keeps them only while
  it builds and deletes the temporary `android/key.properties` at the end.
- It pulls the newest `main`, runs the tests, builds, and puts
  `tamil-alphabets-build-N.aab` on your Desktop.
- **Launch check:** if an Android emulator is running (Android Studio > Device Manager >
  start one), the script installs the bundle on it the way Google Play does, opens the app
  and stops with a warning if the app closes. Don't upload a bundle that fails this check.

## 4. Create the Play developer account

At play.google.com/console: sign up as a **personal** account, pay the one-time registration
fee, verify your identity and your phone, and accept the developer agreement.

## 5. Create the app in Play Console

- App name: `Tamil Alphabets with Kutti`
- Default language: English (you can add Tamil listing text later)
- App or game: App. Free or paid: Free (the app shows family-safe ads).
- Turn on **Play App Signing** when asked. Google keeps the app signing key; your upload key
  from step 1 only proves uploads are yours.

The app ID inside the bundle is `com.dineshwaran.poonthottam`. It can't change after the first
upload, so change it in `android/app/build.gradle.kts` first if you want a different one.

## 6. Fill in "App content" (Policy section)

Answers are drafted in `store/listing.md`.

- **Privacy policy:** host `store/privacy_policy.md` on a public page (for example a Google
  Site or a public GitHub Gist), fill in your name, contact email and date, and paste the URL.
- **Ads:** Yes, my app contains ads.
- **Advertising ID:** No (the app removes the AD_ID permission).
- **App access:** All functionality available without special access (the grown-up area is a
  simple maths question; give reviewers the hint "answer the multiplication").
- **Content rating:** fill the IARC questionnaire: no violence, no user interaction, no
  gambling. Expected result: Everyone / PEGI 3.
- **Target audience:** ages 5 and under, and 6 to 8. This puts the app in the Families
  programme, so it must follow the Families policy (it does: child-safe AdMob ads only, banners
  on menu screens, and bonus videos only when the child chooses one on a screen marked as an ad).
- **Data safety:** the ads SDK's data, as listed in `store/listing.md`.
- **Government app / financial features / health:** No.

## 7. Store listing

Copy the short and full descriptions from `store/listing.md`, and upload from `store/`:
the 512 px icon, the 1024 x 500 feature graphic and at least two phone screenshots
(`store/screenshots/`). Category: Education.

## 8. Ads (AdMob)

1. At admob.google.com, sign in with the Google account that owns the Play developer account
   and create the AdMob account (accepting AdMob's terms is yours).
2. Apps > Add app > Android. If it isn't public on Play yet, answer "No" to "Is the app
   listed on a supported app store?" and link it to the Play listing once it is public.
3. In the app: Ad units > Add ad unit > Banner, name it "Bottom banner", and create it.
   Then Add ad unit > Rewarded, name it "Bonus flower", reward amount 1, reward item "flower".
4. Copy the App ID (`ca-app-pub-...~...`) and both ad unit IDs (`ca-app-pub-.../...`) into
   three GitHub repository variables: `ADMOB_APP_ID`, `ADMOB_BANNER_ID` and
   `ADMOB_REWARDED_ID` (Settings > Secrets and variables > Actions > Variables).
5. Run the Release bundle workflow. That bundle shows real ads. Don't tap ads on your own
   phone: AdMob counts that as invalid activity.
6. Payments (AdMob > Payments) are only needed once earnings reach the payout threshold.

## 8a. Ad-free purchase (Play Console)

1. Play needs a payments profile before it can sell anything (Settings > Payments profile).
   Setting it up and accepting its terms are yours.
2. Upload a bundle built from this version first: Play only lets you add products to an app
   whose uploaded bundle includes Google Play Billing.
3. Monetize with Play > Products > One-time products > Create: product ID `no_ads` (it must be
   exactly this), name "Remove ads", description "Turns off every ad. Bonus flowers become
   free." Price: US$4.99, then set India to ₹199 by hand; Play converts the rest. Activate it.
4. Add yourself as a licence tester (Settings > License testing) to buy it in the closed test
   without being charged.

## 8b. Making people update (in-app updates)

The app asks Google Play for a newer version each time it opens or comes back
to the front. You do nothing extra in Play Console: upload a bundle with a
higher version code as usual.

- **First days:** Play offers the update ("Update available"), at most once a
  day. If the grown-up says yes it downloads while the child plays, and
  installs when the app goes to the background or next opens.
- **After 3 days** (`forceAfterDays` in `lib/logic/update_policy.dart`): the
  update is required. Play's full-screen update shows, and if it is turned
  down the app shows "a new version is ready, ask a grown-up to update" with an
  Update button until it is done.
- **Offline, or installed some other way** (not from Play): Play can't be
  asked, so nothing shows and the app works as usual. A phone that stays
  offline is never blocked.
- **Required at once:** Play Console's upload page has no "priority" box. A
  release is required on day one only if it is uploaded through the Play
  Developer API with in-app update priority 4 or 5. That needs a Google Cloud
  service account linked in Play Console (free). Without it, the 3-day rule
  is what forces updates.
- **Testing it:** in-app updates only work for an app installed from Play
  (closed test or internal app sharing), with a higher version code waiting
  in the same track. Play can take a while to show the new version to a
  phone; clearing the Play Store app's cache helps.

## 9. Closed test (required for new personal accounts)

Testing > Closed testing > create a track, upload `app-release.aab`, add at least 12 testers
by email (a Google Group is easiest), and send them the opt-in link. They must stay opted in
for **14 days in a row**. Ask them to open the app a few times and send feedback.

## 10. Apply for production and publish

After 14 days: Dashboard > Apply for production, answer the questions about the test, and
wait for approval. Then Production > Create new release, upload the latest bundle (run the
Release bundle workflow again; each run gets a higher version code), and send it for review.

Source for the testing rule: Play Console Help, "App testing requirements for new personal
developer accounts".
