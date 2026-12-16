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
  writeBatch,
} from 'firebase/firestore';

const rules = fs.readFileSync('firebase/firestore.rules', 'utf8');
const testEnv = await initializeTestEnvironment({
  projectId: 'demo-vox-live-social-graph-rules',
  firestore: { rules },
});

try {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    for (const uid of ['alice', 'bob']) {
      await setDoc(doc(db, 'users', uid), {
        id: uid,
        status: 'active',
        isBanned: false,
        isSuspended: false,
        role: 'user',
        isOwner: false,
        friendsCount: 0,
        followingCount: 0,
        followersCount: 0,
      });
      await setDoc(doc(db, 'publicProfiles', uid), {
        id: uid,
        numericId: uid === 'alice' ? '100001' : '100002',
        name: uid === 'alice' ? 'Alice' : 'Bob',
        avatar: '',
        level: 1,
        avatarFrame: 'default_frame',
        bio: '',
        gender: 'other',
      });
    }
  });

  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();

  const follow = writeBatch(alice);
  follow.set(doc(alice, 'users', 'alice', 'following', 'bob'), { targetUid: 'bob' });
  follow.set(doc(alice, 'users', 'bob', 'followers', 'alice'), { followerUid: 'alice' });
  await assertSucceeds(follow.commit());

  await assertSucceeds(getDoc(doc(alice, 'publicProfiles', 'bob')));
  await assertSucceeds(getDoc(doc(bob, 'users', 'alice', 'following', 'bob')));

  // User counters are protected; the client must derive live counts from edge docs.
  await assertFails(updateDoc(doc(alice, 'users', 'alice'), { followingCount: 1 }));
  await assertFails(updateDoc(doc(alice, 'users', 'bob'), { followersCount: 1 }));

  const reciprocalFollow = writeBatch(bob);
  reciprocalFollow.set(doc(bob, 'users', 'bob', 'following', 'alice'), { targetUid: 'alice' });
  reciprocalFollow.set(doc(bob, 'users', 'alice', 'followers', 'bob'), { followerUid: 'bob' });
  await assertSucceeds(reciprocalFollow.commit());

  const unfollow = writeBatch(alice);
  unfollow.delete(doc(alice, 'users', 'alice', 'following', 'bob'));
  unfollow.delete(doc(alice, 'users', 'bob', 'followers', 'alice'));
  await assertSucceeds(unfollow.commit());

  const removedFollowing = await getDoc(doc(alice, 'users', 'alice', 'following', 'bob'));
  const reciprocalStillThere = await getDoc(doc(bob, 'users', 'bob', 'following', 'alice'));
  if (removedFollowing.exists() || !reciprocalStillThere.exists()) {
    throw new Error('Unfollow did not remove only the initiating relationship edges.');
  }

  console.log('PASS: social relationship writes are allowed by the existing user-scoped rules.');
  console.log('PASS: public profile reads support connection lists.');
  console.log('PASS: client cannot tamper with stored social counters.');
} finally {
  await testEnv.cleanup();
}
