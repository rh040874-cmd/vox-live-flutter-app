import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'notification_service.dart';

/// Direct Chat Message representation in Firestore
class DirectChatMessage {
  final String id;
  final String chatId;
  final String senderId;
  final String senderName;
  final String senderAvatar;
  final String recipientId;
  final String text;
  final DateTime timestamp;
  final bool isRead;

  const DirectChatMessage({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.senderName,
    required this.senderAvatar,
    required this.recipientId,
    required this.text,
    required this.timestamp,
    this.isRead = false,
  });

  factory DirectChatMessage.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    DateTime parsedTime = DateTime.now();
    if (data['timestamp'] is Timestamp) {
      parsedTime = (data['timestamp'] as Timestamp).toDate();
    } else if (data['timestamp'] is String) {
      parsedTime = DateTime.tryParse(data['timestamp'] as String) ?? DateTime.now();
    }

    return DirectChatMessage(
      id: doc.id,
      chatId: data['chatId'] as String? ?? '',
      senderId: data['senderId'] as String? ?? '',
      senderName: data['senderName'] as String? ?? 'User',
      senderAvatar: data['senderAvatar'] as String? ?? '',
      recipientId: data['recipientId'] as String? ?? '',
      text: data['text'] as String? ?? '',
      timestamp: parsedTime,
      isRead: data['isRead'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'chatId': chatId,
      'senderId': senderId,
      'senderName': senderName,
      'senderAvatar': senderAvatar,
      'recipientId': recipientId,
      'text': text,
      'timestamp': FieldValue.serverTimestamp(),
      'isRead': isRead,
    };
  }
}

/// Representation of a 1-on-1 direct conversation
class DirectChatConversation {
  final String chatId;
  final List<String> participants;
  final String lastMessage;
  final String lastMessageSenderId;
  final DateTime lastMessageTimestamp;
  final Map<String, dynamic>? participantDetails;

  const DirectChatConversation({
    required this.chatId,
    required this.participants,
    required this.lastMessage,
    required this.lastMessageSenderId,
    required this.lastMessageTimestamp,
    this.participantDetails,
  });

  factory DirectChatConversation.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    DateTime parsedTime = DateTime.now();
    if (data['lastMessageTimestamp'] is Timestamp) {
      parsedTime = (data['lastMessageTimestamp'] as Timestamp).toDate();
    } else if (data['lastMessageTimestamp'] is String) {
      parsedTime = DateTime.tryParse(data['lastMessageTimestamp'] as String) ?? DateTime.now();
    }

    final rawList = data['participants'] as List<dynamic>? ?? [];
    final participants = rawList.map((e) => e.toString()).toList();

    return DirectChatConversation(
      chatId: doc.id,
      participants: participants,
      lastMessage: data['lastMessage'] as String? ?? '',
      lastMessageSenderId: data['lastMessageSenderId'] as String? ?? '',
      lastMessageTimestamp: parsedTime,
      participantDetails: data['participantDetails'] as Map<String, dynamic>?,
    );
  }
}

/// Production Direct Chat Service for 1-on-1 private messaging backed by Firestore
class DirectChatService {
  final FirebaseFirestore _firestore;
  final NotificationService _notificationService;

  DirectChatService({
    FirebaseFirestore? firestore,
    NotificationService? notificationService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _notificationService = notificationService ?? NotificationService();

  /// Deterministically creates or returns a unique chatId for two users
  static String getChatId(String userA, String userB) {
    final sorted = [userA, userB]..sort();
    return 'dm_${sorted[0]}_${sorted[1]}';
  }

  /// Streams active 1-on-1 conversations for a user
  Stream<List<DirectChatConversation>> streamUserConversations(String userId) {
    if (userId.isEmpty) return Stream.value([]);

    return _firestore
        .collection('direct_chats')
        .where('participants', arrayContains: userId)
        .orderBy('lastMessageTimestamp', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => DirectChatConversation.fromFirestore(d)).toList())
        .handleError((e) {
      debugPrint('[DirectChatService] streamUserConversations error: $e');
      return <DirectChatConversation>[];
    });
  }

  /// Streams messages inside a specific 1-on-1 chat
  Stream<List<DirectChatMessage>> streamMessages(String chatId) {
    if (chatId.isEmpty) return Stream.value([]);

    return _firestore
        .collection('direct_chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .limit(60)
        .snapshots()
        .map((snap) => snap.docs.map((d) => DirectChatMessage.fromFirestore(d)).toList())
        .handleError((e) {
      debugPrint('[DirectChatService] streamMessages error: $e');
      return <DirectChatMessage>[];
    });
  }

  /// Sends a direct message with atomic metadata updates and notification dispatch
  Future<bool> sendMessage({
    required String senderId,
    required String senderName,
    required String senderAvatar,
    required String recipientId,
    required String text,
    String? recipientName,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty || senderId.isEmpty || recipientId.isEmpty) return false;

    final chatId = getChatId(senderId, recipientId);
    final chatDocRef = _firestore.collection('direct_chats').doc(chatId);
    final msgDocRef = chatDocRef.collection('messages').doc();

    final message = DirectChatMessage(
      id: msgDocRef.id,
      chatId: chatId,
      senderId: senderId,
      senderName: senderName,
      senderAvatar: senderAvatar,
      recipientId: recipientId,
      text: cleanText,
      timestamp: DateTime.now(),
    );

    try {
      final batch = _firestore.batch();

      // Write message document
      batch.set(msgDocRef, message.toMap());

      // Update conversation metadata
      batch.set(
        chatDocRef,
        {
          'chatId': chatId,
          'participants': [senderId, recipientId],
          'lastMessage': cleanText,
          'lastMessageSenderId': senderId,
          'lastMessageTimestamp': FieldValue.serverTimestamp(),
          'participantDetails': {
            senderId: {
              'name': senderName,
              'avatar': senderAvatar,
            },
            if (recipientName != null)
              recipientId: {
                'name': recipientName,
              },
          },
        },
        SetOptions(merge: true),
      );

      await batch.commit();

      // Send in-app notification to recipient (non-fatal if blocked by rules)
      try {
        await _notificationService.sendNotification(
          recipientUserId: recipientId,
          title: 'New message from $senderName',
          body: cleanText.length > 50 ? '${cleanText.substring(0, 47)}...' : cleanText,
          type: 'chat_dm',
          senderId: senderId,
          senderName: senderName,
          senderAvatar: senderAvatar,
          data: {
            'chatId': chatId,
            'senderId': senderId,
            'senderName': senderName,
          },
        );
      } catch (notifErr) {
        debugPrint('[DirectChatService] Notification dispatch skipped: $notifErr');
      }

      return true;
    } catch (e) {
      debugPrint('[DirectChatService] Error sending message: $e');
      return false;
    }
  }

  /// Marks unread messages in a chat as read
  Future<void> markChatAsRead(String chatId, String currentUserId) async {
    try {
      final unreadSnap = await _firestore
          .collection('direct_chats')
          .doc(chatId)
          .collection('messages')
          .where('recipientId', isEqualTo: currentUserId)
          .where('isRead', isEqualTo: false)
          .limit(20)
          .get();

      if (unreadSnap.docs.isNotEmpty) {
        final batch = _firestore.batch();
        for (final doc in unreadSnap.docs) {
          batch.update(doc.reference, {'isRead': true});
        }
        await batch.commit();
      }
    } catch (e) {
      debugPrint('[DirectChatService] markChatAsRead error: $e');
    }
  }
}
