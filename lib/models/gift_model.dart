import 'package:material_ui/material_ui.dart';
import 'user_model.dart';

class GiftModel {
  final String id;
  final String name;
  final String icon;
  final String iconUrl;
  final String animationUrl;
  final int coinCost;
  final int diamondValue;
  final Color color;
  final bool isLucky;
  final String animationType;
  final String category; // 'popular', 'luxury', 'lucky', 'country', 'cp', 'customize'
  final List<int> availableMultipliers; // e.g. [10, 20, 50, 100, 200, 500, 1000]
  final bool premiumComboEffect; // Server-controlled per-gift setting: controls whether combo >= 10 shows premium effect
  final bool isBagEligible;
  final String notificationReach; // 'room' | 'country'
  final String description;
  final bool isActive;
  final bool isArchived;
  final int orderIndex;
  final String? countryCode;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? updatedBy;

  const GiftModel({
    String? id,
    String? giftId,
    String? name,
    String? giftName,
    String? icon,
    String? iconUrl,
    String? animationUrl,
    int? coinCost,
    int? coinPrice,
    int? coinsPrice,
    int? diamondValue,
    this.color = const Color(0xFF8A2BE2),
    this.isLucky = false,
    this.animationType = 'pop',
    this.category = 'popular',
    this.availableMultipliers = const [10, 20, 50, 100, 200, 500, 1000],
    this.premiumComboEffect = false,
    this.isBagEligible = true,
    this.notificationReach = 'room',
    this.description = '',
    this.isActive = true,
    this.isArchived = false,
    int? orderIndex,
    int? displayOrder,
    this.countryCode,
    this.createdAt,
    this.updatedAt,
    this.updatedBy,
  })  : assert(id != null || giftId != null, 'Either id or giftId must be provided'),
        assert(name != null || giftName != null, 'Either name or giftName must be provided'),
        id = id ?? giftId ?? '',
        name = name ?? giftName ?? '',
        icon = icon ?? (iconUrl != null && iconUrl != '' ? iconUrl : '🎁'),
        iconUrl = iconUrl ?? '',
        animationUrl = animationUrl ?? '',
        coinCost = coinCost ?? coinPrice ?? coinsPrice ?? 0,
        diamondValue = diamondValue ?? coinCost ?? coinPrice ?? coinsPrice ?? 0,
        orderIndex = orderIndex ?? displayOrder ?? 999;

  String get giftId => id;
  String get giftName => name;
  int get coinPrice => coinCost;
  int get coinsPrice => coinCost;
  int get displayOrder => orderIndex;

  GiftModel copyWith({
    String? name,
    String? icon,
    String? iconUrl,
    String? animationUrl,
    int? coinCost,
    int? diamondValue,
    Color? color,
    bool? isLucky,
    String? animationType,
    String? category,
    List<int>? availableMultipliers,
    bool? premiumComboEffect,
    bool? isBagEligible,
    String? notificationReach,
    String? description,
    bool? isActive,
    bool? isArchived,
    int? orderIndex,
    String? countryCode,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? updatedBy,
  }) {
    final nextCost = coinCost ?? this.coinCost;
    return GiftModel(
      id: id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      iconUrl: iconUrl ?? this.iconUrl,
      animationUrl: animationUrl ?? this.animationUrl,
      coinCost: nextCost,
      diamondValue: diamondValue ?? (coinCost != null ? nextCost : this.diamondValue),
      color: color ?? this.color,
      isLucky: isLucky ?? this.isLucky,
      animationType: animationType ?? this.animationType,
      category: category ?? this.category,
      availableMultipliers: availableMultipliers ?? this.availableMultipliers,
      premiumComboEffect: premiumComboEffect ?? this.premiumComboEffect,
      isBagEligible: isBagEligible ?? this.isBagEligible,
      notificationReach: notificationReach ?? this.notificationReach,
      description: description ?? this.description,
      isActive: isActive ?? this.isActive,
      isArchived: isArchived ?? this.isArchived,
      orderIndex: orderIndex ?? this.orderIndex,
      countryCode: countryCode ?? this.countryCode,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }

  static DateTime? _parseDateTime(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw);
    try {
      // Supports Firestore Timestamp .toDate() dynamically
      final dynamic converted = (raw as dynamic).toDate();
      if (converted is DateTime) return converted;
    } catch (_) {}
    return null;
  }

