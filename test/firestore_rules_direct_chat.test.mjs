import fs from 'node:fs';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  updateDoc,
  writeBatch,
} from 'firebase/firestore';

const rules = fs.readFileSync('firebase/firestore.rules', 'utf8');
const testEnv = await initializeTestEnvironment({
  projectId: 'demo-vox-live-direct-chat-rules',
  firestore: { rules },
});

function conversationData(chatId, participants, lastMessage, senderId) {
  return {
    chatId,
    participants,
    lastMessage,
    lastMessageSenderId: senderId,
    lastMessageTimestamp: serverTimestamp(),
    participantDetails: {
      alice: { name: 'Alice', avatar: '' },
      bob: { name: 'Bob', avatar: '' },
    },
  };
}

function messageData({ id, chatId, senderId, recipientId, text }) {
  return {
    id,
    chatId,
    senderId,
    senderName: senderId === 'alice' ? 'Alice' : 'Bob',
    senderAvatar: '',
    recipientId,
    text,
    timestamp: serverTimestamp(),
    isRead: false,
  };
}

try {
  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  const charlie = testEnv.authenticatedContext('charlie').firestore();

  // A first-ever direct message creates the parent conversation and first message
  // in one atomic batch. Message create rules must use getAfter(parent).
  const chatId = 'dm_alice_bob';
  const firstBatch = writeBatch(alice);
  firstBatch.set(doc(alice, 'direct_chats', chatId), conversationData(
    chatId, ['alice', 'bob'], 'Hello Bob', 'alice',
  ));
  firstBatch.set(
    doc(alice, 'direct_chats', chatId, 'messages', 'message_1'),
    messageData({
      id: 'message_1',
      chatId,
      senderId: 'alice',
      recipientId: 'bob',
      text: 'Hello Bob',
    }),
  );
  await assertSucceeds(firstBatch.commit());

  // Both participants can read the conversation and message, non-members cannot.
  await assertSucceeds(getDoc(doc(alice, 'direct_chats', chatId)));
  await assertSucceeds(getDoc(doc(bob, 'direct_chats', chatId)));
  await assertSucceeds(getDoc(doc(bob, 'direct_chats', chatId, 'messages', 'message_1')));
  await assertFails(getDoc(doc(charlie, 'direct_chats', chatId)));
  await assertFails(getDoc(doc(charlie, 'direct_chats', chatId, 'messages', 'message_1')));

  // Existing chats accept a second message and read receipts without changing members.
  const secondBatch = writeBatch(bob);
  secondBatch.set(
    doc(bob, 'direct_chats', chatId, 'messages', 'message_2'),
    messageData({
      id: 'message_2',
      chatId,
      senderId: 'bob',
      recipientId: 'alice',
      text: 'Hi Alice',
    }),
  );
  secondBatch.set(
    doc(bob, 'direct_chats', chatId),
    conversationData(chatId, ['alice', 'bob'], 'Hi Alice', 'bob'),
    { merge: true },
  );
  await assertSucceeds(secondBatch.commit());

  await assertSucceeds(updateDoc(
    doc(bob, 'direct_chats', chatId, 'messages', 'message_1'),
    { isRead: true },
  ));

  // A third user cannot create a conversation that does not include them,
  // nor append a message to another pair's conversation.
  await assertFails(setDoc(
    doc(charlie, 'direct_chats', 'dm_charlie_bob'),
    conversationData('dm_charlie_bob', ['alice', 'bob'], 'Forged', 'alice'),
  ));

  const outsiderBatch = writeBatch(charlie);
  outsiderBatch.set(
    doc(charlie, 'direct_chats', chatId, 'messages', 'message_forged'),
    messageData({
      id: 'message_forged',
      chatId,
      senderId: 'charlie',
      recipientId: 'bob',
      text: 'Forged message',
    }),
  );
  await assertFails(outsiderBatch.commit());

  console.log('PASS: first direct message and parent conversation can be created atomically.');
  console.log('PASS: only the two conversation participants can read its messages.');
  console.log('PASS: existing conversations accept subsequent messages and read receipts.');
  console.log('PASS: outsiders cannot create or append to another pair\'s chat.');
} finally {
  await testEnv.cleanup();
}
