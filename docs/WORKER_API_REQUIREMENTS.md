# VOX LIVE — Cloudflare Worker Requirements for Room & Profile Features

**Flutter branch:** `feature/vox-live-room-profile-upgrades`  
**Worker base URL:** `https://vox-live-room-api.husnain-ifra.workers.dev`

This is the backend contract required by the current Flutter feature branch. These endpoints and invariants are **not implemented by this Flutter repository**. The Worker must implement them before the new PIN, dynamic seats, Anti-Kick, persistent-room, and shared-music features are production-ready.

## Security invariants

1. Every endpoint requires a verified Firebase ID token. Resolve the caller UID from the verified token; never trust a caller-provided UID.
2. The room's immutable `ownerId` is the creator UID. `hostId` is the current active stage host. A host handover must never overwrite `ownerId`.
3. `seatCount` is restricted to exactly `10`, `15`, or `20`. Seat index zero is the host seat; valid seat indices are `0..seatCount-1`.
4. The Worker, not the client, enforces room roles, owner rights, Anti-Kick, PIN verification, and seat capacity.
5. Never store a room PIN in plaintext. Never accept a client-provided `antiKickProtected` flag as authoritative.
6. Do not close LiveKit or mark the room closed when the owner leaves, presses the room's exit/close button, or when the last person leaves. The room is a persistent object owned by `ownerId`.
7. Only an explicit platform-administrator archive/delete operation may permanently archive a room. Ordinary room exit must not call that operation.

## Existing endpoint changes

### `POST /v1/rooms/create`

Flutter sends:

```json
{
  "title": "Room title",
  "ownerId": "verified-caller-uid",
  "category": "Music Jam",
  "theme": "midnight-club",
  "roomMode": "Public",
  "seatCount": 10,
  "thumbnail": "Firebase Storage download URL",
  "countryCode": "PK",
  "operationId": "create_uid_timestamp"
}
```

Required Worker behaviour:
- Confirm `ownerId` equals the verified token UID; otherwise use the token UID and reject mismatches.
- Persist `ownerId`, `hostId`, `seatCount`, `thumbnail`, `createdAt`, `status: live`, and `lifecycleState: active` on `/rooms/{roomId}`.
- Create exactly `seatCount` seat documents, indices `0..seatCount-1`; seat zero starts as Host.
- Make creation idempotent using `operationId`.
- Validate `thumbnail` points to the caller's `users/{uid}/room-covers/` Storage namespace before accepting it.
- Return `{ "success": true, "roomId": "...", "seatCount": 10 }`.

### `POST /v1/rooms/moderate` with `action: update_settings`

Required:
- Caller must be immutable room owner or current host with the relevant permission.
- Accept only the supported setting fields: title, activeTheme, seatCount, thumbnail, and any existing allow-listed audio/settings fields.
- Reject every seat count outside 10/15/20.
- On increasing capacity, provision the new seat docs atomically or idempotently.
- On decreasing capacity, reject if any occupied or locked seat would be removed. Delete only empty out-of-range seat docs and update the room document in the same logical operation.
- Validate a new `thumbnail` URL belongs to the room owner's `users/{ownerId}/room-covers/` Storage namespace.
- Do not change room ID, ownerId, hostId, room history, playlist, or membership just because title/theme/photo/seat count changes.

### `POST /v1/rooms/leave`

Required persistent-owner leave behaviour:
- Remove only the authenticated caller's membership and vacate their own occupied seat.
- If the caller is `hostId`, atomically elect/transfer `hostId` to an eligible active member. Preserve the room's `ownerId`.
- If no eligible member is present, keep the room document live with its seat configuration, thumbnail, access rules, and music playlist intact. Do not tear down the LiveKit room; allow a later member/owner to re-enter.
- Leaving must never mark room `closed`/ `archived` and must not broadcast a forced leave to remaining members.
- If the original owner returns after host handover, the Worker must continue to recognize `ownerId` as the owner, independently of current `hostId`.

### `POST /v1/rooms/close`

The current Flutter exit UI no longer calls this route. Ensure ordinary authenticated hosts cannot use it to terminate a persistent room. Restrict archive/delete to a platform-admin-only operation with an explicit separate confirmation workflow.

## Four-digit Room PIN endpoints (new)

### `POST /v1/rooms/lock-with-pin`

Request:
```json
{ "roomId": "room-id", "pin": "4821" }
```

Required:
- Caller must be the room owner/current host.
- Require exactly four ASCII digits.
- Generate a cryptographically random per-room salt and store only a PBKDF2-HMAC-SHA256 hash (or an equally strong password KDF) in server-only room security metadata. Never persist or log the PIN.
- Mark the room locked only after the PIN hash and lock state are successfully written.
- Apply rate limits to PIN changes and verifications.

### `POST /v1/rooms/verify-pin`

Request:
```json
{ "roomId": "room-id", "pin": "4821" }
```

