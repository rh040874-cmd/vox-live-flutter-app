import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/gift_model.dart';
import '../models/user_model.dart';
import 'room_backend_api.dart';

/// Transaction record in user wallet history
class WalletTransaction {
  final String id;
  final String type; // 'gift_sent', 'gift_received', 'recharge', 'lucky_win'
  final int coinsAmount;
  final int diamondsAmount;
  final String description;
  final DateTime timestamp;

  WalletTransaction({
    required this.id,
    required this.type,
    required this.coinsAmount,
    required this.diamondsAmount,
    required this.description,
    required this.timestamp,
  });

  factory WalletTransaction.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final ts = (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now();
    return WalletTransaction(
      id: doc.id,
      type: data['type'] as String? ?? 'recharge',
      coinsAmount: (data['coinsAmount'] as num?)?.toInt() ?? 0,
      diamondsAmount: (data['diamondsAmount'] as num?)?.toInt() ?? 0,
      description: data['description'] as String? ?? '',
      timestamp: ts,
    );
  }
}

/// Authoritative server receipt returned by `sendGiftTransaction`.
class GiftSendReceipt {
  final String transactionId;
  final String idempotencyKey;
  final String giftId;
  final String giftName;
  final int totalCost;
  final int diamondValue;
  final int newCoins;
  final int xpAwarded;
  final bool premiumComboApplied;
  final bool replayed;
  final LuckyResult? luckyResult;

  GiftSendReceipt({
    required this.transactionId,
    required this.idempotencyKey,
    required this.giftId,
    required this.giftName,
    required this.totalCost,
    required this.diamondValue,
    required this.newCoins,
    required this.xpAwarded,
    required this.premiumComboApplied,
    required this.replayed,
    this.luckyResult,
  });
}

/// Structured exception classifying permanent server rejections vs transient retries.
class GiftSendFailure implements Exception {
  final String code;
  final String message;
  final bool isPermanent;

  GiftSendFailure({
    required this.code,
    required this.message,
    required this.isPermanent,
  });

  @override
  String toString() => 'GiftSendFailure($code, permanent=$isPermanent): $message';
}

/// Gifting, Wallet & Economy Service
/// Orchestrates authoritative catalog streaming, atomic gift transactions,
/// and real-time gift event streams.
class GiftService {
  final FirebaseFirestore _firestore;
  final RoomBackendApi _roomApi;

  GiftService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    RoomBackendApi? roomApi,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _roomApi = roomApi ?? RoomBackendApi(auth: auth);

  static const Set<String> _permanentWorkerErrorCodes = <String>{
    'INVALID_ARGUMENT',
    'FAILED_PRECONDITION',
    'NOT_FOUND',
    'PERMISSION_DENIED',
    'ALREADY_EXISTS',
    'UNAUTHENTICATED',
    'OUT_OF_RANGE',
    'ACCOUNT_DISABLED',
    'ACCOUNT_BANNED',
    'ACCOUNT_SUSPENDED',
    'INSUFFICIENT_BALANCE',
    'BILLING_NOT_CONFIGURED',
    'PAYMENT_VERIFICATION_FAILED',
  };

  static GiftSendFailure classifyFailure(Object error) {
    if (error is GiftSendFailure) return error;
    if (error is RoomBackendException) {
      final code = error.code.trim().toUpperCase();
      final isPermanent = _permanentWorkerErrorCodes.contains(code);
      return GiftSendFailure(
        code: code,
        message: error.message.trim().isNotEmpty
            ? error.message.trim()
            : 'Gift transaction failed ($code).',
        isPermanent: isPermanent,
      );
    }
    return GiftSendFailure(
      code: 'unavailable',
      message: error.toString(),
      isPermanent: false,
    );
  }

