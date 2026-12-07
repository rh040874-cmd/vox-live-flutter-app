import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/couple_model.dart';

/// Service managing active Couple / CP relationships, intimacy point progression,
/// and real-time badge level streams.
class CoupleService {
  final FirebaseFirestore _firestore;

  CoupleService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Streams a specific couple document by [coupleId].
  Stream<CoupleModel?> streamCoupleById(String coupleId) {
    if (coupleId.trim().isEmpty) return Stream<CoupleModel?>.value(null);
    return _firestore
        .collection('couples')
        .doc(coupleId)
        .snapshots()
        .map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      final couple = CoupleModel.fromDocument(doc);
      return couple.isActive ? couple : null;
    }).handleError((Object error) {
      debugPrint('[CoupleService] streamCoupleById error: $error');
      return null;
    });
  }

  /// Streams the active [CoupleModel] for [userId], checking both `user1Id` and `user2Id`.
  Stream<CoupleModel?> streamActiveCoupleForUser(String userId) {
    final cleanUid = userId.trim();
    if (cleanUid.isEmpty) {
      return Stream<CoupleModel?>.value(null);
    }

    final controller = StreamController<CoupleModel?>.broadcast();
    CoupleModel? matchAsUser1;
    CoupleModel? matchAsUser2;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sub1;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sub2;

    void emitLatest() {
      if (!controller.isClosed) {
        controller.add(matchAsUser1 ?? matchAsUser2);
      }
    }

    controller.onListen = () {
      sub1 = _firestore
          .collection('couples')
          .where('user1Id', isEqualTo: cleanUid)
          .where('status', isEqualTo: 'active')
          .limit(1)
          .snapshots()
          .listen((snap) {
        matchAsUser1 = snap.docs.isNotEmpty
            ? CoupleModel.fromDocument(snap.docs.first)
            : null;
        emitLatest();
      }, onError: (Object error) {
        debugPrint('[CoupleService] user1Id stream error for $cleanUid: $error');
        matchAsUser1 = null;
        emitLatest();
      });

      sub2 = _firestore
          .collection('couples')
          .where('user2Id', isEqualTo: cleanUid)
          .where('status', isEqualTo: 'active')
          .limit(1)
          .snapshots()
          .listen((snap) {
        matchAsUser2 = snap.docs.isNotEmpty
            ? CoupleModel.fromDocument(snap.docs.first)
            : null;
        emitLatest();
      }, onError: (Object error) {
        debugPrint('[CoupleService] user2Id stream error for $cleanUid: $error');
        matchAsUser2 = null;
        emitLatest();
      });
    };

    controller.onCancel = () async {
      await sub1?.cancel();
      await sub2?.cancel();
    };

    return controller.stream;
  }

  /// Creates or ensures an active couple document using canonical sorted IDs.
  Future<CoupleModel> createOrEnsureCouple({
    required String user1Id,
    required String user2Id,
  }) async {
    final u1 = user1Id.trim();
    final u2 = user2Id.trim();
    if (u1.isEmpty || u2.isEmpty || u1 == u2) {
      throw ArgumentError('Couple requires two distinct non-empty user IDs.');
    }

    final sorted1 = u1.compareTo(u2) <= 0 ? u1 : u2;
    final sorted2 = u1.compareTo(u2) <= 0 ? u2 : u1;
    final coupleId = CoupleModel.canonicalCoupleId(sorted1, sorted2);
    final coupleRef = _firestore.collection('couples').doc(coupleId);

    return _firestore.runTransaction<CoupleModel>((transaction) async {
      final snap = await transaction.get(coupleRef);
      if (snap.exists && snap.data() != null) {
        return CoupleModel.fromDocument(snap);
      }
      final payload = <String, dynamic>{
        'coupleId': coupleId,
        'user1Id': sorted1,
        'user2Id': sorted2,
        'intimacyPoints': 0,
        'badgeLevel': 1,
        'status': 'active',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      transaction.set(coupleRef, payload);
      return CoupleModel(
        coupleId: coupleId,
        user1Id: sorted1,
        user2Id: sorted2,
        intimacyPoints: 0,
        badgeLevel: 1,
        createdAt: DateTime.now(),
        status: 'active',
        updatedAt: DateTime.now(),
      );
    });
  }

  /// Atomically increments `intimacyPoints` and recalculates `badgeLevel`
  /// when couple members exchange a gift inside a room.
  /// Returns the updated [CoupleModel] if the two users form an active couple,
  /// or `null` if they are not currently paired.
  Future<CoupleModel?> incrementIntimacyOnGift({
    required String senderId,
    required String receiverId,
    required int giftCoinPrice,
    String? roomId,
  }) {
    if (giftCoinPrice <= 0) return Future<CoupleModel?>.value(null);
    return incrementIntimacy(
      userAId: senderId,
      userBId: receiverId,
      pointsDelta: giftCoinPrice,
      roomId: roomId,
    );
  }

  /// Atomically increments `intimacyPoints` and recalculates `badgeLevel`
  /// when couple members interact (e.g., mic interaction, chat, gift) inside a room.
  Future<CoupleModel?> incrementIntimacy({
    required String userAId,
    required String userBId,
    int pointsDelta = 10,
    String? roomId,
  }) async {
    final a = userAId.trim();
    final b = userBId.trim();
    if (a.isEmpty || b.isEmpty || a == b || pointsDelta <= 0) {
      return null;
    }

    final canonicalId = CoupleModel.canonicalCoupleId(a, b);
    DocumentReference<Map<String, dynamic>>? coupleRef =
        _firestore.collection('couples').doc(canonicalId);

    final directSnap = await coupleRef.get();
    if (!directSnap.exists) {
      // Fallback lookup if couple was stored with a non-canonical document ID
      final q1 = await _firestore
          .collection('couples')
          .where('user1Id', isEqualTo: a)
          .where('user2Id', isEqualTo: b)
          .where('status', isEqualTo: 'active')
          .limit(1)
          .get();
      if (q1.docs.isNotEmpty) {
        coupleRef = q1.docs.first.reference;
      } else {
        final q2 = await _firestore
            .collection('couples')
            .where('user1Id', isEqualTo: b)
            .where('user2Id', isEqualTo: a)
            .where('status', isEqualTo: 'active')
            .limit(1)
            .get();
        if (q2.docs.isNotEmpty) {
          coupleRef = q2.docs.first.reference;
        } else {
          return null;
        }
      }
    }

    // Capture the resolved reference in a non-nullable local before the
    // transaction callback. The mutable nullable variable above cannot be
    // promoted safely inside an async closure.
    final resolvedCoupleRef = coupleRef;
    if (resolvedCoupleRef == null) return null;

    return _firestore.runTransaction<CoupleModel?>((transaction) async {
      final snap = await transaction.get(resolvedCoupleRef);
      if (!snap.exists || snap.data() == null) return null;

      final current = CoupleModel.fromDocument(snap);
      if (!current.isActive) return null;

      final nextPoints = current.intimacyPoints + pointsDelta;
      final nextLevel = CoupleModel.calculateBadgeLevel(nextPoints);

      transaction.update(resolvedCoupleRef, <String, dynamic>{
        'intimacyPoints': nextPoints,
        'badgeLevel': nextLevel,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return current.copyWith(
        intimacyPoints: nextPoints,
        badgeLevel: nextLevel,
        updatedAt: DateTime.now(),
      );
    });
  }
}
