import 'package:cloud_firestore/cloud_firestore.dart';

DateTime _parseAdminDate(dynamic raw) {
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
  if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
  return DateTime.now();
}

/// Real-time system-wide economy, room concurrency, moderation, and banner metrics
/// for the Admin Overview dashboard.
class SystemCirculationMetrics {
  final int totalCoinsInCirculation;
  final int totalDiamondsInCirculation;
  final int totalWallets;
  final int activeRoomCount;
  final int totalListenersOnline;
  final int pendingReportsCount;
  final int activeBannersCount;
  final int totalRevenueDiamonds;
  final DateTime updatedAt;

  const SystemCirculationMetrics({
    required this.totalCoinsInCirculation,
    required this.totalDiamondsInCirculation,
    required this.totalWallets,
    required this.activeRoomCount,
    required this.totalListenersOnline,
    required this.pendingReportsCount,
    required this.activeBannersCount,
    required this.totalRevenueDiamonds,
    required this.updatedAt,
  });

  factory SystemCirculationMetrics.empty() {
    return SystemCirculationMetrics(
      totalCoinsInCirculation: 0,
      totalDiamondsInCirculation: 0,
      totalWallets: 0,
      activeRoomCount: 0,
      totalListenersOnline: 0,
      pendingReportsCount: 0,
      activeBannersCount: 0,
      totalRevenueDiamonds: 0,
      updatedAt: DateTime.now(),
    );
  }

