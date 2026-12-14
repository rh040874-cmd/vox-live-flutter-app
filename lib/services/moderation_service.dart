import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/safety_report_model.dart';
import 'room_backend_api.dart';

export '../models/safety_report_model.dart';

/// Moderation, User Safety & Reporting Service
class ModerationService {
  ModerationService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    RoomBackendApi? roomApi,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _roomApi = roomApi ?? RoomBackendApi(auth: auth);

  final FirebaseFirestore _firestore;
  final RoomBackendApi _roomApi;

  /// Submits an abuse or content violation report to `/reports`
  Future<void> submitReport({
    required String reporterId,
    required String targetType, // 'room', 'user', 'message', 'moment'
    required String targetId,
    required String targetName,
    required String reason,
    String details = '',
  }) async {
    await _firestore.collection('reports').add({
      'reporterId': reporterId,
      'targetType': targetType,
      'targetId': targetId,
      'reportedUserId': targetId,
      'targetName': targetName,
      'reason': reason,
      'details': details,
      'description': details,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Fetches pending reports for authorized moderators/admins
  Future<List<SafetyReport>> fetchPendingReports() async {
    try {
      final snap = await _firestore
          .collection('reports')
          .where('status', isEqualTo: 'pending')
          .orderBy('createdAt', descending: true)
          .limit(50)
          .get();

      return snap.docs.map((d) => SafetyReport.fromFirestore(d)).toList();
    } catch (e) {
      debugPrint('[ModerationService] Error fetching pending reports: $e');
      return [];
    }
  }

  /// Updates status of a moderation report ('action_taken' or 'dismissed')
  Future<void> updateReportStatus(String reportId, String newStatus, {String? notes, String? actionTaken}) async {
    try {
      final updateData = <String, dynamic>{
        'status': newStatus,
        'reviewedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (notes != null) updateData['notes'] = notes;
      if (actionTaken != null) updateData['actionTaken'] = actionTaken;

      await _firestore.collection('reports').doc(reportId).update(updateData);
    } catch (e) {
      debugPrint('[ModerationService] Error updating report status: $e');
      rethrow;
    }
  }

  /// Moderates a reported Moment exclusively through the server-authoritative Worker `/v1/moderation/moment`
  /// which verifies live moderator role, active account status, and exact report-to-moment binding.
  Future<Map<String, dynamic>> moderateReportedMoment({
    required String momentId,
    required String reportId,
    required String action, // 'delete' | 'remove_media_only' | 'dismiss_report'
    String? notes,
  }) async {
    return _roomApi.post(
      '/v1/moderation/moment',
      <String, dynamic>{
        'momentId': momentId.trim(),
        'reportId': reportId.trim(),
        'action': action.trim().toLowerCase(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
  }

  /// Clears media references belonging to a reported Moment exclusively through `/v1/moderation/moment-media`.
  Future<Map<String, dynamic>> deleteReportedMomentMedia({
    required String momentId,
    required String reportId,
    String? mediaPath,
  }) async {
    return _roomApi.post(
      '/v1/moderation/moment-media',
      <String, dynamic>{
        'momentId': momentId.trim(),
        'reportId': reportId.trim(),
        if (mediaPath != null && mediaPath.trim().isNotEmpty) 'mediaPath': mediaPath.trim(),
      },
    );
  }

  /// Blocks a user by adding them to `/users/{currentUserId}/blocked/{targetUserId}`
  Future<void> blockUser({
    required String currentUserId,
    required String targetUserId,
    required String targetUserName,
  }) async {
    if (currentUserId == targetUserId) {
      throw Exception('You cannot block yourself.');
    }

    await _firestore
        .collection('users')
        .doc(currentUserId)
        .collection('blocked')
        .doc(targetUserId)
        .set({
      'blockedUserId': targetUserId,
      'blockedUserName': targetUserName,
      'blockedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Unblocks a previously blocked user
  Future<void> unblockUser({
    required String currentUserId,
    required String targetUserId,
  }) async {
    await _firestore
        .collection('users')
        .doc(currentUserId)
        .collection('blocked')
        .doc(targetUserId)
        .delete();
  }

  /// Streams set of blocked user IDs for the current user
  Stream<Set<String>> streamBlockedUserIds(String currentUserId) {
    if (currentUserId.isEmpty) {
      return Stream.value({});
    }
    return _firestore
        .collection('users')
        .doc(currentUserId)
        .collection('blocked')
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toSet())
        .handleError((err) {
      debugPrint('[ModerationService] Error streaming blocked users: $err');
      return <String>{};
    });
  }
}
