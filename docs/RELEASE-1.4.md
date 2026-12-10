<div dir="rtl">

# إصدار دايرة 1.4.0 (9)

قائمة الخطوات بالترتيب. علّم ☑ قدام كل خطوة بتخلص.

| القسم | الحالة (10 ديسمبر 2026) |
|---|---|
| أ. السيرفر والباك اند | الكود `v1.4.8` على GitHub ☑ · تحديث السيرفر والصفحات ☐ |
| ب. أندرويد | اتبنت ☑ · الرموز على Crashlytics و GitHub ☑ · Data safety ☑ · اتبعتت للمراجعة ☑ · مستنيين جوجل ⏳ |
| ج. iOS | ☐ |
| د. بعد ما النسخة تظهر في المتجر | ☐ |

ملفات مرتبطة: `docs/REMOTE-CONFIG.md` (عنوان بديل ورسالة عطل)، و `docs/STORE-SUBSCRIPTIONS.md` (منتجات دايرة برو)، و `docs/PLAN-1.4.md` و `docs/HANDOFF.md` في ريبو الباك اند.

---

## أ. السيرفر والباك اند (قبل أي نسخة)

**1. ☑ رفع الكود على GitHub** (اتعمل: `v1.4.8`). للنسخ الجاية:
```powershell
cd D:\odoo19\custom\mine\daira-backend
git checkout main
git pull origin main
git merge --no-ff release/1.4 -m "Daira 1.4.x (backend)"
git tag v1.4.x
git push origin main release/1.4 v1.4.x
git checkout release/1.4
```

**2. ☐ تحديث السيرفر:** pull، وبعدين `-u daira_backend`، وإعادة تشغيل.

**3. ☐ صفحات الشروط والخصوصية وحذف الحساب:**
1. Odoo، ثم **Daira**، ثم **Configuration**، ثم **Content Pages**.
2. افتح **شروط الاستخدام**، ودوس **«تحديث من هذا الإصدار»**، وأكّد.
3. اعمل نفس الحكاية في **سياسة الخصوصية**، وبعدين **حذف حسابك في دايرة**.
4. المفروض كل صفحة يبقى عليها «مطابق لهذا الإصدار». ولو احتجت ترجع، زرار **«تراجع»** بيرجّع النص القديم.
5. افتح الصفحتين دول من المتصفح واتأكد منهم:
   `https://daira.rs-sa.com/daira/privacy?lang=ar`
   `https://daira.rs-sa.com/daira/terms?lang=en`

**4. ☐ دايرة برو مقفولة:** Odoo، ثم **Settings**، ثم **Daira Pro**. لازم «Daira Pro subscriptions» و«Only for the review account» الاتنين يبقوا مقفولين.

**5. ☐ Firebase:** Firebase Console، ثم مشروع **Daira**، ثم **DevOps & Engagement**، ثم **Remote Config**. لازم `outage_active` = **false**، و `api_base_url` = **(in-app default)**.

---

## ب. أندرويد

### ب1. تجهيز الجهاز (مرة واحدة)
- ☑ **Java 21 لازم تبقى مظبوطة**، وإلا بناء الـ release بيفشل بخطأ `List.removeLast()`:
  ```powershell
  flutter config --jdk-dir "C:\Program Files\Eclipse Adoptium\jdk-21.0.13.10002-hotspot"
  cd D:\flutter-apps\daira_odoo\android
  .\gradlew --stop
  cd ..
  flutter doctor -v
  ```
  في ناتج `flutter doctor -v`، تحت Android toolchain، لازم `Java version` يبقى **21**.

### ب2. الكود
- ☑ التطبيق على main عليه tag **`v1.4.0`**، ورقمه **1.4.0+9** في `pubspec.yaml`.

### ب3. بناء الملف
1. ☑ ابني:
   ```powershell
   cd D:\flutter-apps\daira_odoo
   git checkout main
   flutter pub get
   .\tool\release.ps1
   ```
