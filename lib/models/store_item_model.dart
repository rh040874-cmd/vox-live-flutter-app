import 'package:cloud_firestore/cloud_firestore.dart';

/// Store item types supported by the Outfit Store & Voice Room UI.
abstract class StoreItemTypes {
  static const String frame = 'frame';
  static const String bubble = 'bubble';
  static const String entryEffect = 'entry_effect';
}

/// Cosmetic item offered in the VOX LIVE Outfit & Effects Store.
class StoreItemModel {
  final String itemId;
  final String itemName;
  final String itemType; // 'frame', 'bubble', 'entry_effect'
  final int price;
  final int durationDays;
  final String imageUrl;
  final String description;
  final int primaryColorValue;
  final int secondaryColorValue;
  final String badgeEmoji;

  const StoreItemModel({
    required this.itemId,
    required this.itemName,
    required this.itemType,
    required this.price,
    required this.durationDays,
    required this.imageUrl,
    this.description = '',
    this.primaryColorValue = 0xFF8A2BE2,
    this.secondaryColorValue = 0xFF00E5FF,
    this.badgeEmoji = '✨',
  });

  factory StoreItemModel.fromMap(
    Map<String, dynamic> map, {
    String? docId,
  }) {
    final rawType = ((map['itemType'] ?? map['category']) as String?)?.trim() ?? StoreItemTypes.frame;
    final normalizedType = rawType == 'effect' ? StoreItemTypes.entryEffect : rawType;

    return StoreItemModel(
      itemId: ((map['itemId'] ?? map['id']) as String? ?? docId ?? '').trim(),
      itemName: ((map['itemName'] ?? map['name']) as String? ?? 'Cosmetic Item').trim(),
      itemType: normalizedType,
      price: (map['price'] is num) ? (map['price'] as num).toInt() : 0,
      durationDays: (map['durationDays'] is num)
          ? (map['durationDays'] as num).toInt()
          : 7,
      imageUrl: (map['imageUrl'] as String?)?.trim() ?? '',
      description: (map['description'] as String?)?.trim() ?? '',
      primaryColorValue: (map['primaryColorValue'] is num)
          ? (map['primaryColorValue'] as num).toInt()
          : 0xFF8A2BE2,
      secondaryColorValue: (map['secondaryColorValue'] is num)
          ? (map['secondaryColorValue'] as num).toInt()
          : 0xFF00E5FF,
      badgeEmoji: (map['badgeEmoji'] as String?)?.trim().isNotEmpty == true
          ? (map['badgeEmoji'] as String).trim()
          : '✨',
    );
  }

  factory StoreItemModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return StoreItemModel.fromMap(data, docId: doc.id);
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'itemId': itemId,
      'itemName': itemName,
      'itemType': itemType,
      'price': price,
      'durationDays': durationDays,
      'imageUrl': imageUrl,
      if (description.isNotEmpty) 'description': description,
      'primaryColorValue': primaryColorValue,
      'secondaryColorValue': secondaryColorValue,
      'badgeEmoji': badgeEmoji,
    };
  }
}

/// Real-time cosmetic inventory and equipped cosmetic slots for a user under `/userInventory/{userId}`.
class UserInventoryModel {
  final String userId;
  final List<String> ownedItems;
  final String activeFrameId;
  final String activeBubbleId;
  final String activeEntryEffectId;
  final Map<String, DateTime> expiryMap;

  const UserInventoryModel({
    required this.userId,
    required this.ownedItems,
    required this.activeFrameId,
    required this.activeBubbleId,
    this.activeEntryEffectId = '',
    required this.expiryMap,
  });

  factory UserInventoryModel.empty(String userId) {
    return UserInventoryModel(
      userId: userId,
      ownedItems: const <String>[],
      activeFrameId: 'default_frame',
      activeBubbleId: 'default_bubble',
      activeEntryEffectId: '',
      expiryMap: const <String, DateTime>{},
    );
  }

  DateTime? expiryFor(String itemId) => expiryMap[itemId];

  bool isExpired(String itemId) {
    final expiry = expiryMap[itemId];
    if (expiry == null) return false;
    return DateTime.now().isAfter(expiry);
  }

  bool ownsItem(String itemId) {
    return ownedItems.contains(itemId) && !isExpired(itemId);
  }

