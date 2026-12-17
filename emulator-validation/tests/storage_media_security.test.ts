import test, { before, beforeEach, after } from 'node:test';
import assert from 'node:assert/strict';
import {
  initializeTestEnvironment,
  RulesTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  deleteObject,
  getBytes,
  ref,
  uploadBytes,
} from 'firebase/storage';
import * as fs from 'node:fs';

const PROJECT_ID = 'demo-vox-live-room-security';
const ALICE_UID = 'media_owner_uid';
const BOB_UID = 'other_media_user_uid';

let testEnv: RulesTestEnvironment | undefined;

function storageFor(uid: string) {
  if (!testEnv) throw new Error('Storage rules test environment has not initialized');
  return testEnv.authenticatedContext(uid).storage();
}

before(async () => {
  const rules = fs.readFileSync('storage.rules', 'utf8');
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    storage: {
      host: '127.0.0.1',
      port: 9199,
      rules,
    },
  });
});

beforeEach(async () => {
  if (!testEnv) throw new Error('Storage rules test environment has not initialized');
  await testEnv.clearStorage();
});

after(async () => {
  if (testEnv) await testEnv.cleanup();
});

const jpegBytes = new Uint8Array([0xff, 0xd8, 0xff, 0xd9]);
const mp3Bytes = new Uint8Array([0x49, 0x44, 0x33, 0x04, 0x00]);

test('Profile and room-cover images are writable only by their UID owner', async () => {
  const alice = storageFor(ALICE_UID);
  const bob = storageFor(BOB_UID);

  const profileRef = ref(alice, `users/${ALICE_UID}/profile/avatar.jpg`);
  const coverRef = ref(alice, `users/${ALICE_UID}/room-covers/room-cover.webp`);

  await assertSucceeds(uploadBytes(profileRef, jpegBytes, {
    contentType: 'image/jpeg',
  }));
  await assertSucceeds(uploadBytes(coverRef, jpegBytes, {
    contentType: 'image/webp',
  }));

  await assertFails(uploadBytes(
    ref(bob, `users/${ALICE_UID}/profile/forged-avatar.jpg`),
    jpegBytes,
    { contentType: 'image/jpeg' },
  ));
  await assertFails(uploadBytes(
    ref(bob, `users/${ALICE_UID}/room-covers/forged-cover.jpg`),
    jpegBytes,
    { contentType: 'image/jpeg' },
  ));

  // Authenticated profile/room-card clients can read uploaded pictures.
  await assertSucceeds(getBytes(ref(bob, profileRef.fullPath)));
  await assertSucceeds(getBytes(ref(bob, coverRef.fullPath)));

  // Another signed-in user cannot delete the owner's stored picture.
  await assertFails(deleteObject(ref(bob, profileRef.fullPath)));
  await assertSucceeds(deleteObject(profileRef));
});

test('Image uploads reject unsupported MIME types and files larger than 8 MiB', async () => {
  const alice = storageFor(ALICE_UID);
  await assertFails(uploadBytes(
    ref(alice, `users/${ALICE_UID}/profile/animated.gif`),
    jpegBytes,
    { contentType: 'image/gif' },
  ));

  const oversizedImage = new Uint8Array(8 * 1024 * 1024 + 1);
  await assertFails(uploadBytes(
    ref(alice, `users/${ALICE_UID}/room-covers/oversized.jpg`),
    oversizedImage,
    { contentType: 'image/jpeg' },
  ));
});

test("Room music uploads are restricted to the owner UID namespace and audio MIME types", async () => {
  const alice = storageFor(ALICE_UID);
  const bob = storageFor(BOB_UID);
  const ownTrack = ref(alice, `users/${ALICE_UID}/room-music/room-123/track.mp3`);

  await assertSucceeds(uploadBytes(ownTrack, mp3Bytes, {
    contentType: 'audio/mpeg',
  }));
  await assertSucceeds(getBytes(ownTrack));
  // Even an authenticated room participant cannot bypass the Worker stream
  // and fetch the raw object directly from Firebase Storage.
  await assertFails(getBytes(ref(bob, ownTrack.fullPath)));
  await assertFails(uploadBytes(
    ref(bob, `users/${ALICE_UID}/room-music/room-123/forged.mp3`),
    mp3Bytes,
    { contentType: 'audio/mpeg' },
  ));
  await assertFails(uploadBytes(
    ref(alice, `users/${ALICE_UID}/room-music/room-123/not-audio.jpg`),
    jpegBytes,
    { contentType: 'image/jpeg' },
  ));
});

test('Unlisted Storage paths and unauthenticated uploads remain denied', async () => {
  const alice = storageFor(ALICE_UID);
  const unauthenticated = testEnv!.unauthenticatedContext().storage();

  await assertFails(uploadBytes(
    ref(alice, 'unlisted-public-files/avatar.jpg'),
    jpegBytes,
    { contentType: 'image/jpeg' },
  ));
  await assertFails(uploadBytes(
    ref(unauthenticated, `users/${ALICE_UID}/profile/anonymous.jpg`),
    jpegBytes,
    { contentType: 'image/jpeg' },
  ));
});