2. ☑ لو البناء نجح، آخر سطر بيبقى: `✓ Built build\app\outputs\bundle\release\app-release.aab`.
3. ☑ **رموز الأعطال (symbols):** دي اللي بتخلّي تقارير أعطال كود Dart في Crashlytics تتقري بأسماء الملفات والسطور. كل بناء ليه رموز خاصة بيه، ولو ضاعت مفيش طريقة نرجّعها. `release.ps1` بيعمل `build\symbols-<النسخة>.zip`، وبيطبع الأمرين دول:
   - **Crashlytics** (أهم حاجة، وبعدها التقارير بتتترجم لوحدها). محتاج تسطّب الأداة مرة واحدة: `npm install -g firebase-tools` ثم `firebase login`. وبعدين:
     `firebase crashlytics:symbols:upload --app=1:673488642641:android:c34ae845c078856784ce70 build\symbols`
   - **نسخة احتياطية:** على github.com افتح daira-mobile، ثم **Releases**، ثم **Draft a new release**، واختار tag **v1.4.0**، واسحب `build\symbols-1.4.0+9.zip`، ثم **Publish**.
   - **ما تبنيش نسخة جديدة قبل الخطوتين دول**، لأن البناء الجديد بيكتب رموز جديدة فوق القديمة.

### ب4. Google Play Console: Data safety (قبل الرفع)
1. ☑ افتح play.google.com/console، واختار تطبيق **Daira**.
2. ☐ في القائمة اللي على الشمال، انزل لآخرها لحد **Policy and programs** (أو «Monitor and improve» ثم «Policy and programs»)، وبعدين **App content**.
   أسهل طريقة: اكتب **Data safety** في مربع البحث اللي فوق في Play Console.
3. ☐ في كارت **Data safety**، دوس **Manage** (أو «Start» / «Update»).
4. ☐ كمّل الأسئلة لحد صفحة **Data types**، وعلّم دول جنب اللي متعلّم أصلاً:

| القسم | النوع |
|---|---|
| App info and performance | **Crash logs**، **Diagnostics** |
| Photos and videos | **Photos** |
| Financial info | **Other financial info** (بيانات الاستلام) |

5. ☐ لكل نوع جديد، جاوب كده:

| النوع | Collected | Shared | Required / Optional | الغرض |
|---|---|---|---|---|
| Crash logs، Diagnostics | Yes | **No** | Required | App functionality، Analytics |
| Photos | Yes | **No** | Optional | App functionality |
| Other financial info | Yes | **No** | Optional | App functionality |

   **Purchase history ما يتعلّمش دلوقتي**، لأن الاشتراكات مقفولة ومفيش أي بيانات شراء بتتجمع. بيتضاف قبل تفعيل دايرة برو (القسم هـ).

6. ☑ **Next** لحد الآخر، وبعدين **Save**، وبعدين **Submit** (أو «Send for review»).
7. في صفحة **Data collection and security**: البيانات مشفّرة أثناء النقل = **Yes**، وطريقة إنشاء الحساب = **Username, password, and other authentication** (رقم الموبايل وكلمة المرور وتأكيد واتساب)، ورابط حذف الحساب = `https://daira.rs-sa.com/daira/delete-account`.
8. لكل نوع بيانات: **Shared = No**، و **Ephemeral = No** (البيانات بتتحفظ)، وتقارير الأعطال **Required**، والصور وبيانات الاستلام **Users can choose**.

### ب5. Google Play Console: رفع النسخة
1. ☐ القائمة اللي على الشمال، ثم **Test and release** (أو «Release»)، ثم **Production**.
2. ☐ **Create new release**.
3. ☐ في **App bundles**، ارفع:
   `D:\flutter-apps\daira_odoo\build\app\outputs\bundle\release\app-release.aab`
4. ☐ **Release name** بيطلع لوحده `9 (1.4.0)`.
5. ☐ في **Release notes**، الصق نص Google Play من القسم و.
6. ☑ **Next**، وبعدين **Save**، وبعدين **Start rollout to Production**. لو ظهرت رسالة «Do you want to restart your review?»، دوس **Restart review**، عشان النسخة و Data safety يتراجعوا مع بعض.
7. ☐ استنى موافقة جوجل (من ساعات ليوم)، وبعدين كمّل القسم د.

---

## ج. iOS

### ج1. الكود والأدوات
1. ☐ Flutter **3.47 أو أحدث** (`flutter --version`).
2. ☐ نزّل آخر كود:
   ```sh
   git checkout main
   git pull origin main
   flutter pub get
   cd ios && pod install && cd ..
   ```
