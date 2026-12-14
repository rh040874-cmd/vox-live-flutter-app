import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

enum RtcConnectionStatus {
  idle,
  signaling,
  connecting,
  connected,
  reconnecting,
  disconnected,
  failed,
}

/// WebRTC Signaling data models for Firestore-backed audio mesh / peer signaling
class SignalingMessage {
  final String id;
  final String roomId;
  final String senderId;
  final String targetId;
  final String type; // 'offer', 'answer', 'candidate', 'bye'
  final Map<String, dynamic> payload;
  final DateTime timestamp;

  const SignalingMessage({
    required this.id,
    required this.roomId,
    required this.senderId,
    required this.targetId,
    required this.type,
    required this.payload,
    required this.timestamp,
  });

  factory SignalingMessage.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    DateTime time = DateTime.now();
    if (data['timestamp'] is Timestamp) {
      time = (data['timestamp'] as Timestamp).toDate();
    }
    return SignalingMessage(
      id: doc.id,
      roomId: data['roomId'] as String? ?? '',
      senderId: data['senderId'] as String? ?? '',
      targetId: data['targetId'] as String? ?? '',
      type: data['type'] as String? ?? '',
      payload: (data['payload'] as Map<String, dynamic>?) ?? {},
      timestamp: time,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'roomId': roomId,
      'senderId': senderId,
      'targetId': targetId,
      'type': type,
      'payload': payload,
      'timestamp': FieldValue.serverTimestamp(),
    };
  }
}

/// Production WebRTC Signaling Service utilizing Firestore real-time subcollections
/// for SDP offer/answer negotiations and ICE candidate exchanges between speakers
class WebrtcSignalingService {
  final FirebaseFirestore _firestore;

  WebrtcSignalingService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Publishes an SDP Offer to a target peer or broadcast for the room
  Future<void> sendOffer({
    required String roomId,
    required String senderId,
    required String targetId,
    required Map<String, dynamic> sdpOffer,
  }) async {
    try {
      await _firestore
          .collection('rooms')
          .doc(roomId)
          .collection('signaling')
          .add({
        'roomId': roomId,
        'senderId': senderId,
        'targetId': targetId,
        'type': 'offer',
        'payload': sdpOffer,
        'timestamp': FieldValue.serverTimestamp(),
      });
      debugPrint('[WebrtcSignaling] Offer dispatched from $senderId to $targetId in $roomId');
    } catch (e) {
      debugPrint('[WebrtcSignaling] Failed to send offer: $e');
    }
  }

  /// Publishes an SDP Answer responding to an offer
  Future<void> sendAnswer({
    required String roomId,
    required String senderId,
    required String targetId,
    required Map<String, dynamic> sdpAnswer,
  }) async {
    try {
      await _firestore
          .collection('rooms')
          .doc(roomId)
          .collection('signaling')
          .add({
        'roomId': roomId,
        'senderId': senderId,
        'targetId': targetId,
        'type': 'answer',
        'payload': sdpAnswer,
        'timestamp': FieldValue.serverTimestamp(),
      });
      debugPrint('[WebrtcSignaling] Answer dispatched from $senderId to $targetId in $roomId');
    } catch (e) {
      debugPrint('[WebrtcSignaling] Failed to send answer: $e');
    }
  }

  /// Sends an ICE Candidate to a remote peer
  Future<void> sendIceCandidate({
    required String roomId,
    required String senderId,
    required String targetId,
    required Map<String, dynamic> candidate,
  }) async {
    try {
      await _firestore
          .collection('rooms')
          .doc(roomId)
          .collection('signaling')
          .add({
        'roomId': roomId,
        'senderId': senderId,
        'targetId': targetId,
        'type': 'candidate',
        'payload': candidate,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[WebrtcSignaling] Failed to send candidate: $e');
    }
  }

  /// Listens for incoming signaling messages destined for [currentUserId]
  Stream<List<SignalingMessage>> streamIncomingSignals({
    required String roomId,
    required String currentUserId,
  }) {
    if (roomId.isEmpty || currentUserId.isEmpty) return Stream.value([]);

    return _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('signaling')
        .where('targetId', whereIn: [currentUserId, 'all'])
        .orderBy('timestamp', descending: false)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => SignalingMessage.fromFirestore(doc))
              .where((msg) => msg.senderId != currentUserId)
              .toList();
        })
        .handleError((e) {
          debugPrint('[WebrtcSignaling] Signaling stream error: $e');
          return <SignalingMessage>[];
        });
  }

  /// Cleans up obsolete signaling documents when leaving the room
  Future<void> cleanupSignalingForUser({
    required String roomId,
    required String userId,
  }) async {
    try {
      final snap = await _firestore
          .collection('rooms')
          .doc(roomId)
          .collection('signaling')
          .where('senderId', isEqualTo: userId)
          .limit(50)
          .get();

      final batch = _firestore.batch();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      debugPrint('[WebrtcSignaling] Cleaned up signaling session for $userId in $roomId');
    } catch (e) {
      debugPrint('[WebrtcSignaling] Cleanup error: $e');
    }
  }
}
