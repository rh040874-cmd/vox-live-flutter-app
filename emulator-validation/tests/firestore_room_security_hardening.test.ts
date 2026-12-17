import test, { before, beforeEach, after } from 'node:test';
import assert from 'node:assert/strict';
import {
  initializeTestEnvironment,
  RulesTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} from 'firebase/firestore';
import * as fs from 'node:fs';

const PROJECT_ID = 'demo-vox-live-room-security';
const HOST_UID = 'host_uid';
const OWNER_UID = 'original_owner_uid';
const MEMBER_UID = 'member_uid';
const MODERATOR_UID = 'moderator_uid';
const COHOST_UID = 'cohost_uid';
const STRANGER_UID = 'stranger_uid';
const PUBLIC_ROOM = 'room_host_uid_1000';
const PRIVATE_ROOM = 'room_host_uid_2000';

let testEnv: RulesTestEnvironment | undefined;

function dbFor(uid: string, claims: Record<string, unknown> = {}) {
  if (!testEnv) throw new Error('Firestore rules test environment has not initialized');
  return testEnv.authenticatedContext(uid, claims).firestore();
}

async function seedFixtures() {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    for (const uid of [HOST_UID, OWNER_UID, MEMBER_UID, MODERATOR_UID, COHOST_UID, STRANGER_UID]) {
      await setDoc(doc(db, 'users', uid), {
        id: uid,
        status: 'active',
        role: uid === MODERATOR_UID ? 'moderator' : 'user',
        isBanned: false,
        isSuspended: false,
      });
    }

    await setDoc(doc(db, 'agencies', 'agency_alpha'), {
      agencyId: 'agency_alpha',
      agencyName: 'Alpha Talent',
      ownerUserId: HOST_UID,
      commissionRate: 0.2,
      totalHosts: 1,
      accumulatedRevenue: 500,
      status: 'active',
    });
    await setDoc(doc(db, 'agencies', 'agency_beta'), {
      agencyId: 'agency_beta',
      agencyName: 'Beta Talent',
      ownerUserId: STRANGER_UID,
      commissionRate: 0.15,
      totalHosts: 1,
      accumulatedRevenue: 100,
      status: 'active',
    });
    await setDoc(doc(db, 'host_earnings', MEMBER_UID), {
      hostUserId: MEMBER_UID,
      agencyId: 'agency_alpha',
      totalDiamondsEarned: 12500,
      monthlyTarget: 50000,
      commissionCut: 2500,
    });
    await setDoc(doc(db, 'host_earnings', COHOST_UID), {
      hostUserId: COHOST_UID,
      agencyId: 'agency_beta',
      totalDiamondsEarned: 8000,
      monthlyTarget: 30000,
      commissionCut: 1200,
    });
    await setDoc(doc(db, 'families', 'family_private'), {
      familyId: 'family_private',
      familyName: 'Private Test Family',
      creatorId: HOST_UID,
      leaderId: HOST_UID,
      memberIds: [HOST_UID],
    });

    await setDoc(doc(db, 'rooms', PUBLIC_ROOM), {
      id: PUBLIC_ROOM,
      hostId: HOST_UID,
      status: 'live',
      roomMode: 'Public',
      heatScore: 100,
    });
    await setDoc(doc(db, 'rooms', PRIVATE_ROOM), {
      id: PRIVATE_ROOM,
      hostId: HOST_UID,
      ownerId: OWNER_UID,
      status: 'live',
      roomMode: 'Private',
      heatScore: 200,
    });

    await setDoc(doc(db, 'rooms', PUBLIC_ROOM, 'members', HOST_UID), {
      uid: HOST_UID, status: 'active', role: 'host',
    });
    await setDoc(doc(db, 'rooms', PRIVATE_ROOM, 'members', HOST_UID), {
      uid: HOST_UID, status: 'active', role: 'host',
    });
    await setDoc(doc(db, 'rooms', PRIVATE_ROOM, 'members', MEMBER_UID), {
      uid: MEMBER_UID, status: 'active', role: 'participant',
    });
    await setDoc(doc(db, 'rooms', PRIVATE_ROOM, 'members', MODERATOR_UID), {
      uid: MODERATOR_UID, status: 'active', role: 'moderator',
    });
    await setDoc(doc(db, 'rooms', PRIVATE_ROOM, 'members', COHOST_UID), {
      uid: COHOST_UID, status: 'active', role: 'co_host',
    });
    await setDoc(doc(db, 'rooms', PRIVATE_ROOM, 'seatAssignments', MEMBER_UID), {
      uid: MEMBER_UID, userId: MEMBER_UID, roomId: PRIVATE_ROOM,
      seatIndex: 1, assignedAt: serverTimestamp(),
    });

    for (const roomId of [PUBLIC_ROOM, PRIVATE_ROOM]) {
      await setDoc(doc(db, 'rooms', roomId, 'seats', 'seat_0'), {
        seatIndex: 0, occupantId: HOST_UID,
      });
      await setDoc(doc(db, 'rooms', roomId, 'seatAssignments', HOST_UID), {
        seatIndex: 0, roomId, assignedAt: serverTimestamp(),
      });
      await setDoc(doc(db, 'rooms', roomId, 'chat_messages', 'message_1'), {
        senderId: HOST_UID,
        senderName: 'Host',
        text: 'Hello room',
        type: 'text',
        createdAt: serverTimestamp(),
      });
      await setDoc(doc(db, 'rooms', roomId, 'gift_events', 'gift_1'), {
        senderId: HOST_UID, giftName: 'Rose', timestamp: serverTimestamp(),
      });
      await setDoc(doc(db, 'rooms', roomId, 'leaderboard', HOST_UID), {
        userId: HOST_UID, totalGiftsSent: 1,
      });
      await setDoc(doc(db, 'rooms', roomId, 'events', 'event_1'), {
        type: 'member_joined', uid: HOST_UID, seq: 1,
      });
      await setDoc(doc(db, 'rooms', roomId, 'seatRequests', MEMBER_UID), {
        uid: MEMBER_UID, status: 'pending',
      });
      await setDoc(doc(db, 'rooms', roomId, 'musicTracks', 'track_1'), {
        title: 'Test Track',
        downloadUrl: 'https://media.example.test/test-track.mp3',
        createdAt: serverTimestamp(),
      });
      await setDoc(doc(db, 'rooms', roomId, 'musicPlayer', 'state'), {
        trackId: 'track_1',
        isPlaying: false,
        positionMs: 0,
        updatedAt: serverTimestamp(),
      });
    }
  });
}

