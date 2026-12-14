import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/user_model.dart';
import '../models/room_model.dart';

/// Real-Time Chat Service for Live Audio Lounges
/// Backed by Firestore subcollection `/rooms/{roomId}/chat_messages`
class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Anti-spam cooldown tracker
  DateTime? _lastMessageSentAt;
  bool _isSendingTextMessage = false;
  static const Duration _antiSpamCooldown = Duration(milliseconds: 700);

  /// Streams real-time room chat messages ordered by creation time
  Stream<List<ChatMessage>> streamRoomMessages(String roomId, {int limit = 50}) {
    return _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('chat_messages')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
      final messages = snapshot.docs.map((doc) {
        final data = doc.data();
        final ts = (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
        return ChatMessage(
          id: doc.id,
          senderId: data['senderId'] as String?,
          senderName: data['senderName'] as String? ?? 'User',
          senderAvatar: data['senderAvatar'] as String?,
          senderBubbleId: data['senderBubbleId'] as String?,
          text: data['text'] as String? ?? '',
          isGiftAlert: data['type'] == 'gift',
          isGift: data['type'] == 'gift',
          isSystem: data['type'] == 'system' || data['type'] == 'join' || data['type'] == 'leave',
          giftName: data['giftName'] as String?,
          giftIcon: data['giftIcon'] as String?,
          giftMultiplier: (data['giftMultiplier'] as num?)?.toInt(),
          userLevel: (data['senderLevel'] as num?)?.toInt() ?? 1,
          timestamp: ts,
        );
      }).toList();

      // Return oldest to newest for chronological chat stream display
      return messages.reversed.toList();
    }).handleError((Object error, StackTrace stackTrace) {
      // AppState owns this subscription and handles send errors separately.
      // Keep a read-rule/network failure from becoming an uncaught zone error.
      debugPrint('[ChatService] Error streaming messages: $error');
      return <ChatMessage>[];
    });
  }

  /// Sends a validated chat message to the room
  Future<void> sendMessage({
    required String roomId,
    required UserModel sender,
    required String text,
    String type = 'text',
    String? giftName,
    String? giftIcon,
    int? giftMultiplier,
  }) async {
    final cleanRoomId = roomId.trim();
    final cleanText = text.trim();
    if (cleanRoomId.isEmpty || sender.id.trim().isEmpty) {
      throw ArgumentError('A live room and signed-in sender are required.');
    }
    if (cleanText.isEmpty && type == 'text') {
      throw Exception('Message cannot be empty.');
    }
    if (cleanText.length > 350) {
      throw Exception('Room messages are limited to 350 characters.');
    }
    if (type == 'text' && _isSendingTextMessage) {
      throw Exception('A message is already being sent. Please wait.');
    }

    // Match the 700ms local rate guard to Firestore's room-chat send boundary.
    if (type == 'text' && _lastMessageSentAt != null) {
      final elapsed = DateTime.now().difference(_lastMessageSentAt!);
      if (elapsed < _antiSpamCooldown) {
        throw Exception('Please wait a moment before sending another message.');
      }
    }

    if (type == 'text') _isSendingTextMessage = true;

    final messageData = <String, dynamic>{
      'senderId': sender.id,
      'senderName': sender.name,
      'senderAvatar': sender.avatar,
      'senderLevel': sender.level,
      'senderFrame': sender.avatarFrame,
      'text': cleanText,
      'type': type,
      'createdAt': FieldValue.serverTimestamp(),
    };

    if (giftName != null) messageData['giftName'] = giftName;
    if (giftIcon != null) messageData['giftIcon'] = giftIcon;
    if (giftMultiplier != null) messageData['giftMultiplier'] = giftMultiplier;

    try {
      await _firestore
          .collection('rooms')
          .doc(cleanRoomId)
          .collection('chat_messages')
          .add(messageData);
      if (type == 'text') {
        _lastMessageSentAt = DateTime.now();
      }
    } finally {
      if (type == 'text') {
        _isSendingTextMessage = false;
      }
    }
  }

  /// Broadcasts a system announcement or join event to the room chat
  Future<void> sendSystemAnnouncement({
    required String roomId,
    required String announcement,
    String type = 'system',
  }) async {
    await _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('chat_messages')
        .add({
      'senderId': 'system',
      'senderName': 'VOX LIVE',
      'senderAvatar': null,
      'senderLevel': 99,
      'text': announcement,
      'type': type,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