  /// Streams active, non-archived gifts from `/gifts` ordered by `orderIndex` asc then `coinPrice` asc.
  /// Errors propagate cleanly to UI subscribers instead of masking failures with mock data.
  Stream<List<GiftModel>> streamActiveGifts({String? category}) {
    final cleanCategory = category?.trim().toLowerCase();
    return _firestore.collection('gifts').snapshots().map((snapshot) {
      final items = snapshot.docs
          .map((doc) => GiftModel.fromMap(doc.data(), docId: doc.id))
          .where((gift) {
        if (gift.isArchived || !gift.isActive) return false;
        if (cleanCategory != null &&
            cleanCategory.isNotEmpty &&
            cleanCategory != 'all' &&
            gift.category.toLowerCase() != cleanCategory) {
          return false;
        }
        return true;
      }).toList();

      items.sort((a, b) {
        final orderDiff = a.orderIndex.compareTo(b.orderIndex);
        if (orderDiff != 0) return orderDiff;
        final priceDiff = a.coinPrice.compareTo(b.coinPrice);
        if (priceDiff != 0) return priceDiff;
        return a.id.compareTo(b.id);
      });
      return items;
    });
  }

  /// Streams live gift events for the active room overlay banner, resolving
  /// custom Gift Studio catalog items and server snapshot metadata accurately.
  Stream<GiftEvent?> streamActiveRoomGift(
    String roomId, {
    List<GiftModel> catalog = const <GiftModel>[],
  }) {
    return _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('gift_events')
        .orderBy('timestamp', descending: true)
        .limit(1)
        .snapshots()
        .map((snapshot) {
      if (snapshot.docs.isEmpty) return null;
      final doc = snapshot.docs.first;
      final data = doc.data();

      final giftId = (data['giftId'] as String?)?.trim().isNotEmpty == true
          ? (data['giftId'] as String).trim()
          : ((data['giftName'] as String?)?.toLowerCase().trim() ?? 'rose');

      GiftModel? matchedGift;
      for (final g in catalog) {
        if (g.id == giftId || g.name.toLowerCase() == giftId.toLowerCase()) {
          matchedGift = g;
          break;
        }
      }
      matchedGift ??= defaultGifts.cast<GiftModel?>().firstWhere(
            (g) => g!.id == giftId || g.name.toLowerCase() == giftId.toLowerCase(),
            orElse: () => null,
          );

      final resolvedGiftName =
          (data['giftName'] as String?) ?? matchedGift?.name ?? giftId;
      final resolvedIconUrl =
          (data['iconUrl'] as String?) ?? matchedGift?.iconUrl ?? '';
      final resolvedAnimUrl =
          (data['animationUrl'] as String?) ?? matchedGift?.animationUrl ?? '';
      final resolvedIcon = (data['giftIcon'] as String?) ??
          (data['icon'] as String?) ??
          matchedGift?.icon ??
          '🎁';
      final resolvedPrice = (data['unitCoinPrice'] as num?)?.toInt() ??
          (data['diamondValue'] as num?)?.toInt() ??
          matchedGift?.coinCost ??
          0;
      final resolvedComboFlag = data['premiumComboEffect'] != null
          ? data['premiumComboEffect'] == true
          : (matchedGift?.premiumComboEffect ?? false);

      final hydratedGift = (matchedGift ??
              GiftModel(
                id: giftId,
                name: resolvedGiftName,
                icon: resolvedIcon,
                iconUrl: resolvedIconUrl,
                animationUrl: resolvedAnimUrl,
                coinCost: resolvedPrice,
                diamondValue: resolvedPrice,
                category: ((data['category'] as String?) ?? 'popular').toLowerCase(),
                isLucky: data['isLucky'] == true,
                premiumComboEffect: resolvedComboFlag,
              ))
          .copyWith(
        name: resolvedGiftName,
        icon: resolvedIcon,
        iconUrl: resolvedIconUrl,
        animationUrl: resolvedAnimUrl,
        premiumComboEffect: resolvedComboFlag,
      );

      final senderUser = UserModel(
        id: data['senderId'] as String? ?? 'user',
        numericId: (data['senderNumericId'] ?? '000000').toString(),
        name: data['senderName'] as String? ?? 'Supporter',
        avatar: data['senderAvatar'] as String? ??
            'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=150',
        level: (data['senderLevel'] as num?)?.toInt() ?? 1,
        coins: 0,
        diamonds: 0,
      );

      final ts = (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now();

      // Only show live celebratory banners sent within the last 15 seconds
      if (DateTime.now().difference(ts).inSeconds > 15) {
        return null;
      }

      return GiftEvent(
        id: doc.id,
        gift: hydratedGift,
        giftName: resolvedGiftName,
        iconUrl: resolvedIconUrl,
        animationUrl: resolvedAnimUrl,
        sender: senderUser,
        recipientName: data['recipientName'] as String? ?? 'Host',
        comboCount: (data['comboCount'] as num?)?.toInt() ?? 1,
        premiumComboEffectApplied: data['premiumComboEffectApplied'] == true,
        isLucky: data['isLucky'] == true || hydratedGift.isLucky,
        luckyMultiplier: (data['luckyMultiplier'] as num?)?.toInt() ?? 0,
        luckyCoinsWon: (data['luckyCoinsWon'] as num?)?.toInt() ?? 0,
        transactionId: data['transactionId'] as String?,
        idempotencyKey: data['idempotencyKey'] as String?,
        timestamp: ts,
      );
    }).handleError((err) {
      debugPrint('[GiftService] Error streaming gift events: $err');
      return null;
    });
  }

  static String generateClientUuid() {
    final rnd = Random.secure();
    final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  /// Sends a gift via server-authoritative Worker API `/v1/gifts/send`
  /// and returns the full verified server receipt.
  Future<GiftSendReceipt> sendGiftTransaction({
    required String roomId,
    required UserModel sender,
    required String recipientId,
    required String recipientName,
    required GiftModel gift,
    int quantity = 1,
    String? idempotencyKey,
    bool comboRequested = false,
    int comboCount = 1,
  }) async {
    final clientUuid =
        (idempotencyKey != null && idempotencyKey.trim().length >= 16)
            ? idempotencyKey.trim()
            : generateClientUuid();

    try {
      final data = await _roomApi.post(
        '/v1/gifts/send',
        <String, dynamic>{
          'roomId': roomId,
          'recipientId': recipientId,
          'recipientName': recipientName,
          'giftId': gift.id,
          'quantity': quantity,
          'idempotencyKey': clientUuid,
          'comboRequested': comboRequested,
          'comboCount': comboCount < 1 ? 1 : comboCount,
        },
      );

      final luckyMult = (data['luckyMultiplier'] as num?)?.toInt() ?? 0;
      final luckyRefund = (data['luckyRefund'] as num?)?.toInt() ?? 0;
      final LuckyResult? luckyResult = luckyMult > 0
          ? LuckyResult(
              multiplier: luckyMult,
              coinsWon: luckyRefund,
              gift: gift,
              timestamp: DateTime.now(),
            )
          : null;

      return GiftSendReceipt(
        transactionId: data['transactionId'] as String? ?? clientUuid,
        idempotencyKey: data['idempotencyKey'] as String? ?? clientUuid,
        giftId: data['giftId'] as String? ?? gift.id,
        giftName: data['giftName'] as String? ?? gift.name,
        totalCost: (data['totalCost'] as num?)?.toInt() ??
            (gift.coinCost * quantity),
        diamondValue: (data['diamondValue'] as num?)?.toInt() ??
            (data['totalDiamonds'] as num?)?.toInt() ??
            (gift.diamondValue * quantity),
        newCoins: (data['newCoins'] as num?)?.toInt() ?? 0,
        xpAwarded: (data['xpAwarded'] as num?)?.toInt() ??
            (data['totalCost'] as num?)?.toInt() ??
            0,
        premiumComboApplied: data['premiumComboApplied'] == true,
        replayed: data['replayed'] == true,
        luckyResult: luckyResult,
      );
    } catch (e) {
      throw classifyFailure(e);
    }
  }

  /// Backward-compatible wrapper preserved for callers expecting `LuckyResult?`.
  Future<LuckyResult?> sendGift({
    required String roomId,
    required UserModel sender,
    required String recipientId,
    required String recipientName,
    required GiftModel gift,
    int quantity = 1,
    String? idempotencyKey,
    bool comboRequested = false,
    int comboCount = 1,
  }) async {
    final receipt = await sendGiftTransaction(
      roomId: roomId,
      sender: sender,
      recipientId: recipientId,
      recipientName: recipientName,
      gift: gift,
      quantity: quantity,
      idempotencyKey: idempotencyKey,
      comboRequested: comboRequested,
      comboCount: comboCount,
    );
    return receipt.luckyResult;
  }

  /// Streams user's wallet transactions
  Stream<List<WalletTransaction>> streamTransactions(String userId, {int limit = 30}) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('transactions')
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map((d) => WalletTransaction.fromDoc(d)).toList())
        .handleError((err) {
      debugPrint('[GiftService] Error streaming transactions: $err');
      return <WalletTransaction>[];
    });
  }

