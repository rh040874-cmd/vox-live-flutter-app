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
