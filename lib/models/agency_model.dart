import 'package:cloud_firestore/cloud_firestore.dart';

DateTime _parseDateTime(dynamic raw) {
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
  if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
  return DateTime.now();
}


/// A host's request to join an agency. Membership is not active until the
/// agency owner approves the request and the Worker registers the host.
class AgencyJoinRequest {
  final String requestId;
  final String agencyId;
  final String agencyName;
  final String applicantUid;
  final String applicantNumericId;
  final String applicantName;
  final String applicantAvatar;
  final String status;
  final DateTime createdAt;
  final DateTime? reviewedAt;
  final String? reviewedBy;

  const AgencyJoinRequest({
    required this.requestId,
    required this.agencyId,
    required this.agencyName,
    required this.applicantUid,
    required this.applicantNumericId,
    required this.applicantName,
    required this.applicantAvatar,
    required this.status,
    required this.createdAt,
    this.reviewedAt,
    this.reviewedBy,
  });

  factory AgencyJoinRequest.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return AgencyJoinRequest(
      requestId: doc.id,
      agencyId: (data['agencyId'] ?? '').toString(),
      agencyName: (data['agencyName'] ?? '').toString(),
      applicantUid: (data['applicantUid'] ?? '').toString(),
      applicantNumericId: (data['applicantNumericId'] ?? '').toString(),
      applicantName: (data['applicantName'] ?? 'VOX User').toString(),
      applicantAvatar: (data['applicantAvatar'] ?? '').toString(),
      status: (data['status'] ?? 'pending').toString(),
      createdAt: _parseDateTime(data['createdAt']),
      reviewedAt: data['reviewedAt'] == null ? null : _parseDateTime(data['reviewedAt']),
      reviewedBy: data['reviewedBy']?.toString(),
    );
  }
}

/// Invitation sent by a Host Agency owner to a verified VOX user.
class AgencyHostInvitation {
  final String invitationId;
  final String agencyId;
  final String agencyName;
  final String agencyOwnerUid;
  final String agencyOwnerName;
  final String hostUid;
  final String hostNumericId;
  final String hostName;
  final String hostAvatar;
  final String status;
  final int monthlyTarget;
  final DateTime createdAt;

  const AgencyHostInvitation({
    required this.invitationId,
    required this.agencyId,
    required this.agencyName,
    required this.agencyOwnerUid,
    required this.agencyOwnerName,
    required this.hostUid,
    required this.hostNumericId,
    required this.hostName,
    required this.hostAvatar,
    required this.status,
    required this.monthlyTarget,
    required this.createdAt,
  });

  factory AgencyHostInvitation.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return AgencyHostInvitation(
      invitationId: doc.id,
      agencyId: (data['agencyId'] ?? '').toString(),
      agencyName: (data['agencyName'] ?? '').toString(),
      agencyOwnerUid: (data['agencyOwnerUid'] ?? '').toString(),
      agencyOwnerName: (data['agencyOwnerName'] ?? '').toString(),
      hostUid: (data['hostUid'] ?? '').toString(),
      hostNumericId: (data['hostNumericId'] ?? '').toString(),
      hostName: (data['hostName'] ?? 'VOX User').toString(),
      hostAvatar: (data['hostAvatar'] ?? '').toString(),
      status: (data['status'] ?? 'pending').toString(),
      monthlyTarget: (data['monthlyTarget'] is num)
          ? (data['monthlyTarget'] as num).toInt()
          : 100000,
      createdAt: _parseDateTime(data['createdAt']),
    );
  }
}

/// Platform-admin request to assign a new Host Agency to a selected VOX user.
/// The selected user creates the agency after accepting, using the trusted Worker.
class AgencyAssignmentRequest {
  final String requestId;
  final String agencyId;
  final String agencyName;
  final String targetOwnerUid;
  final String targetOwnerNumericId;
  final String targetOwnerName;
  final String requestedByUid;
  final String requestedByName;
  final String status;
  final DateTime createdAt;

  const AgencyAssignmentRequest({
    required this.requestId,
    required this.agencyId,
    required this.agencyName,
    required this.targetOwnerUid,
    required this.targetOwnerNumericId,
    required this.targetOwnerName,
    required this.requestedByUid,
    required this.requestedByName,
    required this.status,
    required this.createdAt,
  });