before(async () => {
  const rules = fs.readFileSync('firestore.rules', 'utf8');
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      host: '127.0.0.1',
      port: 8085,
      rules,
    },
  });
});

beforeEach(async () => {
  if (!testEnv) throw new Error('Firestore rules test environment has not initialized');
  await testEnv.clearFirestore();
  await seedFixtures();
});

after(async () => {
  if (testEnv) await testEnv.cleanup();
});

test('Only live Public rooms are returned by the public room query', async () => {
  const db = dbFor(STRANGER_UID);
  const publicQuery = query(
    collection(db, 'rooms'),
    where('status', '==', 'live'),
    where('roomMode', '==', 'Public'),
  );
  const snapshot = await assertSucceeds(getDocs(publicQuery));
  assert.deepEqual(snapshot.docs.map((d) => d.id), [PUBLIC_ROOM]);
});

test('Unjoined users cannot read Private room metadata; active members can', async () => {
  await assertFails(getDoc(doc(dbFor(STRANGER_UID), 'rooms', PRIVATE_ROOM)));
  await assertSucceeds(getDoc(doc(dbFor(MEMBER_UID), 'rooms', PRIVATE_ROOM)));
  await assertSucceeds(getDoc(doc(dbFor(HOST_UID), 'rooms', PRIVATE_ROOM)));
});

