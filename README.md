# VOX LIVE Flutter Android project

This branch imports the Flutter client snapshot from the supplied 2026-12-04 project archive.

## Environment wired for this import
- Firebase project: `vox-live-48978`
- Android application ID: `com.voxlive.app`
- Android Firebase App ID: `1:890457654253:android:5cd6adbb8314e0e6ffdde4`
- Room API: `https://vox-live-room-api.husnain-ifra.workers.dev`
- Android Google Services file: `android/app/google-services.json`
- POSIX Gradle wrapper mode: executable (`100755`)

## Before building
Run `flutter pub get` in FlutLab so it resolves and writes the dependency lockfile for the current Flutter/Dart SDK. Then build the Android APK.

## Important
This is a historical source snapshot, not a verified copy of any newer unsaved changes in the live FlutLab editor. Check the app in FlutLab before treating it as the latest release source. No service-account private key, LiveKit API secret, release keystore, or `.env` file is included.
