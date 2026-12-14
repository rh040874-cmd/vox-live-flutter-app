import 'package:material_ui/material_ui.dart';
import '../data/iso_countries.dart';

class SpecialBadge {
  final String id;
  final String name;
  final String icon;
  final String description;
  final Color color;
  final String grantedBy;
  final String grantedAt;

  const SpecialBadge({
    required this.id,
    required this.name,
    required this.icon,
    required this.description,
    required this.color,
    this.grantedBy = 'Platform Admin',
    required this.grantedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'icon': icon,
      'description': description,
      'color': color.toARGB32(),
      'grantedBy': grantedBy,
      'grantedAt': grantedAt,
    };
  }

  factory SpecialBadge.fromMap(Map<String, dynamic> map) {
    return SpecialBadge(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      icon: map['icon'] ?? '🏅',
      description: map['description'] ?? '',
      color: Color(map['color'] is int ? map['color'] : 0xFFF59E0B),
      grantedBy: map['grantedBy'] ?? 'Platform Admin',
      grantedAt: map['grantedAt'] ?? '',
    );
  }
}

class UserModel {
  final String id;
  final String numericId;
  final String name;
  final String? email;
  final String avatar;
  final String coverImage;
  final String bio;
  final int coins;
  final int diamonds;
  final int level;          // Wealth / Giver Level (Default: 1)
  final int userExp;        // Experience Points (1 Coin = 1 XP)
  final int nextLevelExp;   // Experience threshold for next level
  final int charmLevel;     // Broadcaster / Charm Level
  final int activeDays;     // Active Days Counter
  final String gender;      // 'male', 'female', 'other'
  final int age;
  final bool isVip;
  final String vipTier;     // 'none', 'vip1'..'vip7'
  final int vipLevel;       // 0..7
  final DateTime? vipExpiresAt;
  final DateTime? vipUpdatedAt;
  final String? vipSource;  // 'coin_purchase', 'verified_recharge', 'owner_grant'
  final int vipQualifyingRechargeCoins;
  final String avatarFrame;
  final String location;
  final String? countryCode;
  final String? countryName;
  final int friendsCount;
  final int followingCount;
  final int followersCount;
  final bool isOwner;       // Platform Owner / Admin privilege
  final String role;        // 'user', 'moderator', 'admin', 'super_admin'
  final String status;      // 'active', 'suspended', 'banned', 'deleted'
  final bool isBanned;
  final bool isSuspended;
  final String? banReason;
  final String? banDuration; // '1h', '24h', '7d', 'permanent'
  final DateTime? banExpiresAt;
  final String? activeBanId;
  final bool isAgencyMember;
  final String? agencyId;
  final String? agencyName;
  final String? entranceEffect;
  final String? equippedVehicle;
  final String? equippedBackground;
  final String activeBubbleId;

  // Profile Cards & Social Status
  final String supportRank;
  final String topSupporterName;
  final String topSupporterAvatar;
  final int topSupporterCoins;
  final String guardianName;
  final String guardianAvatar;
  final int guardianDaysRemaining;
  final String cpPartnerName;
  final String cpPartnerAvatar;
  final int cpLevel;
  final int cpDays;
  final Map<String, int> giftWall;
  final List<SpecialBadge> specialBadges;

