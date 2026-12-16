# Firebase setup

Do this when you are ready for real accounts and online backup. Nothing has been deployed yet.

## 1. Create the project
1. Open https://console.firebase.google.com and create a project.
2. **Authentication** > Sign-in method > enable **Email/Password**.
3. **Firestore Database** > Create database > production mode > region `asia-south1` (Mumbai).
4. **Storage** > Get started (only needed for cow photos; Google may ask for the Blaze plan).
5. **Project settings** > Your apps > add a Web app and an Android app (`com.example.rs_milk_mojo`, or your own id after changing it in `android/app/build.gradle.kts`). Add an iOS app if needed.

## 2. Create your config file
Create `firebase.env.json` in the project folder, with the values from Project settings. Do not commit it.

```json
{
  "FIREBASE_API_KEY": "...",
  "FIREBASE_APP_ID": "...",
  "FIREBASE_MESSAGING_SENDER_ID": "...",
  "FIREBASE_PROJECT_ID": "...",
  "FIREBASE_STORAGE_BUCKET": "..."
}
```

`FIREBASE_APP_ID` and `FIREBASE_API_KEY` differ between Android, iOS and Web, so keep one file per platform (for example `firebase.android.json`, `firebase.web.json`).

## 3. Deploy the security rules
```bash
npm install -g firebase-tools
firebase login
firebase use --add
firebase deploy --only firestore:rules,firestore:indexes,storage
```

The rules allow each signed-in farmer to read and write only `farms/{their own uid}/...`.

## 4. Run or build with Firebase
```bash
flutter run --dart-define-from-file=firebase.android.json
flutter build apk --release --dart-define-from-file=firebase.android.json
flutter build web --dart-define-from-file=firebase.web.json
```

## 5. Check before giving it to the farmers
The Firebase code and rules compile but have **never run against a real project**. With a test account:

- [ ] Register, finish setup, close and reopen the app
- [ ] Add a customer, save milk, record a payment, delete that payment
- [ ] Add an expense and a cow with a photo
- [ ] Turn on airplane mode, save milk, turn it off, confirm it uploads
- [ ] Register a second account and confirm it sees none of the first one's data

For web cow photos you also need to set CORS on the Storage bucket (see Firebase docs).

## 6. Optional: Cloud Functions
`functions/` contains two triggers that recalculate monthly totals on the server as a safety net (useful if one farmer uses two phones at once). The app works without them. They need the Blaze plan:

```bash
cd functions && npm install && cd ..
firebase deploy --only functions
```

## Data layout
```
farms/{uid}                               profile
farms/{uid}/customers/{id}
farms/{uid}/milkDays/{yyyy-MM-dd_shift}   one document per date + shift
farms/{uid}/months/{yyyy-MM}              per-customer milk and paid totals
farms/{uid}/payments/{id}
farms/{uid}/cows/{id}
farms/{uid}/expenses/{id}
```

## Test mode data
Data entered in test mode stays on that device and is **not** uploaded when you switch to Firebase. Start real record-keeping after Firebase is connected.
