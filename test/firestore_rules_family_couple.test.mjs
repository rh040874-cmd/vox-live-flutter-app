import fs from 'node:fs';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  deleteDoc,
  doc,
  getDoc,
  setDoc,
  updateDoc,
} from 'firebase/firestore';

const rules = fs.readFileSync('firebase/firestore.rules', 'utf8');
const testEnv = await initializeTestEnvironment({
  projectId: 'demo-vox-live-family-couple-rules',
  firestore: { rules },
});

try {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'users', 'alice'), {
      id: 'alice', status: 'active', isBanned: false, isSuspended: false, role: 'user',
    });
    await setDoc(doc(db, 'users', 'bob'), {
      id: 'bob', status: 'active', isBanned: false, isSuspended: false, role: 'user',
    });
    await setDoc(doc(db, 'families', 'family-1'), {
      familyId: 'family-1', ownerUserId: 'alice', memberIds: ['alice', 'bob'],
      memberCount: 2, status: 'active',
    });
    await setDoc(doc(db, 'families', 'family-1', 'members', 'alice'), {
      userId: 'alice', role: 'owner', status: 'active',
    });
    await setDoc(doc(db, 'families', 'family-1', 'invites', 'invite-1'), {
      inviteId: 'invite-1', invitedUserId: 'bob', status: 'pending',
    });
    await setDoc(doc(db, 'couples', 'alice_bob'), {
      coupleId: 'alice_bob', user1Id: 'alice', user2Id: 'bob',
      intimacyPoints: 0, badgeLevel: 1, status: 'active',
    });
    await setDoc(doc(db, 'couples', 'bob_other'), {
      coupleId: 'bob_other', user1Id: 'bob', user2Id: 'other',
      intimacyPoints: 0, badgeLevel: 1, status: 'active',
    });
    await setDoc(doc(db, 'couple_invites', 'cp-invite-1'), {
      inviteId: 'cp-invite-1', senderUserId: 'alice',
      invitedUserId: 'bob', status: 'pending',
    });
  });

  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  const stranger = testEnv.authenticatedContext('stranger').firestore();

  // All family state, membership and invites must go through the authenticated Worker.
  await assertFails(getDoc(doc(alice, 'families', 'family-1')));
  await assertFails(getDoc(doc(alice, 'families', 'family-1', 'members', 'alice')));
  await assertFails(getDoc(doc(bob, 'families', 'family-1', 'invites', 'invite-1')));
  await assertFails(setDoc(doc(alice, 'families', 'family-2'), {
    familyId: 'family-2', ownerUserId: 'alice',
  }));
  await assertFails(updateDoc(doc(alice, 'families', 'family-1'), { memberCount: 99 }));
  await assertFails(deleteDoc(doc(alice, 'families', 'family-1')));
  await assertFails(setDoc(doc(alice, 'families', 'family-1', 'members', 'mallory'), {
    userId: 'mallory', role: 'member', status: 'active',
  }));

  // Active Couple documents are readable only by one of the two participants (or staff).
  await assertSucceeds(getDoc(doc(alice, 'couples', 'alice_bob')));
  await assertSucceeds(getDoc(doc(bob, 'couples', 'alice_bob')));
  await assertFails(getDoc(doc(stranger, 'couples', 'alice_bob')));
  await assertFails(getDoc(doc(alice, 'couples', 'bob_other')));
  await assertFails(setDoc(doc(alice, 'couples', 'alice_stranger'), {
    coupleId: 'alice_stranger', user1Id: 'alice', user2Id: 'stranger',
    status: 'active',
  }));
  await assertFails(updateDoc(doc(alice, 'couples', 'alice_bob'), { badgeLevel: 99 }));
  await assertFails(deleteDoc(doc(alice, 'couples', 'alice_bob')));

  // CP invitations also remain private server-authored records.
  await assertFails(getDoc(doc(alice, 'couple_invites', 'cp-invite-1')));
  await assertFails(getDoc(doc(bob, 'couple_invites', 'cp-invite-1')));
  await assertFails(setDoc(doc(alice, 'couple_invites', 'cp-forged'), {
    inviteId: 'cp-forged', senderUserId: 'alice', invitedUserId: 'stranger',
    status: 'accepted',
  }));

  console.log('PASS: Family documents and subcollections are never directly readable or writable by clients.');
  console.log('PASS: active Couple documents are readable only by their participants.');
  console.log('PASS: Couple records and CP invitations cannot be client-created, edited or deleted.');
} finally {
  await testEnv.cleanup();
}
