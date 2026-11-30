# دايرة / Daira

Flutter app for rotating savings circles (جمعيات), backed only by the Odoo 19
module `daira_backend`. Package `com.daira.circles`, links `daira://`
(the previous app uses `daira-legacy://`).

## One app

One Android app, `com.daira.circles` ("Daira"), links `daira://`. Locally it runs
against your Odoo (`config/local.json`), the store build against production
(`config/prod.json`). A debug build cannot replace the store app on the same
phone (different signature): uninstall the store app before running locally.

Signing: the upload key `android/app/daira-upload.jks` and `android/key.properties` are committed on
purpose (this repository is private). Never print or paste the values in `key.properties`.
Kept out of git: `config/local.json` (copy `config/local.example.json`).

## Run locally

1. In PyCharm run Odoo with `D:\odoo19\conf\daira.conf` (database `19_daira`, port `8019`).
2. Connect the phone with USB debugging and run `.\tool\run.ps1`
   (opens the adb tunnel, checks Odoo, runs the app).

## Release

1. Once: `.\tool\make-keystore.ps1` (back up the key and password).
2. Raise `version:` in `pubspec.yaml`.
3. `.\tool\release.ps1` builds `build\app\outputs\bundle\release\app-release.aab`.
4. Upload to Google Play. iOS builds and App Store Connect go through Fayed (Mac + Xcode).
5. Add each build in Odoo (Daira → Configuration → App Releases), one record per platform,
   and choose optional or mandatory.

## Structure

| Folder | What lives there |
|---|---|
| `lib/core/api` | `ApiClient` for `/daira/api/v1`: envelope, client headers, token refresh, Idempotency-Key, app-wide signals |
| `lib/core/models` | Typed models (circle, round, obligation, home, notifications, app settings) and exact `Money` |
| `lib/core/data` | Repositories, one per API area |
| `lib/core/providers.dart` | Riverpod wiring, session, language/theme, start-up gates |
| `lib/app` | `DairaApp` and the router (gates → sign-in → app) |
| `lib/design` | Identity v2 tokens (generated colors), theme, Phosphor `AppIcons`, components |
| `lib/features` | Screens (`auth/` phone-first sign-in and reverse WhatsApp proof, `contacts/` linking members by phone, `circles/payments.dart` WhatsApp reminder) |
| `lib/l10n` | Arabic/English ARB files and message helpers |

The backend decides at start-up (`GET /app/config`): maintenance, forced or
optional update per build, currencies (suggested from the phone's country),
limits, feature flags and announcements. Any call that meets maintenance or a
forced update sends the app back to the right gate.

Money is always integers in minor units. Every money action sends the record
`version` and one `Idempotency-Key` per user action, reused on retry, so it is
applied once.

## Design

Colors come from `design/identity-v2/design-tokens.json`. After editing the JSON:

```powershell
python tool/gen_colors.py
```

Use `context.colors` for color roles, `AppIcons` for icons, `RingLoader` for
loading (the amber segment orbits the ring), `Skeleton` for lists and
`MessageView` for empty/blocked states.

## Store images

- App Store: `flutter test test/store --dart-define=STORE_SHOTS=true` (add `--dart-define=STORE_DEVICE=ipad`
  for iPad), then `python tool/appstore_frames.py` (`--ipad`). Output in `design/store/appstore-screenshots/`
  (iPhone 1206×2622) and `design/store/ipad-screenshots/` (iPad 13", 2048×2732).
- Google Play: `python tool/store_frames.py`. Listing texts: `design/store/listing.md`.
- The app is built for iPhone and iPad (`TARGETED_DEVICE_FAMILY = "1,2"`); on iPad it shows a phone-width column.

## Checks

```powershell
flutter pub get
flutter gen-l10n
dart format lib test
flutter analyze
flutter test
```

More context (product, history, open items, rules): `docs/HANDOFF.md` in the backend repository.