  UserModel({
    required this.id,
    required this.numericId,
    required this.name,
    this.email,
    required this.avatar,
    this.coverImage = 'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=800&auto=format&fit=crop&q=80',
    this.bio = 'New voice lounge member 🎙️✨',
    this.coins = 0,
    this.diamonds = 0,
    this.level = 1,
    this.userExp = 0,
    this.nextLevelExp = 1000,
    this.charmLevel = 1,
    this.activeDays = 1,
    this.gender = 'male',
    this.age = 18, // Aligned with RegistrationValidation.defaultRegistrationAge
    this.isVip = false,
    this.vipTier = 'none',
    this.vipLevel = 0,
    this.vipExpiresAt,
    this.vipUpdatedAt,
    this.vipSource,
    this.vipQualifyingRechargeCoins = 0,
    this.avatarFrame = 'default_frame',
    this.location = 'Global Lounge',
    this.countryCode,
    this.countryName,
    this.friendsCount = 0,
    this.followingCount = 0,
    this.followersCount = 0,
    this.isOwner = false,
    this.role = 'user',
    this.status = 'active',
    this.isBanned = false,
    this.isSuspended = false,
    this.banReason,
    this.banDuration,
    this.banExpiresAt,
    this.activeBanId,
    this.isAgencyMember = false,
    this.agencyId,
    this.agencyName,
    this.entranceEffect,
    this.equippedVehicle,
    this.equippedBackground,
    this.activeBubbleId = 'default_bubble',
    this.supportRank = 'Member',
    this.topSupporterName = 'None',
    this.topSupporterAvatar = 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=150',
    this.topSupporterCoins = 0,
    this.guardianName = 'None',
    this.guardianAvatar = 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=150',
    this.guardianDaysRemaining = 0,
    this.cpPartnerName = 'None',
    this.cpPartnerAvatar = 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=150',
    this.cpLevel = 0,
    this.cpDays = 0,
    this.giftWall = const {},
    this.specialBadges = const [],
  });

  /// Canonical ISO-3166 resolution without fabricating a country for legacy unset users.
  ({String code, String name, String flag, bool isKnown}) get resolvedCountry =>
      IsoCountries.resolveDisplay(countryCode, legacyName: countryName);

  String get countryFlagEmoji =>
      (countryCode != null && countryCode!.trim().isNotEmpty)
          ? IsoCountries.flagForCode(countryCode)
          : '';

  /// Returns true when the account has an active permanent ban or unexpired timed suspension.
  bool get isCurrentlyBanned {
    final normalizedStatus = status.trim().toLowerCase();
    if (normalizedStatus == 'deleted') return true;
    final hasBanFlag = isBanned ||
        isSuspended ||
        normalizedStatus == 'banned' ||
        normalizedStatus == 'suspended';
    if (!hasBanFlag) return false;
    if (banDuration == 'permanent' || normalizedStatus == 'banned' && banExpiresAt == null) {
      return true;
    }
    if (banExpiresAt != null) {
      return banExpiresAt!.isAfter(DateTime.now());
    }
    return true;
  }

  /// An agency is shown as verified only when membership is active and a real
  /// non-empty agency name is present in the account profile.
  bool get hasVerifiedAgency =>
      isAgencyMember &&
      (agencyId?.trim().isNotEmpty ?? false) &&
      (agencyName?.trim().isNotEmpty ?? false);

  /// VIP 4+ grants anti-kick in public rooms; VIP 7 grants it in all rooms.
  bool get hasPublicRoomAntiKickProtection => activeVipTierLevel >= 4;

  bool get hasUniversalAntiKickProtection => activeVipTierLevel >= 7;

  /// Authoritative non-expired standard VIP 1-7 status check.
  bool get hasActiveVip {
    if (!isVip) return false;
    final lower = vipTier.trim().toLowerCase();
    if (lower.isEmpty || lower == 'none' || lower == '0' || lower.contains('svip')) {
      return false;
    }
    if (vipExpiresAt != null && !vipExpiresAt!.isAfter(DateTime.now())) {
      return false;
    }
    return true;
  }

  /// Resolves active VIP numeric tier 1-7 (0 when inactive, expired, or none).
  int get activeVipTierLevel {
    if (!hasActiveVip) return 0;
    if (vipLevel >= 1 && vipLevel <= 7) return vipLevel;
    final raw = vipTier.trim().toLowerCase();
    if (raw.contains('bronze') || raw == 'vip1' || raw == 'vip_1' || raw == '1') return 1;
    if (raw.contains('silver') || raw == 'vip2' || raw == 'vip_2' || raw == '2') return 2;
    if (raw.contains('gold') || raw == 'vip3' || raw == 'vip_3' || raw == '3') return 3;
    if (raw.contains('platinum') || raw == 'vip4' || raw == 'vip_4' || raw == '4') return 4;
    if (raw.contains('diamond') || raw == 'vip5' || raw == 'vip_5' || raw == '5') return 5;
    if (raw.contains('crown') || raw == 'vip6' || raw == 'vip_6' || raw == '6') return 6;
    if (raw.contains('sovereign') || raw.contains('royal') || raw == 'vip7' || raw == 'vip_7' || raw == '7') {
      return 7;
    }
    return 1;
  }

