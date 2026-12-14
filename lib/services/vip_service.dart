import 'gift_service.dart';
import 'room_backend_api.dart';

class VipTierEconomyInfo {
  final int tierLevel;
  final String tierKey;
  final String name;
  final List<String> perks;
  final int? coinPrice;
  final int? durationDays;
  final int? qualifyingRechargeCoins;
  final int? rechargeDurationDays;
  final bool pricingConfigured;
  final bool rechargeThresholdConfigured;

  const VipTierEconomyInfo({
    required this.tierLevel,
    required this.tierKey,
    required this.name,
    required this.perks,
    this.coinPrice,
    this.durationDays,
    this.qualifyingRechargeCoins,
    this.rechargeDurationDays,
    required this.pricingConfigured,
    required this.rechargeThresholdConfigured,
  });

  factory VipTierEconomyInfo.fromMap(Map<String, dynamic> map) {
    final rawPerks = map['perks'];
    final perks = rawPerks is List
        ? rawPerks.map((e) => e.toString()).toList()
        : const <String>[];
    return VipTierEconomyInfo(
      tierLevel: (map['tierLevel'] as num?)?.toInt() ?? 0,
      tierKey: (map['tierKey'] ?? 'none').toString(),
      name: (map['name'] ?? '').toString(),
      perks: perks,
      coinPrice: (map['coinPrice'] as num?)?.toInt(),
      durationDays: (map['durationDays'] as num?)?.toInt(),
      qualifyingRechargeCoins: (map['qualifyingRechargeCoins'] as num?)?.toInt(),
      rechargeDurationDays: (map['rechargeDurationDays'] as num?)?.toInt(),
      pricingConfigured: map['pricingConfigured'] == true,
      rechargeThresholdConfigured: map['rechargeThresholdConfigured'] == true,
    );
  }
}

class VipMembershipStatus {
  final bool isVip;
  final bool active;
  final bool isExpired;
  final String vipTier;
  final int tierLevel;
  final DateTime? vipExpiresAt;
  final DateTime? vipUpdatedAt;
  final String? vipSource;
  final int qualifyingRechargeCoins;

  const VipMembershipStatus({
    required this.isVip,
    required this.active,
    required this.isExpired,
    required this.vipTier,
    required this.tierLevel,
    this.vipExpiresAt,
    this.vipUpdatedAt,
    this.vipSource,
    required this.qualifyingRechargeCoins,
  });

  factory VipMembershipStatus.fromMap(Map<String, dynamic> map) {
    DateTime? parseIso(dynamic raw) {
      if (raw is String && raw.trim().isNotEmpty) {
        return DateTime.tryParse(raw.trim());
      }
      return null;
    }

    return VipMembershipStatus(
      isVip: map['isVip'] == true,
      active: map['active'] == true,
      isExpired: map['isExpired'] == true,
      vipTier: (map['vipTier'] ?? 'none').toString(),
      tierLevel: (map['tierLevel'] as num?)?.toInt() ?? 0,
      vipExpiresAt: parseIso(map['vipExpiresAt']),
      vipUpdatedAt: parseIso(map['vipUpdatedAt']),
      vipSource: map['vipSource'] as String?,
      qualifyingRechargeCoins: (map['qualifyingRechargeCoins'] as num?)?.toInt() ?? 0,
    );
  }
}

class VipClubStatePayload {
  final VipMembershipStatus membership;
  final bool pricingConfigured;
  final bool completePricingConfigured;
  final bool rechargeThresholdsConfigured;
  final bool completeRechargeThresholdsConfigured;
  final List<String> missingOwnerConfig;
  final List<VipTierEconomyInfo> tiers;

  const VipClubStatePayload({
    required this.membership,
    required this.pricingConfigured,
    required this.completePricingConfigured,
    required this.rechargeThresholdsConfigured,
    required this.completeRechargeThresholdsConfigured,
    required this.missingOwnerConfig,
    required this.tiers,
  });

  VipTierEconomyInfo? tierForLevel(int level) {
    for (final t in tiers) {
      if (t.tierLevel == level) return t;
    }
    return null;
  }

