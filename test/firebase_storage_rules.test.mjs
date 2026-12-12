import fs from 'node:fs';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  getBytes,
  ref,
  uploadBytes,
} from 'firebase/storage';

const rules = fs.readFileSync('firebase/storage.rules', 'utf8');
const testEnv = await initializeTestEnvironment({
  projectId: 'demo-vox-live-storage-rules',
  storage: { rules },
});

try {
  const alice = testEnv.authenticatedContext('alice').storage();
  const bob = testEnv.authenticatedContext('bob').storage();
  const imageBytes = new Uint8Array([0x89, 0x50, 0x4e, 0x47]);
  const audioBytes = new Uint8Array([0x49, 0x44, 0x33, 0x04]);

  // Profile and room-cover images are writable by their owner and readable by signed-in users.
  const profilePath = 'users/alice/profile/profile.png';
  await assertSucceeds(uploadBytes(ref(alice, profilePath), imageBytes, {
    contentType: 'image/png',
  }));
  await assertSucceeds(getBytes(ref(bob, profilePath)));
  await assertFails(uploadBytes(ref(alice, 'users/bob/profile/forged.png'), imageBytes, {
    contentType: 'image/png',
  }));
  await assertFails(uploadBytes(ref(alice, 'users/alice/profile/forged.svg'), imageBytes, {
    contentType: 'image/svg+xml',
  }));

  const coverPath = 'users/alice/room-covers/room.png';
  await assertSucceeds(uploadBytes(ref(alice, coverPath), imageBytes, {
    contentType: 'image/png',
  }));
  await assertSucceeds(getBytes(ref(bob, coverPath)));

  // Room music stays private to the uploader and accepts only approved audio MIME types.
  const musicPath = 'users/alice/room-music/room_1/song.mp3';
  await assertSucceeds(uploadBytes(ref(alice, musicPath), audioBytes, {
    contentType: 'audio/mpeg',
  }));
  await assertSucceeds(getBytes(ref(alice, musicPath)));
  await assertFails(getBytes(ref(bob, musicPath)));
  await assertFails(uploadBytes(ref(bob, 'users/alice/room-music/room_1/forged.mp3'), audioBytes, {
    contentType: 'audio/mpeg',
  }));
  await assertFails(uploadBytes(ref(alice, 'users/alice/room-music/room_1/forged.bin'), audioBytes, {
    contentType: 'application/octet-stream',
  }));

  // Unlisted object paths are denied by default.
  await assertFails(uploadBytes(ref(alice, 'miscellaneous/file.bin'), audioBytes, {
    contentType: 'application/octet-stream',
  }));

  console.log('PASS: profile and room-cover images are owner-writable and signed-in readable.');
  console.log('PASS: profile image path ownership and MIME validation are enforced.');
  console.log('PASS: room music is private to its uploader and validates audio MIME types.');
  console.log('PASS: unlisted Storage paths are denied.');
} finally {
  await testEnv.cleanup();
}
