# Daira 1.4 — release notes for the team

> **ملخص بالعربي:** خطوات تخص نسخة 1.4: إعداد Crashlytics على iOS (فايد)، اللي يتكتب في Data safety و App Privacy، وسطور صفحة الخصوصية اللي تتضاف من Odoo. الخطة الكاملة في `docs/PLAN-1.4.md` في ريبو الباك اند.

## 1. Checks on the development machine (Hossam)

```powershell
cd D:\flutter-apps\daira_odoo
git checkout release/1.4
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
```

Try on a phone and on a tablet emulator (Android Studio → Device Manager → Pixel Tablet), portrait and landscape:
- Account → Delete account while in an active circle: first the explanation (member / organizer), then «Delete anyway».
- Tablet landscape: the tabs are a side rail; sheets keep the content width.
- Account → «Rate Daira» appears only when the store link is set in Odoo for that platform.
- A completed or cancelled circle (organizer): «Repeat this circle» is the first round button; it opens a new draft with the same members (deleted accounts left out).
- «دايرة برو» stays hidden: with both Odoo switches off (Settings → Daira Pro) nothing changes for anyone.
- Paywall with the review account: Odoo → Settings → Daira Pro → «Only for the review account» on, «Active circles
  without Pro» = 1. Sign in as the review account: Account shows a «دايرة برو» card; starting a second circle opens
  the paywall instead of an error. Until the products exist in the stores the sheet says the store is not available
  (that is expected); buying is tested in Phase 3 with sandbox testers. Switch it off again afterwards.

The app needs the backend from `release/1.4` (local Odoo) for deletion confirmation, repeat and the new fields.

**Build tools (6 Dec):** the project builds with Flutter 3.50: Android Gradle Plugin 9.3.1, Gradle 9.5.0, Kotlin
Gradle Plugin 2.4.20, google-services 4.4.4 (`android/settings.gradle.kts`, `gradle-wrapper.properties`). Keep
`android.builtInKotlin=false` and `android.newDsl=false` in `gradle.properties` until Flutter and the plugins move to
the new DSL. Older Flutter (3.47) also accepts these versions. iOS builds are not affected.

**Material and Cupertino as packages (6 Dec):** the app imports `package:material_ui/material_ui.dart` (and
`cupertino_ui`) instead of `package:flutter/material.dart`, as Flutter 3.50 asks. Localizations come from
`appLocalizationsDelegates` in `lib/l10n/messages.dart`; `lib/l10n/generated/` is left out of `flutter analyze`.
New screens and tests import `material_ui`. Whoever builds 1.4 (Fayed for iOS) needs Flutter 3.47 or newer.

## 2. Crash reports on iOS (Fayed)

1. `git pull`, then in `ios/`: `pod install`.
2. Xcode → Runner target → Build Settings → *Debug Information Format* (Release) = **DWARF with dSYM File**.
3. Build Phases → **+** → *New Run Script Phase*, placed last, with:
   ```sh
   "${PODS_ROOT}/FirebaseCrashlytics/run"
   ```
   Input Files:
   ```
   ${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}
   ${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}/Contents/Resources/DWARF/${PRODUCT_NAME}
   ${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}/Contents/Info.plist
   $(TARGET_BUILD_DIR)/$(UNLOCALIZED_RESOURCES_FOLDER_PATH)/GoogleService-Info.plist
   $(TARGET_BUILD_DIR)/$(EXECUTABLE_PATH)
   ```
4. Archive as usual. The first crash from a TestFlight build should appear in Firebase → Crashlytics within minutes.

Android needs nothing extra (Gradle plugin is in the project). `tool/release.ps1` builds with
`--split-debug-info=build/symbols`: keep that folder per version; uploading it with the Firebase CLI
(`firebase crashlytics:symbols:upload --app=<android app id> build/symbols`) makes Dart stack traces readable.

## 2b. Subscriptions on iOS (Fayed, same build)

`in_app_purchase` is new. After `pod install`: Xcode → Runner target → *Signing & Capabilities* → **+ Capability** →
**In-App Purchase**. Nothing else changes; the paywall stays hidden until Odoo switches it on.

## 3. Store disclosures (before publishing 1.4)

