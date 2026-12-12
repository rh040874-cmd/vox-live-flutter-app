import fs from 'node:fs';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  doc,
  serverTimestamp,
  setDoc,
  writeBatch,
} from 'firebase/firestore';

const rules = fs.readFileSync('firebase/firestore.rules', 'utf8');
const testEnv = await initializeTestEnvironment({
  projectId: 'demo-vox-live-room-chat-rules',
  firestore: { rules },
});

try {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    for (const uid of ['alice', 'bob', 'charlie']) {
      await setDoc(doc(db, 'users', uid), {
        id: uid,
        status: 'active',
        isBanned: false,
        isSuspended: false,
        role: 'user',
        isOwner: false,
      });
    }
    await setDoc(doc(db, 'rooms', 'room_1'), {
      id: 'room_1',
      hostId: 'alice',
      ownerId: 'alice',
      status: 'live',
      roomMode: 'Public',
    });
    await setDoc(doc(db, 'rooms', 'room_1', 'members', 'bob'), {
      uid: 'bob',
      status: 'active',
      role: 'participant',
    });
  });

  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  const charlie = testEnv.authenticatedContext('charlie').firestore();

  const makeMessage = (senderId, text, type = 'text') => ({
    senderId,
    senderName: senderId === 'alice' ? 'Alice' : 'Bob',
    senderAvatar: '',
    senderLevel: 1,
    senderFrame: 'default_frame',
    text,
    type,
    createdAt: serverTimestamp(),
  });

  // Host and active members can write text messages that match the rules schema.
  await assertSucceeds(setDoc(
    doc(alice, 'rooms', 'room_1', 'chat_messages', 'host_message'),
    makeMessage('alice', 'Hello room'),
  ));
  await assertSucceeds(setDoc(
    doc(bob, 'rooms', 'room_1', 'chat_messages', 'member_message'),
    makeMessage('bob', 'Hello host'),
  ));

  // Non-members, unsupported message types, empty messages, and overlong messages fail.
  await assertFails(setDoc(
    doc(charlie, 'rooms', 'room_1', 'chat_messages', 'outsider_message'),
    makeMessage('charlie', 'I am not a room member'),
  ));
  await assertFails(setDoc(
    doc(bob, 'rooms', 'room_1', 'chat_messages', 'gift_message'),
    makeMessage('bob', 'Gift event', 'gift'),
  ));
  await assertFails(setDoc(
    doc(bob, 'rooms', 'room_1', 'chat_messages', 'long_message'),
    makeMessage('bob', 'x'.repeat(351)),
  ));
  await assertFails(setDoc(
    doc(bob, 'rooms', 'room_1', 'chat_messages', 'empty_message'),
    makeMessage('bob', '   '),
  ));

  // A sender cannot spoof another user's identity.
  const spoofBatch = writeBatch(bob);
  spoofBatch.set(
    doc(bob, 'rooms', 'room_1', 'chat_messages', 'spoofed_message'),
    {
      ...makeMessage('alice', 'Spoofed sender'),
      senderId: 'alice',
    },
  );
  await assertFails(spoofBatch.commit());

  console.log('PASS: room host and active members can send text messages.');
  console.log('PASS: non-members and spoofed senders cannot post room chat.');
  console.log('PASS: message type, empty text, and 350-character limits are enforced.');
} finally {
  await testEnv.cleanup();
}