Required:
- Require exactly four digits and constant-time hash comparison.
- Limit attempts per UID and per room/IP; add cooldown after repeated failures.
- On success, create a short-lived server-side grant for `(roomId, uid)` (for example, 10 minutes) and return `{ "verified": true }`.
- On failure return `{ "verified": false }` without revealing whether the room exists or which part was wrong.
- Existing room-join validation and LiveKit-token issuance must check that grant for locked rooms. A client-only PIN dialog is not an access-control boundary.
- Owner can enter their own locked room without a visitor PIN. Replacing/removing PIN must require owner authorization.

## Anti-Kick enforcement

The VIP product already defines:
- VIP 4–6: Anti-Kick in public rooms.
- VIP 7: Anti-Kick in every room.

For **every** moderation operation which removes a room member or kicks a seat:
1. Load the target's authoritative user/VIP document from Firestore using the Firebase Admin SDK.
2. Determine active tier from verified `vipLevel` / `vipTier` and expiry timestamp; expired VIP is not protected.
3. Reject the kick with a stable `ANTI_KICK_PROTECTED` response when VIP 7 is active, or when VIP 4–6 is active and the room is Public.
4. Apply this check to both `kick_room` and `kick_seat`, and every alternate kick/remove endpoint. Co-host/moderator permission checks do not override Anti-Kick.
5. Recalculate entitlement at the time of kick. Never trust a client's `antiKickProtected`, VIP tier, seat metadata, or UI state.
6. When streaming member metadata, the Worker may emit `antiKickProtected` for display, but it is display-only. Client enforcement is already present as a convenience guard.

## Room Music endpoints (new)

Audio upload storage path used by Flutter:
`users/{verifiedUploaderUid}/room-music/{roomId}/{timestamp}.{mp3|m4a|aac|wav}`

Firebase Storage rules cap files at 25 MB and allow only supported audio content types.

### `POST /v1/rooms/music/add-track`

Current Flutter request:
```json
{
  "roomId": "room-id",
  "title": "Track name",
  "downloadUrl": "Firebase Storage download URL",
  "storagePath": "users/uid/room-music/room-id/timestamp.mp3",
  "fileSize": 123456,
  "format": "mp3"
}
```

Required:
- Only immutable room owner may upload/add a track.
- Derive uploader UID from verified auth; require it to match the Storage object path.
- Confirm the Storage object exists, is <=25 MB and its server-reported content type is one of MP3/M4A/AAC/WAV. Do not trust fileSize/format from JSON.
- Validate the object is scoped to the requested room and creator UID. Do not accept arbitrary external URLs.
- Prefer resolving the download URL from the verified Firebase Storage object rather than trusting the provided URL.
- Create `/rooms/{roomId}/musicTracks/{trackId}` with title, storagePath, downloadUrl, format, fileSize, uploadedBy, createdAt and status.
- Reject playlist writes from non-owners. Return the new `trackId`.

### `POST /v1/rooms/music/control`

Allowed actions: `play`, `pause`, `resume`, `next`, `previous`, `seek`, `stop`.

- Only immutable room owner/current host may control shared playback.
- Validate the selected track belongs to this room.
- Write one shared document at `/rooms/{roomId}/musicPlayer/state` with `trackId`, `isPlaying`, `status`, `positionMs`, `updatedAt`, `updatedBy`, and optionally durationMs.
- For next/previous, select track server-side from the room playlist; never accept arbitrary user URLs.
- Update timestamps using server time. All listeners consume this document and `musicTracks` collection in real time.
- Do not delete the playlist when the owner leaves or when the room has zero active members.

## Storage paths and rules

The Flutter repository adds `storage.rules`:
- `users/{uid}/profile/{fileName}`: owner-write, authenticated-read, image only, max 8 MB.
- `users/{uid}/room-covers/{fileName}`: owner-write, authenticated-read, image only, max 8 MB.
- `users/{uid}/room-music/{roomId}/{fileName}`: owner-write, authenticated-read, supported audio only, max 25 MB.

Deploy these rules in Firebase Console → Storage → Rules (or through Firebase CLI with the Storage rules file). The Worker must independently enforce room ownership before attaching an uploaded audio/cover object to room metadata.

## Required Firestore shape

`/rooms/{roomId}`:
- `ownerId`: immutable original creator UID
- `hostId`: current host UID (may change)
- `seatCount`: 10, 15, or 20
- `thumbnail`: optional verified room-cover URL
- `status: live`, `lifecycleState: active|locked` while persistent
- existing room metadata and counters

`/rooms/{roomId}/seats/seat_{index}`:
- exactly one document for each index from zero through seatCount minus one
- server-owned occupant, lock, mute, and role state
- if sending VIP details for client display, derive them from the user's authoritative user document

`/rooms/{roomId}/members/{uid}`:
- active/left/kicked state and role
- `antiKickProtected` may be emitted as display metadata, but never treated as authoritative by the Worker

`/rooms/{roomId}/musicTracks/{trackId}`: immutable room playlist records.

`/rooms/{roomId}/musicPlayer/state`: shared playback cursor/state.

PIN salt/hash and PIN grants should live in server-only security documents or fields not readable by clients.