  /// Factory placeholder for unauthenticated / initial guest state
  factory UserModel.initialGuest() {
    return UserModel(
      id: 'guest',
      numericId: '000000',
      name: 'Guest User',
      avatar: 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=240',
      bio: 'Sign in to participate in audio rooms and live chat',
      coins: 0,
      diamonds: 0,
      level: 1,
      isOwner: false,
    );
  }

  /// Serialization for Cloud Firestore users/{uid}
  Map<String, dynamic> toMap() {
    final normalizedCode = IsoCountries.normalizeCode(countryCode);
    final resolvedMeta = normalizedCode.isNotEmpty ? IsoCountries.findByCode(normalizedCode) : null;
    return {
      'id': id,
      'numericId': numericId,
      'name': name,
      if (email != null) 'email': email,
      'avatar': avatar,
      'coverImage': coverImage,
      'bio': bio,
      'coins': coins,
      'diamonds': diamonds,
      'level': level,
      'userExp': userExp,
      'nextLevelExp': nextLevelExp,
      'charmLevel': charmLevel,
      'activeDays': activeDays,
      'gender': gender,
      'age': age,
      'isVip': isVip,
      'vipTier': vipTier,
      'vipLevel': vipLevel,
      if (vipExpiresAt != null) 'vipExpiresAt': vipExpiresAt!.toIso8601String(),
      if (vipUpdatedAt != null) 'vipUpdatedAt': vipUpdatedAt!.toIso8601String(),
      if (vipSource != null) 'vipSource': vipSource,
      'vipQualifyingRechargeCoins': vipQualifyingRechargeCoins,
      'avatarFrame': avatarFrame,
      'location': location,
      if (resolvedMeta != null) ...{
        'countryCode': resolvedMeta.code,
        'countryName': resolvedMeta.name,
        'countryFlag': resolvedMeta.flagEmoji,
      },
      'friendsCount': friendsCount,
      'followingCount': followingCount,
      'followersCount': followersCount,
      'isOwner': isOwner,
      'role': role,
      'status': status,
      'isBanned': isBanned,
      'isSuspended': isSuspended,
      if (banReason != null) 'banReason': banReason,
      if (banDuration != null) 'banDuration': banDuration,
      if (banExpiresAt != null) 'banExpiresAt': banExpiresAt!.toIso8601String(),
      if (activeBanId != null) 'activeBanId': activeBanId,
      'isAgencyMember': isAgencyMember,
      if (agencyId != null) 'agencyId': agencyId,
      if (agencyName != null) 'agencyName': agencyName,
      if (entranceEffect != null) 'entranceEffect': entranceEffect,
      if (equippedVehicle != null) 'equippedVehicle': equippedVehicle,
      if (equippedBackground != null) 'equippedBackground': equippedBackground,
      'activeBubbleId': activeBubbleId,
      'supportRank': supportRank,
      'topSupporterName': topSupporterName,
      'topSupporterAvatar': topSupporterAvatar,
      'topSupporterCoins': topSupporterCoins,
      'guardianName': guardianName,
      'guardianAvatar': guardianAvatar,
      'guardianDaysRemaining': guardianDaysRemaining,
      'cpPartnerName': cpPartnerName,
      'cpPartnerAvatar': cpPartnerAvatar,
      'cpLevel': cpLevel,
      'cpDays': cpDays,
      'giftWall': giftWall,
      'specialBadges': specialBadges.map((b) => b.toMap()).toList(),
    };
  }