  factory VipClubStatePayload.fromMap(Map<String, dynamic> map) {
    final membershipMap = map['membership'] is Map
        ? Map<String, dynamic>.from(map['membership'] as Map)
        : const <String, dynamic>{};
    final rawMissing = map['missingOwnerConfig'];
    final missing = rawMissing is List
        ? rawMissing.map((e) => e.toString()).toList()
        : const <String>[];
    final rawTiers = map['tiers'];
    final tiers = rawTiers is List
        ? rawTiers
            .whereType<Map>()
            .map((e) => VipTierEconomyInfo.fromMap(Map<String, dynamic>.from(e)))
            .toList()
        : const <VipTierEconomyInfo>[];

    return VipClubStatePayload(
      membership: VipMembershipStatus.fromMap(membershipMap),
      pricingConfigured: map['pricingConfigured'] == true,
      completePricingConfigured: map['completePricingConfigured'] == true,
      rechargeThresholdsConfigured: map['rechargeThresholdsConfigured'] == true,
      completeRechargeThresholdsConfigured:
          map['completeRechargeThresholdsConfigured'] == true,
      missingOwnerConfig: missing,
      tiers: tiers,
    );
  }
}

class VipPurchaseReceipt {
  final String purchaseId;
  final String transactionId;
  final int tierLevel;
  final String vipTier;
  final String tierName;
  final int coinsPaid;
  final int durationDays;
  final int newCoins;
  final DateTime? vipExpiresAt;
  final String vipSource;
  final bool replayed;

  const VipPurchaseReceipt({
    required this.purchaseId,
    required this.transactionId,
    required this.tierLevel,
    required this.vipTier,
    required this.tierName,
    required this.coinsPaid,
    required this.durationDays,
    required this.newCoins,
    this.vipExpiresAt,
    required this.vipSource,
    required this.replayed,
  });

  factory VipPurchaseReceipt.fromMap(Map<String, dynamic> map) {
    final rawExp = map['vipExpiresAt'];
    final DateTime? exp =
        rawExp is String && rawExp.trim().isNotEmpty ? DateTime.tryParse(rawExp.trim()) : null;
    return VipPurchaseReceipt(
      purchaseId: (map['purchaseId'] ?? '').toString(),
      transactionId: (map['transactionId'] ?? '').toString(),
      tierLevel: (map['tierLevel'] as num?)?.toInt() ?? 0,
      vipTier: (map['vipTier'] ?? 'none').toString(),
      tierName: (map['tierName'] ?? '').toString(),
      coinsPaid: (map['coinsPaid'] as num?)?.toInt() ?? 0,
      durationDays: (map['durationDays'] as num?)?.toInt() ?? 0,
      newCoins: (map['newCoins'] as num?)?.toInt() ?? 0,
      vipExpiresAt: exp,
      vipSource: (map['vipSource'] ?? 'coin_purchase').toString(),
      replayed: map['replayed'] == true,
    );
  }
}

/// Server-authoritative client service for VOX LIVE VIP Club (Tiers 1–7).
/// All VIP pricing checks, coin deductions, recharge qualifications, and
/// memberships execute strictly via the authenticated Cloudflare Worker API.
class VipService {
  VipService({RoomBackendApi? roomApi}) : _roomApi = roomApi ?? RoomBackendApi();

  final RoomBackendApi _roomApi;

  Future<VipClubStatePayload> fetchVipStatus() async {
    final data = await _roomApi.get('/v1/vip/status');
    return VipClubStatePayload.fromMap(data);
  }

  Future<VipPurchaseReceipt> purchaseVipWithCoins({
    required int tierLevel,
    String? idempotencyKey,
  }) async {
    final attemptKey =
        (idempotencyKey != null && idempotencyKey.trim().length >= 16)
            ? idempotencyKey.trim()
            : GiftService.generateClientUuid();

    final data = await _roomApi.post(
      '/v1/vip/purchase',
      <String, dynamic>{
        'tierLevel': tierLevel,
        'idempotencyKey': attemptKey,
      },
    );
    return VipPurchaseReceipt.fromMap(data);
  }
}