  /// Google Play Billing Purchase Verification & Coin Recharge
  /// Requires official Google Play Developer API verification via the Worker API.
  /// Direct client-side coin balance mutations without verified payment are strictly forbidden.
  Future<Map<String, dynamic>> rechargeCoins({
    required String userId,
    required int coinsAmount,
    required double usdCost,
    String? productId,
    String? purchaseToken,
    String? paymentGateway,
    String? packageName,
  }) async {
    if (purchaseToken == null || purchaseToken.isEmpty) {
      debugPrint('[GiftService] Purchase token missing. Google Play verification blocked.');
      return {
        'success': false,
        'blocked': true,
        'message': 'Google Play Billing purchase token is missing. Unverified balance manipulation is blocked.',
      };
    }

    try {
      final data = await _roomApi.post(
        '/v1/billing/verify-payment',
        <String, dynamic>{
          'packageName': packageName ?? 'com.voxlive.app',
          'productId': productId ?? 'vox_coins_starter_50k',
          'purchaseToken': purchaseToken,
          'paymentGateway': paymentGateway ?? 'google_play',
        },
      );

      return {
        'success': true,
        'blocked': false,
        'coinsCredited': data['coinsCredited'] ?? coinsAmount,
        'data': data,
      };
    } on RoomBackendException catch (fe) {
      debugPrint('[GiftService] Server payment verification error: ${fe.code} - ${fe.message}');
      return {
        'success': false,
        'blocked': fe.code == 'FAILED_PRECONDITION' ||
            fe.code == 'BILLING_NOT_CONFIGURED' ||
            fe.code == 'PAYMENT_VERIFICATION_FAILED' ||
            fe.code == 'PERMISSION_DENIED',
        'code': fe.code,
        'message': fe.message.isNotEmpty
            ? fe.message
            : 'Purchase verification rejected by server.',
      };
    } catch (e) {
      debugPrint('[GiftService] Payment verification failed: $e');
      return {
        'success': false,
        'blocked': false,
        'message': 'Failed to verify Google Play purchase: $e',
      };
    }
  }

  /// Fetches an authorized, opaque purchase account identifier from the backend
  /// (derived via server-only secret) to bind Google Play purchases securely.
  Future<String?> getBillingAccountIdentifier() async {
    try {
      final data = await _roomApi.post(
        '/v1/billing/account-identifier',
        const <String, dynamic>{},
      );
      return data['opaqueAccountId'] as String?;
    } catch (e) {
      debugPrint('[GiftService] Error fetching billing account identifier: $e');
      return null;
    }
  }
}