  factory SystemCirculationMetrics.fromMap(Map<String, dynamic> map) {
    return SystemCirculationMetrics(
      totalCoinsInCirculation: (map['totalCoinsInCirculation'] is num)
          ? (map['totalCoinsInCirculation'] as num).toInt()
          : 0,
      totalDiamondsInCirculation: (map['totalDiamondsInCirculation'] is num)
          ? (map['totalDiamondsInCirculation'] as num).toInt()
          : 0,
      totalWallets:
          (map['totalWallets'] is num) ? (map['totalWallets'] as num).toInt() : 0,
      activeRoomCount: (map['activeRoomCount'] is num)
          ? (map['activeRoomCount'] as num).toInt()
          : 0,
      totalListenersOnline: (map['totalListenersOnline'] is num)
          ? (map['totalListenersOnline'] as num).toInt()
          : 0,
      pendingReportsCount: (map['pendingReportsCount'] is num)
          ? (map['pendingReportsCount'] as num).toInt()
          : 0,
      activeBannersCount: (map['activeBannersCount'] is num)
          ? (map['activeBannersCount'] as num).toInt()
          : 0,
      totalRevenueDiamonds: (map['totalRevenueDiamonds'] is num)
          ? (map['totalRevenueDiamonds'] as num).toInt()
          : 0,
      updatedAt: _parseAdminDate(map['updatedAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'totalCoinsInCirculation': totalCoinsInCirculation,
      'totalDiamondsInCirculation': totalDiamondsInCirculation,
      'totalWallets': totalWallets,
      'activeRoomCount': activeRoomCount,
      'totalListenersOnline': totalListenersOnline,
      'pendingReportsCount': pendingReportsCount,
      'activeBannersCount': activeBannersCount,
      'totalRevenueDiamonds': totalRevenueDiamonds,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}

/// Global platform configuration flags synced in `/app_settings/global`.
class GlobalAppSettingsModel {
  final bool maintenanceMode;
  final bool giftingEnabled;
  final bool storePurchasesEnabled;
  final bool agencySettlementsEnabled;
  final int minWithdrawDiamonds;
  final String globalAnnouncement;
  final String updatedBy;
  final DateTime updatedAt;

  const GlobalAppSettingsModel({
    this.maintenanceMode = false,
    this.giftingEnabled = true,
    this.storePurchasesEnabled = true,
    this.agencySettlementsEnabled = true,
    this.minWithdrawDiamonds = 5000,
    this.globalAnnouncement = '',
    this.updatedBy = 'system',
    required this.updatedAt,
  });

  factory GlobalAppSettingsModel.defaults() {
    return GlobalAppSettingsModel(updatedAt: DateTime.now());
  }

  factory GlobalAppSettingsModel.fromMap(Map<String, dynamic> map) {
    return GlobalAppSettingsModel(
      maintenanceMode: map['maintenanceMode'] == true,
      giftingEnabled: map['giftingEnabled'] != false,
      storePurchasesEnabled: map['storePurchasesEnabled'] != false,
      agencySettlementsEnabled: map['agencySettlementsEnabled'] != false,
      minWithdrawDiamonds: (map['minWithdrawDiamonds'] is num)
          ? (map['minWithdrawDiamonds'] as num).toInt()
          : 5000,
      globalAnnouncement: (map['globalAnnouncement'] as String?)?.trim() ?? '',
      updatedBy: (map['updatedBy'] as String?)?.trim() ?? 'system',
      updatedAt: _parseAdminDate(map['updatedAt']),
    );
  }

  factory GlobalAppSettingsModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    if (!doc.exists || doc.data() == null) {
      return GlobalAppSettingsModel.defaults();
    }
    return GlobalAppSettingsModel.fromMap(doc.data()!);
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'maintenanceMode': maintenanceMode,
      'giftingEnabled': giftingEnabled,
      'storePurchasesEnabled': storePurchasesEnabled,
      'agencySettlementsEnabled': agencySettlementsEnabled,
      'minWithdrawDiamonds': minWithdrawDiamonds,
      'globalAnnouncement': globalAnnouncement,
      'updatedBy': updatedBy,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  GlobalAppSettingsModel copyWith({
    bool? maintenanceMode,
    bool? giftingEnabled,
    bool? storePurchasesEnabled,
    bool? agencySettlementsEnabled,
    int? minWithdrawDiamonds,
    String? globalAnnouncement,
    String? updatedBy,
    DateTime? updatedAt,
  }) {
    return GlobalAppSettingsModel(
      maintenanceMode: maintenanceMode ?? this.maintenanceMode,
      giftingEnabled: giftingEnabled ?? this.giftingEnabled,
      storePurchasesEnabled: storePurchasesEnabled ?? this.storePurchasesEnabled,
      agencySettlementsEnabled:
          agencySettlementsEnabled ?? this.agencySettlementsEnabled,
      minWithdrawDiamonds: minWithdrawDiamonds ?? this.minWithdrawDiamonds,
      globalAnnouncement: globalAnnouncement ?? this.globalAnnouncement,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Immutable administrative audit log record stored in `/audit_logs/{logId}`.
class AdminAuditLogModel {
  final String logId;
  final String actionType;
  final String adminUid;
  final String adminRole;
  final String targetId;
  final Map<String, dynamic> details;
  final DateTime timestamp;

  const AdminAuditLogModel({
    required this.logId,
    required this.actionType,
    required this.adminUid,
    required this.adminRole,
    required this.targetId,
    required this.details,
    required this.timestamp,
  });

  factory AdminAuditLogModel.fromMap(
    Map<String, dynamic> map, {
    String? docId,
  }) {
    final resolvedAction =
        ((map['actionType'] ?? map['action']) as String?)?.trim() ?? 'ADMIN_ACTION';
    final resolvedTarget = ((map['targetUserId'] ??
            map['bannerId'] ??
            map['targetId'] ??
            map['roomId'] ??
            map['giftId'] ??
            '') as String)
        .trim();
    final rawDetails = map['details'];
    final parsedDetails = rawDetails is Map
        ? Map<String, dynamic>.from(rawDetails)
        : <String, dynamic>{};

    return AdminAuditLogModel(
      logId: ((map['id'] as String?) ?? docId ?? '').trim(),
      actionType: resolvedAction,
      adminUid: ((map['adminUid'] ?? map['executorUid']) as String?)?.trim() ?? 'system',
      adminRole: (map['adminRole'] as String?)?.trim() ?? 'admin',
      targetId: resolvedTarget,
      details: parsedDetails,
      timestamp: _parseAdminDate(map['timestamp'] ?? map['createdAt']),
    );
  }

  factory AdminAuditLogModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return AdminAuditLogModel.fromMap(data, docId: doc.id);
  }
}