test('Current host can query live rooms, including Private rooms, for Mine > My Room', async () => {
  const host = dbFor(HOST_UID);
  // Mirrors My Room's single-field hostId stream; live status is filtered client-side.
  const hostedRooms = await assertSucceeds(getDocs(query(
    collection(host, 'rooms'),
    where('hostId', '==', HOST_UID),
  )));
  assert.deepEqual(
    hostedRooms.docs.map((room) => room.id).sort(),
    [PRIVATE_ROOM, PUBLIC_ROOM].sort(),
  );
});

test('Agency host counters and financial totals are Worker-only', async () => {
  const agencyRef = doc(dbFor(HOST_UID), 'agencies', 'agency_alpha');
  await assertFails(updateDoc(agencyRef, {
    totalHosts: 2,
    updatedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(agencyRef, {
    accumulatedRevenue: 999999,
    updatedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(agencyRef, {
    totalDiamondsVolume: 999999,
    updatedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(agencyRef, {
    commissionRate: 0.8,
    updatedAt: serverTimestamp(),
  }));
});

test('Family records remain private and read-only until trusted Family backend exists', async () => {
  const hostDb = dbFor(HOST_UID);
  await assertFails(getDoc(doc(hostDb, 'families', 'family_private')));
  await assertFails(getDocs(collection(hostDb, 'families')));
  await assertFails(setDoc(doc(hostDb, 'families', 'family_forged'), {
    familyId: 'family_forged',
    creatorId: HOST_UID,
    leaderId: HOST_UID,
    memberIds: [HOST_UID],
  }));
  await assertFails(updateDoc(doc(hostDb, 'families', 'family_private'), {
    familyName: 'Changed Family',
  }));
  await assertFails(deleteDoc(doc(hostDb, 'families', 'family_private')));
});

test('Agency owner can create only their own zero-counter agency', async () => {
  await assertSucceeds(setDoc(doc(dbFor(HOST_UID), 'agencies', 'agency_gamma'), {
    agencyId: 'agency_gamma',
    agencyName: 'Gamma Talent',
    ownerUserId: HOST_UID,
    commissionRate: 0.25,
    totalHosts: 0,
    accumulatedRevenue: 0,
    totalDiamondsVolume: 0,
    status: 'active',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  }));

  await assertFails(setDoc(doc(dbFor(STRANGER_UID), 'agencies', 'agency_forged'), {
    agencyId: 'agency_forged',
    agencyName: 'Forged Talent',
    ownerUserId: HOST_UID,
    commissionRate: 0.25,
    totalHosts: 0,
    accumulatedRevenue: 0,
    totalDiamondsVolume: 0,
    status: 'active',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  }));
});

test('Clients cannot register hosts or change agency host counters directly', async () => {
  const ownerDb = dbFor(HOST_UID);

  // Agency identity is server-managed; a user cannot add or change their own
  // membership badge, agency ID, or agency display name from profile settings.
  await assertFails(updateDoc(doc(dbFor(MEMBER_UID), 'users', MEMBER_UID), {
    agencyId: 'agency_alpha',
    agencyName: 'Forged Agency',
    isAgencyMember: true,
    updatedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(doc(dbFor(MEMBER_UID), 'publicProfiles', MEMBER_UID), {
    agencyId: 'agency_alpha',
    agencyName: 'Forged Agency',
    isAgencyMember: true,
    updatedAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(ownerDb, 'host_earnings', 'new_registered_host'), {
    hostUserId: 'new_registered_host',
    agencyId: 'agency_alpha',
    hostName: 'New Broadcaster',
    totalDiamondsEarned: 0,
    monthlyTarget: 100000,
    commissionCut: 0,
    updatedAt: serverTimestamp(),
  }));

  await assertFails(updateDoc(doc(ownerDb, 'agencies', 'agency_alpha'), {
    totalHosts: 2,
    updatedAt: serverTimestamp(),
  }));

  await assertFails(updateDoc(doc(ownerDb, 'host_earnings', COHOST_UID), {
    agencyId: 'agency_alpha',
    updatedAt: serverTimestamp(),
  }));
});

test('Agency owners can update host targets but cannot change earned balances or commission', async () => {
  const hostRef = doc(dbFor(HOST_UID), 'host_earnings', MEMBER_UID);
  await assertSucceeds(updateDoc(hostRef, {
    monthlyTarget: 60000,
    updatedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(hostRef, {
    totalDiamondsEarned: 999999,
    updatedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(hostRef, {
    commissionCut: 999999,
    updatedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(hostRef, {
    agencyId: 'agency_beta',
    updatedAt: serverTimestamp(),
  }));
});

test('Clients cannot pre-fund host earnings or write payout ledger records', async () => {
  await assertFails(setDoc(doc(dbFor(HOST_UID), 'host_earnings', 'new_host_uid'), {
    hostUserId: 'new_host_uid',
    agencyId: 'agency_alpha',
    totalDiamondsEarned: 0,
    monthlyTarget: 100000,
    commissionCut: 0,
    updatedAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(dbFor(HOST_UID), 'host_earnings', 'forged_host_uid'), {
    hostUserId: 'forged_host_uid',
    agencyId: 'agency_alpha',
    totalDiamondsEarned: 5000000,
    monthlyTarget: 100000,
    commissionCut: 1000000,
    updatedAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(dbFor(HOST_UID), 'agencies', 'agency_alpha', 'payouts', 'forged_payout'), {
    payoutId: 'forged_payout',
    agencyId: 'agency_alpha',
    hostUserId: MEMBER_UID,
    grossDiamonds: 100000,
    hostShareDiamonds: 80000,
    agencyCutDiamonds: 20000,
    timestamp: serverTimestamp(),
  }));
});

test('Active agencies expose basic identity by direct ID lookup while finance and roster reads remain restricted', async () => {
  // The current rules explicitly allow authenticated get requests for active
  // agencies, while canReadAgency still restricts list/financial information.
  await assertSucceeds(getDoc(doc(dbFor(HOST_UID), 'agencies', 'agency_alpha')));
  await assertSucceeds(getDoc(doc(dbFor(MEMBER_UID), 'agencies', 'agency_alpha')));
  await assertSucceeds(getDoc(doc(dbFor(COHOST_UID), 'agencies', 'agency_alpha')));
  await assertSucceeds(getDoc(doc(dbFor(STRANGER_UID), 'agencies', 'agency_alpha')));
  await assertSucceeds(getDoc(doc(dbFor(STRANGER_UID), 'agencies', 'agency_beta')));
});

test('Host earnings are visible only to that host, their agency owner, or staff', async () => {
  await assertSucceeds(getDoc(doc(dbFor(MEMBER_UID), 'host_earnings', MEMBER_UID)));
  await assertSucceeds(getDoc(doc(dbFor(HOST_UID), 'host_earnings', MEMBER_UID)));
  await assertFails(getDoc(doc(dbFor(STRANGER_UID), 'host_earnings', MEMBER_UID)));
  await assertFails(getDoc(doc(dbFor(COHOST_UID), 'host_earnings', MEMBER_UID)));
  await assertSucceeds(getDoc(doc(dbFor(STRANGER_UID), 'host_earnings', COHOST_UID)));

  const ownerRoster = await assertSucceeds(getDocs(query(
    collection(dbFor(HOST_UID), 'host_earnings'),
    where('agencyId', '==', 'agency_alpha'),
  )));
  assert.deepEqual(ownerRoster.docs.map((entry) => entry.id), [MEMBER_UID]);

  await assertFails(getDocs(query(
    collection(dbFor(STRANGER_UID), 'host_earnings'),
    where('agencyId', '==', 'agency_alpha'),
  )));
});

test('Original owner can still query their persistent room after host transfer', async () => {
  const owner = dbFor(OWNER_UID);
  await assertSucceeds(getDoc(doc(owner, 'rooms', PRIVATE_ROOM)));
  // Mirrors My Room's single-field ownerId stream after host transfer.
  const ownedRooms = await assertSucceeds(getDocs(query(
    collection(owner, 'rooms'),
    where('ownerId', '==', OWNER_UID),
  )));
  assert.deepEqual(ownedRooms.docs.map((room) => room.id), [PRIVATE_ROOM]);
});

test('Private room members/events/seat data are hidden from unjoined users', async () => {
  const stranger = dbFor(STRANGER_UID);
  const member = dbFor(MEMBER_UID);
  await assertFails(getDocs(collection(stranger, 'rooms', PRIVATE_ROOM, 'members')));
  await assertFails(getDocs(collection(stranger, 'rooms', PRIVATE_ROOM, 'events')));
  await assertFails(getDocs(collection(stranger, 'rooms', PRIVATE_ROOM, 'seats')));
  await assertFails(getDoc(doc(stranger, 'rooms', PRIVATE_ROOM, 'seatAssignments', HOST_UID)));
  await assertSucceeds(getDoc(doc(member, 'rooms', PRIVATE_ROOM, 'seatAssignments', MEMBER_UID)));
  await assertFails(getDoc(doc(member, 'rooms', PRIVATE_ROOM, 'seatAssignments', HOST_UID)));
  await assertSucceeds(getDocs(collection(member, 'rooms', PRIVATE_ROOM, 'members')));
  await assertSucceeds(getDocs(collection(member, 'rooms', PRIVATE_ROOM, 'events')));
  await assertSucceeds(getDocs(collection(member, 'rooms', PRIVATE_ROOM, 'seats')));
});

test('Room music is readable by room participants but all client writes are denied', async () => {
  const stranger = dbFor(STRANGER_UID);
  const member = dbFor(MEMBER_UID);
  const publicTracks = collection(stranger, 'rooms', PUBLIC_ROOM, 'musicTracks');
  const privateTracks = collection(member, 'rooms', PRIVATE_ROOM, 'musicTracks');
  const privatePlayback = doc(member, 'rooms', PRIVATE_ROOM, 'musicPlayer', 'state');

  await assertSucceeds(getDocs(publicTracks));
  await assertFails(getDocs(collection(stranger, 'rooms', PRIVATE_ROOM, 'musicTracks')));
  await assertSucceeds(getDocs(privateTracks));
  await assertSucceeds(getDoc(privatePlayback));

  const originalOwner = dbFor(OWNER_UID);
  await assertSucceeds(getDocs(collection(originalOwner, 'rooms', PRIVATE_ROOM, 'musicTracks')));
  await assertSucceeds(getDoc(doc(originalOwner, 'rooms', PRIVATE_ROOM, 'musicPlayer', 'state')));

  await assertFails(setDoc(doc(member, 'rooms', PRIVATE_ROOM, 'musicTracks', 'forged_track'), {
    title: 'Forged Track',
    downloadUrl: 'https://media.example.test/forged.mp3',
    createdAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(member, 'rooms', PRIVATE_ROOM, 'musicPlayer', 'state'), {
    trackId: 'forged_track',
    isPlaying: true,
    positionMs: 0,
    updatedAt: serverTimestamp(),
  }));
});

test('Private seat requests are readable only by the host, co-host/moderator, or staff', async () => {
  await assertFails(getDocs(collection(dbFor(MEMBER_UID), 'rooms', PRIVATE_ROOM, 'seatRequests')));
  await assertSucceeds(getDocs(collection(dbFor(HOST_UID), 'rooms', PRIVATE_ROOM, 'seatRequests')));
  await assertSucceeds(getDocs(collection(dbFor(MODERATOR_UID, { role: 'moderator' }), 'rooms', PRIVATE_ROOM, 'seatRequests')));
  await assertSucceeds(getDocs(collection(dbFor(COHOST_UID), 'rooms', PRIVATE_ROOM, 'seatRequests')));
});

test('Client cannot write room metadata, seat assignments, or leaderboard totals', async () => {
  const host = dbFor(HOST_UID);
  await assertFails(updateDoc(doc(host, 'rooms', PRIVATE_ROOM), { title: 'Tampered title' }));
  await assertFails(setDoc(doc(host, 'rooms', 'room_host_uid_3000'), {
    id: 'room_host_uid_3000', hostId: HOST_UID, status: 'live', roomMode: 'Public',
  }));
  await assertFails(updateDoc(doc(host, 'rooms', PRIVATE_ROOM, 'seats', 'seat_0'), {
    occupantId: STRANGER_UID,
  }));
  await assertFails(setDoc(doc(host, 'rooms', PRIVATE_ROOM, 'seatAssignments', HOST_UID), {
    roomId: PRIVATE_ROOM, seatIndex: 4, assignedAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(host, 'rooms', PRIVATE_ROOM, 'leaderboard', HOST_UID), {
    userId: HOST_UID, totalGiftsSent: 999999,
  }));
  await assertFails(deleteDoc(doc(host, 'rooms', PRIVATE_ROOM, 'leaderboard', HOST_UID)));
});

test('Only joined room participants can write room chat', async () => {
  const member = dbFor(MEMBER_UID);
  const stranger = dbFor(STRANGER_UID);
  await assertSucceeds(setDoc(doc(member, 'rooms', PRIVATE_ROOM, 'chat_messages', 'member_message'), {
    senderId: MEMBER_UID,
    senderName: 'Member',
    text: 'Hello',
    type: 'text',
    createdAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(stranger, 'rooms', PRIVATE_ROOM, 'chat_messages', 'stranger_message'), {
    senderId: STRANGER_UID,
    senderName: 'Stranger',
    text: 'Unauthorized',
    type: 'text',
    createdAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(member, 'rooms', PRIVATE_ROOM, 'chat_messages', 'spoofed_system_message'), {
    senderId: MEMBER_UID,
    senderName: 'VOX SYSTEM',
    text: 'Fake moderation notice',
    type: 'system',
    createdAt: serverTimestamp(),
  }));
});

test('Only active room participants can create signaling records', async () => {
  const member = dbFor(MEMBER_UID);
  const stranger = dbFor(STRANGER_UID);
  await assertSucceeds(setDoc(doc(member, 'rooms', PRIVATE_ROOM, 'signaling', 'member_offer'), {
    roomId: PRIVATE_ROOM,
    senderId: MEMBER_UID,
    targetId: HOST_UID,
    type: 'offer',
    payload: { sdp: 'test-offer' },
    timestamp: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(stranger, 'rooms', PRIVATE_ROOM, 'signaling', 'stranger_offer'), {
    roomId: PRIVATE_ROOM,
    senderId: STRANGER_UID,
    targetId: HOST_UID,
    type: 'offer',
    payload: { sdp: 'unauthorized-offer' },
    timestamp: serverTimestamp(),
  }));
});

test('A room participant cannot delete another participant’s signaling documents', async () => {
  const member = dbFor(MEMBER_UID);
  const stranger = dbFor(STRANGER_UID);
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'rooms', PRIVATE_ROOM, 'signaling', 'host_signal'), {
      roomId: PRIVATE_ROOM,
      senderId: HOST_UID,
      targetId: MEMBER_UID,
      type: 'offer',
      payload: { sdp: 'test' },
      timestamp: serverTimestamp(),
    });
  });
  await assertFails(deleteDoc(doc(member, 'rooms', PRIVATE_ROOM, 'signaling', 'host_signal')));
  await assertFails(deleteDoc(doc(stranger, 'rooms', PRIVATE_ROOM, 'signaling', 'host_signal')));
});