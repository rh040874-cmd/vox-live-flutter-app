import 'package:cloud_firestore/cloud_firestore.dart';

/// Couple tier visual metadata derived from [CoupleModel.badgeLevel].
class CoupleTierInfo {
  final int level;
  final String title;
  final String emoji;
  final int minPoints;
  final int primaryColorHex;
  final int secondaryColorHex;

  const CoupleTierInfo({
    required this.level,
    required this.title,
    required this.emoji,
    required this.minPoints,
    required this.primaryColorHex,
    required this.secondaryColorHex,
  });
}

/// Couple / CP relationship document persisted at `/couples/{coupleId}`.
class CoupleModel {
  final String coupleId;
  final String user1Id;
  final String user2Id;
  final int intimacyPoints;
  final int badgeLevel;
  final DateTime createdAt;
  final String status;
  final DateTime? updatedAt;

  const CoupleModel({
    required this.coupleId,
    required this.user1Id,
    required this.user2Id,
    required this.intimacyPoints,
    required this.badgeLevel,
    required this.createdAt,
    this.status = 'active',
    this.updatedAt,
  });

  static const List<CoupleTierInfo> tiers = <CoupleTierInfo>[
    CoupleTierInfo(
      level: 1,
      title: 'Rose Bond',
      emoji: '🌹',
      minPoints: 0,
      primaryColorHex: 0xFFFF2E93,
      secondaryColorHex: 0xFFF43F5E,
    ),
    CoupleTierInfo(
      level: 2,
      title: 'Heartbeat',
      emoji: '💖',
      minPoints: 500,
      primaryColorHex: 0xFFEC4899,
      secondaryColorHex: 0xFFC026D3,
    ),
    CoupleTierInfo(
      level: 3,
      title: 'Twin Flames',
      emoji: '🔥',
      minPoints: 2000,
      primaryColorHex: 0xFFF97316,
      secondaryColorHex: 0xFFFF2E93,
    ),
    CoupleTierInfo(
      level: 4,
      title: 'Soulmates',
      emoji: '💍',
      minPoints: 5000,
      primaryColorHex: 0xFF8A2BE2,
      secondaryColorHex: 0xFF00E5FF,
    ),
    CoupleTierInfo(
      level: 5,
      title: 'Celestial Pair',
      emoji: '✨',
      minPoints: 15000,
      primaryColorHex: 0xFF00E5FF,
      secondaryColorHex: 0xFF6366F1,
    ),
    CoupleTierInfo(
      level: 6,
      title: 'Eternal Royalty',
      emoji: '👑',
      minPoints: 50000,
      primaryColorHex: 0xFFF59E0B,
      secondaryColorHex: 0xFFFF2E93,
    ),
  ];

  /// Computes the deterministic canonical couple document ID for two user IDs.
  static String canonicalCoupleId(String uidA, String uidB) {
    final a = uidA.trim();
    final b = uidB.trim();
    return a.compareTo(b) <= 0 ? '${a}_$b' : '${b}_$a';
  }

  /// Calculates couple badge level (1..6) based on cumulative intimacy points.
  static int calculateBadgeLevel(int intimacyPoints) {
    int level = 1;
    for (final tier in tiers) {
      if (intimacyPoints >= tier.minPoints) {
        level = tier.level;
      }
    }
    return level;
  }

  /// Resolves visual tier descriptor for any badge level.
  static CoupleTierInfo tierForLevel(int level) {
    final clamped = level.clamp(1, tiers.length);
    return tiers[clamped - 1];
  }

  CoupleTierInfo get tierInfo => tierForLevel(badgeLevel);
  bool get isActive => status == 'active';

  bool involvesUser(String userId) => user1Id == userId || user2Id == userId;

  String? partnerIdFor(String userId) {
    if (user1Id == userId) return user2Id;
    if (user2Id == userId) return user1Id;
    return null;
  }

  factory CoupleModel.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return CoupleModel.fromMap(data, docId: doc.id);
  }

  factory CoupleModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    final rawCoupleId = (map['coupleId'] as String?)?.trim();
    final resolvedPoints =
        (map['intimacyPoints'] is num) ? (map['intimacyPoints'] as num).toInt() : 0;
    final rawBadgeLevel = (map['badgeLevel'] is num)
        ? (map['badgeLevel'] as num).toInt()
        : calculateBadgeLevel(resolvedPoints);

    return CoupleModel(
      coupleId: (rawCoupleId != null && rawCoupleId.isNotEmpty)
          ? rawCoupleId
          : (docId ?? ''),
      user1Id: (map['user1Id'] as String?) ?? '',
      user2Id: (map['user2Id'] as String?) ?? '',
      intimacyPoints: resolvedPoints < 0 ? 0 : resolvedPoints,
      badgeLevel: rawBadgeLevel < 1 ? 1 : rawBadgeLevel,
      createdAt: _parseDateTime(map['createdAt']),
      status: (map['status'] as String?) ?? 'active',
      updatedAt: map['updatedAt'] != null ? _parseDateTime(map['updatedAt']) : null,
    );
  }

  Map<String, dynamic> toMap({bool useServerTimestamp = false}) {
    return <String, dynamic>{
      'coupleId': coupleId,
      'user1Id': user1Id,
      'user2Id': user2Id,
      'intimacyPoints': intimacyPoints,
      'badgeLevel': badgeLevel,
      'status': status,
      'createdAt': useServerTimestamp
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt),
      'updatedAt': useServerTimestamp
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(updatedAt ?? DateTime.now()),
    };
  }

  CoupleModel copyWith({
    String? coupleId,
    String? user1Id,
    String? user2Id,
    int? intimacyPoints,
    int? badgeLevel,
    DateTime? createdAt,
    String? status,
    DateTime? updatedAt,
  }) {
    return CoupleModel(
      coupleId: coupleId ?? this.coupleId,
      user1Id: user1Id ?? this.user1Id,
      user2Id: user2Id ?? this.user2Id,
      intimacyPoints: intimacyPoints ?? this.intimacyPoints,
      badgeLevel: badgeLevel ?? this.badgeLevel,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      updatedAt: updatedAt ?? this.updatedAt,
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
