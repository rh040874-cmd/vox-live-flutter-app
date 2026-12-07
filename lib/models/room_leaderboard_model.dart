import 'package:cloud_firestore/cloud_firestore.dart';

/// Contributor entry stored at `/rooms/{roomId}/leaderboard/{userId}`.
class RoomContributorModel {
  final String userId;
  final String userName;
  final String userAvatar;
  final int userLevel;
  final int totalGiftsSent;
  final DateTime updatedAt;
  final int rank;

  const RoomContributorModel({
    required this.userId,
    required this.userName,
    required this.userAvatar,
    this.userLevel = 1,
    required this.totalGiftsSent,
    required this.updatedAt,
    this.rank = 0,
  });

  factory RoomContributorModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    int rank = 0,
  }) {
    final data = doc.data() ?? <String, dynamic>{};
    return RoomContributorModel.fromMap(data, docId: doc.id, rank: rank);
  }

  factory RoomContributorModel.fromMap(
    Map<String, dynamic> map, {
    String? docId,
    int rank = 0,
  }) {
    final rawUserId = (map['userId'] as String?)?.trim();
    final rawTotal = map['totalGiftsSent'] ?? map['totalCoins'] ?? 0;
    final rawLevel = map['userLevel'] ?? map['level'] ?? 1;

    return RoomContributorModel(
      userId: (rawUserId != null && rawUserId.isNotEmpty)
          ? rawUserId
          : (docId ?? ''),
      userName: (map['userName'] as String?)?.trim().isNotEmpty == true
          ? (map['userName'] as String).trim()
          : ((map['senderName'] as String?)?.trim().isNotEmpty == true
              ? (map['senderName'] as String).trim()
              : 'Supporter'),
      userAvatar: (map['userAvatar'] as String?)?.trim().isNotEmpty == true
          ? (map['userAvatar'] as String).trim()
          : 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=150',
      userLevel: rawLevel is num ? rawLevel.toInt() : 1,
      totalGiftsSent: rawTotal is num ? rawTotal.toInt() : 0,
      updatedAt: _parseDateTime(map['updatedAt']),
      rank: rank,
    );
  }

  Map<String, dynamic> toMap({bool useServerTimestamp = false}) {
    return <String, dynamic>{
      'userId': userId,
      'userName': userName,
      'userAvatar': userAvatar,
      'userLevel': userLevel,
      'totalGiftsSent': totalGiftsSent,
      'updatedAt': useServerTimestamp
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(updatedAt),
    };
  }

  RoomContributorModel copyWith({
    String? userId,
    String? userName,
    String? userAvatar,
    int? userLevel,
    int? totalGiftsSent,
    DateTime? updatedAt,
    int? rank,
  }) {
    return RoomContributorModel(
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userAvatar: userAvatar ?? this.userAvatar,
      userLevel: userLevel ?? this.userLevel,
      totalGiftsSent: totalGiftsSent ?? this.totalGiftsSent,
      updatedAt: updatedAt ?? this.updatedAt,
      rank: rank ?? this.rank,
    );
  }

  static DateTime _parseDateTime(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is String && raw.isNotEmpty) {
      return DateTime.tryParse(raw) ?? DateTime.now();
    }
    return DateTime.now();
  }
}
