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
    }).handleError((err) {
      debugPrint('[ChatService] Error streaming messages: $err');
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
    final cleanText = text.trim();
    if (cleanText.isEmpty && type == 'text') {
      throw Exception('Message cannot be empty.');
    }
    if (cleanText.length > 250) {
      throw Exception('Message exceeds 250 characters limit.');
    }

    // Client-side anti-spam check for regular messages
    if (type == 'text' && _lastMessageSentAt != null) {
      final elapsed = DateTime.now().difference(_lastMessageSentAt!);
      if (elapsed < _antiSpamCooldown) {
        throw Exception('Please wait a moment before sending another message.');
      }
    }

    _lastMessageSentAt = DateTime.now();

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

    await _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('chat_messages')
        .add(messageData);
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
