# Dairy Ledger

Complete, daylight-friendly dairy farm management application built with **Flutter**, **Dart**, and **Firebase** for farms managing 10+ cows and regular milk customers.

## Features Implemented
- **Accounts & Multi-Farm Access**: Email/password sign up, verification, sign in, password reset, multi-farm switching, and Owner/Staff role enforcement across UI, Firestore rules, and Cloud Functions.
- **Customer Management**: Add, search, filter by route, edit, archive/restore, customer-specific rates, optional opening balance ledger adjustment, 4-tab profile (Overview, Deliveries, Bills, Payments), 12+ month Year View, and PDF/CSV statements.
- **Milk Yield & Deliveries**: Register cows with unique ear tags, batch-record morning/evening herd yields, track herd events & follow-ups, daily delivery sheet with defaults/route filters/copy-previous-day drafts, delivered/skipped/paused/missed statuses, price-snapshot preservation, and duplicate prevention.
- **Monthly Billing, Carry-Forward & Payments**: Draft previews, single & idempotent bulk finalization, snapshot vs. live balance separation, carry-forward without double-charging, FIFO/targeted payment allocation, one-tap Mark as Paid, owner-only payment reversal & invoice correction with audit history, and advance customer credits.
- **WhatsApp Bill Sharing**: Day-by-day monthly bill preview (including `"No delivery."` days, earlier unpaid bills by invoice number, payments applied, and refreshed live amount payable), inline WhatsApp number saving, `wa.me` launch, and itemized PDF share/download/print.
- **Dashboard, Expenses, Reports & Localization**: Today's yield & deliveries, billed sales vs. cash collected, expenses by category with receipts, cash flow reports with filters & CSV export, English & Marathi (`en` / `mr`), and an offline Demo Farm.
- **Offline Drafting & Sync**: Offline milk & delivery drafting with visible `Pending Sync` badges, sync queue, and conflict detection against confirmed server edits.

## Integer Units & Rounding Rule
- **Money**: Stored in integer **paise** (`₹1 = 100 paise`).
- **Quantities**: Stored in integer **millilitres** (`1 L = 1000 mL`).
- **Line Charge Rounding**: Half-up to the nearest paisa:
  `(millilitres * ratePerLitrePaise + 500) ~/ 1000`

## Firebase Setup & Billing Notes
1. Install Firebase CLI (`npm install -g firebase-tools`) and FlutterFire CLI (`dart pub global activate flutterfire_cli`).
2. Copy `.firebaserc.example` to `.firebaserc` (gitignored) and set your Firebase project ID. Never commit private credentials or `google-services.json` / `GoogleService-Info.plist` for production secrets.
3. Configure FlutterFire:
   ```bash
   flutterfire configure
   ```
   Or pass `--dart-define` values (`FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_PROJECT_ID`, `FIREBASE_STORAGE_BUCKET`, `FIREBASE_AUTH_DOMAIN`).
4. Deploy rules and indexes:
   ```bash
   firebase deploy --only firestore:rules,firestore:indexes,storage
   ```
5. **Firebase Billing Requirement**:
   - **Spark (Free)**: Authentication, Cloud Firestore, Firebase Hosting, Storage (within free limits), and local Firebase Emulators work without enabling billing.
   - **Blaze (Pay-as-you-go)**: Required to deploy Cloud Functions (`functions/`) to production. Without Blaze, run functions locally with the Firebase Emulator Suite (`USE_FIREBASE_EMULATOR=true`).

### Local Emulator Suite
```bash
cd functions && npm install && cd ..
firebase emulators:start
flutter run -d chrome --dart-define=USE_FIREBASE_EMULATOR=true --dart-define=FIREBASE_PROJECT_ID=dairy-ledger-local
```

## Windows Implementation Note
FlutterFire's `cloud_functions` plugin does not provide a production Windows C++ implementation, and native Windows builds require the Visual Studio "Desktop development with C++" workload. Dairy Ledger handles this in two ways:
1. **Verified Installable Windows Desktop App (PWA)**: Built via `flutter build web`, configured with `web/manifest.json` and installable via Edge/Chrome ("Install Dairy Ledger") or `windows_packaging/install_dairy_ledger_pwa.ps1`.
2. **Native Windows Runner + HTTPS Fallback**: `windows/` runner files are configured, and `FirebaseDairyRepository` automatically falls back to authenticated HTTPS Callable requests on Windows if native `cloud_functions` is unavailable.

## Running Tests
```bash
flutter analyze
flutter test
node --test functions/billing_core.test.js
```

## Build Commands
- **Web (and Windows PWA)**: `flutter build web --release`
- **Windows Native** (requires Visual Studio C++): `flutter build windows --release`
- **Android** (requires Android SDK + cmdline-tools + accepted licenses): `flutter build apk --release`
- **iOS** (requires macOS + Xcode + signing): `flutter build ipa --release`
