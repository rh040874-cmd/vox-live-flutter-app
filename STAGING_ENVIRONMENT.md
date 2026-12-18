# VOX LIVE isolated Android staging

This branch is an Android-only staging build. It is intentionally isolated from the production branch.

- Firebase project: `vox-live-staging`
- Android application ID: `com.voxlive.app.staging`
- Cloudflare Worker: `https://613c2993-vox-live-room-api.husnain-ifra.workers.dev`
- Production `master` and the production Worker are not changed by this branch.

## Current limitations

- The uploaded staging `google-services.json` contains no OAuth clients. Email/password sign-in can be tested after enabling that provider in the staging Firebase project. Google Sign-In requires the staging Android SHA-1 to be registered and a refreshed config file containing the OAuth client entries.
- Firebase Storage uploads cannot be verified until Storage is available in the staging project. Do not enable or bill Storage as part of this staging setup.
- iOS and Web staging Firebase apps have not been registered; this branch intentionally refuses to initialize them.

## Build

The `staging-android-build.yml` workflow builds a debug APK and uploads it as `vox-live-android-staging-apk`.