  factory GiftModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    final resolvedId = (map['giftId'] as String?) ?? (map['id'] as String?) ?? docId ?? '';
    final resolvedName = (map['giftName'] as String?) ?? (map['name'] as String?) ?? 'Gift';
    final rawPrice = map['coinPrice'] ?? map['coinCost'] ?? map['coinsPrice'] ?? 0;
    final parsedPrice = rawPrice is num ? rawPrice.toInt() : 0;
    final rawDiamond = map['diamondValue'];
    final parsedDiamond = rawDiamond is num ? rawDiamond.toInt() : parsedPrice;
    final resolvedIconUrl = (map['iconUrl'] as String?) ?? '';
    final resolvedIcon = (map['icon'] as String?)?.trim().isNotEmpty == true
        ? (map['icon'] as String).trim()
        : (resolvedIconUrl.isNotEmpty ? '🎁' : '🎁');
    final rawOrder = map['orderIndex'] ?? map['displayOrder'] ?? 999;
    final parsedOrder = rawOrder is num ? rawOrder.toInt() : 999;

    return GiftModel(
      id: resolvedId,
      name: resolvedName,
      icon: resolvedIcon,
      iconUrl: resolvedIconUrl,
      animationUrl: (map['animationUrl'] as String?) ?? '',
      coinCost: parsedPrice,
      diamondValue: parsedDiamond,
      color: map['color'] is int ? Color(map['color'] as int) : const Color(0xFF8A2BE2),
      isLucky: map['isLucky'] == true,
      animationType: (map['animationType'] as String?) ?? 'pop',
      category: ((map['category'] as String?) ?? 'popular').toLowerCase(),
      availableMultipliers: (map['availableMultipliers'] is List)
          ? (map['availableMultipliers'] as List)
              .whereType<num>()
              .map((n) => n.toInt())
              .toList()
          : const [10, 20, 50, 100, 200, 500, 1000],
      premiumComboEffect: map['premiumComboEffect'] == true,
      isBagEligible: map['isBagEligible'] != false,
      notificationReach: (map['notificationReach'] as String?) ?? 'room',
      description: (map['description'] as String?) ?? '',
      isActive: map['isActive'] != false,
      isArchived: map['isArchived'] == true,
      orderIndex: parsedOrder,
      countryCode: (map['countryCode'] as String?)?.trim().isNotEmpty == true
          ? (map['countryCode'] as String).trim().toUpperCase()
          : null,
      createdAt: _parseDateTime(map['createdAt']),
      updatedAt: _parseDateTime(map['updatedAt']),
      updatedBy: map['updatedBy'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'giftId': giftId,
      'id': id,
      'giftName': giftName,
      'name': name,
      'description': description,
      'coinPrice': coinPrice,
      'coinCost': coinCost,
      'diamondValue': diamondValue,
      'icon': icon,
      'iconUrl': iconUrl,
      'animationUrl': animationUrl,
      'isLucky': isLucky,
      'isActive': isActive,
      'isArchived': isArchived,
      'orderIndex': orderIndex,
      'displayOrder': orderIndex,
      if (countryCode != null) 'countryCode': countryCode,
      'animationType': animationType,
      'category': category,
      'premiumComboEffect': premiumComboEffect,
      'isBagEligible': isBagEligible,
      'notificationReach': notificationReach,
      if (updatedBy != null) 'updatedBy': updatedBy,
    };
  }
}

class GiftEvent {
  final String id;
  final GiftModel gift;
  final String giftName;
  final String iconUrl;
  final String animationUrl;
  final UserModel sender;
  final String recipientName;
  final int comboCount;
  final bool premiumComboEffectApplied;
  final bool isLucky;
  final int luckyMultiplier;
  final int luckyCoinsWon;
  final String? transactionId;
  final String? idempotencyKey;
  final DateTime timestamp;

  GiftEvent({
    required this.id,
    required this.gift,
    String? giftName,
    String? iconUrl,
    String? animationUrl,
    required this.sender,
    required this.recipientName,
    this.comboCount = 1,
    this.premiumComboEffectApplied = false,
    bool? isLucky,
    this.luckyMultiplier = 0,
    this.luckyCoinsWon = 0,
    this.transactionId,
    this.idempotencyKey,
    required this.timestamp,
  })  : giftName = giftName ?? gift.name,
        iconUrl = iconUrl ?? gift.iconUrl,
        animationUrl = animationUrl ?? gift.animationUrl,
        isLucky = isLucky ?? gift.isLucky;
}

class LuckyResult {
  final int multiplier; // 10, 20, 50, 100, 200, 500, 1000
  final int coinsWon; // Refund returned directly to coins balance!
  final GiftModel gift;
  final DateTime timestamp;

  LuckyResult({
    required this.multiplier,
    required this.coinsWon,
    required this.gift,
    required this.timestamp,
  });
}