  /// Deserialization from Cloud Firestore users/{uid}
  factory UserModel.fromMap(String docId, Map<String, dynamic> data) {
    Map<String, int> parsedGiftWall = {};
    if (data['giftWall'] is Map) {
      (data['giftWall'] as Map).forEach((k, v) {
        if (v is num) {
          parsedGiftWall[k.toString()] = v.toInt();
        }
      });
    }

    List<SpecialBadge> parsedBadges = [];
    if (data['specialBadges'] is List) {
      for (final item in (data['specialBadges'] as List)) {
        if (item is Map<String, dynamic>) {
          parsedBadges.add(SpecialBadge.fromMap(item));
        }
      }
    }

    DateTime? parseOptDate(dynamic rawVal) {
      if (rawVal is DateTime) return rawVal;
      if (rawVal is String && rawVal.trim().isNotEmpty) {
        return DateTime.tryParse(rawVal.trim());
      }
      if (rawVal is int) {
        return DateTime.fromMillisecondsSinceEpoch(rawVal);
      }
      if (rawVal != null) {
        try {
          final dynamic dt = (rawVal as dynamic).toDate();
          if (dt is DateTime) return dt;
        } catch (_) {}
      }
      return null;
    }

    final DateTime? parsedBanExpiresAt = parseOptDate(data['banExpiresAt']);
    final DateTime? parsedVipExpiresAt = parseOptDate(data['vipExpiresAt']);
    final DateTime? parsedVipUpdatedAt = parseOptDate(data['vipUpdatedAt']);

    return UserModel(
      id: docId,
      numericId: (data['numericId'] ?? docId.hashCode.abs().toString().padLeft(6, '0').substring(0, 6)).toString(),
      name: data['name'] ?? 'User_${docId.substring(0, 4)}',
      email: data['email'] as String?,
      avatar: data['avatar'] ?? 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=240',
      coverImage: data['coverImage'] ?? 'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=800&auto=format&fit=crop&q=80',
      bio: data['bio'] ?? 'Live voice host & enthusiast 🎙️✨',
      coins: (data['coins'] is num) ? (data['coins'] as num).toInt() : 0,
      diamonds: (data['diamonds'] is num) ? (data['diamonds'] as num).toInt() : 0,
      level: (data['level'] is num) ? (data['level'] as num).toInt() : 1,
      userExp: (data['userExp'] is num) ? (data['userExp'] as num).toInt() : 0,
      nextLevelExp: (data['nextLevelExp'] is num) ? (data['nextLevelExp'] as num).toInt() : 1000,
      charmLevel: (data['charmLevel'] is num) ? (data['charmLevel'] as num).toInt() : 1,
      activeDays: (data['activeDays'] is num) ? (data['activeDays'] as num).toInt() : 1,
      gender: data['gender'] ?? 'male',
      age: (data['age'] is num) ? (data['age'] as num).toInt() : 18,
      isVip: data['isVip'] == true,
      vipTier: data['vipTier'] ?? 'none',
      vipLevel: (data['vipLevel'] is num) ? (data['vipLevel'] as num).toInt() : 0,
      vipExpiresAt: parsedVipExpiresAt,
      vipUpdatedAt: parsedVipUpdatedAt,
      vipSource: data['vipSource'] as String?,
      vipQualifyingRechargeCoins: (data['vipQualifyingRechargeCoins'] is num)
          ? (data['vipQualifyingRechargeCoins'] as num).toInt()
          : 0,
      avatarFrame: data['avatarFrame'] ?? 'default_frame',
      location: data['location'] ?? 'Global Lounge',
      countryCode: (data['countryCode'] as String?)?.trim().isNotEmpty == true
          ? IsoCountries.normalizeCode(data['countryCode'] as String)
          : null,
      countryName: (data['countryName'] as String?)?.trim().isNotEmpty == true
          ? (data['countryName'] as String).trim()
          : null,
      friendsCount: (data['friendsCount'] is num) ? (data['friendsCount'] as num).toInt() : 0,
      followingCount: (data['followingCount'] is num) ? (data['followingCount'] as num).toInt() : 0,
      followersCount: (data['followersCount'] is num) ? (data['followersCount'] as num).toInt() : 0,
      isOwner: data['isOwner'] == true,
      role: (data['role'] as String?)?.trim().isNotEmpty == true ? (data['role'] as String).trim() : 'user',
      status: (data['status'] as String?)?.trim().isNotEmpty == true ? (data['status'] as String).trim() : 'active',
      isBanned: data['isBanned'] == true,
      isSuspended: data['isSuspended'] == true,
      banReason: data['banReason'] as String?,
      banDuration: data['banDuration'] as String?,
      banExpiresAt: parsedBanExpiresAt,
      activeBanId: data['activeBanId'] as String?,
      isAgencyMember: data['isAgencyMember'] == true,
      agencyId: (data['agencyId'] as String?)?.trim().isNotEmpty == true
          ? (data['agencyId'] as String).trim()
          : null,
      agencyName: data['agencyName'] as String?,
      entranceEffect: data['entranceEffect'] as String?,
      equippedVehicle: data['equippedVehicle'] as String?,
      equippedBackground: data['equippedBackground'] as String?,
      activeBubbleId: (data['activeBubbleId'] as String?)?.trim().isNotEmpty == true
          ? (data['activeBubbleId'] as String).trim()
          : 'default_bubble',
      supportRank: data['supportRank'] ?? 'Member',
      topSupporterName: data['topSupporterName'] ?? 'None',
      topSupporterAvatar: data['topSupporterAvatar'] ?? 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=150',
      topSupporterCoins: (data['topSupporterCoins'] is num) ? (data['topSupporterCoins'] as num).toInt() : 0,
      guardianName: data['guardianName'] ?? 'None',
      guardianAvatar: data['guardianAvatar'] ?? 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=150',
      guardianDaysRemaining: (data['guardianDaysRemaining'] is num) ? (data['guardianDaysRemaining'] as num).toInt() : 0,
      cpPartnerName: data['cpPartnerName'] ?? 'None',
      cpPartnerAvatar: data['cpPartnerAvatar'] ?? 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=150',
      cpLevel: (data['cpLevel'] is num) ? (data['cpLevel'] as num).toInt() : 0,
      cpDays: (data['cpDays'] is num) ? (data['cpDays'] as num).toInt() : 0,
      giftWall: parsedGiftWall,
      specialBadges: parsedBadges,
    );
  }

