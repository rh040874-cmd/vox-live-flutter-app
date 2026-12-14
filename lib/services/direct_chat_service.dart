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

/// A real Firebase user that can be selected to start a direct conversation.
class DirectMessageContact {
  final String userId;
  final String name;
  final String avatar;

  const DirectMessageContact({
    required this.userId,
    required this.name,
    required this.avatar,
  });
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
        .snapshots()
        .map((snap) {
      final conversations = snap.docs
          .map((document) => DirectChatConversation.fromFirestore(document))
          .toList();
      conversations.sort(
        (a, b) => b.lastMessageTimestamp.compareTo(a.lastMessageTimestamp),
      );
      return conversations;
    }).handleError((Object error, StackTrace stackTrace) {
      debugPrint('[DirectChatService] streamUserConversations error: $error');
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  /// Ensures the two real participants have a conversation document before the
  /// message stream subscribes. Without this, opening a brand-new chat would
  /// read a child collection whose parent does not exist yet and fail rules checks.
  Future<void> ensureConversation({
    required String senderId,
    required String senderName,
    required String senderAvatar,
    required String recipientId,
    String? recipientName,
  }) async {
    final cleanSenderId = senderId.trim();
    final cleanRecipientId = recipientId.trim();
    final cleanSenderName = senderName.trim();
    if (cleanSenderId.isEmpty ||
        cleanRecipientId.isEmpty ||
        cleanSenderName.isEmpty ||
        cleanSenderId == cleanRecipientId) {
      throw ArgumentError('A valid sender and recipient are required.');
    }

    final chatId = getChatId(cleanSenderId, cleanRecipientId);
    final chatRef = _firestore.collection('direct_chats').doc(chatId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(chatRef);
      if (snapshot.exists) {
        final data = snapshot.data() ?? <String, dynamic>{};
        final participants = (data['participants'] as List<dynamic>? ?? [])
            .map((value) => value.toString())
            .toSet();
        if (!participants.contains(cleanSenderId) ||
            !participants.contains(cleanRecipientId) ||
            participants.length != 2) {
          throw StateError('This conversation does not belong to these two users.');
        }
        return;
      }

      transaction.set(chatRef, <String, dynamic>{
        'chatId': chatId,
        'participants': <String>[cleanSenderId, cleanRecipientId],
        'lastMessage': '',
        'lastMessageSenderId': '',
        'lastMessageTimestamp': FieldValue.serverTimestamp(),
        'participantDetails': <String, dynamic>{
          cleanSenderId: <String, dynamic>{
            'name': cleanSenderName,
            'avatar': senderAvatar,
          },
          cleanRecipientId: <String, dynamic>{
            if (recipientName != null && recipientName.trim().isNotEmpty)
              'name': recipientName.trim(),
          },
        },
      });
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
        .handleError((Object error, StackTrace stackTrace) {
      debugPrint('[DirectChatService] streamMessages error: $error');
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  /// Loads real users followed by [currentUserId] from their sanitized public profiles.
  /// Demo IDs and guessed contact records are never used as message recipients.
  Future<List<DirectMessageContact>> loadFollowingContacts(String currentUserId) async {
    final cleanUid = currentUserId.trim();
    if (cleanUid.isEmpty) return const <DirectMessageContact>[];

    final followingSnapshot = await _firestore
        .collection('users')
        .doc(cleanUid)
        .collection('following')
        .get();

    final contacts = await Future.wait(
      followingSnapshot.docs.map((followingDoc) async {
        final contactUid = followingDoc.id.trim();
        if (contactUid.isEmpty || contactUid == cleanUid) return null;

        final profileSnapshot = await _firestore
            .collection('publicProfiles')
            .doc(contactUid)
            .get();
        final data = profileSnapshot.data();
        if (!profileSnapshot.exists || data == null) return null;

        final name = (data['name'] as String? ?? '').trim();
        final avatar = (data['avatar'] as String? ?? '').trim();
        if (name.isEmpty) return null;

        return DirectMessageContact(
          userId: contactUid,
          name: name,
          avatar: avatar,
        );
      }),
    );

    final result = contacts.whereType<DirectMessageContact>().toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return result;
  }

  /// Sends a direct message and updates the conversation atomically.
  /// First-message parent creation and message creation are committed in one batch;
  /// matching Firestore rules must evaluate the parent with getAfter().
  Future<bool> sendMessage({
    required String senderId,
    required String senderName,
    required String senderAvatar,
    required String recipientId,
    required String text,
    String? recipientName,
  }) async {
    final cleanSenderId = senderId.trim();
    final cleanRecipientId = recipientId.trim();
    final cleanSenderName = senderName.trim();
    final cleanText = text.trim();

    if (cleanSenderId.isEmpty || cleanRecipientId.isEmpty || cleanSenderName.isEmpty) {
      throw ArgumentError('A signed-in sender and a real recipient are required.');
    }
    if (cleanSenderId == cleanRecipientId) {
      throw ArgumentError('You cannot send a direct message to yourself.');
    }
    if (cleanText.isEmpty) return false;
    if (cleanText.length > 1000) {
      throw ArgumentError('Direct messages are limited to 1,000 characters.');
    }

    final chatId = getChatId(cleanSenderId, cleanRecipientId);
    final chatDocRef = _firestore.collection('direct_chats').doc(chatId);
    final msgDocRef = chatDocRef.collection('messages').doc();

    final message = DirectChatMessage(
      id: msgDocRef.id,
      chatId: chatId,
      senderId: cleanSenderId,
      senderName: cleanSenderName,
      senderAvatar: senderAvatar,
      recipientId: cleanRecipientId,
      text: cleanText,
      timestamp: DateTime.now(),
    );

    try {
      final batch = _firestore.batch();

      batch.set(msgDocRef, message.toMap());
      batch.set(
        chatDocRef,
        <String, dynamic>{
          'chatId': chatId,
          'participants': <String>[cleanSenderId, cleanRecipientId],
          'lastMessage': cleanText,
          'lastMessageSenderId': cleanSenderId,
          'lastMessageTimestamp': FieldValue.serverTimestamp(),
          'participantDetails': <String, dynamic>{
            cleanSenderId: <String, dynamic>{
              'name': cleanSenderName,
              'avatar': senderAvatar,
            },
            cleanRecipientId: <String, dynamic>{
              if (recipientName != null && recipientName.trim().isNotEmpty)
                'name': recipientName.trim(),
            },
          },
        },
        SetOptions(merge: true),
      );

      await batch.commit();

      // Notifications are best-effort. A notification failure must never undo a sent message.
      try {
        await _notificationService.sendNotification(
          recipientUserId: cleanRecipientId,
          title: 'New message from $cleanSenderName',
          body: cleanText.length > 50 ? '${cleanText.substring(0, 47)}...' : cleanText,
          type: 'chat_dm',
          senderId: cleanSenderId,
          senderName: cleanSenderName,
          senderAvatar: senderAvatar,
          data: <String, dynamic>{
            'chatId': chatId,
            'senderId': cleanSenderId,
            'senderName': cleanSenderName,
          },
        );
      } catch (notificationError) {
        debugPrint('[DirectChatService] Notification dispatch skipped: $notificationError');
      }

      return true;
    } catch (error, stackTrace) {
      debugPrint('[DirectChatService] Error sending direct message: $error');
      Error.throwWithStackTrace(
        Exception('Message could not be sent. Check your connection and chat permissions, then try again.'),
        stackTrace,
      );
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
