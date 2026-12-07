import 'package:cloud_firestore/cloud_firestore.dart';

/// User virtual currency wallet model persisted at `/wallets/{userId}`.
class WalletModel {
  final String userId;
  final int coinBalance;
  final int diamondBalance;
  final DateTime updatedAt;

  const WalletModel({
    required this.userId,
    required this.coinBalance,
    required this.diamondBalance,
    required this.updatedAt,
  });

  /// Factory constructor for an initialized zero-balance wallet.
  factory WalletModel.empty(String userId) {
    return WalletModel(
      userId: userId,
      coinBalance: 0,
      diamondBalance: 0,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  /// Factory constructor from a Firestore [DocumentSnapshot].
  factory WalletModel.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    return WalletModel.fromMap(data, docId: doc.id);
  }

  /// Deserializes a Firestore/JSON map into [WalletModel].
  factory WalletModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    final resolvedUserId = (map['userId'] as String?)?.trim();
    final rawCoins = map['coinBalance'] ?? map['coins'] ?? 0;
    final rawDiamonds = map['diamondBalance'] ?? map['diamonds'] ?? 0;

    return WalletModel(
      userId: (resolvedUserId != null && resolvedUserId.isNotEmpty)
          ? resolvedUserId
          : (docId ?? ''),
      coinBalance: rawCoins is num ? rawCoins.toInt() : 0,
      diamondBalance: rawDiamonds is num ? rawDiamonds.toInt() : 0,
      updatedAt: _parseDateTime(map['updatedAt']),
    );
  }

  /// Serializes this [WalletModel] into a Firestore-compatible map.
  Map<String, dynamic> toMap({bool useServerTimestamp = false}) {
    return <String, dynamic>{
      'userId': userId,
      'coinBalance': coinBalance,
      'diamondBalance': diamondBalance,
      'updatedAt': useServerTimestamp
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(updatedAt),
    };
  }

  WalletModel copyWith({
    String? userId,
    int? coinBalance,
    int? diamondBalance,
    DateTime? updatedAt,
  }) {
    return WalletModel(
      userId: userId ?? this.userId,
      coinBalance: coinBalance ?? this.coinBalance,
      diamondBalance: diamondBalance ?? this.diamondBalance,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime _parseDateTime(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is num) return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
    if (raw is String && raw.isNotEmpty) {
      return DateTime.tryParse(raw) ?? DateTime.now();
    }
    return DateTime.now();
  }
}
