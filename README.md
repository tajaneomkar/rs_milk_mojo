# RS Milk Mojo

A simple digital milk diary and billing app for milk farmers. Marathi (default), Hindi and English.

## Run it

```bash
flutter pub get
flutter run                 # phone or emulator
flutter run -d chrome       # browser
flutter build apk --debug   # Android APK -> build/app/outputs/flutter-apk/app-debug.apk
flutter build web           # web -> build/web
```

Without any configuration the app runs in **test mode**: accounts and data are saved only on that device. For real use with online backup, follow [FIREBASE_SETUP.md](FIREBASE_SETUP.md).

## Daily use

1. **Home**: today's milk, this month's sales, money to collect.
2. **Milk Entry**: check each customer's quantity with − / +, then press Save once.
3. **Customers**: add a customer, see their milk, bills and payments.
4. **Bills**: bills build themselves from saved milk. Open one to record a payment, send it on WhatsApp or make a PDF.
5. **More**: cows, dairy expenses, household expenses, reports, settings.

## How bills are calculated

- Month's milk amount = sum of each saved delivery × the rate saved with it.
- Total payable = previous outstanding + month's milk amount.
- Remaining = total payable − payments for that bill. Extra money is kept as advance.
- Nothing exists for a customer before their milk start date.
- Money is stored as whole paise and milk as whole millilitres.

## Code layout

| Folder | Contents |
|---|---|
| `lib/presentation` | Screens and shared widgets |
| `lib/state` | Cubits |
| `lib/domain` | Models, billing calculations, validation rules |
| `lib/data` | Repository, with device and Firestore storage |
| `lib/core` | Theme, translations (`l10n/`), money and date helpers |
| `functions` | Optional Cloud Functions |

Each translation is one line: `key: [English, Marathi, Hindi]`.
