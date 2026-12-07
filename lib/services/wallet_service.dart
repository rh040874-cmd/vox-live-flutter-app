import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/gift_model.dart';
import '../models/user_model.dart';
import '../models/wallet_model.dart';
import 'gift_service.dart';
import 'room_backend_api.dart';

/// Authoritative wallet, virtual gifting, and catalog service.
/// Reads live balances from `/users/{userId}` (with read-only `/wallets/{userId}` fallback)
/// and delegates all gift/balance mutations to the Cloudflare Worker `/v1/gifts/send`.
class WalletService {
  final FirebaseFirestore _firestore;
  final GiftService _giftService;

  WalletService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    RoomBackendApi? roomApi,
    GiftService? giftService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _giftService = giftService ??
            GiftService(
              firestore: firestore,
              auth: auth,
              roomApi: roomApi,
            );

  /// Streams a user's live wallet state from the authoritative `/users/{userId}` document.
  Stream<WalletModel> streamWallet(String userId) {
    final cleanUserId = userId.trim();
    if (cleanUserId.isEmpty) {
      return Stream<WalletModel>.value(WalletModel.empty(''));
    }
    return _firestore
        .collection('users')
        .doc(cleanUserId)
        .snapshots()
        .map((doc) {
      if (!doc.exists || doc.data() == null) {
        return WalletModel.empty(cleanUserId);
      }
      return WalletModel.fromDocument(doc);
    }).handleError((Object error) {
      debugPrint('[WalletService] streamWallet error for $cleanUserId: $error');
      return WalletModel.empty(cleanUserId);
    });
  }

  /// Fetches a single snapshot of the user's wallet from `/users/{userId}`,
  /// falling back read-only to legacy `/wallets/{userId}` only if needed.
  Future<WalletModel> getWallet(String userId) async {
    final cleanUserId = userId.trim();
    if (cleanUserId.isEmpty) return WalletModel.empty('');

    final userDoc = await _firestore.collection('users').doc(cleanUserId).get();
    if (userDoc.exists && userDoc.data() != null) {
      final data = userDoc.data()!;
      if (data['coins'] != null || data['diamonds'] != null) {
        return WalletModel.fromDocument(userDoc);
      }
    }

    final legacyDoc = await _firestore.collection('wallets').doc(cleanUserId).get();
    if (legacyDoc.exists && legacyDoc.data() != null) {
      return WalletModel.fromDocument(legacyDoc);
    }

    return userDoc.exists && userDoc.data() != null
        ? WalletModel.fromDocument(userDoc)
        : WalletModel.empty(cleanUserId);
  }

  /// Non-mutating verification helper retained for API compatibility.
  /// Authoritative wallet state lives on `/users/{userId}` (provisioned on registration).
  Future<void> ensureWalletExists(String userId) async {
    final cleanUserId = userId.trim();
    if (cleanUserId.isEmpty) return;
    try {
      await _firestore.collection('users').doc(cleanUserId).get();
    } catch (error) {
      debugPrint('[WalletService] ensureWalletExists read notice for $cleanUserId: $error');
    }
  }

  /// Streams active, non-archived virtual gifts from `/gifts` ordered by `orderIndex` then `coinPrice`,
  /// falling back to [defaultGifts] if the Firestore collection has not been seeded yet.
  Stream<List<GiftModel>> streamGifts() {
    return _firestore
        .collection('gifts')
        .snapshots()
        .map((snapshot) {
      if (snapshot.docs.isEmpty) {
        return List<GiftModel>.from(defaultGifts);
      }
      final items = snapshot.docs
          .map((doc) => GiftModel.fromMap(doc.data(), docId: doc.id))
          .where((g) => !g.isArchived && g.isActive)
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
      debugPrint('[WalletService] streamGifts error (using catalog fallback): $error');
      return List<GiftModel>.from(defaultGifts);
    });
  }

  /// Sends a virtual gift via server-authoritative Worker API `/v1/gifts/send`.
  /// Returns `false` cleanly on `INSUFFICIENT_BALANCE` so UI can roll back;
  /// rethrows permanent/transient [GiftSendFailure] errors for UI rollback & display.
  Future<bool> sendVirtualGift({
    required String senderId,
    required String receiverId,
    required GiftModel gift,
    required String roomId,
    String receiverName = 'Host',
    int quantity = 1,
    String? idempotencyKey,
    bool comboRequested = false,
    int comboCount = 1,
  }) async {
    final cleanSenderId = senderId.trim();
    final cleanReceiverId = receiverId.trim();
    final cleanRoomId = roomId.trim();

    if (cleanSenderId.isEmpty || cleanReceiverId.isEmpty || cleanRoomId.isEmpty) {
      throw ArgumentError('senderId, receiverId, and roomId must be non-empty.');
    }
    if (cleanSenderId == cleanReceiverId) {
      throw StateError('You cannot send a virtual gift to yourself.');
    }
    if (gift.coinPrice <= 0) {
      throw ArgumentError('Gift coinPrice must be greater than zero.');
    }

    final senderStub = UserModel(
      id: cleanSenderId,
      numericId: '000000',
      name: 'Supporter',
      avatar: '',
    );

    try {
      await _giftService.sendGiftTransaction(
        roomId: cleanRoomId,
        sender: senderStub,
        recipientId: cleanReceiverId,
        recipientName: receiverName.trim().isNotEmpty ? receiverName.trim() : 'Host',
        gift: gift,
        quantity: quantity,
        idempotencyKey: idempotencyKey,
        comboRequested: comboRequested,
        comboCount: comboCount,
      );
      return true;
    } on GiftSendFailure catch (failure) {
      if (failure.code == 'INSUFFICIENT_BALANCE') {
        return false;
      }
      rethrow;
    }
  }
}
