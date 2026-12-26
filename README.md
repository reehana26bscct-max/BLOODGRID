# BLOODGRID

An Android-first Flutter health journal for seniors and the people they trust. The app records measurements for personal tracking; it does not diagnose conditions or recommend treatment.

## What is included

- Animated splash and three onboarding screens.
- Email/password sign-in, registration, password reset and sign-out using Firebase Authentication.
- On-device guest mode. Measurement records and profile details are stored with Android Keystore-backed secure storage and are kept separate per signed-in Firebase account.
- Dashboard, editable senior profile, emergency contact and profile photo.
- Blood pressure, blood glucose, heart rate, SpO2, temperature and weight records with dates, times, notes and supported units.
- Searchable-by-type/date history and interactive charts with day, week, month and custom date ranges.
- Daily local reminders, downloadable/shareable PDF reports with trend bars and dated readings.
- Firebase Storage profile photos, Firestore CRUD and a secure invite/revoke workflow for read-only caregiver access.
- Firestore offline persistence and an explicit retryable sync path. Local secure records remain available if Firebase is not configured or offline.
- Firestore and Storage rules that scope records to their owner and explicitly approved caregiver links.

## Local development

Install Flutter 3.50 or newer, Android SDK Platform 37, and JDK 21 or newer (select it as Android Studio's Gradle JDK). From this folder:

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

The app starts in private on-device mode until Firebase is configured. No service-account key or Firebase credentials are included in this repository.

## Firebase setup

1. Create a Firebase project and register an Android app with package ID `com.bloodgrid.app`.
2. Enable Email/Password in Firebase Authentication. Create Firestore and Storage.
3. Deploy `firestore.rules` and `storage.rules` (the accompanying `firebase.json` maps both files).
4. Provide Firebase application options through the required Dart defines. Do not put credentials in source code or commit local config files.

```powershell
flutter run `
  --dart-define=FIREBASE_API_KEY=<firebase-api-key> `
  --dart-define=FIREBASE_APP_ID=<android-firebase-app-id> `
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=<sender-id> `
  --dart-define=FIREBASE_PROJECT_ID=<project-id> `
  --dart-define=FIREBASE_STORAGE_BUCKET=<project-bucket>
```

The same defines are needed for a Firebase-enabled release build. Without them, the app clearly offers local-only mode and does not simulate authentication or cloud sync.

Caregiver invitations are one-time, randomly generated codes. A senior who creates a code grants the redeemed caregiver read-only access to that senior's profile and readings. Keep invitation codes private; the senior can revoke an accepted link in the profile. The Firestore rules deny cross-account access unless an accepted link document exists.

## Release build

```powershell
flutter analyze
flutter test
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`. The generated Gradle release variant uses Flutter's debug signing configuration so the APK is signed for development/testing. Before publishing, replace that with a private production keystore and keep its passwords and key files outside version control.

## Data and health disclaimer

Guest records are encrypted by the Android secure-storage plugin and stay on that device. Signed-in accounts use separate local secure-storage namespaces. Cloud sync reads from the authenticated user's Firestore paths and applies the supplied security rules; when offline, use the app locally and retry sync after reconnecting. Android app backup is disabled so local health records are not copied into device backups.

BLOODGRID is not a medical device. Reading ranges and charts are for organizing measurements only. Consult a qualified healthcare professional about health concerns.
