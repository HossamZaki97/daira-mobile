# «Daira Pro» in the stores — setup for Moustafa

> **ملخص بالعربي:** خطوات إنشاء اشتراك «دايرة برو» في Google Play و App Store Connect بنفس الأسماء اللي السيرفر مستنيها، وإزاي تطلع بيانات التحقق اللي حسام هيحطها في إعدادات Odoo بنفسه. متبعتش أي مفتاح أو ملف JSON في شات أو إيميل.

The backend expects exactly these product IDs (Odoo → Daira → Settings → Daira Pro → «Store product IDs»):

| Product ID | Period | Starting price | Trial |
| --- | --- | --- | --- |
| `daira_pro_monthly` | 1 month, auto-renewing | Egypt ≈ 49 EGP · elsewhere ≈ USD 2.99 | none |
| `daira_pro_yearly` | 1 year, auto-renewing | Egypt ≈ 399 EGP · elsewhere ≈ USD 24.99 | 7 days free |

Display name: «دايرة برو» / «Daira Pro». Description (both stores):
- AR: «جمعيات بلا حد كمنظّم، كشف حساب للجمعية، منظّم مساعد، وتذكيرات أكثر. الأعضاء مجانًا دائمًا.»
- EN: «Unlimited circles as organizer, circle statements, a co-organizer and more reminders. Members are always free.»

## Once per store account, or per app?

| Once per store account (covers every app on it) | Per app |
| --- | --- |
| Paid Apps agreement, bank, tax, Small Business Program (Apple) | Creating the subscriptions and their prices |
| Payments profile, bank, tax (Google) | Review screenshot and note for the subscriptions (Apple) |
| Adding Hossam as Admin | Uploading a build with billing before creating products (Google) |
| In-App Purchase key (Apple) and the service account (Google) | Giving the service account access to the new app (Google) |

**Only Moustafa (account owner) can do:** accept the Paid Apps agreement (Apple), create the Google payments profile,
enrol in the Small Business Program. **Everything else** Hossam can do himself once he is Admin.

## Step 1 — Moustafa, today (about 15 minutes)

1. App Store Connect → **Business** → accept the **Paid Apps** agreement; add bank account and tax forms.
2. App Store Connect → **Users and Access → +** → Hossam's Apple ID, role **Admin**.
3. Apple Small Business Program: enrol (developer.apple.com/app-store/small-business-program).
4. Play Console → **Setup → Payments profile**: merchant profile with bank account; tax form (W-8BEN for non-US).
5. Play Console → **Users and permissions → Invite new user** → Hossam's Gmail, **Admin** (all permissions).

The rest below is for whoever is Admin (Hossam), when the app's subscription screen is ready.

## Before anything (both accounts, done in step 1)

- **App Store Connect → Business:** Paid Apps agreement accepted, bank account and tax forms complete.
- **App Store Small Business Program:** enrol (15% commission instead of 30%).
- **Play Console → Setup → Payments profile:** merchant profile with bank account; tax forms (W-8BEN for non-US).

## Google Play Console

0. Google only allows creating products after a build that contains billing (the app with the subscription screen)
   is uploaded to a test track: upload it to **Internal testing** first.
1. **Monetize → Products → Subscriptions → Create subscription**
   - Product ID `daira_pro_monthly`, name «Daira Pro». Add a **base plan**: auto-renewing, billing period 1 month.
     Set the price (EGP for Egypt; Play proposes local prices for the other countries — review the Gulf ones).
   - Product ID `daira_pro_yearly`: base plan 1 year; add an **offer**: free trial 7 days, eligibility «new customers».
   - Activate both base plans.
2. **Purchase checks for Odoo (service account):**
   - Google Cloud console (the project linked in Play Console → Setup → API access): enable the **Google Play Android
     Developer API**, create a **service account**, create a **JSON key**.
   - Play Console → **Users and permissions → Invite new user** with the service account email; app permissions:
     **View financial data** and **Manage orders and subscriptions**.
   - Give the JSON file to Hossam in person (USB or password manager). He pastes it into Odoo
     («Google Play service account (JSON)»). It can take up to 24 hours before Google accepts a new service account.
3. **Testing:** Setup → **License testing** → add the testers' Gmail addresses (test purchases are free and renew fast).

## App Store Connect

1. **App → Monetization → Subscriptions → Create subscription group** «Daira Pro».
2. In the group, two **auto-renewable subscriptions**:
   - Reference name «Daira Pro Monthly», Product ID `daira_pro_monthly`, duration 1 month.
   - «Daira Pro Yearly», Product ID `daira_pro_yearly`, duration 1 year; **Introductory offer**: free, 1 week.
   - Price: pick the price point closest to the table for Egypt, then review other countries.
   - Localization Arabic and English (display name + description above).
   - **Review information:** a screenshot of the subscription screen in the app and a note: «Organizers subscribe to
     create more circles. Use the review account; subscriptions can be bought with a sandbox account.»
   - The first subscriptions are submitted **with an app version** (select them on the version page before submitting).
3. **Purchase checks for Odoo (In-App Purchase key):** Users and Access → **Integrations → In-App Purchase** →
   generate a key. Note the **Issuer ID** and **Key ID**, download the **.p8** file (it can be downloaded only once).
   Give them to Hossam in person; he pastes them into Odoo. Never in chat or email.
4. **Testing:** Users and Access → **Sandbox → Test accounts**. TestFlight builds also buy in the sandbox.

## When both are ready

Tell Hossam. He fills the credentials in Odoo, tests a purchase, a restore and a cancellation on both platforms
with the flag still off for everyone else, then turns on «Daira Pro subscriptions».
