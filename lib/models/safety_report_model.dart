import 'package:cloud_firestore/cloud_firestore.dart';

/// Typed Safety and Content Violation Report Model
class SafetyReport {
  final String id;
  final String reporterId;
  final String targetType; // 'user', 'room', 'message', 'moment'
  final String targetId;
  final String reportedUserId;
  final String targetName;
  final String reason;
  final String description;
  final String status; // 'pending', 'under_review', 'action_taken', 'dismissed'
  final DateTime createdAt;

  const SafetyReport({
    required this.id,
    required this.reporterId,
    required this.targetType,
    this.targetId = '',
    required this.reportedUserId,
    required this.targetName,
    required this.reason,
    required this.description,
    required this.status,
    required this.createdAt,
  });

  factory SafetyReport.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    DateTime parsedTime = DateTime.now();
    if (data['createdAt'] is Timestamp) {
      parsedTime = (data['createdAt'] as Timestamp).toDate();
    } else if (data['createdAt'] is String) {
      parsedTime = DateTime.tryParse(data['createdAt'] as String) ?? DateTime.now();
    }

    final resolvedTargetId = (data['targetId'] ?? data['reportedUserId'] ?? '') as String;
    return SafetyReport(
      id: doc.id,
      reporterId: data['reporterId'] as String? ?? '',
      targetType: data['targetType'] as String? ?? 'user',
      targetId: resolvedTargetId,
      reportedUserId: (data['reportedUserId'] ?? resolvedTargetId) as String,
      targetName: (data['targetName'] ?? '') as String,
      reason: (data['reason'] ?? 'harassment') as String,
      description: (data['details'] ?? data['description'] ?? '') as String,
      status: (data['status'] ?? 'pending') as String,
      createdAt: parsedTime,
    );
  }

  Map<String, dynamic> toMap() {
    final resolvedTarget = targetId.isNotEmpty ? targetId : reportedUserId;
    return {
      'reporterId': reporterId,
      'targetType': targetType,
      'targetId': resolvedTarget,
      'reportedUserId': reportedUserId,
      'targetName': targetName,
      'reason': reason,
      'details': description,
      'description': description,
      'status': status,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }
}
