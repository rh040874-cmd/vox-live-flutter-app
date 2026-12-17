# VOX LIVE — Project Handover

## Project identity

- Firebase project: `vox-live-48978`
- Firestore database: `(default)`
- Android application ID: `com.voxlive.app`
- iOS bundle ID: `com.voxlive.app`
- Storage bucket: `vox-live-48978.firebasestorage.app`
- Cloudflare Worker API: `https://vox-live-room-api.husnain-ifra.workers.dev`
- Flutter/Dart CI SDK: Flutter 3.50.3 (Dart 3.13+)
- iOS deployment target: 15.0

## Included Flutter project

This archive contains the full tracked Flutter project, not just `lib/`: `lib/`, `test/`, `assets/`, `android/`, `ios/`, `pubspec.yaml`, `pubspec.lock`, Android Gradle wrapper, `lib/firebase_options.dart`, `android/app/google-services.json`, `firebase/firestore.rules`, `firebase/storage.rules`, `firebase.json`, and `.firebaserc`.

## FlutLab import

1. Import the complete ZIP as a Flutter project in FlutLab.
2. Keep the full folder structure; do not upload only the `lib` directory.
3. Run package resolution / `flutter pub get`.
4. Build Android after the import.

GitHub changes do not appear in FlutLab automatically. Download and import the newly generated full project ZIP after code changes are verified.

## Room, Family and Couple functionality

- Room creation defaults to 10 seats; supported capacities are 10, 15 and 20. Room settings retain seat capacity, room cover and theme.
- Room lock requires a four-digit PIN; the server verifies the PIN before allowing entry.
- Room music is uploaded to private owner-scoped storage and streamed through the authenticated Worker. Only permitted owners/hosts can manage playback; original room owner permissions survive host transfer.
- Rooms persist when a host/owner leaves; ordinary leave does not archive a room. Platform-admin-only archive behavior is enforced in the staging Worker candidate.
- Mine/Profile exposes the user's own room shortcut, profile-picture upload and a copy-account-UID action.
- Family Center uses authenticated Worker endpoints for create, invite, accept/decline, member removal, leave, ownership transfer, close and status. A user can only join after accepting an invitation; family size is limited to 20.
- Couple Center provides consent-based CP invite, accept/decline/cancel, status and end actions. Both profiles are unlinked when CP ends.
- Couple and Family direct client writes are blocked by Firestore rules; trusted state is server-authored.

## Validation and deployment boundary

- The GitHub quality gate runs Dart analysis, Flutter tests, Firestore and Storage Emulator tests, and Android Gradle configuration checks.
- Family/Couple security tests verify that family documents and subcollections are not directly readable or writable by app clients, Couple records can only be read by their participants, and CP invitations remain server-only.
- The Cloudflare Worker changes including Family/Couple lifecycle endpoints, Anti-Kick, room PIN, 10/15/20 seats, room music and persistent-room protections are on the private `worker-bundle-staging` branch. The staging CI test suite passed, but this candidate has **not** been deployed to production.
- The live Cloudflare Worker remains on the previously deployed production version. Do not assume the staging-only features are active in the live app until a separate non-production Firebase/Worker end-to-end test and production release are completed.
- Firebase Firestore and Storage rules have only been tested in local emulators; they have **not** been deployed to the live Firebase project.
- Preserve the existing Cloudflare production `ALLOWED_ORIGINS` list, including the FlutLab preview origin, during any future release.

## Google Sign-In

- The sign-in screen already includes Google sign-in and the Android Firebase config has exactly one matching `com.voxlive.app` client.
- Add the SHA-1 fingerprint of the actual APK signing certificate used for the installed build to Firebase Console → Project Settings → Android app `com.voxlive.app` → SHA certificate fingerprints. Then download a fresh `google-services.json`, replace `android/app/google-services.json`, and rebuild.
- Google account 2-Step Verification is not a substitute for adding the APK signing certificate fingerprint.
- Google Sign-In still requires a physical-device test after the matching SHA-1 is registered.

## Google Play Billing

