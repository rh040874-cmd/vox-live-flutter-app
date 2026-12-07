import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationModel {
  final String id;
  final String title;
  final String body;
  final String type; // 'gift', 'follow', 'system', 'room_invite', 'chat_dm'
  final String? senderId;
  final String? senderName;
  final String? senderAvatar;
  final Map<String, dynamic>? data;
  final bool isRead;
  final DateTime createdAt;

  NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    this.senderId,
    this.senderName,
    this.senderAvatar,
    this.data,
    this.isRead = false,
    required this.createdAt,
  });

  factory NotificationModel.fromDoc(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>? ?? {};
    final ts = (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    final rawExtra = map['data'];
    return NotificationModel(
      id: doc.id,
      title: map['title'] as String? ?? 'Notification',
      body: map['body'] as String? ?? '',
      type: map['type'] as String? ?? 'system',
      senderId: map['senderId'] as String?,
      senderName: map['senderName'] as String?,
      senderAvatar: map['senderAvatar'] as String?,
      data: rawExtra is Map ? Map<String, dynamic>.from(rawExtra) : null,
      isRead: map['isRead'] == true,
      createdAt: ts,
    );
  }
}
