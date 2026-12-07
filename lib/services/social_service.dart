import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/user_model.dart';

/// Social & Profile Service
/// Manages user relationships, social graphs, online presence,
/// and bidirectional synchronization between private /users/{uid}
/// and sanitized /publicProfiles/{uid}.
class SocialService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Follows a target user using an atomic batch
  Future<void> followUser({
    required String currentUserId,
    required String targetUserId,
  }) async {
    if (currentUserId == targetUserId) {
      throw Exception('You cannot follow yourself.');
    }

    final batch = _firestore.batch();

    // 1. Add target to current user's following subcollection
    final followingRef = _firestore
        .collection('users')
        .doc(currentUserId)
        .collection('following')
        .doc(targetUserId);
    batch.set(followingRef, {
      'targetUid': targetUserId,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // 2. Add current user to target's followers subcollection
    final followersRef = _firestore
        .collection('users')
        .doc(targetUserId)
        .collection('followers')
        .doc(currentUserId);
    batch.set(followersRef, {
      'followerUid': currentUserId,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // 3. Atomically update counters
    final currentUserRef = _firestore.collection('users').doc(currentUserId);
    batch.update(currentUserRef, {
      'followingCount': FieldValue.increment(1),
    });

    final targetUserRef = _firestore.collection('users').doc(targetUserId);
    batch.update(targetUserRef, {
      'followersCount': FieldValue.increment(1),
    });

    await batch.commit();
  }

  /// Unfollows a target user using an atomic batch
  Future<void> unfollowUser({
    required String currentUserId,
    required String targetUserId,
  }) async {
    final batch = _firestore.batch();

    final followingRef = _firestore
        .collection('users')
        .doc(currentUserId)
        .collection('following')
        .doc(targetUserId);
    batch.delete(followingRef);

    final followersRef = _firestore
        .collection('users')
        .doc(targetUserId)
        .collection('followers')
        .doc(currentUserId);
    batch.delete(followersRef);

    final currentUserRef = _firestore.collection('users').doc(currentUserId);
    batch.update(currentUserRef, {
      'followingCount': FieldValue.increment(-1),
    });

    final targetUserRef = _firestore.collection('users').doc(targetUserId);
    batch.update(targetUserRef, {
      'followersCount': FieldValue.increment(-1),
    });

    await batch.commit();
  }

  /// Streams whether the current user is following the target user
  Stream<bool> isFollowingStream({
    required String currentUserId,
    required String targetUserId,
  }) {
    if (currentUserId.isEmpty || targetUserId.isEmpty) {
      return Stream.value(false);
    }
    return _firestore
        .collection('users')
        .doc(currentUserId)
        .collection('following')
        .doc(targetUserId)
        .snapshots()
        .map((snapshot) => snapshot.exists)
        .handleError((_) => false);
  }

  /// Streams set of followed user IDs for filtering rooms
  Stream<Set<String>> streamFollowingUserIds(String currentUserId) {
    if (currentUserId.isEmpty) {
      return Stream.value({});
    }
    return _firestore
        .collection('users')
        .doc(currentUserId)
        .collection('following')
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toSet())
        .handleError((err) {
      debugPrint('[SocialService] Error streaming following set: $err');
      return <String>{};
    });
  }

  /// Updates profile metadata in private /users/{uid} and synchronizes
  /// public fields to /publicProfiles/{uid}
  Future<void> updateUserProfile({
    required String userId,
    required Map<String, dynamic> fields,
  }) async {
    final sanitizedPrivate = Map<String, dynamic>.from(fields);
    // Disallow tampering with critical balance and authority fields
    sanitizedPrivate.remove('coins');
    sanitizedPrivate.remove('diamonds');
    sanitizedPrivate.remove('isOwner');
    sanitizedPrivate.remove('role');
    sanitizedPrivate.remove('id');
    sanitizedPrivate.remove('numericId');

    sanitizedPrivate['updatedAt'] = FieldValue.serverTimestamp();

    final batch = _firestore.batch();

    // 1. Update private user doc
    final userRef = _firestore.collection('users').doc(userId);
    batch.update(userRef, sanitizedPrivate);

    // 2. Synchronize approved public fields to public profile
    final publicRef = _firestore.collection('publicProfiles').doc(userId);
    final publicFields = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (fields.containsKey('name')) publicFields['name'] = fields['name'];
    if (fields.containsKey('avatar')) publicFields['avatar'] = fields['avatar'];
    if (fields.containsKey('bio')) publicFields['bio'] = fields['bio'];
    if (fields.containsKey('avatarFrame')) publicFields['avatarFrame'] = fields['avatarFrame'];
    if (fields.containsKey('gender')) publicFields['gender'] = fields['gender'];

    batch.set(publicRef, publicFields, SetOptions(merge: true));

    await batch.commit();
  }

  /// Updates real-time online presence status
  Future<void> updateUserPresence(String userId, bool isOnline) async {
    if (userId.isEmpty) return;
    try {
      await _firestore.collection('users').doc(userId).collection('status').doc('presence').set({
        'isOnline': isOnline,
        'lastSeen': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[SocialService] Error updating online presence: $e');
    }
  }

  /// Streams a user's sanitized public profile
  Stream<DocumentSnapshot?> streamPublicProfile(String userId) {
    if (userId.isEmpty) return Stream.value(null);
    return _firestore.collection('publicProfiles').doc(userId).snapshots();
  }
}