  factory UserInventoryModel.fromMap(
    Map<String, dynamic> map, {
    String? docId,
  }) {
    final rawOwned = map['ownedItems'];
    final parsedOwned = <String>[];
    if (rawOwned is List) {
      for (final entry in rawOwned) {
        if (entry != null) {
          final clean = entry.toString().trim();
          if (clean.isNotEmpty) parsedOwned.add(clean);
        }
      }
    }

    final rawExpiryMap = map['expiryMap'];
    final parsedExpiryMap = <String, DateTime>{};
    if (rawExpiryMap is Map) {
      rawExpiryMap.forEach((key, value) {
        final itemKey = key.toString().trim();
        if (itemKey.isEmpty) return;
        if (value is Timestamp) {
          parsedExpiryMap[itemKey] = value.toDate();
        } else if (value is DateTime) {
          parsedExpiryMap[itemKey] = value;
        } else if (value is int) {
          parsedExpiryMap[itemKey] = DateTime.fromMillisecondsSinceEpoch(value);
        } else if (value is String) {
          final parsed = DateTime.tryParse(value);
          if (parsed != null) {
            parsedExpiryMap[itemKey] = parsed;
          }
        }
      });
    }

    final frame = (map['activeFrameId'] as String?)?.trim();
    final bubble = (map['activeBubbleId'] as String?)?.trim();
    final effect = (map['activeEntryEffectId'] as String?)?.trim();

    return UserInventoryModel(
      userId: ((map['userId'] as String?) ?? docId ?? '').trim(),
      ownedItems: parsedOwned,
      activeFrameId: (frame != null && frame.isNotEmpty) ? frame : 'default_frame',
      activeBubbleId: (bubble != null && bubble.isNotEmpty) ? bubble : 'default_bubble',
      activeEntryEffectId: effect ?? '',
      expiryMap: parsedExpiryMap,
    );
  }

  factory UserInventoryModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return UserInventoryModel.fromMap(data, docId: doc.id);
  }

  Map<String, dynamic> toMap() {
    final serializedExpiry = <String, dynamic>{};
    expiryMap.forEach((key, value) {
      serializedExpiry[key] = Timestamp.fromDate(value);
    });

    return <String, dynamic>{
      'userId': userId,
      'ownedItems': ownedItems,
      'activeFrameId': activeFrameId,
      'activeBubbleId': activeBubbleId,
      'activeEntryEffectId': activeEntryEffectId,
      'expiryMap': serializedExpiry,
    };
  }

  UserInventoryModel copyWith({
    String? userId,
    List<String>? ownedItems,
    String? activeFrameId,
    String? activeBubbleId,
    String? activeEntryEffectId,
    Map<String, DateTime>? expiryMap,
  }) {
    return UserInventoryModel(
      userId: userId ?? this.userId,
      ownedItems: ownedItems ?? this.ownedItems,
      activeFrameId: activeFrameId ?? this.activeFrameId,
      activeBubbleId: activeBubbleId ?? this.activeBubbleId,
      activeEntryEffectId: activeEntryEffectId ?? this.activeEntryEffectId,
      expiryMap: expiryMap ?? this.expiryMap,
    );
  }
}

