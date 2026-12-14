import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/outfit_model.dart';
import '../models/user_model.dart';
import 'gift_service.dart';
import 'room_backend_api.dart';

/// Persistent Inventory & Outfits Service
/// Manages user ownership of avatar frames, entrance vehicles,
/// room effects, and background wallpapers in Cloud Firestore.
class InventoryService {
  InventoryService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    RoomBackendApi? roomApi,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _roomApi = roomApi ?? RoomBackendApi(auth: auth);

  final FirebaseFirestore _firestore;
  final RoomBackendApi _roomApi;

  /// Streams user's owned outfit item IDs from `/users/{uid}/inventory`
  Stream<Set<String>> streamOwnedOutfitIds(String userId) {
    if (userId.isEmpty) return Stream.value({});
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('inventory')
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toSet())
        .handleError((err) {
      debugPrint('[InventoryService] Error streaming owned outfits: $err');
      return <String>{};
    });
  }

  /// Streams user's complete owned inventory items from `/users/{uid}/inventory`
  Stream<List<Map<String, dynamic>>> streamFullInventory(String userId) {
    if (userId.isEmpty) return Stream.value([]);
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('inventory')
        .snapshots()
        .map((snap) => snap.docs.map((d) => {'id': d.id, ...d.data()}).toList())
        .handleError((err) {
      debugPrint('[InventoryService] Error streaming inventory items: $err');
      return <Map<String, dynamic>>[];
    });
  }

  /// Alias for streamOwnedOutfitIds
  Stream<Set<String>> streamOwnedItemIds(String userId) => streamOwnedOutfitIds(userId);

  /// Streams user's currently equipped outfits from their user doc
  Stream<Map<String, String>> streamEquippedOutfits(String userId) {
    if (userId.isEmpty) return Stream.value({});
    return _firestore
        .collection('users')
        .doc(userId)
        .snapshots()
        .map((snap) {
      final data = snap.data() ?? {};
      return <String, String>{
        'frame': data['avatarFrame'] as String? ?? 'default_frame',
        'vehicle': data['equippedVehicle'] as String? ?? 'cyber_sports_car',
        'effect': data['entranceEffect'] as String? ?? 'golden_dragon_banner',
        'background': data['equippedBackground'] as String? ?? 'default',
        'bubble': data['activeBubbleId'] as String? ?? 'default_bubble',
      };
    }).handleError((err) {
      debugPrint('[InventoryService] Error streaming equipped outfits: $err');
      return <String, String>{};
    });
  }

  /// Purchases an outfit using server-authoritative Worker API
  /// Balances and ownership are verified and written strictly by the server.
  Future<bool> purchaseOutfit({
    required String userId,
    required OutfitItem item,
    required OutfitDurationOption duration,
    String? idempotencyKey,
  }) async {
    final effectiveKey =
        (idempotencyKey != null && idempotencyKey.trim().length >= 16)
            ? idempotencyKey.trim()
            : GiftService.generateClientUuid();
    try {
      final data = await _roomApi.post(
        '/v1/outfits/purchase',
        <String, dynamic>{
          'itemId': item.id,
          'currency': 'diamonds',
          'durationDays': duration.days,
          'idempotencyKey': effectiveKey,
        },
      );
      return data['success'] == true;
    } on RoomBackendException catch (e) {
      if (e.code.trim().toUpperCase() == 'INSUFFICIENT_BALANCE') {
        return false;
      }
      debugPrint('[InventoryService] purchaseOutfit error: $e');
      rethrow;
    } catch (e) {
      debugPrint('[InventoryService] purchaseOutfit error: $e');
      rethrow;
    }
  }

  /// Equips or unequips an outfit item via server-authoritative Worker API
  /// Verifies unexpired ownership before updating cosmetic slots.
  Future<void> toggleEquipOutfit({
    required String userId,
    required String category,
    required String itemId,
    required bool isCurrentlyEquipped,
  }) async {
    try {
      await _roomApi.post(
        '/v1/outfits/equip',
        <String, dynamic>{
          'itemId': itemId,
          'category': category,
          'unequip': isCurrentlyEquipped,
        },
      );
    } catch (e) {
      debugPrint('[InventoryService] toggleEquipOutfit error: $e');
      rethrow;
    }
  }

  /// Platform Staff Free Grant System via server-authoritative Worker API
  /// Enforces custom claim and live role checks (admin, super_admin, moderator) on the server.
  Future<void> grantOutfitToUser({
    required String adminId,
    required String adminName,
    required UserModel targetUser,
    required OutfitItem item,
    required String durationLabel,
  }) async {
    try {
      await _roomApi.post(
        '/v1/outfits/grant',
        <String, dynamic>{
          'targetUserId': targetUser.id,
          'itemId': item.id,
          'durationLabel': durationLabel,
        },
      );
    } catch (e) {
      debugPrint('[InventoryService] grantOutfitToUser error: $e');
      rethrow;
    }
  }

  /// Alias for streamEquippedOutfits
  Stream<Map<String, String>> streamEquippedItems(String userId) => streamEquippedOutfits(userId);

  /// Alias for purchaseOutfit
  Future<bool> purchaseItem({
    required String userId,
    required OutfitItem item,
    required OutfitDurationOption duration,
    String? idempotencyKey,
  }) =>
      purchaseOutfit(
        userId: userId,
        item: item,
        duration: duration,
        idempotencyKey: idempotencyKey,
      );

  /// Equips an item
  Future<void> equipItem({
    required String userId,
    required String category,
    required String itemId,
  }) => toggleEquipOutfit(userId: userId, category: category, itemId: itemId, isCurrentlyEquipped: false);

  /// Unequips an item
  Future<void> unequipItem({
    required String userId,
    required String category,
  }) => toggleEquipOutfit(userId: userId, category: category, itemId: '', isCurrentlyEquipped: true);

  /// Alias for grantOutfitToUser
  Future<void> grantItemByAdmin({
    required UserModel adminUser,
    required UserModel targetUser,
    required OutfitItem item,
    required String durationLabel,
  }) => grantOutfitToUser(
    adminId: adminUser.id,
    adminName: adminUser.name,
    targetUser: targetUser,
    item: item,
    durationLabel: durationLabel,
  );
}
