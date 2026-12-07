import 'package:cloud_firestore/cloud_firestore.dart';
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

    final normalizedRate =
        (commissionRate > 1.0 ? commissionRate / 100.0 : commissionRate)
            .clamp(0.0, 0.9);
    final now = DateTime.now();

    final agencyRef = _firestore.collection('agencies').doc(cleanAgencyId);
    await agencyRef.set(<String, dynamic>{
      'agencyId': cleanAgencyId,
      'agencyName': cleanName,
      'ownerUserId': cleanOwnerId,
      'commissionRate': normalizedRate,
      'totalHosts': 0,
      'accumulatedRevenue': 0,
      'totalDiamondsVolume': 0,
      'status': 'active',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final created = AgencyModel(
      agencyId: cleanAgencyId,
      agencyName: cleanName,
      ownerUserId: cleanOwnerId,
      commissionRate: normalizedRate,
      totalHosts: 0,
      createdAt: now,
    );
    await _cacheService.cacheAgencySummary(created);
    return created;
  }

  /// Atomically registers a broadcaster into `/host_earnings/{hostUserId}` and
  /// increments `totalHosts` in `/agencies/{agencyId}`.
  Future<void> registerHostToAgency({
    required String agencyId,
    required String hostUserId,
    required String hostName,
    String hostAvatar = '',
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

    final agencyRef = _firestore.collection('agencies').doc(cleanAgencyId);
    final hostRef = _firestore.collection('host_earnings').doc(cleanHostId);

    await _firestore.runTransaction<void>((transaction) async {
      final agencySnap = await transaction.get(agencyRef);
      if (!agencySnap.exists || agencySnap.data() == null) {
        throw StateError('Agency $cleanAgencyId does not exist.');
      }
      final existingHostSnap = await transaction.get(hostRef);
      final existingAgencyId =
          (existingHostSnap.data()?['agencyId'] as String?)?.trim() ?? '';
      if (existingHostSnap.exists &&
          existingAgencyId.isNotEmpty &&
          existingAgencyId != cleanAgencyId) {
        throw StateError(
          'This host is already registered with another agency. '
          'A verified agency-transfer process is required before re-registering.',
        );
      }
      final alreadyRegisteredHere = existingHostSnap.exists &&
          existingAgencyId == cleanAgencyId;

      if (!alreadyRegisteredHere) {
        transaction.update(agencyRef, <String, dynamic>{
          'totalHosts': FieldValue.increment(1),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      transaction.set(
        hostRef,
        <String, dynamic>{
          'hostUserId': cleanHostId,
          'agencyId': cleanAgencyId,
          'hostName': hostName.trim().isEmpty ? 'Broadcaster' : hostName.trim(),
          if (hostAvatar.trim().isNotEmpty) 'hostAvatar': hostAvatar.trim(),
          'totalDiamondsEarned': existingHostSnap.exists
              ? ((existingHostSnap.data()?['totalDiamondsEarned'] as num?)?.toInt() ?? 0)
              : 0,
          'monthlyTarget': monthlyTarget,
          'commissionCut': existingHostSnap.exists
              ? ((existingHostSnap.data()?['commissionCut'] as num?)?.toInt() ?? 0)
              : 0,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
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
