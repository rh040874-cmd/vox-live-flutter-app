import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/admin_model.dart';
import '../models/banner_model.dart';
import '../models/gift_model.dart';
import '../models/room_model.dart';
import '../models/safety_report_model.dart';
import 'room_backend_api.dart';

/// Real-time Administrative Monitoring & Control Service backed by Cloud Firestore
/// and server-authoritative Cloudflare Worker API endpoints.
class AdminService {
  final FirebaseFirestore _firestore;
  final RoomBackendApi _roomApi;

  AdminService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    RoomBackendApi? roomApi,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _roomApi = roomApi ?? RoomBackendApi(auth: auth);

  /// Aggregates real-time streams across `/wallets`, `/rooms`, `/reports`,
  /// `/banners`, and `/agencies` into live [SystemCirculationMetrics].
  Stream<SystemCirculationMetrics> streamSystemCirculation() {
    late final StreamController<SystemCirculationMetrics> controller;
    final subscriptions = <StreamSubscription<dynamic>>[];

    int coinsCirculation = 0;
    int diamondsCirculation = 0;
    int totalWallets = 0;
    int activeRooms = 0;
    int totalListeners = 0;
    int pendingReports = 0;
    int activeBanners = 0;
    int agencyRevenue = 0;

    void emit() {
      if (!controller.isClosed) {
        controller.add(
          SystemCirculationMetrics(
            totalCoinsInCirculation: coinsCirculation,
            totalDiamondsInCirculation: diamondsCirculation,
            totalWallets: totalWallets,
            activeRoomCount: activeRooms,
            totalListenersOnline: totalListeners,
            pendingReportsCount: pendingReports,
            activeBannersCount: activeBanners,
            totalRevenueDiamonds: diamondsCirculation + agencyRevenue,
            updatedAt: DateTime.now(),
          ),
        );
      }
    }

    controller = StreamController<SystemCirculationMetrics>(
      onListen: () {
        emit();
        subscriptions.add(
          _firestore.collection('wallets').snapshots().listen(
            (snap) {
              var coins = 0;
              var diamonds = 0;
              for (final doc in snap.docs) {
                final data = doc.data();
                coins += (data['coinBalance'] is num)
                    ? (data['coinBalance'] as num).toInt()
                    : 0;
                diamonds += (data['diamondBalance'] is num)
                    ? (data['diamondBalance'] as num).toInt()
                    : 0;
              }
              coinsCirculation = coins;
              diamondsCirculation = diamonds;
              totalWallets = snap.docs.length;
              emit();
            },
            onError: (Object err) =>
                debugPrint('[AdminService] wallets stream error: $err'),
          ),
        );

        subscriptions.add(
          _firestore
              .collection('rooms')
              .where('status', isEqualTo: 'live')
              .snapshots()
              .listen(
            (snap) {
              var listeners = 0;
              for (final doc in snap.docs) {
                listeners += (doc.data()['listenersCount'] is num)
                    ? (doc.data()['listenersCount'] as num).toInt()
                    : 0;
              }
              activeRooms = snap.docs.length;
              totalListeners = listeners;
              emit();
            },
            onError: (Object err) =>
                debugPrint('[AdminService] rooms stream error: $err'),
          ),
        );

        subscriptions.add(
          _firestore
              .collection('reports')
              .where('status', isEqualTo: 'pending')
              .snapshots()
              .listen(
            (snap) {
              pendingReports = snap.docs.length;
              emit();
            },
            onError: (Object err) =>
                debugPrint('[AdminService] reports stream error: $err'),
          ),
        );

        subscriptions.add(
          _firestore
              .collection('banners')
              .where('isActive', isEqualTo: true)
              .snapshots()
              .listen(
            (snap) {
              activeBanners = snap.docs.length;
              emit();
            },
            onError: (Object err) =>
                debugPrint('[AdminService] banners stream error: $err'),
          ),
        );

        subscriptions.add(
          _firestore.collection('agencies').snapshots().listen(
            (snap) {
              var rev = 0;
              for (final doc in snap.docs) {
                rev += (doc.data()['accumulatedRevenue'] is num)
                    ? (doc.data()['accumulatedRevenue'] as num).toInt()
                    : 0;
              }
              agencyRevenue = rev;
              emit();
            },
            onError: (Object err) =>
                debugPrint('[AdminService] agencies stream error: $err'),
          ),
        );
      },
      onCancel: () async {
        for (final sub in subscriptions) {
          await sub.cancel();
        }
        await controller.close();
      },
    );

    return controller.stream;
  }