| What 1.4 adds | Google Play → Data safety | App Store Connect → App Privacy |
| --- | --- | --- |
| Crash reports (Crashlytics) | *App info and performance*: **Crash logs**, **Diagnostics**: collected, not shared, required; purpose *App functionality*, *Analytics* | *Diagnostics → Crash Data*: not linked to the user, not used for tracking |
| Payment proof photos | *Photos and videos → Photos*: collected, not shared, optional; *App functionality* | *User Content → Photos or Videos*: linked to the user, not tracking |
| Payout details | *Financial info → Other financial info*: collected, optional; *App functionality* | *Financial Info → Other Financial Info*: linked, not tracking |
| Subscriptions (in the build, off until Phase 3) | *Financial info → Purchase history*; *App functionality* | *Purchases → Purchase History*: linked, not tracking |

## 4. Privacy page lines (Odoo → Daira → Content Pages → privacy)

The page is edited by staff, so add these by hand. Arabic, under «ما نحفظه»:

> - تقارير الأعطال: إذا تعطّل التطبيق يُرسل تقرير تقني (نوع الخطأ وطراز الهاتف وإصدار النظام والتطبيق) عبر خدمة Google Firebase Crashlytics لنصلحه، بدون اسمك أو رقمك أو بريدك.

and under «من يراها», after the Firebase Cloud Messaging sentence:

> تُعالج تقارير الأعطال عبر Google Firebase Crashlytics.

English page, under «What we keep»:

> - Crash reports: if the app crashes, a technical report (error type, phone model, system and app version) is sent through Google Firebase Crashlytics so we can fix it, without your name, number or email.

Also under «ما نحفظه» (1.4):

> - صور إثبات الدفع: عندما ترفق صورة بدفعة نحفظها ليراها من أرسلها ومنظم الجمعية فقط (وفريق دايرة عند طلب المساعدة)، وتُحذف تلقائيًا بعد انتهاء الجمعية بمدة محددة.
> - بيانات الاستلام: ما تكتبه بنفسك (عنوان InstaPay أو رقم محفظة أو IBAN) ليظهر لمنظم جمعيتك. بيانات المنظم تظهر لأعضاء جمعيته.
> - الاشتراك في دايرة برو: نوع الاشتراك وتاريخ انتهائه ومعرّف الشراء من Google Play أو App Store، لنتحقق منه مع المتجر. لا نرى بيانات بطاقتك أو وسيلة الدفع؛ الدفع يتم بالكامل عبر المتجر.

and in «ما لا نجمعه», replace the words about photos with:

> لا نصل إلى صورك؛ نحفظ فقط الصورة التي تختارها بنفسك لإثبات دفعة.

English page, under «What we keep»:

> - Payment proof photos: when you attach a photo to a payment we keep it so only you and the circle's organizer can see it (and the Daira team when helping with a problem); it is deleted automatically a set time after the circle ends.
> - Payout details: what you type yourself (InstaPay address, wallet number or IBAN), shown to your circle's organizer. An organizer's details are shown to their circle's members.
> - Daira Pro subscription: the plan, its end date and the purchase id from Google Play or the App Store, so we can check it with the store. We never see your card or payment method; the store handles the payment.

and in «What we don't collect»: «We don't access your photos; we keep only a photo you choose yourself as payment proof.»

## 5. What's new (store listings, 1.4)

Subscriptions are off at launch, so Daira Pro is not mentioned yet.

Arabic:

```
• إثبات الدفع: أرفق صورة التحويل مع الدفعة ليراها المنظم.
• بيانات الاستلام: أضف عنوان InstaPay أو رقم المحفظة أو IBAN ليظهر في دورك مع زر «نسخ».
• كرّر الجمعية: جمعية جديدة بنفس الأعضاء والمبلغ والمواعيد بضغطة واحدة.
• كل العملات، مع بحث سريع.
• شاشات أوضح على الآيباد والتابلت.
• حذف الحساب متاح دائمًا، حتى أثناء جمعية نشطة.
• تحسينات في الثبات والأداء.
```

English:

```
• Payment proof: attach a photo of the transfer so the organizer can see it.
• Payout details: add your InstaPay address, wallet number or IBAN; it shows in your round with a Copy button.
• Repeat a circle: same members, amount and schedule in one tap.
• Every currency, with quick search.
• Clearer layout on iPad and tablets.
• You can always delete your account, even during an active circle.
• Stability and performance improvements.
```

## 6. Daira Pro switch-on (Phase 3, after the store products exist)

1. Odoo → Settings → Daira Pro: product ids, «Free trial (days)» equal to the yearly trial in both stores, purchase
   checks (Play service account, App Store In-App Purchase key).
2. «Only for the review account» on; buy, restore and cancel with sandbox testers (Google Play license testers,
   App Store sandbox accounts) on the review account.
3. Apple: the first subscriptions are submitted with an app version; App Review uses the review account.
4. After approval: «Daira Pro subscriptions» on (the review-only switch hides itself).