  factory AgencyAssignmentRequest.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return AgencyAssignmentRequest(
      requestId: doc.id,
      agencyId: (data['agencyId'] ?? '').toString(),
      agencyName: (data['agencyName'] ?? '').toString(),
      targetOwnerUid: (data['targetOwnerUid'] ?? '').toString(),
      targetOwnerNumericId: (data['targetOwnerNumericId'] ?? '').toString(),
      targetOwnerName: (data['targetOwnerName'] ?? 'VOX User').toString(),
      requestedByUid: (data['requestedByUid'] ?? '').toString(),
      requestedByName: (data['requestedByName'] ?? 'VOX Admin').toString(),
      status: (data['status'] ?? 'pending').toString(),
      createdAt: _parseDateTime(data['createdAt']),
    );
  }
}

/// Talent Agency metadata & accumulated commission ledger stored in `/agencies/{agencyId}`.
class AgencyModel {
  final String agencyId;
  final String agencyName;
  final String ownerUserId;
  final double commissionRate; // Normalized 0.0..1.0 (e.g. 0.20 = 20% agency cut)
  final int totalHosts;
  final int accumulatedRevenue;
  final int totalDiamondsVolume;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AgencyModel({
    required this.agencyId,
    required this.agencyName,
    required this.ownerUserId,
    required this.commissionRate,
    required this.totalHosts,
    required this.createdAt,
    this.accumulatedRevenue = 0,
    this.totalDiamondsVolume = 0,
    this.status = 'active',
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? createdAt;

  /// Normalizes rates given either as decimal (0.20) or percentage (20.0).
  double get normalizedCommissionRate {
    final raw = commissionRate > 1.0 ? (commissionRate / 100.0) : commissionRate;
    return raw.clamp(0.0, 0.9);
  }

  int get commissionPercent => (normalizedCommissionRate * 100).round();

  factory AgencyModel.fromMap(
    Map<String, dynamic> map, {
    String? docId,
  }) {
    final rawRate = map['commissionRate'];
    double parsedRate = 0.20;
    if (rawRate is num) {
      parsedRate = rawRate.toDouble();
      if (parsedRate > 1.0) {
        parsedRate = parsedRate / 100.0;
      }
      parsedRate = parsedRate.clamp(0.0, 0.9);
    }

    final parsedCreatedAt = _parseDateTime(map['createdAt']);
    final parsedUpdatedAt = map['updatedAt'] != null
        ? _parseDateTime(map['updatedAt'])
        : parsedCreatedAt;

    return AgencyModel(
      agencyId: ((map['agencyId'] as String?) ?? docId ?? '').trim(),
      // Missing agency names remain empty rather than inventing a brand.
      agencyName: ((map['agencyName'] as String?)?.trim().isNotEmpty == true)
          ? (map['agencyName'] as String).trim()
          : '',
      ownerUserId: ((map['ownerUserId'] as String?) ?? '').trim(),
      commissionRate: parsedRate,
      totalHosts: (map['totalHosts'] is num) ? (map['totalHosts'] as num).toInt() : 0,
      accumulatedRevenue: (map['accumulatedRevenue'] is num)
          ? (map['accumulatedRevenue'] as num).toInt()
          : 0,
      totalDiamondsVolume: (map['totalDiamondsVolume'] is num)
          ? (map['totalDiamondsVolume'] as num).toInt()
          : 0,
      status: ((map['status'] as String?)?.trim().isNotEmpty == true)
          ? (map['status'] as String).trim()
          : 'active',
      createdAt: parsedCreatedAt,
      updatedAt: parsedUpdatedAt,
    );
  }

  factory AgencyModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return AgencyModel.fromMap(data, docId: doc.id);
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'agencyId': agencyId,
      'agencyName': agencyName,
      'ownerUserId': ownerUserId,
      'commissionRate': normalizedCommissionRate,
      'totalHosts': totalHosts,
      'accumulatedRevenue': accumulatedRevenue,
      'totalDiamondsVolume': totalDiamondsVolume,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  AgencyModel copyWith({
    String? agencyId,
    String? agencyName,
    String? ownerUserId,
    double? commissionRate,
    int? totalHosts,
    int? accumulatedRevenue,
    int? totalDiamondsVolume,
    String? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AgencyModel(
      agencyId: agencyId ?? this.agencyId,
      agencyName: agencyName ?? this.agencyName,
      ownerUserId: ownerUserId ?? this.ownerUserId,
      commissionRate: commissionRate ?? this.commissionRate,
      totalHosts: totalHosts ?? this.totalHosts,
      accumulatedRevenue: accumulatedRevenue ?? this.accumulatedRevenue,
      totalDiamondsVolume: totalDiamondsVolume ?? this.totalDiamondsVolume,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Registered Agency Host earnings, monthly diamond goal, and cumulative agency cut
/// stored in `/host_earnings/{hostUserId}`.
class HostEarningsModel {
  final String hostUserId;
  final String agencyId;
  final int totalDiamondsEarned;
  final int monthlyTarget;
  final int commissionCut;
  final String hostName;
  final String hostAvatar;
  final DateTime updatedAt;

  const HostEarningsModel({
    required this.hostUserId,
    required this.agencyId,
    required this.totalDiamondsEarned,
    required this.monthlyTarget,
    required this.commissionCut,
    this.hostName = 'Broadcaster',
    this.hostAvatar = '',
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? const _EpochDateTime();

  double get targetProgress {
    if (monthlyTarget <= 0) return 0.0;
    return (totalDiamondsEarned / monthlyTarget).clamp(0.0, 1.0);
  }

  int get targetCompletionPercent => (targetProgress * 100).round();

  factory HostEarningsModel.fromMap(
    Map<String, dynamic> map, {
    String? docId,
  }) {
    return HostEarningsModel(
      hostUserId: ((map['hostUserId'] as String?) ?? docId ?? '').trim(),
      agencyId: ((map['agencyId'] as String?) ?? '').trim(),
      totalDiamondsEarned: (map['totalDiamondsEarned'] is num)
          ? (map['totalDiamondsEarned'] as num).toInt()
          : 0,
      monthlyTarget: (map['monthlyTarget'] is num)
          ? (map['monthlyTarget'] as num).toInt()
          : 100000,
      commissionCut: (map['commissionCut'] is num)
          ? (map['commissionCut'] as num).toInt()
          : 0,
      hostName: ((map['hostName'] as String?)?.trim().isNotEmpty == true)
          ? (map['hostName'] as String).trim()
          : 'Broadcaster',
      hostAvatar: (map['hostAvatar'] as String?)?.trim() ?? '',
      updatedAt: map['updatedAt'] != null
          ? _parseDateTime(map['updatedAt'])
          : DateTime.now(),
    );
  }

  factory HostEarningsModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return HostEarningsModel.fromMap(data, docId: doc.id);
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'hostUserId': hostUserId,
      'agencyId': agencyId,
      'totalDiamondsEarned': totalDiamondsEarned,
      'monthlyTarget': monthlyTarget,
      'commissionCut': commissionCut,
      'hostName': hostName,
      if (hostAvatar.isNotEmpty) 'hostAvatar': hostAvatar,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  HostEarningsModel copyWith({
    String? hostUserId,
    String? agencyId,
    int? totalDiamondsEarned,
    int? monthlyTarget,
    int? commissionCut,
    String? hostName,
    String? hostAvatar,
    DateTime? updatedAt,
  }) {
    return HostEarningsModel(
      hostUserId: hostUserId ?? this.hostUserId,
      agencyId: agencyId ?? this.agencyId,
      totalDiamondsEarned: totalDiamondsEarned ?? this.totalDiamondsEarned,
      monthlyTarget: monthlyTarget ?? this.monthlyTarget,
      commissionCut: commissionCut ?? this.commissionCut,
      hostName: hostName ?? this.hostName,
      hostAvatar: hostAvatar ?? this.hostAvatar,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Immutable commission settlement entry stored in `/agencies/{agencyId}/payouts/{payoutId}`.
class AgencyPayoutModel {
  final String payoutId;
  final String agencyId;
  final String hostUserId;
  final String hostName;
  final int grossDiamonds;
  final int hostShareDiamonds;
  final int agencyCutDiamonds;
  final double commissionRate;
  final String status;
  final DateTime timestamp;

  const AgencyPayoutModel({
    required this.payoutId,
    required this.agencyId,
    required this.hostUserId,
    required this.grossDiamonds,
    required this.hostShareDiamonds,
    required this.agencyCutDiamonds,
    required this.commissionRate,
    required this.timestamp,
    this.hostName = 'Broadcaster',
    this.status = 'settled',
  });

  factory AgencyPayoutModel.fromMap(
    Map<String, dynamic> map, {
    String? docId,
  }) {
    return AgencyPayoutModel(
      payoutId: ((map['payoutId'] as String?) ?? docId ?? '').trim(),
      agencyId: ((map['agencyId'] as String?) ?? '').trim(),
      hostUserId: ((map['hostUserId'] as String?) ?? '').trim(),
      hostName: ((map['hostName'] as String?)?.trim().isNotEmpty == true)
          ? (map['hostName'] as String).trim()
          : 'Broadcaster',
      grossDiamonds: (map['grossDiamonds'] is num)
          ? (map['grossDiamonds'] as num).toInt()
          : 0,
      hostShareDiamonds: (map['hostShareDiamonds'] is num)
          ? (map['hostShareDiamonds'] as num).toInt()
          : 0,
      agencyCutDiamonds: (map['agencyCutDiamonds'] is num)
          ? (map['agencyCutDiamonds'] as num).toInt()
          : 0,
      commissionRate: (map['commissionRate'] is num)
          ? (map['commissionRate'] as num).toDouble()
          : 0.20,
      status: ((map['status'] as String?)?.trim().isNotEmpty == true)
          ? (map['status'] as String).trim()
          : 'settled',
      timestamp: _parseDateTime(map['timestamp'] ?? map['createdAt']),
    );
  }

  factory AgencyPayoutModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return AgencyPayoutModel.fromMap(data, docId: doc.id);
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'payoutId': payoutId,
      'agencyId': agencyId,
      'hostUserId': hostUserId,
      'hostName': hostName,
      'grossDiamonds': grossDiamonds,
      'hostShareDiamonds': hostShareDiamonds,
      'agencyCutDiamonds': agencyCutDiamonds,
      'commissionRate': commissionRate,
      'status': status,
      'timestamp': Timestamp.fromDate(timestamp),
    };
  }
}

class _EpochDateTime implements DateTime {
  const _EpochDateTime();
  DateTime get _inner => DateTime.fromMillisecondsSinceEpoch(0);
  @override
  DateTime add(Duration duration) => _inner.add(duration);
  @override
  int compareTo(DateTime other) => _inner.compareTo(other);
  @override
  int get day => _inner.day;
  @override
  Duration difference(DateTime other) => _inner.difference(other);
  @override
  int get hour => _inner.hour;
  @override
  bool isAfter(DateTime other) => _inner.isAfter(other);
  @override
  bool isAtSameMomentAs(DateTime other) => _inner.isAtSameMomentAs(other);
  @override
  bool isBefore(DateTime other) => _inner.isBefore(other);
  @override
  bool get isUtc => _inner.isUtc;
  @override
  int get microsecond => _inner.microsecond;
  @override
  int get microsecondsSinceEpoch => _inner.microsecondsSinceEpoch;
  @override
  int get millisecond => _inner.millisecond;
  @override
  int get millisecondsSinceEpoch => _inner.millisecondsSinceEpoch;
  @override
  int get minute => _inner.minute;
  @override
  int get month => _inner.month;
  @override
  int get second => _inner.second;
  @override
  DateTime subtract(Duration duration) => _inner.subtract(duration);
  @override
  String get timeZoneName => _inner.timeZoneName;
  @override
  Duration get timeZoneOffset => _inner.timeZoneOffset;
  @override
  String toIso8601String() => _inner.toIso8601String();
  @override
  DateTime toLocal() => _inner.toLocal();
  @override
  DateTime toUtc() => _inner.toUtc();
  @override
  int get weekday => _inner.weekday;
  @override
  int get year => _inner.year;
}
