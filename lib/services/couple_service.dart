import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/couple_model.dart';
import 'room_backend_api.dart';

/// Couple / CP real-time reads plus consent-based actions backed by the Worker.
/// The client never creates or mutates trusted /couples documents directly.
class CoupleService {
  final FirebaseFirestore _firestore;
  final RoomBackendApi _api;

  CoupleService({
    FirebaseFirestore? firestore,
    RoomBackendApi? api,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _api = api ?? RoomBackendApi();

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

  /// Streams the active CoupleModel for userId, checking both participant fields.
  Stream<CoupleModel?> streamActiveCoupleForUser(String userId) {
    final cleanUid = userId.trim();
    if (cleanUid.isEmpty) return Stream<CoupleModel?>.value(null);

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

  Future<Map<String, dynamic>> getMyStatus() {
    return _api.post('/v1/couple/status', const <String, dynamic>{});
  }

  /// Sends a consent invitation. The other user must explicitly accept it.
  Future<Map<String, dynamic>> invitePartner(String targetUserId) {
    return _api.post('/v1/couple/invite', <String, dynamic>{
      'targetUserId': targetUserId.trim(),
    });
  }

  /// The invited person can accept or decline; the sender can cancel.
  Future<Map<String, dynamic>> respondToInvitation({
    required String inviteId,
    required bool accept,
  }) {
    return _api.post('/v1/couple/respond', <String, dynamic>{
      'inviteId': inviteId.trim(),
      'accept': accept,
    });
  }

  /// Either partner can end the relationship; the Worker updates both profiles.
  Future<Map<String, dynamic>> endRelationship(String coupleId) {
    return _api.post('/v1/couple/end', <String, dynamic>{
      if (coupleId.trim().isNotEmpty) 'coupleId': coupleId.trim(),
    });
  }

  @visibleForTesting
  RoomBackendApi get debugApi => _api;
}
