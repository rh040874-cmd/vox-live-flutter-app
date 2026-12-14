import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/store_item_model.dart';
import 'gift_service.dart';
import 'local_cache_service.dart';
import 'room_backend_api.dart';

/// Real-time Outfit Store, Inventory, and Cosmetic Equipping Service.
/// Reads authoritative inventory from `/users/{userId}` + `/users/{userId}/inventory`
/// (with read-only fallback merge from legacy `/userInventory/{userId}`) and
/// delegates all purchase & equip mutations to Cloudflare Worker endpoints.
class StoreService {
  final FirebaseFirestore _firestore;
  final LocalCacheService _cacheService;
  final RoomBackendApi _roomApi;

  StoreService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    RoomBackendApi? roomApi,
    LocalCacheService? cacheService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _roomApi = roomApi ?? RoomBackendApi(auth: auth),
        _cacheService = cacheService ?? LocalCacheService();

  /// Streams store items filtered optionally by [itemType] (`'frame'`, `'bubble'`, `'entry_effect'`),
  /// falling back cleanly to [defaultStoreItems] when the Firestore catalog is unseeded.
  Stream<List<StoreItemModel>> streamStoreItems({String? itemType}) {
    Query<Map<String, dynamic>> query = _firestore
        .collection('store_items')
        .orderBy('price');

    if (itemType != null && itemType.trim().isNotEmpty) {
      query = query.where('itemType', isEqualTo: itemType.trim());
    }

    return query.snapshots().map((snapshot) {
      if (snapshot.docs.isEmpty) {
        return _filterDefaults(itemType);
      }
      return snapshot.docs.map(StoreItemModel.fromDocument).toList();
    }).handleError((Object error) {
      debugPrint('[StoreService] streamStoreItems error (using fallback): $error');
      return _filterDefaults(itemType);
    });
  }

  static List<StoreItemModel> _filterDefaults(String? itemType) {
    if (itemType == null || itemType.trim().isEmpty) {
      return List<StoreItemModel>.from(defaultStoreItems);
    }
    return defaultStoreItems
        .where((item) => item.itemType == itemType.trim())
        .toList();
  }

