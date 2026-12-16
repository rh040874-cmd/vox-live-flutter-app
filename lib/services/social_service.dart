import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/user_model.dart';

enum SocialConnectionType { friends, followers, following }

/// Social & Profile Service
/// Manages idempotent user relationships and streams public connection lists.
class SocialService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _following(String uid) =>
      _firestore.collection('users').doc(uid).collection('following');

  CollectionReference<Map<String, dynamic>> _followers(String uid) =>
      _firestore.collection('users').doc(uid).collection('followers');

  /// Follows a target user without changing protected counters on users/{uid}.
  /// Counts are derived from relationship subcollections.
  Future<bool> followUser({
    required String currentUserId,
    required String targetUserId,
  }) async {
    if (currentUserId.isEmpty || targetUserId.isEmpty) {
      throw ArgumentError('Both user IDs are required.');
    }
    if (currentUserId == targetUserId) {
      throw StateError('You cannot follow yourself.');
    }

    final followingRef = _following(currentUserId).doc(targetUserId);
    final followerRef = _followers(targetUserId).doc(currentUserId);

    return _firestore.runTransaction<bool>((transaction) async {
      final followingSnapshot = await transaction.get(followingRef);
      final followerSnapshot = await transaction.get(followerRef);
      if (followingSnapshot.exists && followerSnapshot.exists) return false;

      final now = FieldValue.serverTimestamp();
      if (!followingSnapshot.exists) {
        transaction.set(followingRef, {
          'targetUid': targetUserId,
          'createdAt': now,
        });
      }
      if (!followerSnapshot.exists) {
        transaction.set(followerRef, {
          'followerUid': currentUserId,
          'createdAt': now,
        });
      }
      return true;
    });
  }

  /// Unfollows idempotently and removes both sides of the relationship.
  Future<bool> unfollowUser({
    required String currentUserId,
    required String targetUserId,
  }) async {
    if (currentUserId.isEmpty || targetUserId.isEmpty) {
      throw ArgumentError('Both user IDs are required.');
    }
    if (currentUserId == targetUserId) return false;

    final followingRef = _following(currentUserId).doc(targetUserId);
    final followerRef = _followers(targetUserId).doc(currentUserId);

    return _firestore.runTransaction<bool>((transaction) async {
      final followingSnapshot = await transaction.get(followingRef);
      final followerSnapshot = await transaction.get(followerRef);
      if (!followingSnapshot.exists && !followerSnapshot.exists) return false;
      if (followingSnapshot.exists) transaction.delete(followingRef);
      if (followerSnapshot.exists) transaction.delete(followerRef);
      return true;
    });
  }

  /// Streams whether the current user is following the target user.
  Stream<bool> isFollowingStream({
    required String currentUserId,
    required String targetUserId,
  }) {
    if (currentUserId.isEmpty || targetUserId.isEmpty) {
      return Stream.value(false);
    }
    return _following(currentUserId)
        .doc(targetUserId)
        .snapshots()
        .map((snapshot) => snapshot.exists)
        .handleError((_) => false);
  }

  /// Streams IDs followed by a user.
  Stream<Set<String>> streamFollowingUserIds(String userId) {
    if (userId.isEmpty) return Stream.value(<String>{});
    return _following(userId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.id).toSet())
        .handleError((error) {
      debugPrint('[SocialService] Following stream error: $error');
    });
  }

  /// Streams IDs that follow a user.
  Stream<Set<String>> streamFollowerUserIds(String userId) {
    if (userId.isEmpty) return Stream.value(<String>{});
    return _followers(userId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.id).toSet())
        .handleError((error) {
      debugPrint('[SocialService] Followers stream error: $error');
    });
  }

  /// Friends are mutual follows. Listen to both collections so the count
  /// updates when either person follows or unfollows the other.
  Stream<Set<String>> streamFriendUserIds(String userId) {
    if (userId.isEmpty) return Stream.value(<String>{});

    late StreamSubscription<Set<String>> followingSubscription;
    late StreamSubscription<Set<String>> followersSubscription;
    final controller = StreamController<Set<String>>();
    var followingIds = <String>{};
    var followerIds = <String>{};

    void emitMutualFriends() {
      if (!controller.isClosed) {
        controller.add(followingIds.intersection(followerIds));
      }
    }

    followingSubscription = streamFollowingUserIds(userId).listen(
      (ids) {
        followingIds = ids;
        emitMutualFriends();
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('[SocialService] Friends/following stream error: $error');
      },
    );
    followersSubscription = streamFollowerUserIds(userId).listen(
      (ids) {
        followerIds = ids;
        emitMutualFriends();
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('[SocialService] Friends/followers stream error: $error');
      },
    );

    controller.onCancel = () async {
      await followingSubscription.cancel();
      await followersSubscription.cancel();
    };
    return controller.stream;
  }

  /// Streams full public profiles for one of the three connection lists.
  Stream<List<UserModel>> streamConnections({
    required String userId,
    required SocialConnectionType type,
  }) {
    final Stream<Set<String>> idsStream = switch (type) {
      SocialConnectionType.friends => streamFriendUserIds(userId),
      SocialConnectionType.followers => streamFollowerUserIds(userId),
      SocialConnectionType.following => streamFollowingUserIds(userId),
    };

    return idsStream.asyncMap((ids) async {
      if (ids.isEmpty) return <UserModel>[];
      final orderedIds = ids.toList()..sort();
      final profiles = <UserModel>[];
      for (var offset = 0; offset < orderedIds.length; offset += 30) {
        final chunk = orderedIds.skip(offset).take(30).toList();
        final snapshot = await _firestore
            .collection('publicProfiles')
            .where(FieldPath.documentId, whereIn: chunk)
            .get();
        for (final doc in snapshot.docs) {
          profiles.add(UserModel.fromMap(doc.id, doc.data()));
        }
      }
      profiles.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return profiles;
    });
  }

  /// Updates profile metadata in private /users/{uid} and synchronizes
  /// public fields to /publicProfiles/{uid}.
  Future<void> updateUserProfile({
    required String userId,
    required Map<String, dynamic> fields,
  }) async {
    final sanitizedPrivate = Map<String, dynamic>.from(fields);
    sanitizedPrivate.remove('coins');
    sanitizedPrivate.remove('diamonds');
    sanitizedPrivate.remove('isOwner');
    sanitizedPrivate.remove('role');
    sanitizedPrivate.remove('id');
    sanitizedPrivate.remove('numericId');

    sanitizedPrivate['updatedAt'] = FieldValue.serverTimestamp();
    final batch = _firestore.batch();
    final userRef = _firestore.collection('users').doc(userId);
    batch.update(userRef, sanitizedPrivate);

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

  /// Updates real-time online presence status.
  Future<void> updateUserPresence(String userId, bool isOnline) async {
    if (userId.isEmpty) return;
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('status')
          .doc('presence')
          .set({
        'isOnline': isOnline,
        'lastSeen': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (error) {
      debugPrint('[SocialService] Error updating online presence: $error');
    }
  }

  /// Streams a user's sanitized public profile.
  Stream<DocumentSnapshot?> streamPublicProfile(String userId) {
    if (userId.isEmpty) return Stream.value(null);
    return _firestore.collection('publicProfiles').doc(userId).snapshots();
  }
}