  UserModel copyWith({
    String? id,
    String? numericId,
    String? name,
    String? email,
    bool clearEmail = false,
    String? avatar,
    String? coverImage,
    String? bio,
    int? coins,
    int? diamonds,
    int? level,
    int? userExp,
    int? nextLevelExp,
    int? charmLevel,
    int? activeDays,
    String? gender,
    int? age,
    bool? isVip,
    String? vipTier,
    int? vipLevel,
    DateTime? vipExpiresAt,
    bool clearVipExpiresAt = false,
    DateTime? vipUpdatedAt,
    bool clearVipUpdatedAt = false,
    String? vipSource,
    bool clearVipSource = false,
    int? vipQualifyingRechargeCoins,
    String? avatarFrame,
    String? location,
    String? countryCode,
    bool clearCountryCode = false,
    String? countryName,
    bool clearCountryName = false,
    int? friendsCount,
    int? followingCount,
    int? followersCount,
    bool? isOwner,
    String? role,
    String? status,
    bool? isBanned,
    bool? isSuspended,
    String? banReason,
    bool clearBanReason = false,
    String? banDuration,
    bool clearBanDuration = false,
    DateTime? banExpiresAt,
    bool clearBanExpiresAt = false,
    String? activeBanId,
    bool clearActiveBanId = false,
    bool? isAgencyMember,
    String? agencyId,
    bool clearAgencyId = false,
    String? agencyName,
    bool clearAgencyName = false,
    String? entranceEffect,
    bool clearEntranceEffect = false,
    String? equippedVehicle,
    bool clearEquippedVehicle = false,
    String? equippedBackground,
    bool clearEquippedBackground = false,
    String? activeBubbleId,
    String? supportRank,
    String? topSupporterName,
    String? topSupporterAvatar,
    int? topSupporterCoins,
    String? guardianName,
    String? guardianAvatar,
    int? guardianDaysRemaining,
    String? cpPartnerName,
    String? cpPartnerAvatar,
    int? cpLevel,
    int? cpDays,
    Map<String, int>? giftWall,
    List<SpecialBadge>? specialBadges,
  }) {
    return UserModel(
      id: id ?? this.id,
      numericId: numericId ?? this.numericId,
      name: name ?? this.name,
      email: clearEmail ? null : (email ?? this.email),
      avatar: avatar ?? this.avatar,
      coverImage: coverImage ?? this.coverImage,
      bio: bio ?? this.bio,
      coins: coins ?? this.coins,
      diamonds: diamonds ?? this.diamonds,
      level: level ?? this.level,
      userExp: userExp ?? this.userExp,
      nextLevelExp: nextLevelExp ?? this.nextLevelExp,
      charmLevel: charmLevel ?? this.charmLevel,
      activeDays: activeDays ?? this.activeDays,
      gender: gender ?? this.gender,
      age: age ?? this.age,
      isVip: isVip ?? this.isVip,
      vipTier: vipTier ?? this.vipTier,
      vipLevel: vipLevel ?? this.vipLevel,
      vipExpiresAt: clearVipExpiresAt ? null : (vipExpiresAt ?? this.vipExpiresAt),
      vipUpdatedAt: clearVipUpdatedAt ? null : (vipUpdatedAt ?? this.vipUpdatedAt),
      vipSource: clearVipSource ? null : (vipSource ?? this.vipSource),
      vipQualifyingRechargeCoins:
          vipQualifyingRechargeCoins ?? this.vipQualifyingRechargeCoins,
      avatarFrame: avatarFrame ?? this.avatarFrame,
      location: location ?? this.location,
      countryCode: clearCountryCode ? null : (countryCode ?? this.countryCode),
      countryName: clearCountryName ? null : (countryName ?? this.countryName),
      friendsCount: friendsCount ?? this.friendsCount,
      followingCount: followingCount ?? this.followingCount,
      followersCount: followersCount ?? this.followersCount,
      isOwner: isOwner ?? this.isOwner,
      role: role ?? this.role,
      status: status ?? this.status,
      isBanned: isBanned ?? this.isBanned,
      isSuspended: isSuspended ?? this.isSuspended,
      banReason: clearBanReason ? null : (banReason ?? this.banReason),
      banDuration: clearBanDuration ? null : (banDuration ?? this.banDuration),
      banExpiresAt: clearBanExpiresAt ? null : (banExpiresAt ?? this.banExpiresAt),
      activeBanId: clearActiveBanId ? null : (activeBanId ?? this.activeBanId),
      isAgencyMember: isAgencyMember ?? this.isAgencyMember,
      agencyId: clearAgencyId ? null : (agencyId ?? this.agencyId),
      agencyName: clearAgencyName ? null : (agencyName ?? this.agencyName),
      entranceEffect: clearEntranceEffect ? null : (entranceEffect ?? this.entranceEffect),
      equippedVehicle: clearEquippedVehicle ? null : (equippedVehicle ?? this.equippedVehicle),
      equippedBackground: clearEquippedBackground ? null : (equippedBackground ?? this.equippedBackground),
      activeBubbleId: activeBubbleId ?? this.activeBubbleId,
      supportRank: supportRank ?? this.supportRank,
      topSupporterName: topSupporterName ?? this.topSupporterName,
      topSupporterAvatar: topSupporterAvatar ?? this.topSupporterAvatar,
      topSupporterCoins: topSupporterCoins ?? this.topSupporterCoins,
      guardianName: guardianName ?? this.guardianName,
      guardianAvatar: guardianAvatar ?? this.guardianAvatar,
      guardianDaysRemaining: guardianDaysRemaining ?? this.guardianDaysRemaining,
      cpPartnerName: cpPartnerName ?? this.cpPartnerName,
      cpPartnerAvatar: cpPartnerAvatar ?? this.cpPartnerAvatar,
      cpLevel: cpLevel ?? this.cpLevel,
      cpDays: cpDays ?? this.cpDays,
      giftWall: giftWall ?? this.giftWall,
      specialBadges: specialBadges ?? this.specialBadges,
    );
  }
}
