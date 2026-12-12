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

  // Creation, consent, and intimacy progression are intentionally not client-writable.
  // The current UI only reads couple badges; a server-backed invite/accept flow is required
  // before any client-facing mutation API is exposed.

}
