import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/notification_model.dart';

/// Notification Service
/// Handles in-app alerts, social triggers, and unread badges
class NotificationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Streams user notifications ordered by creation time
  Stream<List<NotificationModel>> streamNotifications(String userId, {int limit = 40}) {
    if (userId.isEmpty) {
      return Stream.value([]);
    }
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map((d) => NotificationModel.fromDoc(d)).toList())
        .handleError((err) {
      debugPrint('[NotificationService] Error streaming notifications: $err');
      return <NotificationModel>[];
    });
  }

  /// Streams unread notification count
  Stream<int> streamUnreadCount(String userId) {
    if (userId.isEmpty) {
      return Stream.value(0);
    }
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snap) => snap.docs.length)
        .handleError((_) => 0);
  }

  /// Marks a single notification as read
  Future<void> markAsRead(String userId, String notificationId) async {
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .doc(notificationId)
        .update({'isRead': true});
  }

  /// Marks all notifications as read using a batch
  Future<void> markAllAsRead(String userId) async {
    final unread = await _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .where('isRead', isEqualTo: false)
        .get();

    final batch = _firestore.batch();
    for (final doc in unread.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }

  /// Sends a notification to a target user
  Future<void> sendNotification({
    required String recipientUserId,
    required String title,
    required String body,
    required String type,
    String? senderId,
    String? senderName,
    String? senderAvatar,
    Map<String, dynamic>? data,
  }) async {
    await _firestore
        .collection('users')
        .doc(recipientUserId)
        .collection('notifications')
        .add({
      'title': title,
      'body': body,
      'type': type,
      'senderId': senderId,
      'senderName': senderName,
      'senderAvatar': senderAvatar,
      if (data != null && data.isNotEmpty) 'data': Map<String, dynamic>.from(data),
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