final List<GiftModel> defaultGifts = [
  // 1. Popular Gifts
  GiftModel(id: 'rose', name: 'Red Rose', icon: '🌹', coinCost: 10, diamondValue: 10, category: 'popular', orderIndex: 1, description: 'Single crimson token of appreciation.', color: const Color(0xFFFF2E93)),
  GiftModel(id: 'mic', name: 'Golden Mic', icon: '🎙️', coinCost: 50, diamondValue: 50, category: 'popular', orderIndex: 2, description: 'Electrified broadcast stage microphone.', color: const Color(0xFFF59E0B)),
  GiftModel(id: 'heart', name: 'Love Pulse', icon: '💖', coinCost: 100, diamondValue: 100, category: 'popular', orderIndex: 3, description: 'Pulsing heart energy across armchair seats.', color: const Color(0xFFE91E63)),
  GiftModel(id: 'coffee', name: 'Espresso', icon: '☕', coinCost: 100, diamondValue: 100, category: 'popular', orderIndex: 4, description: 'Fresh brew for late night lounge stages.', color: const Color(0xFFD97706)),
  GiftModel(id: 'disco', name: 'Disco Ball', icon: '🪩', coinCost: 500, diamondValue: 500, category: 'popular', premiumComboEffect: true, orderIndex: 5, description: 'Mirror ball dazzling the 15-armchair room.', color: const Color(0xFF00E5FF)),

  // 2. Luxury Gifts
  GiftModel(id: 'car', name: 'Super Sports Car', icon: '🏎️', coinCost: 1000, diamondValue: 1000, category: 'luxury', premiumComboEffect: true, orderIndex: 6, description: 'Gold alloy supercar tearing down the chat.', color: const Color(0xFFFFD700)),
  GiftModel(id: 'supercar', name: 'Cyber Supercar', icon: '🏎️', coinCost: 5000, diamondValue: 5000, category: 'luxury', premiumComboEffect: true, notificationReach: 'country', orderIndex: 7, description: 'Cyan-neon cyber hypercar with country-wide broadcast.', color: const Color(0xFF00E5FF)),
  GiftModel(id: 'crown', name: 'Imperial Crown', icon: '👑', coinCost: 5000, diamondValue: 5000, category: 'luxury', premiumComboEffect: true, notificationReach: 'country', orderIndex: 8, description: 'Regal crown for the top broadcaster.', color: const Color(0xFFF59E0B)),
  GiftModel(id: 'rocket', name: 'Galactic Rocket', icon: '🚀', coinCost: 10000, diamondValue: 10000, category: 'luxury', premiumComboEffect: true, notificationReach: 'country', orderIndex: 9, description: 'Orbital booster blast with screen-shaking sound FX.', color: const Color(0xFFEC4899)),
  GiftModel(id: 'dragon', name: 'Golden Dragon', icon: '🐉', coinCost: 20000, diamondValue: 20000, category: 'luxury', premiumComboEffect: true, notificationReach: 'country', orderIndex: 10, description: 'Mythic golden dragon soaring through the room.', color: const Color(0xFF8A2BE2)),
  GiftModel(id: 'yacht', name: 'Royal Yacht', icon: '🛥️', coinCost: 30000, diamondValue: 30000, category: 'luxury', premiumComboEffect: true, notificationReach: 'country', orderIndex: 11, description: 'Sovereign twin-deck mega yacht with ocean wake.', color: const Color(0xFF38BDF8)),
  GiftModel(id: 'sovereign_crown', name: 'Sovereign Crown', icon: '👑', coinCost: 50000, diamondValue: 50000, category: 'luxury', premiumComboEffect: true, notificationReach: 'country', orderIndex: 12, description: 'The highest imperial honour in VOX LIVE.', color: const Color(0xFFF59E0B)),

  // 3. Lucky Gifts (10x to 1000x Return into Coins)
  GiftModel(id: 'lucky_dice', name: 'Lucky Dice (10x-1000x)', icon: '🎲', coinCost: 20, diamondValue: 20, category: 'lucky', isLucky: true, orderIndex: 13, description: 'Roll 10x-1000x multiplier coin payout.', color: const Color(0xFF00E5FF)),
  GiftModel(id: 'lucky_clover', name: 'Lucky Clover (10x-1000x)', icon: '🍀', coinCost: 100, diamondValue: 100, category: 'lucky', isLucky: true, orderIndex: 14, description: 'Four-leaf charm with high win odds.', color: const Color(0xFF10B981)),
  GiftModel(id: 'lucky_chest', name: 'Treasure Chest (10x-1000x)', icon: '💎', coinCost: 500, diamondValue: 500, category: 'lucky', isLucky: true, premiumComboEffect: true, orderIndex: 15, description: 'Sunken vault bursting with lucky multipliers.', color: const Color(0xFF3B82F6)),
  GiftModel(id: 'lucky_box', name: 'Mystery Box (10x-1000x)', icon: '🎁', coinCost: 500, diamondValue: 500, category: 'lucky', isLucky: true, premiumComboEffect: true, orderIndex: 16, description: 'Surprise crate containing coins or diamonds.', color: const Color(0xFFF59E0B)),
  GiftModel(id: 'lucky_phoenix', name: 'Golden Phoenix (10x-1000x)', icon: '🔥', coinCost: 2000, diamondValue: 2000, category: 'lucky', isLucky: true, premiumComboEffect: true, notificationReach: 'country', orderIndex: 17, description: 'Flaming phoenix with top-tier 1000x jackpot.', color: const Color(0xFFEF4444)),

  // 4. Country Gifts
  GiftModel(id: 'falcon', name: 'Falcon of Arabia', icon: '🦅', coinCost: 800, diamondValue: 800, category: 'country', countryCode: 'AE', premiumComboEffect: true, notificationReach: 'country', orderIndex: 18, description: 'Royal falcon of the desert.', color: const Color(0xFFF59E0B)),
  GiftModel(id: 'crescent_star', name: 'Crescent & Star', icon: '🌙', coinCost: 1200, diamondValue: 1200, category: 'country', countryCode: 'PK', premiumComboEffect: true, notificationReach: 'country', orderIndex: 19, description: 'Luminescent national heritage crescent.', color: const Color(0xFF10B981)),
  GiftModel(id: 'royal_taj', name: 'Royal Taj', icon: '🕌', coinCost: 2500, diamondValue: 2500, category: 'country', countryCode: 'IN', premiumComboEffect: true, notificationReach: 'country', orderIndex: 20, description: 'Imperial marble monument with lights.', color: const Color(0xFF00E5FF)),
  GiftModel(id: 'desert_caravan', name: 'Desert Caravan', icon: '🐪', coinCost: 3500, diamondValue: 3500, category: 'country', countryCode: 'SA', premiumComboEffect: true, notificationReach: 'country', orderIndex: 21, description: 'Golden sand spice caravan.', color: const Color(0xFFD97706)),

  // 5. CP (Couple & Romance) Gifts
  GiftModel(id: 'cupid_arrow', name: "Cupid's Arrow", icon: '🏹', coinCost: 600, diamondValue: 600, category: 'cp', orderIndex: 22, description: 'Golden arrow linking two soulmates on stage.', color: const Color(0xFFFF2E93)),
  GiftModel(id: 'cp_ring', name: 'Soulmate Ring', icon: '💍', coinCost: 1500, diamondValue: 1500, category: 'cp', premiumComboEffect: true, orderIndex: 23, description: 'Twin diamond bands with eternal glow.', color: const Color(0xFFC084FC)),
  GiftModel(id: 'cp_eternal_heart', name: 'Eternal Heart', icon: '💝', coinCost: 3000, diamondValue: 3000, category: 'cp', premiumComboEffect: true, notificationReach: 'country', orderIndex: 24, description: 'Ruby heart pulsing across the global feed.', color: const Color(0xFFEC4899)),
  GiftModel(id: 'cp_romance_carriage', name: 'Romance Carriage', icon: '🎠', coinCost: 8000, diamondValue: 8000, category: 'cp', premiumComboEffect: true, notificationReach: 'country', orderIndex: 25, description: 'Fairy tale crystal carriage with white stallions.', color: const Color(0xFFF43F5E)),

  // 6. Customize Gifts
  GiftModel(id: 'fireworks', name: 'Celebration Fireworks', icon: '🎆', coinCost: 1000, diamondValue: 1000, category: 'customize', premiumComboEffect: true, orderIndex: 26, description: 'Multi-burst pyrotechnic blast over the lounge.', color: const Color(0xFFF59E0B)),
  GiftModel(id: 'custom_neon_sign', name: 'Custom Neon Sign', icon: '✨', coinCost: 2000, diamondValue: 2000, category: 'customize', premiumComboEffect: true, notificationReach: 'country', orderIndex: 27, description: 'Host name illuminated in glowing neon tubes.', color: const Color(0xFF00E5FF)),
  GiftModel(id: 'custom_spotlight', name: 'Broadcaster Spotlight', icon: '🔦', coinCost: 5000, diamondValue: 5000, category: 'customize', premiumComboEffect: true, notificationReach: 'country', orderIndex: 28, description: 'Focus high-intensity searchlights on the speaker.', color: const Color(0xFF8A2BE2)),
];
