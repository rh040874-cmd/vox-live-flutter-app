import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/agency_model.dart';
import 'local_cache_service.dart';
import 'room_backend_api.dart';

/// Agency Management & Host Commission Engine backed by Cloud Firestore
/// `/agencies/{agencyId}`, `/agencies/{agencyId}/payouts/{payoutId}`,
/// `/host_earnings/{hostUserId}`, and `/wallets/{hostUserId}`.
class AgencyService {
  final FirebaseFirestore _firestore;
  final RoomBackendApi _backendApi;
  final LocalCacheService _cacheService;

  AgencyService({
    FirebaseFirestore? firestore,
    RoomBackendApi? backendApi,
    LocalCacheService? cacheService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _backendApi = backendApi ?? RoomBackendApi(),
        _cacheService = cacheService ?? LocalCacheService();

  /// Streams a single agency by [agencyId], yielding cached KPI summary first if available.
  Stream<AgencyModel?> streamAgency(String agencyId) async* {
    final cleanId = agencyId.trim();
    if (cleanId.isEmpty) {
      yield null;
      return;
    }

    final cached = await _cacheService.getCachedAgencySummary(cleanId);
    if (cached != null) {
      yield cached;
    }

    try {
      await for (final doc
          in _firestore.collection('agencies').doc(cleanId).snapshots()) {
        if (!doc.exists || doc.data() == null) {
          yield null;
          continue;
        }
        final agency = AgencyModel.fromDocument(doc);
        await _cacheService.cacheAgencySummary(agency);
        yield agency;
      }
    } catch (error) {
      debugPrint('[AgencyService] streamAgency error: $error');
      if (cached != null) yield cached;
    }
  }

  /// Streams the primary agency owned by [ownerUserId], yielding cached KPI summary first.
  Stream<AgencyModel?> streamAgencyByOwner(String ownerUserId) async* {
    final cleanUid = ownerUserId.trim();
    if (cleanUid.isEmpty) {
      yield null;
      return;
    }

    final cached = await _cacheService.getCachedAgencyByOwner(cleanUid);
    if (cached != null) {
      yield cached;
    }

    try {
      await for (final snapshot in _firestore
          .collection('agencies')
          .where('ownerUserId', isEqualTo: cleanUid)
          .limit(1)
          .snapshots()) {
        if (snapshot.docs.isEmpty) {
          yield null;
          continue;
        }
        final agency = AgencyModel.fromDocument(snapshot.docs.first);
        await _cacheService.cacheAgencySummary(agency);
        yield agency;
      }
    } catch (error) {
      debugPrint('[AgencyService] streamAgencyByOwner error: $error');
      if (cached != null) yield cached;
    }
  }

  /// Streams all registered hosts belonging to [agencyId] ordered by totalDiamondsEarned descending,
  /// yielding cached host summaries immediately if present.
  Stream<List<HostEarningsModel>> streamAgencyHosts(String agencyId) async* {
    final cleanId = agencyId.trim();
    if (cleanId.isEmpty) {
      yield const <HostEarningsModel>[];
      return;
    }

    final cachedHosts = await _cacheService.getCachedAgencyHosts(cleanId);
    if (cachedHosts.isNotEmpty) {
      yield cachedHosts;
    }

    try {
      await for (final snapshot in _firestore
          .collection('host_earnings')
          .where('agencyId', isEqualTo: cleanId)
          .orderBy('totalDiamondsEarned', descending: true)
          .snapshots()) {
        final hosts = snapshot.docs.map(HostEarningsModel.fromDocument).toList();
        await _cacheService.cacheAgencyHosts(cleanId, hosts);
        yield hosts;
      }
    } catch (error) {
      debugPrint('[AgencyService] streamAgencyHosts error: $error');
      if (cachedHosts.isNotEmpty) yield cachedHosts;
    }
  }

  /// Streams only the signed-in host's own agency earnings document.
  /// Agency members must not query the full host roster or payout ledger.
  Stream<HostEarningsModel?> streamHostEarnings(String hostUserId) async* {
    final cleanUid = hostUserId.trim();
    if (cleanUid.isEmpty) {
      yield null;
      return;
    }
    try {
      await for (final doc
          in _firestore.collection('host_earnings').doc(cleanUid).snapshots()) {
        yield doc.exists ? HostEarningsModel.fromDocument(doc) : null;
      }
    } catch (error) {
      debugPrint('[AgencyService] streamHostEarnings error: $error');
      yield null;
    }
  }

  /// Submits a pending request to join an agency by its shareable agency ID.
  /// The Firestore rules verify that the target agency exists and that the
  /// applicant is not already a registered agency host.
  Future<String> submitJoinRequest({
    required String agencyId,
    required String applicantUid,
    required String applicantNumericId,
    required String applicantName,
    String applicantAvatar = '',
  }) async {
    final cleanAgencyId = agencyId.trim();
    final cleanUid = applicantUid.trim();
    if (cleanAgencyId.isEmpty || cleanUid.isEmpty || applicantName.trim().isEmpty) {
      throw ArgumentError('Agency ID and applicant profile are required.');
    }
    final callerUid = FirebaseAuth.instance.currentUser?.uid;
    if (callerUid == null || callerUid != cleanUid) {
      throw StateError('Please sign in again before applying.');
    }

    final agencySnapshot = await _firestore.collection('agencies').doc(cleanAgencyId).get();
    if (!agencySnapshot.exists) {
      throw StateError('No active Host Agency was found with ID $cleanAgencyId.');
    }
    final agencyData = agencySnapshot.data() ?? <String, dynamic>{};
    if ((agencyData['status'] ?? 'active').toString() != 'active') {
      throw StateError('This Host Agency is not accepting new hosts.');
    }
    final agencyName = (agencyData['agencyName'] ?? '').toString().trim();
    if (agencyName.isEmpty) throw StateError('The selected Host Agency has no valid name.');

    final requests = _firestore.collection('agency_join_requests');
    final existing = await requests
        .where('agencyId', isEqualTo: cleanAgencyId)
        .where('applicantUid', isEqualTo: cleanUid)
        .where('status', isEqualTo: 'pending')
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      throw StateError('You already have a pending request for this agency.');
    }

    final requestRef = requests.doc();
    await requestRef.set(<String, dynamic>{
      'agencyId': cleanAgencyId,
      'agencyName': agencyName,
      'applicantUid': cleanUid,
      'applicantNumericId': applicantNumericId.trim(),
      'applicantName': applicantName.trim(),
      'applicantAvatar': applicantAvatar.trim(),
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return requestRef.id;
  }

  /// Streams applications created by one applicant.
  Stream<List<AgencyJoinRequest>> streamMyJoinRequests(String applicantUid) {
    final uid = applicantUid.trim();
    if (uid.isEmpty) return Stream.value(const <AgencyJoinRequest>[]);
    return _firestore
        .collection('agency_join_requests')
        .where('applicantUid', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
      final requests = snapshot.docs
          .map(AgencyJoinRequest.fromDocument)
          .toList();
      requests.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return requests;
    }).handleError((Object error) {
      debugPrint('[AgencyService] streamMyJoinRequests error: $error');
      return <AgencyJoinRequest>[];
    });
  }

  /// Streams all join applications for an agency owner.
  Stream<List<AgencyJoinRequest>> streamJoinRequests(String agencyId) {
    final cleanId = agencyId.trim();
    if (cleanId.isEmpty) return Stream.value(const <AgencyJoinRequest>[]);
    return _firestore
        .collection('agency_join_requests')
        .where('agencyId', isEqualTo: cleanId)
        .snapshots()
        .map((snapshot) {
      final requests = snapshot.docs
          .map(AgencyJoinRequest.fromDocument)
          .toList();
      requests.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return requests;
    }).handleError((Object error) {
      debugPrint('[AgencyService] streamJoinRequests error: $error');
      return <AgencyJoinRequest>[];
    });
  }

  /// Approves or rejects an application. Approval first goes through the
  /// existing trusted Worker host-registration transaction.
  Future<void> reviewJoinRequest({
    required AgencyJoinRequest request,
    required String agencyId,
    required String reviewerUid,
    required bool approve,
    int monthlyTarget = 100000,
  }) async {
    final cleanAgencyId = agencyId.trim();
    final cleanReviewerUid = reviewerUid.trim();
    if (cleanAgencyId.isEmpty || cleanReviewerUid.isEmpty ||
        request.agencyId != cleanAgencyId || request.status != 'pending') {
      throw StateError('This application is no longer available for review.');
    }
    final callerUid = FirebaseAuth.instance.currentUser?.uid;
    if (callerUid == null || callerUid != cleanReviewerUid) {
      throw StateError('Only the signed-in agency owner can review applications.');
    }

    if (approve) {
      await registerHostToAgency(
        agencyId: cleanAgencyId,
        hostUserId: request.applicantUid,
        monthlyTarget: monthlyTarget,
      );
    }

    await _firestore
        .collection('agency_join_requests')
        .doc(request.requestId)
        .update(<String, dynamic>{
      'status': approve ? 'approved' : 'rejected',
      'reviewedBy': cleanReviewerUid,
      'reviewedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Stores agency contact/referral details separately from the public agency
  /// and financial ledger. Only the verified owner can access this document.
  Future<void> saveAgencyPrivateDetails({
    required String agencyId,
    required String phoneNumber,
    String? bdId,
  }) async {
    final cleanId = agencyId.trim();
    final cleanPhone = phoneNumber.trim();
    final cleanBdId = bdId?.trim() ?? '';
    if (cleanId.isEmpty || cleanPhone.isEmpty) {
      throw ArgumentError('Agency ID and phone number are required.');
    }
    await _firestore.collection('agency_private_details').doc(cleanId).set(
      <String, dynamic>{
        'phoneNumber': cleanPhone,
        'bdId': cleanBdId,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// Looks up a public VOX profile by its user-facing numeric ID.
  /// Multiple matches are treated as a data-integrity error rather than guessed.
  Future<Map<String, dynamic>> findPublicProfileByNumericId(String numericId) async {
    final cleanId = numericId.trim();
    if (cleanId.isEmpty) throw ArgumentError('VOX ID is required.');
    final snapshot = await _firestore
        .collection('publicProfiles')
        .where('numericId', isEqualTo: cleanId)
        .limit(2)
        .get();
    if (snapshot.docs.isEmpty) {
      throw StateError('No VOX account was found with ID #$cleanId.');
    }
    if (snapshot.docs.length > 1) {
      throw StateError('This VOX ID is duplicated. Please contact support.');
    }
    final doc = snapshot.docs.single;
    return <String, dynamic>{'uid': doc.id, ...doc.data()};
  }

  /// Sends a consent-first invitation from an agency owner to a VOX host.
  Future<String> createHostInvitation({
    required AgencyModel agency,
    required String agencyOwnerUid,
    required String agencyOwnerName,
    required String hostUid,
    required String hostNumericId,
    required String hostName,
    required String hostAvatar,
    int monthlyTarget = 100000,
  }) async {
    final ownerUid = agencyOwnerUid.trim();
    final targetUid = hostUid.trim();
    if (ownerUid.isEmpty || targetUid.isEmpty || agency.agencyId.trim().isEmpty) {
      throw ArgumentError('Agency and host account details are required.');
    }
    final callerUid = FirebaseAuth.instance.currentUser?.uid;
    if (callerUid == null || callerUid != ownerUid || callerUid != agency.ownerUserId) {
      throw StateError('Only the signed-in agency owner can invite a host.');
    }
    if (targetUid == ownerUid) throw StateError('You cannot invite yourself.');
    if (monthlyTarget <= 0) throw ArgumentError('Monthly target must be greater than zero.');

    final target = await _firestore.collection('publicProfiles').doc(targetUid).get();
    if (!target.exists) throw StateError('The selected VOX profile is no longer available.');
    final data = target.data() ?? <String, dynamic>{};
    if ((data['numericId'] ?? '').toString() != hostNumericId.trim() ||
        (data['name'] ?? '').toString() != hostName.trim() ||
        (data['avatar'] ?? '').toString() != hostAvatar.trim()) {
      throw StateError('The selected host profile changed. Please search by VOX ID again.');
    }

    final existing = await _firestore
        .collection('agency_host_invitations')
        .where('agencyId', isEqualTo: agency.agencyId)
        .where('hostUid', isEqualTo: targetUid)
        .where('status', whereIn: ['pending', 'accepted_by_host'])
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      throw StateError('There is already an active invitation for this host.');
    }

    final ref = _firestore.collection('agency_host_invitations').doc();
    await ref.set(<String, dynamic>{
      'agencyId': agency.agencyId,
      'agencyName': agency.agencyName,
      'agencyOwnerUid': ownerUid,
      'agencyOwnerName': agencyOwnerName.trim(),
      'hostUid': targetUid,
      'hostNumericId': hostNumericId.trim(),
      'hostName': hostName.trim(),
      'hostAvatar': hostAvatar.trim(),
      'monthlyTarget': monthlyTarget,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Streams invitations received by the signed-in host.
  Stream<List<AgencyHostInvitation>> streamMyHostInvitations(String hostUid) {
    final uid = hostUid.trim();
    if (uid.isEmpty) return Stream.value(const <AgencyHostInvitation>[]);
    return _firestore
        .collection('agency_host_invitations')
        .where('hostUid', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
      final values = snapshot.docs.map(AgencyHostInvitation.fromDocument).toList();
      values.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return values;
    }).handleError((Object error) {
      debugPrint('[AgencyService] streamMyHostInvitations error: $error');
      return <AgencyHostInvitation>[];
    });
  }

  /// Streams host invitations issued by this agency.
  Stream<List<AgencyHostInvitation>> streamAgencyHostInvitations(String agencyId) {
    final cleanId = agencyId.trim();
    if (cleanId.isEmpty) return Stream.value(const <AgencyHostInvitation>[]);
    return _firestore
        .collection('agency_host_invitations')
        .where('agencyId', isEqualTo: cleanId)
        .snapshots()
        .map((snapshot) {
      final values = snapshot.docs.map(AgencyHostInvitation.fromDocument).toList();
      values.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return values;
    }).handleError((Object error) {
      debugPrint('[AgencyService] streamAgencyHostInvitations error: $error');
      return <AgencyHostInvitation>[];
    });
  }

  /// Host accepts/rejects an owner invitation. Acceptance is consent only;
  /// the owner completes the server-authoritative membership transaction.
  Future<void> respondToHostInvitation({
    required AgencyHostInvitation invitation,
    required String hostUid,
    required bool accept,
  }) async {
    final callerUid = FirebaseAuth.instance.currentUser?.uid;
    if (callerUid == null || callerUid != hostUid || invitation.hostUid != callerUid ||
        invitation.status != 'pending') {
      throw StateError('This host invitation is no longer available.');
    }
    await _firestore.collection('agency_host_invitations').doc(invitation.invitationId).update({
      'status': accept ? 'accepted_by_host' : 'rejected_by_host',
      'hostRespondedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Agency owner finalizes registration only after the host has consented.
  Future<void> finalizeAcceptedHostInvitation({
    required AgencyHostInvitation invitation,
    required String agencyOwnerUid,
  }) async {
    final callerUid = FirebaseAuth.instance.currentUser?.uid;
    if (callerUid == null || callerUid != agencyOwnerUid ||
        callerUid != invitation.agencyOwnerUid ||
        invitation.status != 'accepted_by_host') {
      throw StateError('The host has not accepted this invitation or you are not its owner.');
    }
    await registerHostToAgency(
      agencyId: invitation.agencyId,
      hostUserId: invitation.hostUid,
      monthlyTarget: invitation.monthlyTarget,
    );
    await _firestore
        .collection('agency_host_invitations')
        .doc(invitation.invitationId)
        .update({
      'status': 'registered',
      'registeredAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Platform admin assigns a new agency identity to a target VOX account.
  /// The target user still has to accept and create the agency via the Worker.
  Future<String> createAgencyAssignmentRequest({
    required String agencyId,
    required String agencyName,
    required String targetOwnerUid,
    required String targetOwnerNumericId,
    required String targetOwnerName,
    required String requestedByUid,
    required String requestedByName,
  }) async {
    final cleanAgencyId = agencyId.trim();
    final cleanName = agencyName.trim();
    final targetUid = targetOwnerUid.trim();
    final callerUid = FirebaseAuth.instance.currentUser?.uid;
    if (callerUid == null || callerUid != requestedByUid.trim()) {
      throw StateError('Please sign in again as an administrator.');
    }
    if (cleanAgencyId.isEmpty || cleanName.isEmpty || targetUid.isEmpty) {
      throw ArgumentError('Agency ID, name and target account are required.');
    }
    final target = await _firestore.collection('publicProfiles').doc(targetUid).get();
    if (!target.exists) throw StateError('The target VOX profile is not available.');
    final data = target.data() ?? <String, dynamic>{};
    if ((data['numericId'] ?? '').toString() != targetOwnerNumericId.trim() ||
        (data['name'] ?? '').toString() != targetOwnerName.trim()) {
      throw StateError('The target account details changed. Search by VOX ID again.');
    }
    final existing = await _firestore
        .collection('agency_assignment_requests')
        .where('agencyId', isEqualTo: cleanAgencyId)
        .where('status', isEqualTo: 'pending')
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      throw StateError('An assignment request already exists for this Agency ID.');
    }

    final ref = _firestore.collection('agency_assignment_requests').doc();
    await ref.set(<String, dynamic>{
      'agencyId': cleanAgencyId,
      'agencyName': cleanName,
      'targetOwnerUid': targetUid,
      'targetOwnerNumericId': targetOwnerNumericId.trim(),
      'targetOwnerName': targetOwnerName.trim(),
      'requestedByUid': callerUid,
      'requestedByName': requestedByName.trim(),
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Streams agency assignment requests addressed to one VOX user.
  Stream<List<AgencyAssignmentRequest>> streamMyAgencyAssignmentRequests(String targetOwnerUid) {
    final uid = targetOwnerUid.trim();
    if (uid.isEmpty) return Stream.value(const <AgencyAssignmentRequest>[]);
    return _firestore
        .collection('agency_assignment_requests')
        .where('targetOwnerUid', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
      final values = snapshot.docs.map(AgencyAssignmentRequest.fromDocument).toList();
      values.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return values;
    }).handleError((Object error) {
      debugPrint('[AgencyService] streamMyAgencyAssignmentRequests error: $error');
      return <AgencyAssignmentRequest>[];
    });
  }

  /// Streams agency assignment requests for the platform-admin review ledger.
  Stream<List<AgencyAssignmentRequest>> streamAllAgencyAssignmentRequests() {
    return _firestore
        .collection('agency_assignment_requests')
        .snapshots()
        .map((snapshot) {
      final values = snapshot.docs.map(AgencyAssignmentRequest.fromDocument).toList();
      values.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return values;
    }).handleError((Object error) {
      debugPrint('[AgencyService] streamAllAgencyAssignmentRequests error: $error');
      return <AgencyAssignmentRequest>[];
    });
  }

  /// Recipient accepts/rejects an agency assignment. Accepting uses the existing
  /// Worker create route under the target user's own verified Firebase identity.
  Future<void> respondToAgencyAssignmentRequest({
    required AgencyAssignmentRequest request,
    required String targetOwnerUid,
    required bool accept,
  }) async {
    final callerUid = FirebaseAuth.instance.currentUser?.uid;
    if (callerUid == null || callerUid != targetOwnerUid ||
        callerUid != request.targetOwnerUid || request.status != 'pending') {
      throw StateError('This agency assignment request is no longer available.');
    }
    if (accept) {
      await createAgency(
        agencyId: request.agencyId,
        agencyName: request.agencyName,
        ownerUserId: callerUid,
      );
    }
    await _firestore
        .collection('agency_assignment_requests')
        .doc(request.requestId)
        .update(<String, dynamic>{
      'status': accept ? 'approved' : 'rejected',
      'reviewedBy': callerUid,
      'reviewedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Streams commission payout settlement history for [agencyId] newest-first.
  Stream<List<AgencyPayoutModel>> streamPayoutHistory(
    String agencyId, {
    int limit = 30,
  }) {
    final cleanId = agencyId.trim();
    if (cleanId.isEmpty) {
      return Stream<List<AgencyPayoutModel>>.value(const <AgencyPayoutModel>[]);
    }

    return _firestore
        .collection('agencies')
        .doc(cleanId)
        .collection('payouts')
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map(AgencyPayoutModel.fromDocument).toList())
        .handleError((Object error) {
      debugPrint('[AgencyService] streamPayoutHistory error: $error');
      return <AgencyPayoutModel>[];
    });
  }

  /// Creates a talent agency document in `/agencies/{agencyId}`.
  Future<AgencyModel> createAgency({
    required String agencyId,
    required String agencyName,
    required String ownerUserId,
    double commissionRate = 0.20,
  }) async {
    final cleanAgencyId = agencyId.trim();
    final cleanName = agencyName.trim();
    final cleanOwnerId = ownerUserId.trim();
    if (cleanAgencyId.isEmpty || cleanName.isEmpty || cleanOwnerId.isEmpty) {
      throw ArgumentError('agencyId, agencyName, and ownerUserId are required.');
    }

    final callerUid = FirebaseAuth.instance.currentUser?.uid;
    if (callerUid == null || callerUid != cleanOwnerId) {
      throw StateError('The signed-in account must own the agency being created.');
    }

    final normalizedRate =
        commissionRate > 1.0 ? commissionRate / 100.0 : commissionRate;
    if (!normalizedRate.isFinite || normalizedRate < 0.05 || normalizedRate > 0.5) {
      throw ArgumentError('Agency commission rate must be between 5% and 50%.');
    }

    // Agency creation and verified owner-profile linking are committed by the
    // trusted Worker in one transaction; client rules keep agency fields read-only.
    final payload = await _backendApi.post('/v1/agency/create', <String, dynamic>{
      'agencyId': cleanAgencyId,
      'agencyName': cleanName,
      'commissionRate': normalizedRate,
    });
    if (payload['success'] != true ||
        (payload['agencyId'] ?? '').toString() != cleanAgencyId) {
      throw StateError('The room server did not confirm agency creation.');
    }

    final created = AgencyModel(
      agencyId: cleanAgencyId,
      agencyName: (payload['agencyName'] ?? cleanName).toString(),
      ownerUserId: (payload['ownerUserId'] ?? callerUid).toString(),
      commissionRate: (payload['commissionRate'] as num?)?.toDouble() ?? normalizedRate,
      totalHosts: (payload['totalHosts'] as num?)?.toInt() ?? 0,
      accumulatedRevenue: (payload['accumulatedRevenue'] as num?)?.toInt() ?? 0,
      totalDiamondsVolume: (payload['totalDiamondsVolume'] as num?)?.toInt() ?? 0,
      status: (payload['status'] ?? 'active').toString(),
      createdAt: DateTime.now(),
    );
    await _cacheService.cacheAgencySummary(created);
    return created;
  }

  /// Atomically registers a broadcaster into `/host_earnings/{hostUserId}` and
  /// increments `totalHosts` in `/agencies/{agencyId}`.
  Future<void> registerHostToAgency({
    required String agencyId,
    required String hostUserId,
    int monthlyTarget = 100000,
  }) async {
    final cleanAgencyId = agencyId.trim();
    final cleanHostId = hostUserId.trim();
    if (cleanAgencyId.isEmpty || cleanHostId.isEmpty) {
      throw ArgumentError('agencyId and hostUserId must be non-empty.');
    }
    if (monthlyTarget <= 0) {
      throw ArgumentError('monthlyTarget must be greater than zero.');
    }

    // Host membership and agency counters are written together by the trusted
    // Worker transaction. The client never creates or moves host_earnings docs.
    await _backendApi.post('/v1/agency/register-host', <String, dynamic>{
      'agencyId': cleanAgencyId,
      'hostUserId': cleanHostId,
      'monthlyTarget': monthlyTarget,
    });
  }

  /// Updates a registered host's monthly diamond target.
  Future<void> updateHostMonthlyTarget({
    required String hostUserId,
    required int monthlyTarget,
  }) async {
    final cleanHostId = hostUserId.trim();
    if (cleanHostId.isEmpty) {
      throw ArgumentError('hostUserId must be non-empty.');
    }
    if (monthlyTarget <= 0) {
      throw ArgumentError('monthlyTarget must be positive.');
    }

    await _firestore.collection('host_earnings').doc(cleanHostId).update(<String, dynamic>{
      'monthlyTarget': monthlyTarget,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Atomically settles host diamond earnings with agency percentage commission split
  /// via the server-authoritative Worker backend (`POST /v1/agency/settle-earnings`).
  Future<AgencyPayoutModel> settleHostEarnings({
    required String hostUserId,
    required int diamondAmount,
    String? agencyId,
  }) async {
    final resp = await settleHostEarningsViaServer(
      hostUserId: hostUserId,
      diamondAmount: diamondAmount,
      agencyId: agencyId,
    );
    return AgencyPayoutModel.fromMap(<String, dynamic>{
      ...resp,
      if (!resp.containsKey('timestamp') && !resp.containsKey('createdAt'))
        'timestamp': DateTime.now(),
    });
  }

  /// Invokes the server-authoritative `settleHostEarnings` Worker endpoint for
  /// agency owner or admin host settlements enforced server-side.
  Future<Map<String, dynamic>> settleHostEarningsViaServer({
    required String hostUserId,
    required int diamondAmount,
    String? agencyId,
  }) async {
    final cleanHostId = hostUserId.trim();
    if (cleanHostId.isEmpty) {
      throw ArgumentError('hostUserId must be non-empty.');
    }
    if (diamondAmount <= 0) {
      throw ArgumentError('diamondAmount must be greater than zero.');
    }

    return _backendApi.post('/v1/agency/settle-earnings', <String, dynamic>{
      'hostUserId': cleanHostId,
      'diamondAmount': diamondAmount,
      if (agencyId != null && agencyId.trim().isNotEmpty) 'agencyId': agencyId.trim(),
    });
  }
}