3. ☐ **ما تغيّرش رقم النسخة.** لازم يفضل **1.4.0 (9)** زي ما هو في `pubspec.yaml`، لأن السيرفر بيعتمد على رقم 9 في التحديث ودايرة برو. افتح `ios/Runner.xcworkspace`، ومن General اتأكد إن Version = 1.4.0 و Build = 9.

### ج2. Xcode (مرة واحدة للنسخة دي)
1. ☐ **Crashlytics، ملفات dSYM:** Runner target، ثم **Build Settings**، ثم ابحث عن *Debug Information Format*، وخلّي Release = **DWARF with dSYM File**.
2. ☐ **Crashlytics، رفع الـ dSYM:** Runner target، ثم **Build Phases**، ثم **+**، ثم **New Run Script Phase**، واسحبها لآخر القائمة. اكتب فيها:
   ```sh
   "${PODS_ROOT}/FirebaseCrashlytics/run"
   ```
   وفي **Input Files** ضيف الخمسة دول:
   ```
   ${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}
   ${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}/Contents/Resources/DWARF/${PRODUCT_NAME}
   ${DWARF_DSYM_FOLDER_PATH}/${DWARF_DSYM_FILE_NAME}/Contents/Info.plist
   $(TARGET_BUILD_DIR)/$(UNLOCALIZED_RESOURCES_FOLDER_PATH)/GoogleService-Info.plist
   $(TARGET_BUILD_DIR)/$(EXECUTABLE_PATH)
   ```
3. ☐ **In-App Purchase:** Runner target، ثم **Signing & Capabilities**، ثم **+ Capability**، ثم **In-App Purchase**. ده لازم حتى والاشتراكات مقفولة.
4. ☐ **Remote Config:** مش محتاج غير `pod install` اللي اتعمل في ج1.

### ج3. البناء والتجربة
1. ☐ **Product**، ثم **Archive**، وبعدين **Distribute App**، ثم **App Store Connect**، ثم **Upload**.
2. ☐ جرّبه من **TestFlight**: الدخول برقم الموبايل، وفتح جمعية، وتسجيل دفعة بصورة، وحذف حساب تجريبي.

### ج4. App Store Connect
1. ☐ **Apps**، ثم **Daira**، ثم **+** جنب iOS App، ثم اعمل نسخة **1.4.0**.
2. ☐ في **Build** اختار **1.4.0 (9)**.
3. ☐ في **What's New in This Version**: النص العربي في Arabic، والإنجليزي في English، من القسم و.
4. ☐ **Support URL:** `https://daira.rs-sa.com/daira/help`. القديم كان بيفتح صفحة الخصوصية.
5. ☐ **App Privacy** (من القائمة اللي على الشمال)، ثم **Edit**، وضيف دول. وكلهم **Not used for tracking**:

| الفئة | النوع | مربوط بالمستخدم؟ | الغرض |
|---|---|---|---|
| Diagnostics | Crash Data | **No** | App Functionality |
| User Content | Photos or Videos | Yes | App Functionality |
| Financial Info | Other Financial Info | Yes | App Functionality |

   **Purchases ← Purchase History ما يتضافش دلوقتي.** بيتضاف مع أول تقديم للاشتراكات (القسم هـ).

   وبعدين **Publish**.
6. ☐ **App Review Information:** بيانات دخول حساب المراجعة (برقم الموبايل) تفضل زي ما هي. ما تتكتبش في أي ملف.
7. ☐ **Add for Review**، وبعدين **Submit**.
8. ☐ بعد الموافقة كمّل القسم د.

---

## د. بعد ما النسخة تظهر في المتجر (لكل منصة لوحدها)

1. ☐ **اتأكد إن النسخة ظاهرة** في Google Play أو App Store، وإن زرار Update ظاهر لموبايل عليه نسخة قديمة.
2. ☐ Odoo، ثم **Daira**، ثم **Configuration**، ثم **App Releases**، ثم **New**:
   - **Platform:** Android أو iOS.
   - **Version:** `1.4.0`، و«الجديد» بيتملى لوحده بالعربي والإنجليزي.
   - **Build:** `9`.
   - **الإصدارات الأقدم:** **«إلزامي من تاريخ»**، وحط تاريخ بعد **7 أيام**.
   - **Save**.