- The Android Wallet screen verifies purchase tokens through the authenticated Worker; client-side success alone does not credit coins.
- The Worker requires encrypted secrets `GOOGLE_PLAY_SERVICE_ACCOUNT_KEY` and `BILLING_BINDING_SECRET` (optional `BILLING_BINDING_SECRET_PREVIOUS` during rotation). These values must be added in Cloudflare Worker Settings → Variables and Secrets as Secret values; do not commit or paste them into chat.
- The Google Play Console products must exist and match the Android product IDs: `vox_coins_starter_10k`, `vox_coins_starter_50k`, `vox_coins_bronze_220k`, `vox_coins_silver_600k`, `vox_coins_gold_1350k`, `vox_coins_diamond_3000k`.
- Service-account access, secrets, Play Console product setup and an internal-testing purchase must all be completed before recharge is enabled for public users.

## Release signing and rollout

- A debug APK is for testing only. No owner's Play Store release keystore is included; create/use the owner's secure release keystore before generating a Play Store AAB.
- Do not deploy the Worker candidate or Firebase rules directly to live from a staging build. First test on a separate non-production Firebase/Worker environment, verify FlutLab preview CORS, room audio, uploads, Family/CP flows and billing, then use a separately reviewed production release.
- No paid-plan upgrade or card entry was performed as part of this work. Check provider quotas and current plan limits before public launch.

## Wallet history and latest verified build

- The full-screen My Wallet page displays the live coin/diamond balances and the newest 30 entries from the user's server-authored `/users/{userId}/transactions` subcollection.
- The Worker writes recharge, gift sent, lucky refund, VIP coin purchase and store purchase entries using `type`, `coinsAmount`, `diamondsAmount`, `description` and server timestamps. The history UI displays the available transaction types.
- Firestore rules allow each user to read only their own transaction subcollection and deny all client-side transaction writes. The emulator regression test verifies owner-only reads and rejected forged writes.
- Latest completed verification for Flutter revision `b87ef91259c3a139479d6024345aad3bed467e5b`: Android debug APK build SUCCESS, iOS no-signing configuration build SUCCESS, and the pre-build quality/security gate SUCCESS. Flutter analysis reported no issues; all 34 Flutter tests passed; Firestore and Storage Emulator suites passed.
- Stable CI debug certificate SHA-1: `9a4183ad41a08589fe9f1714ce874ea0493e3c6b`. SHA-256: `e9b485860ff717fda70394953f4ec9a99027d85bb696921b726c869f654ed889`. The CI now restores a persistent debug keystore cache so the fingerprint stays stable across future builds.
- The APK is a debug/testing build, not a Play Store release AAB. Register the SHA-1 in Firebase Console for Android app `com.voxlive.app`, download fresh `google-services.json`, then physically test Google Sign-In.
- Latest verified workflow runs: [Flutter build](https://github.com/rh040874-cmd/vox-live-flutter-app/actions/runs/49892625857) and [quality/security gate](https://github.com/rh040874-cmd/vox-live-flutter-app/actions/runs/49892637371).

## Production Cloudflare audit (read-only, Dec 17, 2026)

- Production Worker `vox-live-room-api` was deployed as version `6a52b401` on Dec 5, 2026 at 21:17:31 UTC from the GitHub `main` branch. The read-only health check currently returns `success=true`, canonical Firebase project `vox-live-48978` and `livekitConfigured=true`.
- Production `ALLOWED_ORIGINS` already contains `https://vox-live-48978.web.app`, `https://vox-live-48978.firebaseapp.com` and `https://preview.flutlab.io`.
- Existing encrypted production secrets are present: `FIREBASE_SERVICE_ACCOUNT_JSON`, `LIVEKIT_API_KEY`, `LIVEKIT_API_SECRET` and `LIVEKIT_URL`.
- Missing billing secrets: `GOOGLE_PLAY_SERVICE_ACCOUNT_KEY` and `BILLING_BINDING_SECRET`. `BILLING_BINDING_SECRET_PREVIOUS` is optional and should only be added during a secret rotation. Secret values were not read or modified.
- The read-only audit did not deploy the staging bundle or alter production settings. Family/Couple, Anti-Kick and later room changes in the staging candidate are not live until their separate non-production end-to-end checks and release review are completed.

## CI resilience

- The Android debug signing keystore is restored from a persistent Actions cache so successive debug builds use the same certificate fingerprint.
- Android build and security-gate workflows retry recognized transient NDK archive and Kotlin Gradle repository metadata failures up to three attempts, clearing only the affected incomplete NDK or Gradle metadata cache.
- Documentation-only handover edits no longer trigger a full Android/iOS compile. The complete source packaging workflow waits for a successful build and downloads the iOS Podfile.lock from that exact workflow run.
