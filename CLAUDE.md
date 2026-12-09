# Daira app — notes for Claude

Full handover (product, history, open items, rules): `docs/HANDOFF.md` in the backend repo
(`HossamZaki97/daira-backend`, local `D:\odoo19\custom\mine\daira-backend\docs\HANDOFF.md`). Read it first.

- Flutter app `com.daira.circles` (Android + iOS), scheme `daira://`, version in `pubspec.yaml` (1.3.0+5 now). Backend: Odoo 19 `daira_backend`, production https://daira.rs-sa.com.
- Reply to Hossam in Egyptian Arabic. Code, commits and docs in English. Explain before non-trivial changes. Keep the UX clear and uncluttered, in Daira's identity (`design/identity-v2`).
- Riverpod + go_router. API client in `lib/core/api`. Money in integer minor units. Every money action sends `version` + one `Idempotency-Key`.
- One app, no flavors: `config/local.json` (local Odoo via `tool/run.ps1`) vs `config/prod.json`.
- Server address or outage message without an update: Firebase Remote Config, `docs/REMOTE-CONFIG.md` (app 1.4+).
- Never print or commit secrets. `android/key.properties` holds the signing passwords: show key names only.
- Checks: `flutter pub get && flutter gen-l10n && flutter analyze && flutter test`. Texts live in `lib/l10n/app_ar.arb` / `app_en.arb`.
- Store screenshots: `flutter test test/store --dart-define=STORE_SHOTS=true` (`--dart-define=STORE_DEVICE=ipad` for iPad) → `python tool/appstore_frames.py` (`--ipad`). Play images: `tool/store_frames.py`.
- iOS builds and App Store Connect go through Fayed, who also pushes here. Pull before pushing `main`.
