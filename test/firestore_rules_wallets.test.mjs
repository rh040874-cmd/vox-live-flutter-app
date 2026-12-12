import fs from 'node:fs';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  setDoc,
  updateDoc,
} from 'firebase/firestore';

const rules = fs.readFileSync('firebase/firestore.rules', 'utf8');
const testEnv = await initializeTestEnvironment({
  projectId: 'demo-vox-live-rules',
  firestore: { rules },
});

try {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();

    await setDoc(doc(db, 'wallets/alice'), {
      userId: 'alice',
      coinBalance: 100,
      diamondBalance: 10,
    });
    await setDoc(doc(db, 'wallets/bob'), {
      userId: 'bob',
      coinBalance: 0,
      diamondBalance: 50,
    });
    await setDoc(doc(db, 'transactions/seeded'), {
      senderId: 'alice',
      receiverId: 'bob',
      coinAmount: 10,
      diamondAmount: 1,
      roomId: 'room_1',
      giftId: 'rose',
    });
  });

  const aliceDb = testEnv.authenticatedContext('alice').firestore();

  // Legacy wallet reads remain available to the account owner.
  await assertSucceeds(getDoc(doc(aliceDb, 'wallets/alice')));
  await assertFails(getDoc(doc(aliceDb, 'wallets/bob')));

  // Clients cannot create their own or another user's wallet.
  await assertFails(setDoc(doc(aliceDb, 'wallets/new-user'), {
    userId: 'new-user',
    coinBalance: 0,
    diamondBalance: 0,
  }));
  await assertFails(setDoc(doc(aliceDb, 'wallets/bob-created-by-alice'), {
    userId: 'bob-created-by-alice',
    coinBalance: 0,
    diamondBalance: 999999,
  }));

  // Clients cannot debit their own legacy wallet or credit anyone else's.
  await assertFails(updateDoc(doc(aliceDb, 'wallets/alice'), {
    coinBalance: 90,
  }));
  await assertFails(updateDoc(doc(aliceDb, 'wallets/bob'), {
    diamondBalance: 999999,
  }));

  // Transaction history remains readable by its participants, but is server-authored.
  await assertSucceeds(getDoc(doc(aliceDb, 'transactions/seeded')));
  await assertFails(setDoc(doc(aliceDb, 'transactions/forged'), {
    senderId: 'alice',
    receiverId: 'bob',
    coinAmount: 1,
    diamondAmount: 1,
    roomId: 'room_1',
    giftId: 'rose',
  }));

  console.log('PASS: legacy wallet reads stay available to their owner.');
  console.log('PASS: wallet creation and balance mutations are server-only.');
  console.log('PASS: root financial transaction records are server-only.');
} finally {
  await testEnv.cleanup();
}
