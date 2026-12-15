# Publishing அ ஆ பூந்தோட்டம் (A Aa Poonthottam) on Google Play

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

## 4. Create the Play developer account

At play.google.com/console: sign up as a **personal** account, pay the one-time registration
fee, verify your identity and your phone, and accept the developer agreement.

## 5. Create the app in Play Console

- App name: `A Aa Poonthottam: Tamil ABCs`
- Default language: English (you can add Tamil listing text later)
- App or game: App. Free or paid: Free (subscriptions are added separately).
- Turn on **Play App Signing** when asked. Google keeps the app signing key; your upload key
  from step 1 only proves uploads are yours.

The app ID inside the bundle is `com.dineshwaran.poonthottam`. It can't change after the first
upload, so change it in `android/app/build.gradle.kts` first if you want a different one.

## 6. Fill in "App content" (Policy section)

Answers are drafted in `store/listing.md`.

- **Privacy policy:** host `store/privacy_policy.md` on a public page (for example a Google
  Site or a public GitHub Gist), fill in your name, contact email and date, and paste the URL.
- **Ads:** No.
- **App access:** All functionality available without special access (the grown-up area is a
  simple maths question; give reviewers the hint "answer the multiplication").
- **Content rating:** fill the IARC questionnaire: no violence, no user interaction, no
  gambling. Expected result: Everyone / PEGI 3.
- **Target audience:** ages 5 and under, and 6 to 8. This puts the app in the Families
  programme, so it must follow the Families policy (it does: no ads, no data collected).
- **Data safety:** No data collected, no data shared.
- **Government app / financial features / health:** No.

## 7. Store listing

Copy the short and full descriptions from `store/listing.md`, and upload from `store/`:
the 512 px icon, the 1024 x 500 feature graphic and at least two phone screenshots
(`store/screenshots/`). Category: Education.

## 8. Subscriptions (optional at launch)

Monetize > Subscriptions: create `full_garden_monthly` and `full_garden_yearly`, set prices,
and activate them. Until they exist the app works with the 43 free letters and the grown-up
area shows "Plans are not set up yet." You'll also need a payments profile for this.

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