  static DateTime? _parseExpiry(dynamic raw) {
    if (raw == null) return null;
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  /// Streams a user's live inventory and equipped frame/bubble/entryEffect state from
  /// `/users/{userId}` and `/users/{userId}/inventory` (merging any read-only legacy archive).
  Stream<UserInventoryModel> streamUserInventory(String userId) {
    final cleanUserId = userId.trim();
    if (cleanUserId.isEmpty) {
      return Stream<UserInventoryModel>.value(UserInventoryModel.empty(''));
    }

    late final StreamController<UserInventoryModel> controller;
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? userSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? invSub;
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? publicSub;

    Map<String, dynamic> latestUserData = const <String, dynamic>{};
    Map<String, dynamic> latestPublicData = const <String, dynamic>{};
    List<QueryDocumentSnapshot<Map<String, dynamic>>> latestInvDocs = const [];
    UserInventoryModel? legacyArchive;

    void emitMerged() {
      if (controller.isClosed) return;
      final ownedSet = <String>{
        ...?legacyArchive?.ownedItems,
      };
      final expiryMap = <String, DateTime>{
        ...?legacyArchive?.expiryMap,
      };

      for (final doc in latestInvDocs) {
        final data = doc.data();
        final id = ((data['itemId'] as String?) ?? doc.id).trim();
        if (id.isEmpty) continue;
        ownedSet.add(id);
        final exp = _parseExpiry(data['expiresAt']);
        if (exp != null) {
          expiryMap[id] = exp;
        }
      }

      final userFrame = (latestUserData['avatarFrame'] as String?)?.trim();
      final pubFrame = (latestPublicData['avatarFrame'] as String?)?.trim();
      final userBubble = (latestUserData['activeBubbleId'] as String?)?.trim();
      final pubBubble = (latestPublicData['activeBubbleId'] as String?)?.trim();
      final userEffect = (latestUserData['entranceEffect'] as String?)?.trim();
      final pubEffect = (latestPublicData['entranceEffect'] as String?)?.trim();

      final activeFrameId = (userFrame != null && userFrame.isNotEmpty)
          ? userFrame
          : ((pubFrame != null && pubFrame.isNotEmpty)
              ? pubFrame
              : (legacyArchive?.activeFrameId ?? 'default_frame'));
      final activeBubbleId = (userBubble != null && userBubble.isNotEmpty)
          ? userBubble
          : ((pubBubble != null && pubBubble.isNotEmpty)
              ? pubBubble
              : (legacyArchive?.activeBubbleId ?? 'default_bubble'));
      final rawEffect = (userEffect != null && userEffect.isNotEmpty)
          ? userEffect
          : pubEffect;
      final activeEntryEffectId = (rawEffect != null && rawEffect != 'none')
          ? rawEffect
          : (rawEffect == 'none' ? '' : (legacyArchive?.activeEntryEffectId ?? ''));

      final inventory = UserInventoryModel(
        userId: cleanUserId,
        ownedItems: ownedSet.toList(),
        activeFrameId: activeFrameId,
        activeBubbleId: activeBubbleId,
        activeEntryEffectId: activeEntryEffectId,
        expiryMap: expiryMap,
      );

      unawaited(_cacheService.cacheUserInventory(inventory));
      controller.add(inventory);
    }

    controller = StreamController<UserInventoryModel>.broadcast(
      onListen: () async {
        try {
          final cached = await _cacheService.getCachedUserInventory(cleanUserId);
          if (cached != null && !controller.isClosed) {
            controller.add(cached);
          }

          // Optional read-only legacy archive hydration (never mutated)
          try {
            final legacySnap = await _firestore
                .collection('userInventory')
                .doc(cleanUserId)
                .get();
            if (legacySnap.exists && legacySnap.data() != null) {
              legacyArchive = UserInventoryModel.fromDocument(legacySnap);
            }
          } catch (_) {}

          // Public profile stream works across all signed-in users for frames & bubbles
          publicSub = _firestore
              .collection('publicProfiles')
              .doc(cleanUserId)
              .snapshots()
              .listen(
            (doc) {
              latestPublicData = doc.data() ?? const <String, dynamic>{};
              emitMerged();
            },
            onError: (Object error) {
              debugPrint('[StoreService] publicProfile snapshot error for $cleanUserId: $error');
            },
          );

          userSub = _firestore
              .collection('users')
              .doc(cleanUserId)
              .snapshots()
              .listen(
            (doc) {
              latestUserData = doc.data() ?? const <String, dynamic>{};
              emitMerged();
            },
            onError: (Object error) {
              // Expected for other users' private /users/{uid}; publicProfiles still resolves cosmetics.
              debugPrint('[StoreService] user snapshot error for $cleanUserId: $error');
            },
          );

          invSub = _firestore
              .collection('users')
              .doc(cleanUserId)
              .collection('inventory')
              .snapshots()
              .listen(
            (snap) {
              latestInvDocs = snap.docs;
              emitMerged();
            },
            onError: (Object error) {
              debugPrint('[StoreService] inventory snapshot error for $cleanUserId: $error');
            },
          );
        } catch (error) {
          debugPrint('[StoreService] streamUserInventory init error for $cleanUserId: $error');
          if (!controller.isClosed) {
            controller.add(UserInventoryModel.empty(cleanUserId));
          }
        }
      },
      onCancel: () async {
        await userSub?.cancel();
        await invSub?.cancel();
        await publicSub?.cancel();
      },
    );

    return controller.stream;
  }

  /// Purchases a coin-denominated [StoreItemModel] via server-authoritative Worker
  /// `/v1/outfits/purchase` with transactional idempotency & duplicate-ownership protection.
  /// Returns `false` cleanly on `INSUFFICIENT_BALANCE`; rethrows other errors.
  Future<bool> purchaseItem({
    required String userId,
    required StoreItemModel item,
    String? idempotencyKey,
  }) async {
    final cleanUserId = userId.trim();
    if (cleanUserId.isEmpty) {
      throw ArgumentError('userId must be non-empty.');
    }
    if (item.itemId.trim().isEmpty) {
      throw ArgumentError('itemId must be non-empty.');
    }
    if (item.price <= 0) {
      throw ArgumentError('Item price must be greater than zero.');
    }

    final effectiveIdempotencyKey =
        (idempotencyKey != null && idempotencyKey.trim().length >= 16)
            ? idempotencyKey.trim()
            : GiftService.generateClientUuid();

    try {
      final res = await _roomApi.post(
        '/v1/outfits/purchase',
        <String, dynamic>{
          'itemId': item.itemId.trim(),
          'currency': 'coins',
          'durationDays': item.durationDays,
          'idempotencyKey': effectiveIdempotencyKey,
        },
      );
      return res['success'] == true;
    } on RoomBackendException catch (e) {
      if (e.code.trim().toUpperCase() == 'INSUFFICIENT_BALANCE') {
        return false;
      }
      rethrow;
    }
  }

  /// Syncs cached inventory after local/offline mutation helper.
  Future<void> warmInventoryCache(UserInventoryModel inventory) =>
      _cacheService.cacheUserInventory(inventory);

  /// Switches the user's equipped frame, chat bubble, or entry effect via Worker `/v1/outfits/equip`.
  Future<void> equipItem({
    required String userId,
    required String itemId,
    required String itemType,
  }) async {
    final cleanUserId = userId.trim();
    final cleanItemId = itemId.trim();
    final cleanType = itemType.trim().toLowerCase();

    if (cleanUserId.isEmpty) {
      throw ArgumentError('userId must be non-empty.');
    }

    String workerCategory;
    if (cleanType == StoreItemTypes.frame) {
      workerCategory = 'frame';
    } else if (cleanType == StoreItemTypes.bubble) {
      workerCategory = 'bubble';
    } else if (cleanType == StoreItemTypes.entryEffect || cleanType == 'effect') {
      workerCategory = 'effect';
    } else {
      throw ArgumentError('Unsupported itemType: $cleanType');
    }

    final isReset = cleanItemId.isEmpty ||
        cleanItemId == 'default_frame' ||
        cleanItemId == 'default_bubble';

    await _roomApi.post(
      '/v1/outfits/equip',
      <String, dynamic>{
        'itemId': cleanItemId,
        'category': workerCategory,
        'unequip': isReset,
      },
    );
  }
}