  /// Streams flagged moderation reports newest-first from `/reports`.
  Stream<List<SafetyReport>> streamFlaggedReports({int limit = 50}) {
    return _firestore
        .collection('reports')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(SafetyReport.fromFirestore).toList())
        .handleError((Object error) {
      debugPrint('[AdminService] streamFlaggedReports error: $error');
      return <SafetyReport>[];
    });
  }

  /// Streams all Discover banners (active & inactive) ordered by `displayOrder`.
  Stream<List<EventBannerModel>> streamAllBanners() {
    return _firestore
        .collection('banners')
        .orderBy('displayOrder', descending: false)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => EventBannerModel.fromMap(d.id, d.data()))
            .toList())
        .handleError((Object error) {
      debugPrint('[AdminService] streamAllBanners error: $error');
      return <EventBannerModel>[];
    });
  }

  /// Streams immutable admin audit logs from `/audit_logs` newest-first.
  Stream<List<AdminAuditLogModel>> streamAuditLogs({int limit = 50}) {
    return _firestore
        .collection('audit_logs')
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) =>
            snap.docs.map(AdminAuditLogModel.fromDocument).toList())
        .handleError((Object error) {
      debugPrint('[AdminService] streamAuditLogs error: $error');
      return <AdminAuditLogModel>[];
    });
  }

  /// Streams global platform settings from `/app_settings/global`.
  Stream<GlobalAppSettingsModel> streamGlobalAppSettings() {
    return _firestore
        .collection('app_settings')
        .doc('global')
        .snapshots()
        .map(GlobalAppSettingsModel.fromDocument)
        .handleError((Object error) {
      debugPrint('[AdminService] streamGlobalAppSettings error: $error');
      return GlobalAppSettingsModel.defaults();
    });
  }

  /// Streams virtual gift catalog from `/gifts` (including disabled & archived for Admin inspection)
  /// sorted by `orderIndex` asc then `coinPrice` asc, falling back to [defaultGifts] if empty.
  Stream<List<GiftModel>> streamGiftCatalog() {
    return _firestore
        .collection('gifts')
        .snapshots()
        .map((snap) {
      if (snap.docs.isEmpty) {
        return List<GiftModel>.from(defaultGifts);
      }
      final items = snap.docs
          .map((d) => GiftModel.fromMap(d.data(), docId: d.id))
          .toList();
      items.sort((a, b) {
        final orderDiff = a.orderIndex.compareTo(b.orderIndex);
        if (orderDiff != 0) return orderDiff;
        final priceDiff = a.coinPrice.compareTo(b.coinPrice);
        if (priceDiff != 0) return priceDiff;
        return a.id.compareTo(b.id);
      });
      return items;
    }).handleError((Object error) {
      debugPrint('[AdminService] streamGiftCatalog error: $error');
      return List<GiftModel>.from(defaultGifts);
    });
  }

  /// Streams live voice rooms for priority override & concurrency inspection.
  Stream<List<RoomModel>> streamLiveRooms({int limit = 50}) {
    return _firestore
        .collection('rooms')
        .where('status', isEqualTo: 'live')
        .orderBy('heatScore', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => RoomModel.fromMap(d.id, d.data()))
            .toList())
        .handleError((Object error) {
      debugPrint('[AdminService] streamLiveRooms error: $error');
      return <RoomModel>[];
    });
  }

  static const Set<String> allowedBanDurations = <String>{
    '1h',
    '24h',
    '7d',
    'permanent',
  };

  /// Suspends, bans, or reinstates an abusive account via Worker `/v1/admin/users/suspend`.
  Future<Map<String, dynamic>> suspendOrBanUser({
    required String targetUserId,
    required bool banned,
    required String reason,
    String duration = 'permanent',
  }) async {
    final normalizedDuration = duration.trim().toLowerCase();
    if (banned && !allowedBanDurations.contains(normalizedDuration)) {
      throw ArgumentError.value(
        duration,
        'duration',
        'Ban duration must be one of: 1h, 24h, 7d, permanent',
      );
    }

    return _roomApi.post(
      '/v1/admin/users/suspend',
      <String, dynamic>{
        'targetUserId': targetUserId.trim(),
        'banned': banned,
        'reason': reason.trim(),
        'duration': normalizedDuration,
      },
    );
  }

  /// Explicitly lifts an active ban/suspension via Worker `/v1/admin/users/lift-ban`.
  Future<Map<String, dynamic>> liftUserBan({
    required String targetUserId,
    String reason = 'Ban lifted by verified administrator',
  }) async {
    return _roomApi.post(
      '/v1/admin/users/lift-ban',
      <String, dynamic>{
        'targetUserId': targetUserId.trim(),
        'reason': reason.trim(),
      },
    );
  }

  /// Assigns a verified role ('user', 'moderator', 'admin') via Worker `/v1/admin/users/assign-role`.
  Future<Map<String, dynamic>> assignUserRole({
    required String targetUserId,
    required String newRole,
  }) async {
    return _roomApi.post(
      '/v1/admin/users/assign-role',
      <String, dynamic>{
        'targetUserId': targetUserId.trim(),
        'newRole': newRole.trim().toLowerCase(),
      },
    );
  }

  /// Server-authoritative Moments moderation requiring an exact valid active reportId.
  Future<Map<String, dynamic>> moderateMoment({
    required String momentId,
    required String reportId,
    required String action, // 'delete' | 'remove_media_only' | 'dismiss_report'
    String? notes,
  }) async {
    return _roomApi.post(
      '/v1/moderation/moment',
      <String, dynamic>{
        'momentId': momentId.trim(),
        'reportId': reportId.trim(),
        'action': action.trim().toLowerCase(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
  }

  /// Clears media belonging to a reported Moment via Worker `/v1/moderation/moment-media`.
  Future<Map<String, dynamic>> deleteMomentMediaByReport({
    required String momentId,
    required String reportId,
    String? mediaPath,
  }) async {
    return _roomApi.post(
      '/v1/moderation/moment-media',
      <String, dynamic>{
        'momentId': momentId.trim(),
        'reportId': reportId.trim(),
        if (mediaPath != null && mediaPath.trim().isNotEmpty) 'mediaPath': mediaPath.trim(),
      },
    );
  }

  /// Updates the review status of a flagged user report in `/reports/{reportId}`.
  Future<void> resolveReport({
    required String reportId,
    required String status,
    String? actionTaken,
    String? notes,
  }) async {
    final payload = <String, dynamic>{
      'status': status,
      'reviewedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (actionTaken != null) payload['actionTaken'] = actionTaken;
    if (notes != null) payload['notes'] = notes;

    await _firestore.collection('reports').doc(reportId.trim()).update(payload);
  }

  /// Upserts a gift item inside the global `/gifts` catalog via Worker `/v1/admin/gifts/manage`.
  Future<Map<String, dynamic>> upsertDefaultGift(GiftModel gift) async {
    return _roomApi.post(
      '/v1/admin/gifts/manage',
      <String, dynamic>{
        'action': 'upsert',
        'gift': gift.toMap(),
      },
    );
  }

  /// Soft-archives a gift item inside `/gifts` via Worker `/v1/admin/gifts/manage` (preserves ledger history).
  Future<Map<String, dynamic>> archiveCatalogGift(String giftId) async {
    return _roomApi.post(
      '/v1/admin/gifts/manage',
      <String, dynamic>{
        'action': 'archive',
        'giftId': giftId.trim(),
      },
    );
  }

  /// Restores a soft-archived gift item inside `/gifts` via Worker `/v1/admin/gifts/manage`.
  Future<Map<String, dynamic>> restoreCatalogGift(String giftId) async {
    return _roomApi.post(
      '/v1/admin/gifts/manage',
      <String, dynamic>{
        'action': 'restore',
        'giftId': giftId.trim(),
      },
    );
  }

  /// Soft-archives a gift item from `/gifts` via Worker `/v1/admin/gifts/manage` (preserves ledger integrity).
  Future<Map<String, dynamic>> deleteCatalogGift(String giftId) =>
      archiveCatalogGift(giftId);

  /// Seeds all curated [defaultGifts] entries into `/gifts` via Worker `/v1/admin/gifts/manage`.
  Future<Map<String, dynamic>> seedDefaultGiftsCatalog() async {
    return _roomApi.post(
      '/v1/admin/gifts/manage',
      <String, dynamic>{
        'action': 'seed_defaults',
        'gifts': defaultGifts.map((g) => g.toMap()).toList(),
      },
    );
  }

  /// Overrides room pinning, priority boost score, and discovery tag via Worker `/v1/admin/rooms/override-priority`.
  Future<Map<String, dynamic>> overrideRoomPriority({
    required String roomId,
    required bool isPinned,
    required int priorityScore,
    String? tag,
  }) async {
    return _roomApi.post(
      '/v1/admin/rooms/override-priority',
      <String, dynamic>{
        'roomId': roomId.trim(),
        'isPinned': isPinned,
        'priorityScore': priorityScore,
        if (tag != null && tag.trim().isNotEmpty) 'tag': tag.trim(),
      },
    );
  }

  /// Updates global platform toggle flags in `/app_settings/global` via Worker `/v1/admin/settings/update`.
  Future<Map<String, dynamic>> updateGlobalAppSettings(
    GlobalAppSettingsModel settings,
  ) async {
    return _roomApi.post(
      '/v1/admin/settings/update',
      <String, dynamic>{
        'maintenanceMode': settings.maintenanceMode,
        'giftingEnabled': settings.giftingEnabled,
        'storePurchasesEnabled': settings.storePurchasesEnabled,
        'agencySettlementsEnabled': settings.agencySettlementsEnabled,
        'minWithdrawDiamonds': settings.minWithdrawDiamonds,
        'globalAnnouncement': settings.globalAnnouncement,
      },
    );
  }

  /// Toggles active state of a Discover banner via Worker `/v1/admin/banners/toggle-status`.
  Future<Map<String, dynamic>> toggleBannerStatus({
    required String bannerId,
    required bool isActive,
  }) async {
    return _roomApi.post(
      '/v1/admin/banners/toggle-status',
      <String, dynamic>{
        'bannerId': bannerId.trim(),
        'isActive': isActive,
      },
    );
  }
}
