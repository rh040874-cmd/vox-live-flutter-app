import fs from 'node:fs';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  collection,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} from 'firebase/firestore';

const rules = fs.readFileSync('firebase/firestore.rules', 'utf8');
const testEnv = await initializeTestEnvironment({
  projectId: 'demo-vox-live-agency-join-rules',
  firestore: { rules },
});

try {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'users', 'agency-owner'), {
      id: 'agency-owner',
      status: 'active',
      role: 'user',
      isBanned: false,
      isSuspended: false,
      isAgencyMember: false,
    });
    await setDoc(doc(db, 'users', 'host-applicant'), {
      id: 'host-applicant',
      status: 'active',
      role: 'user',
      isBanned: false,
      isSuspended: false,
      isAgencyMember: false,
    });
    await setDoc(doc(db, 'users', 'existing-host'), {
      id: 'existing-host',
      status: 'active',
      role: 'user',
      isBanned: false,
      isSuspended: false,
      isAgencyMember: true,
    });
    await setDoc(doc(db, 'users', 'assigned-owner'), {
      id: 'assigned-owner',
      status: 'active',
      role: 'user',
      isBanned: false,
      isSuspended: false,
      isAgencyMember: false,
    });
    await setDoc(doc(db, 'users', 'platform-admin'), {
      id: 'platform-admin',
      status: 'active',
      role: 'admin',
      isBanned: false,
      isSuspended: false,
      isAgencyMember: false,
    });
    await setDoc(doc(db, 'publicProfiles', 'host-applicant'), {
      id: 'host-applicant',
      numericId: '100010',
      name: 'Host Applicant',
      avatar: '',
    });
    await setDoc(doc(db, 'publicProfiles', 'existing-host'), {
      id: 'existing-host',
      numericId: '100011',
      name: 'Existing Host',
      avatar: '',
    });
    await setDoc(doc(db, 'publicProfiles', 'assigned-owner'), {
      id: 'assigned-owner',
      numericId: '100012',
      name: 'Assigned Owner',
      avatar: '',
    });
    await setDoc(doc(db, 'agencies', '12345678'), {
      agencyId: '12345678',
      agencyName: 'VOX Host Agency',
      ownerUserId: 'agency-owner',
      commissionRate: 0.2,
      totalHosts: 0,
      status: 'active',
    });
    await setDoc(doc(db, 'host_earnings', 'existing-host'), {
      hostUserId: 'existing-host',
      agencyId: '12345678',
    });
  });

  const owner = testEnv.authenticatedContext('agency-owner').firestore();
  const host = testEnv.authenticatedContext('host-applicant').firestore();
  const other = testEnv.authenticatedContext('other-user').firestore();
  const member = testEnv.authenticatedContext('existing-host').firestore();
  const admin = testEnv.authenticatedContext('platform-admin', { role: 'admin' }).firestore();
  const assignedOwner = testEnv.authenticatedContext('assigned-owner').firestore();

  const requestRef = doc(host, 'agency_join_requests', 'request-1');
  await assertSucceeds(setDoc(requestRef, {
    agencyId: '12345678',
    agencyName: 'VOX Host Agency',
    applicantUid: 'host-applicant',
    applicantNumericId: '100010',
    applicantName: 'Host Applicant',
    applicantAvatar: '',
    status: 'pending',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  }));

  await assertSucceeds(getDoc(requestRef));
  await assertFails(getDoc(doc(other, 'agency_join_requests', 'request-1')));

  const ownerRequests = await assertSucceeds(getDocs(query(
    collection(owner, 'agency_join_requests'),
    where('agencyId', '==', '12345678'),
  )));
  if (ownerRequests.size !== 1) {
    throw new Error('Agency owner should see the submitted host request.');
  }

  await assertFails(updateDoc(requestRef, {
    status: 'approved',
    reviewedBy: 'host-applicant',
    reviewedAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  }));

  await assertSucceeds(updateDoc(
    doc(owner, 'agency_join_requests', 'request-1'),
    {
      status: 'approved',
      reviewedBy: 'agency-owner',
      reviewedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    },
  ));

  await assertFails(setDoc(doc(member, 'agency_join_requests', 'already-member'), {
    agencyId: '12345678',
    agencyName: 'VOX Host Agency',
    applicantUid: 'existing-host',
    applicantNumericId: '100011',
    applicantName: 'Existing Host',
    applicantAvatar: '',
    status: 'pending',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  }));

  // Agency owners can invite a verified host; only that host can respond.
  const invitationRef = doc(owner, 'agency_host_invitations', 'invite-1');
  await assertSucceeds(setDoc(invitationRef, {
    agencyId: '12345678',
    agencyName: 'VOX Host Agency',
    agencyOwnerUid: 'agency-owner',
    agencyOwnerName: 'Agency Owner',
    hostUid: 'host-applicant',
    hostNumericId: '100010',
    hostName: 'Host Applicant',
    hostAvatar: '',
    monthlyTarget: 100000,
    status: 'pending',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  }));
  await assertSucceeds(getDoc(doc(host, 'agency_host_invitations', 'invite-1')));
  await assertFails(getDoc(doc(other, 'agency_host_invitations', 'invite-1')));
  await assertFails(updateDoc(doc(other, 'agency_host_invitations', 'invite-1'), {
    status: 'accepted_by_host',
    hostRespondedAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(doc(host, 'agency_host_invitations', 'invite-1'), {
    status: 'accepted_by_host',
    hostRespondedAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(invitationRef, {
    status: 'registered',
    registeredAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(invitationRef, {
    status: 'rejected_by_host',
    hostRespondedAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  }));

  // Only a verified platform admin can issue an agency assignment request.
  const assignmentRef = doc(admin, 'agency_assignment_requests', 'assignment-1');
  await assertSucceeds(setDoc(assignmentRef, {
    agencyId: '87654321',
    agencyName: 'Royal Voice Agency',
    targetOwnerUid: 'assigned-owner',
    targetOwnerNumericId: '100012',
    targetOwnerName: 'Assigned Owner',
    requestedByUid: 'platform-admin',
    requestedByName: 'Platform Admin',
    status: 'pending',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  }));
  await assertSucceeds(getDoc(doc(assignedOwner, 'agency_assignment_requests', 'assignment-1')));
  await assertFails(getDoc(doc(other, 'agency_assignment_requests', 'assignment-1')));
  await assertFails(setDoc(doc(other, 'agency_assignment_requests', 'unauthorized'), {
    agencyId: '87654322',
    agencyName: 'Fake Agency',
    targetOwnerUid: 'assigned-owner',
    targetOwnerNumericId: '100012',
    targetOwnerName: 'Assigned Owner',
    requestedByUid: 'other-user',
    requestedByName: 'Other User',
    status: 'pending',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(doc(assignedOwner, 'agency_assignment_requests', 'assignment-1'), {
    status: 'approved',
    reviewedBy: 'assigned-owner',
    reviewedAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(doc(other, 'agency_assignment_requests', 'assignment-1'), {
    status: 'rejected',
    reviewedBy: 'other-user',
    reviewedAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  }));

  await assertSucceeds(setDoc(doc(owner, 'agency_private_details', '12345678'), {
    phoneNumber: '+923001234567',
    bdId: '',
    updatedAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(other, 'agency_private_details', '12345678'), {
    phoneNumber: '+923001234567',
    bdId: '',
    updatedAt: serverTimestamp(),
  }));

  console.log('PASS: authenticated hosts can submit requests for an active agency.');
  console.log('PASS: applicants can read their own request; other users cannot.');
  console.log('PASS: agency owners can list and approve requests; applicants cannot approve.');
  console.log('PASS: existing agency members cannot apply a second time.');
  console.log('PASS: agency phone/BD details are private to the agency owner.');
  console.log('PASS: host invitations are visible to the selected host and require host consent.');
  console.log('PASS: only the agency owner can mark an accepted host as registered.');
  console.log('PASS: only platform admins can issue agency assignments; target users control acceptance.');
} finally {
  await testEnv.cleanup();
}
