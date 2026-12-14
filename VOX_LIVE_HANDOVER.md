# VOX LIVE — Project Handover

## Project identity

- Firebase project: `vox-live-48978`
- Firestore database: `(default)`
- Android application ID: `com.voxlive.app`
- iOS bundle ID: `com.voxlive.app`
- Storage bucket: `vox-live-48978.firebasestorage.app`

## Included Flutter project

This archive contains the full tracked Flutter project, not just `lib/`:

- `lib/`, `test/`, `assets/`
- `android/`, `ios/`
- `pubspec.yaml`, `pubspec.lock`
- `lib/firebase_options.dart`
- `android/app/google-services.json` (the matching `com.voxlive.app` Firebase client is included)
- `firebase/firestore.rules`, `firebase/storage.rules`, `firebase.json`, `.firebaserc`

## FlutLab import

1. Import the complete ZIP as a Flutter project in FlutLab.
2. Keep the full folder structure; do not upload only the `lib` directory.
3. Run package resolution / `flutter pub get`.
4. Build Android after the import. The project was configured and verified through GitHub Actions.

The Android Firebase config was checked against the Gradle `applicationId` and Dart `FirebaseOptions.android.appId`.

## Validation and deployment boundary

- Flutter tests and Android debug build are verified by GitHub Actions for the specific source commit recorded in the handover.
- Firestore and Storage rules passed the Firebase Emulator Suite on the demo project `demo-vox-live-room-security`.
- Family collection access is intentionally denied until a trusted Family backend and membership/invitation flow exist.
- **Firebase rules have not been deployed to the live project.**
- **The Cloudflare Worker candidate has not been deployed to production.** The staged build is included separately under `cloudflare-worker-staging/` in the consolidated delivery.
- Do not paste or commit Cloudflare secret values. Configure them only as encrypted Worker secrets in the Cloudflare dashboard.
- No release signing keystore is included. The verified Android output is a debug APK; Play Store release signing requires the owner's own release keystore.

## Free-tier note

The project targets the Firebase Spark project ID above. No paid-plan upgrade or card entry was performed as part of this work. Always check provider quotas and current plan limits before opening the service publicly.
