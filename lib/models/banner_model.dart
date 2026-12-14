import 'package:cloud_firestore/cloud_firestore.dart';

class EventBannerModel {
  final String id;
  final String title;
  final String subtitle;
  final String imageUrl;
  final String badgeTag;
  final String badgeColor; // hex or color name
  final String linkedRoomId;
  final String? targetActionUrl;
  final String actionLabel;
  final String timeTag;
  final int listenerCount;
  final int displayOrder;
  final bool isActive;
  final bool isLive;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? creatorUid;

  EventBannerModel({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    String? badgeTag,
    String? badgeText,
    this.badgeColor = '#8B5CF6',
    this.linkedRoomId = '',
    this.targetActionUrl,
    this.actionLabel = 'Explore Now',
    this.timeTag = 'Featured Event',
    this.listenerCount = 1420,
    this.displayOrder = 0,
    this.isActive = true,
    this.isLive = true,
    this.startDate,
    this.endDate,
    this.creatorUid,
  }) : badgeTag = badgeTag ?? badgeText ?? 'MEGA EVENT';

  String get badgeText => badgeTag;

  bool isCurrentlyActive([DateTime? now]) {
    if (!isActive) return false;
    final current = now ?? DateTime.now().toUtc();
    if (startDate != null && current.isBefore(startDate!.toUtc())) {
      return false;
    }
    if (endDate != null && current.isAfter(endDate!.toUtc())) {
      return false;
    }
    return true;
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate().toUtc();
    if (value is DateTime) return value.toUtc();
    if (value is String && value.trim().isNotEmpty) {
      return DateTime.tryParse(value.trim())?.toUtc();
    }
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
    }
    return null;
  }

  factory EventBannerModel.fromMap(String docId, Map<String, dynamic> data) {
    return EventBannerModel(
      id: (data['id'] as String?)?.isNotEmpty == true ? data['id'] as String : docId,
      title: (data['title'] as String?) ?? '',
      subtitle: (data['subtitle'] as String?) ?? '',
      imageUrl: (data['imageUrl'] as String?) ?? '',
      badgeTag: (data['badgeTag'] as String?) ?? (data['badgeText'] as String?) ?? 'FEATURED',
      badgeColor: (data['badgeColor'] as String?) ?? '#8B5CF6',
      linkedRoomId: (data['linkedRoomId'] as String?) ?? (data['roomId'] as String?) ?? '',
      targetActionUrl: data['targetActionUrl'] as String?,
      actionLabel: (data['actionLabel'] as String?) ?? 'Explore Now',
      timeTag: (data['eventTime'] as String?) ?? (data['timeTag'] as String?) ?? 'Live Event',
      listenerCount: (data['listenersCount'] as num?)?.toInt() ?? 0,
      displayOrder: (data['displayOrder'] as num?)?.toInt() ?? 0,
      isActive: data['isActive'] as bool? ?? true,
      isLive: data['isLive'] as bool? ?? true,
      startDate: _parseDate(data['startDate']),
      endDate: _parseDate(data['endDate']),
      creatorUid: data['creatorUid'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'imageUrl': imageUrl,
      'badgeTag': badgeTag,
      'badgeColor': badgeColor,
      'linkedRoomId': linkedRoomId.isNotEmpty ? linkedRoomId : null,
      'targetActionUrl': targetActionUrl,
      'actionLabel': actionLabel,
      'displayOrder': displayOrder,
      'isActive': isActive,
      'startDate': startDate?.toIso8601String(),
      'endDate': endDate?.toIso8601String(),
      'creatorUid': creatorUid,
    };
  }

  EventBannerModel copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? imageUrl,
    String? badgeTag,
    String? badgeText,
    String? badgeColor,
    String? linkedRoomId,
    String? targetActionUrl,
    String? actionLabel,
    String? timeTag,
    int? listenerCount,
    int? displayOrder,
    bool? isActive,
    bool? isLive,
    DateTime? startDate,
    DateTime? endDate,
    String? creatorUid,
  }) {
    return EventBannerModel(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      imageUrl: imageUrl ?? this.imageUrl,
      badgeTag: badgeTag ?? badgeText ?? this.badgeTag,
      badgeColor: badgeColor ?? this.badgeColor,
      linkedRoomId: linkedRoomId ?? this.linkedRoomId,
      targetActionUrl: targetActionUrl ?? this.targetActionUrl,
      actionLabel: actionLabel ?? this.actionLabel,
      timeTag: timeTag ?? this.timeTag,
      listenerCount: listenerCount ?? this.listenerCount,
      displayOrder: displayOrder ?? this.displayOrder,
      isActive: isActive ?? this.isActive,
      isLive: isLive ?? this.isLive,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      creatorUid: creatorUid ?? this.creatorUid,
    );
  }
}
