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
    await setDoc(doc(db, 'users/alice/transactions/recharge'), {
      type: 'recharge',
      coinsAmount: 10000,
      diamondsAmount: 0,
      description: 'Verified Google Play recharge',
      timestamp: new Date(),
    });
    await setDoc(doc(db, 'transactions/seeded'), {
      senderId: 'alice',
      receiverId: 'bob',
      coinAmount: 10,
      diamondAmount: 1,
      roomId: 'room_1',
      giftId: 'rose',
    });
    await setDoc(doc(db, 'couples/alice_bob'), {
      coupleId: 'alice_bob',
      user1Id: 'alice',
      user2Id: 'bob',
      intimacyPoints: 120,
      badgeLevel: 2,
      status: 'active',
    });
    await setDoc(doc(db, 'userInventory/alice'), {
      userId: 'alice',
      ownedItems: ['default_frame', 'premium_frame_forged'],
      activeFrameId: 'default_frame',
      activeBubbleId: 'default_bubble',
      expiryMap: {},
      updatedAt: new Date(),
    });
  });

  const aliceDb = testEnv.authenticatedContext('alice').firestore();

  // A user can read their own server-authored wallet ledger, but cannot
  // read another account's ledger or forge a transaction entry.
  await assertSucceeds(getDoc(doc(aliceDb, 'users/alice/transactions/recharge')));
  const bobDb = testEnv.authenticatedContext('bob').firestore();
  await assertFails(getDoc(doc(bobDb, 'users/alice/transactions/recharge')));
  await assertFails(setDoc(doc(aliceDb, 'users/alice/transactions/forged'), {
    type: 'recharge',
    coinsAmount: 999999999,
    diamondsAmount: 0,
    description: 'Forged recharge',
    timestamp: new Date(),
  }));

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

  // Couple state is private to the two participants and all mutations are server-authored.
  await assertSucceeds(getDoc(doc(aliceDb, 'couples/alice_bob')));
  const charlieDb = testEnv.authenticatedContext('charlie').firestore();
  await assertFails(getDoc(doc(charlieDb, 'couples/alice_bob')));
  await assertFails(setDoc(doc(aliceDb, 'couples/alice_charlie'), {
    coupleId: 'alice_charlie',
    user1Id: 'alice',
    user2Id: 'charlie',
    intimacyPoints: 999999,
    badgeLevel: 6,
    status: 'active',
  }));
  await assertFails(updateDoc(doc(aliceDb, 'couples/alice_bob'), {
    intimacyPoints: 999999,
    badgeLevel: 6,
  }));

  // Legacy inventory is readable for existing cosmetic rendering but is never client-writable.
  await assertSucceeds(getDoc(doc(aliceDb, 'userInventory/alice')));
  await assertFails(setDoc(doc(aliceDb, 'userInventory/new-user'), {
    userId: 'new-user',
    ownedItems: ['premium_frame_forged'],
    activeFrameId: 'premium_frame_forged',
    activeBubbleId: 'default_bubble',
    expiryMap: {},
    updatedAt: new Date(),
  }));
  await assertFails(updateDoc(doc(aliceDb, 'userInventory/alice'), {
    ownedItems: ['premium_frame_forged', 'more_forged_items'],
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

  console.log('PASS: per-user wallet ledger is private and server-authored.');\n  console.log('PASS: legacy wallet reads stay available to their owner.');
  console.log('PASS: wallet creation and balance mutations are server-only.');
  console.log('PASS: root financial transaction records are server-only.');
  console.log('PASS: couple records are private to their two members.');
  console.log('PASS: clients cannot forge couple status, intimacy points, or badge levels.');
  console.log('PASS: legacy inventory remains readable but client writes are denied.');
} finally {
  await testEnv.cleanup();
}