/// Curated default store catalog for Avatar Frames, Chat Bubbles, and Entry Effects.
const List<StoreItemModel> defaultStoreItems = [
  // Avatar Frames
  StoreItemModel(
    itemId: 'million_champion',
    itemName: 'Million Champion Frame',
    itemType: StoreItemTypes.frame,
    price: 500,
    durationDays: 7,
    imageUrl: 'assets/outfit/million_champion_frame.jpg',
    description: 'Golden laurel champion halo with radiant crown emblem.',
    primaryColorValue: 0xFFFFD700,
    secondaryColorValue: 0xFFFFA500,
    badgeEmoji: '👑',
  ),
  StoreItemModel(
    itemId: 'noble_crown',
    itemName: 'Noble Crown Frame',
    itemType: StoreItemTypes.frame,
    price: 1200,
    durationDays: 15,
    imageUrl: 'assets/outfit/noble_crown_frame.jpg',
    description: 'Imperial violet and magenta sovereign crown avatar ring.',
    primaryColorValue: 0xFF8A2BE2,
    secondaryColorValue: 0xFFFF2E93,
    badgeEmoji: '💎',
  ),
  StoreItemModel(
    itemId: 'neon_cyber_ring',
    itemName: 'Neon Cyber Ring',
    itemType: StoreItemTypes.frame,
    price: 800,
    durationDays: 7,
    imageUrl: 'assets/outfit/cyber_sports_car.jpg',
    description: 'High-voltage cyan and emerald neon pulse border.',
    primaryColorValue: 0xFF00E5FF,
    secondaryColorValue: 0xFF10B981,
    badgeEmoji: '⚡',
  ),
  StoreItemModel(
    itemId: 'dragon_emperor_frame',
    itemName: 'Dragon Emperor Frame',
    itemType: StoreItemTypes.frame,
    price: 2500,
    durationDays: 30,
    imageUrl: 'assets/outfit/lion_king.jpg',
    description: 'Mythic crimson & amber dragon flame aura around stage seats.',
    primaryColorValue: 0xFFEF4444,
    secondaryColorValue: 0xFFF59E0B,
    badgeEmoji: '🐉',
  ),

  // Chat Bubbles
  StoreItemModel(
    itemId: 'bubble_neon_pulse',
    itemName: 'Neon Pulse Bubble',
    itemType: StoreItemTypes.bubble,
    price: 300,
    durationDays: 7,
    imageUrl: '',
    description: 'Electric cyan gradient chat bubble for live room messages.',
    primaryColorValue: 0xFF00E5FF,
    secondaryColorValue: 0xFF3B82F6,
    badgeEmoji: '💬',
  ),
  StoreItemModel(
    itemId: 'bubble_royal_gold',
    itemName: 'Royal Gold Bubble',
    itemType: StoreItemTypes.bubble,
    price: 900,
    durationDays: 15,
    imageUrl: '',
    description: 'Velvet gold chat frame with imperial amber shimmer.',
    primaryColorValue: 0xFFF59E0B,
    secondaryColorValue: 0xFFFFD700,
    badgeEmoji: '✨',
  ),
  StoreItemModel(
    itemId: 'bubble_sakura_mist',
    itemName: 'Sakura Mist Bubble',
    itemType: StoreItemTypes.bubble,
    price: 600,
    durationDays: 15,
    imageUrl: '',
    description: 'Rose-magenta luminous chat bubble for VIP speakers.',
    primaryColorValue: 0xFFFF2E93,
    secondaryColorValue: 0xFFE879F9,
    badgeEmoji: '🌸',
  ),
  StoreItemModel(
    itemId: 'bubble_cyber_matrix',
    itemName: 'Cyber Matrix Bubble',
    itemType: StoreItemTypes.bubble,
    price: 1500,
    durationDays: 30,
    imageUrl: '',
    description: 'Deep emerald holographic border for room chat.',
    primaryColorValue: 0xFF10B981,
    secondaryColorValue: 0xFF06B6D4,
    badgeEmoji: '🛡️',
  ),

  // Entry Effects
  StoreItemModel(
    itemId: 'golden_dragon_banner',
    itemName: 'Golden Dragon Arrival',
    itemType: StoreItemTypes.entryEffect,
    price: 1500,
    durationDays: 7,
    imageUrl: 'assets/outfit/lion_king.jpg',
    description: 'Golden dragon welcome banner broadcast on stage entry.',
    primaryColorValue: 0xFFF59E0B,
    secondaryColorValue: 0xFFEF4444,
    badgeEmoji: '🐉',
  ),
  StoreItemModel(
    itemId: 'cyber_matrix_warp',
    itemName: 'Cyber Matrix Warp',
    itemType: StoreItemTypes.entryEffect,
    price: 1200,
    durationDays: 15,
    imageUrl: 'assets/outfit/cyber_sports_car.jpg',
    description: 'Neon warp beam effect announced across the voice lounge.',
    primaryColorValue: 0xFF00E5FF,
    secondaryColorValue: 0xFF8A2BE2,
    badgeEmoji: '🚀',
  ),
  StoreItemModel(
    itemId: 'celestial_phoenix_arrival',
    itemName: 'Celestial Phoenix Entry',
    itemType: StoreItemTypes.entryEffect,
    price: 3000,
    durationDays: 30,
    imageUrl: 'assets/outfit/white_tiger.jpg',
    description: 'Radiant starlight phoenix entrance animation.',
    primaryColorValue: 0xFFE879F9,
    secondaryColorValue: 0xFFFF2E93,
    badgeEmoji: '🔥',
  ),
];
