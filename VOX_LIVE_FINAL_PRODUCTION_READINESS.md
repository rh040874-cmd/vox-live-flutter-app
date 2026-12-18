# VOX LIVE — Final Production Release Readiness (18 Dec 2026)

This file records the one-time owner-side credentials and approvals required to complete the production rollout. Do not place secret values in this repository, source code, issues, or chat.

## Already verified in GitHub

- Flutter 3.50.3 Android debug APK build and iOS no-code-sign configuration build succeeded on 17 Dec 2026 (workflow run `50129186214`).
- Complete Flutter source ZIP packaging and verification succeeded on 18 Dec 2026 (workflow run `50223832756`).
- The Android debug APK certificate SHA-1 is `9a4183ad41a08589fe9f1714ce874ea0493e3c6b`.
- The current canonical Firebase rules copies were tested in isolated Firestore and Storage emulators by workflow run 50124649089; the run succeeded.
- The Worker staging candidate passes its Anti-Kick, PIN, seat-capacity, persistent-room, room music, Agency, Family and Couple bundle test groups in workflow run 50123471206.
- The production Cloudflare Worker is still on the 5 Dec 2026 production deployment. Do not assume the staging-only endpoints are live.

## Firebase rules deployment status (18 Dec 2026)

- The current canonical Firestore rules passed isolated emulator tests in run `50124649089`.
- The owner confirmed that the canonical Firestore Rules were manually published in Firebase Console on 18 Dec 2026. This is owner-reported completion; it has not been independently queried from the Firebase Console.
- Firebase Storage rules are still pending because Storage access/billing is not enabled. Do not enable billing just for this checklist. When Storage becomes available, publish only the canonical `firebase/storage.rules` file from this repository. Do not publish the earlier stale `Pasted text.txt` rules.
- The manual-only workflow `.github/workflows/deploy-firebase-rules.yml` remains available to run the emulator tests before a rules deployment. It requires a `FIREBASE_SERVICE_ACCOUNT_JSON` GitHub Actions secret with Firestore/Storage rules deployment permissions; never commit the JSON or paste it into chat.

## Cloudflare Worker staging environment

The Cloudflare Production environment has Firebase and LiveKit secret entries, as confirmed by the owner's 18 Dec screenshot; secret values are encrypted and were not inspected. Preview Base has the non-secret routing variables but was previously audited without the Firebase service-account and LiveKit secrets. Do not copy production credentials into Preview while it points at the production Firebase project. First provision an isolated, non-production Firebase staging project, then configure Preview Base for that project and its dedicated service account. Before real end-to-end tests, configure Preview Base with:

Plaintext variables:
- `FIREBASE_PROJECT_ID=<isolated-staging-project-id>`
- `FIREBASE_DATABASE_ID=(default)`
- `ALLOWED_ORIGINS=https://<isolated-staging-project-id>.web.app,https://<isolated-staging-project-id>.firebaseapp.com,https://preview.flutlab.io`

Encrypted secrets:
- `FIREBASE_SERVICE_ACCOUNT_JSON`
- `LIVEKIT_API_KEY`
- `LIVEKIT_API_SECRET`
- `LIVEKIT_URL`

The staging Preview cannot be tested against authenticated Firebase/LiveKit services until these values are entered. Production secrets are encrypted and are not exportable through this workflow.

## Google Sign-In

Register the debug build SHA-1 above under Firebase Console → Project Settings → Android app `com.voxlive.app` → SHA certificate fingerprints, then download a fresh `google-services.json` and rebuild.

The Play upload/release key and the Play App Signing certificate have their own fingerprints. Register their SHA-1 fingerprints too when those certificates exist. The debug SHA-1 is not a substitute for the release certificate.

## Google Play Billing

The Android client uses these exact one-time product IDs:
- `vox_coins_starter_10k`
- `vox_coins_starter_50k`
- `vox_coins_bronze_220k`
- `vox_coins_silver_600k`
- `vox_coins_gold_1350k`
- `vox_coins_diamond_3000k`

Create and activate matching products in Play Console with prices and coin amounts consistent with the server catalogue. Then grant the Google Play Android Publisher API service account access to the Play Console app `com.voxlive.app`.

Add these encrypted Cloudflare Worker secrets only after the service account and catalogue are ready:
- `GOOGLE_PLAY_SERVICE_ACCOUNT_KEY`
- `BILLING_BINDING_SECRET`

`BILLING_BINDING_SECRET_PREVIOUS` is optional and is only for controlled secret rotation. The production Worker audit found the two required billing secrets missing.

An internal-testing purchase must succeed end-to-end before public recharge is enabled. A client-side purchase callback is not evidence that coins were credited.

## Signed Play release AAB

The manual-only workflow is `.github/workflows/release-android-aab.yml`. It requires the owner's permanent Play upload keystore and these GitHub Actions secrets:
- `VOX_RELEASE_KEYSTORE_BASE64`
- `VOX_RELEASE_STORE_PASSWORD`
- `VOX_RELEASE_KEY_ALIAS`
- `VOX_RELEASE_KEY_PASSWORD`

Keep the upload keystore backed up securely by the app owner. Do not use the CI debug keystore as a Play upload key. Once these four secrets are present, run the AAB workflow from `master` with a new versionCode. The signed AAB is uploaded as a 30-day workflow artifact.

## Staging Worker preview verification (17 Dec 2026)

- Cloudflare Preview Base has the three non-secret variables configured, but they currently reference production project `vox-live-48978`; this is suitable only for Worker health/routing checks and must be changed to an isolated staging Firebase project before authenticated integration tests.
- Wrangler preview deployment failed initially because `[previews.vars]` was missing. The staging branch now includes those safe preview values and the generated tested `worker.js` entrypoint.
- GitHub Worker bundle validation run 50128160728 completed successfully. Cloudflare preview deployment version `81b6f4e9` is Ready; its version-specific `/health` returned `success=true` and canonical Firebase project `vox-live-48978`.
- That preview health response also reports `livekitConfigured=false`. The Preview Base still has no Firebase service-account or LiveKit secrets, so this proves preview routing/Worker startup only—not authenticated Firestore writes, LiveKit token generation, room audio, Family/Couple, or music streaming end-to-end.
- Production Worker remains on the previously deployed production version. The staging bundle has not been promoted to production.

## Release acceptance gate

Do not call the release complete until all of the following are verified:
1. Previews Base Worker has the staging-only Firebase/LiveKit secrets and the candidate passes live authenticated room/Family/Couple/music tests against a non-production Firebase project.
2. Current canonical Firestore rules are published in production (owner-confirmed); Storage rules are published only after Storage becomes available and after emulator validation.
3. Google Sign-In works on a physical Android device with the correct installed-build certificate registered.
4. Play Console product catalogue and Publisher API service account are active; internal-test purchase verifies server-side and credits exactly the server catalogue amount.
5. The production Worker candidate is reviewed and deployed separately after staging acceptance.
6. A signed release AAB builds with the owner's upload key and is accepted in Play Console internal testing.
