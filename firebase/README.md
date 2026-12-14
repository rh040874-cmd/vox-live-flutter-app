# VOX LIVE Firebase Security Rules

These rule files target the VOX LIVE Firebase project:

- Project: `vox-live-48978`
- Firestore database: `(default)`
- Storage bucket: `vox-live-48978.firebasestorage.app`

## Included files

- `firebase/firestore.rules`
- `firebase/storage.rules`
- Root `firebase.json` points Firebase CLI at these files.
- Root `.firebaserc` selects the VOX LIVE project for CLI commands.

## Validation status

The rules were exercised against the Firebase Emulator Suite using the non-production demo project `demo-vox-live-room-security`.

Latest validation:
- GitHub Actions run: `47904125054`
- Result: **23 tests passed, 0 failed**
- Checks include private-room reads, persistent room-owner access after host transfer, server-only agency membership/counters, prevention of client-forged agency identity, host-only earnings access, Family collection denial until a trusted Family backend exists, and private room-music storage reads.

## Deployment boundary

**These rules have not been deployed to the live Firebase project.** They are included for review and future controlled deployment. The Family collection is intentionally denied to client reads and writes until a real Family backend, invitation flow, and membership model are implemented.

When ready to deploy, review the rules first, then from the project root use:

```bash
firebase deploy --only firestore:rules,storage
```

This deploys only Firestore and Storage rules. It does not deploy Cloud Functions or change the Cloudflare Worker. Do not deploy until the production-data impact has been reviewed.