3. ☐ افتح التطبيق بنسخة قديمة: المفروض تظهر ورقة التحديث، ومعاها تاريخ الإلزام.
4. ☐ بعد التاريخ: تقدر تخليها **«إلزامي الآن»**، أو تسيبها زي ما هي، لأن بعد التاريخ هي إجبارية أصلاً.

**مهم:** ما تضيفش النسخة في App Releases قبل ما تبقى ظاهرة في المتجر، عشان زرار التحديث ما يفتحش صفحة لسه مفيهاش النسخة الجديدة.

---

## هـ. تفعيل دايرة برو (بعدين، لما المتجرين يجهزوا)

1. ☐ المنتجات `daira_pro_monthly` و `daira_pro_yearly` تتعمل في المتجرين (`docs/STORE-SUBSCRIPTIONS.md`).
2. ☐ Odoo، ثم **Settings**، ثم **Daira Pro**:
   - أرقام المنتجات.
   - **Free trial (days)**: نفس أيام التجربة المجانية للخطة السنوية في المتجرين.
   - بيانات التحقق: حساب خدمة Google Play، ومفتاح In-App Purchase من App Store.
3. ☐ **حدّث الإفصاحات قبل التفعيل:**
   - Google Play ← Data safety: ضيف **Financial info ← Purchase history** (Collected، Not shared، Optional، App functionality).
   - App Store Connect ← App Privacy: ضيف **Purchases ← Purchase History** (مربوط بالمستخدم، مش للتتبع، App Functionality).
4. ☐ شغّل **Only for the review account**، وجرّب الشراء والاسترجاع والإلغاء بحسابات الـ sandbox على حساب المراجعة.
5. ☐ Apple: أول اشتراك بيتقدّم للمراجعة مع نسخة من التطبيق.
6. ☐ بعد الموافقة: شغّل **Daira Pro subscriptions**.
   - النسخ الأقدم من build 9 مفيش عليها حد مجاني أبدًا.

---

## و. نص «الجديد» للمتاجر

دايرة برو مش مذكورة، لأنها مقفولة وقت النشر.

**Google Play** (الصقه زي ما هو):
```
<ar>
• إثبات الدفع: أرفق صورة التحويل مع الدفعة ليراها المنظم.
• بيانات الاستلام: أضف عنوان InstaPay أو رقم المحفظة أو IBAN ليظهر في دورك مع زر «نسخ».
• كرّر الجمعية: جمعية جديدة بنفس الأعضاء والمبلغ والمواعيد بضغطة واحدة.
• كل العملات، مع بحث سريع.
• شاشات أوضح على الآيباد والتابلت.
• حذف الحساب متاح دائمًا، حتى أثناء جمعية نشطة.
• تحسينات في الثبات والأداء.
</ar>
<en-US>
• Payment proof: attach a photo of the transfer so the organizer can see it.
• Payout details: add your InstaPay address, wallet number or IBAN; it shows in your round with a Copy button.
• Repeat a circle: same members, amount and schedule in one tap.
• Every currency, with quick search.
• Clearer layout on iPad and tablets.
• You can always delete your account, even during an active circle.
• Stability and performance improvements.
</en-US>
```

**App Store:** نفس النصوص من غير `<ar>` و `<en-US>`. العربي في لغة Arabic، والإنجليزي في English.

---

## ز. الجديد في 1.4 (للمرجع)

- **إثبات الدفع:** صورة التحويل مع الدفعة، ويشوفها العضو والمنظم بس.
- **بيانات الاستلام:** InstaPay أو محفظة أو IBAN، مع زرار «نسخ».
- **كرّر الجمعية** بضغطة واحدة.
- **أي عملة**، مع بحث سريع.
- **حذف الحساب متاح دايمًا**، حتى أثناء جمعية نشطة.
- **التحديث:** ورقة اختيارية مرة واحدة لكل نسخة، وشاشة إجبارية بشكل دايرة.
- **حماية من بره السيرفر:** عنوان بديل ورسالة عطل من Firebase.
- **دايرة برو:** موجودة ومقفولة.
- **تقارير الأعطال** بـ Crashlytics.
- إصلاح حذف الحساب من 1.3.1.
- الأيباد والتابلت: التبويبات على الجنب في الوضع العرضي.

</div>
