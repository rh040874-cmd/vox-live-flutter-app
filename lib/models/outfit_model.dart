import 'package:material_ui/material_ui.dart';

class OutfitDurationOption {
  final int days;
  final String label;
  final int priceDiamonds;

  const OutfitDurationOption({
    required this.days,
    required this.label,
    required this.priceDiamonds,
  });
}

class OutfitItem {
  final String id;
  final String name;
  final String displayShort;
  final String category; // 'frame', 'vehicle', 'effect', 'background'
  final int price; // Base price in diamonds
  final bool isRestricted; // Admin/Owner grant only
  final String? restrictionReason;
  final String imageAsset;
  final List<Color> cardGradient;
  final List<OutfitDurationOption> durations;
  final String description;
  final bool hasEyePreview;
  final IconData fallbackIcon;

  const OutfitItem({
    required this.id,
    required this.name,
    required this.displayShort,
    required this.category,
    required this.price,
    this.isRestricted = false,
    this.restrictionReason,
    required this.imageAsset,
    required this.cardGradient,
    required this.durations,
    required this.description,
    this.hasEyePreview = true,
    required this.fallbackIcon,
  });
}

class OutfitGrantRecord {
  final String id;
  final String adminId;
  final String targetUserId;
  final String targetUserName;
  final String itemId;
  final String itemName;
  final String category;
  final String durationLabel;
  final String grantedAt;
  final String grantedBy;

  const OutfitGrantRecord({
    required this.id,
    required this.adminId,
    required this.targetUserId,
    required this.targetUserName,
    required this.itemId,
    required this.itemName,
    required this.category,
    required this.durationLabel,
    required this.grantedAt,
    this.grantedBy = 'Rana Husnain (Platform Owner)',
  });
}

/// Catalog matching the VOX LIVE Outfit Store screenshots
const List<OutfitItem> DEFAULT_FLUTTER_OUTFITS = [
  // ==========================================
  // 1. AVATAR FRAMES
  // ==========================================
  OutfitItem(
    id: 'million_champion',
    name: 'Million Champion Frame',
    displayShort: 'Million Ch...',
    category: 'frame',
    price: 700000,
    isRestricted: true,
    restrictionReason: '👑 Platform Champion Crown — Exclusively granted by Rana Husnain',
    imageAsset: 'assets/outfit/million_champion_frame.jpg',
    cardGradient: [Color(0xFF734DF2), Color(0xFF855BF7), Color(0xFFAF87FF)],
    durations: [
      OutfitDurationOption(days: 7, label: '7 days', priceDiamonds: 700000),
      OutfitDurationOption(days: 15, label: '15 days', priceDiamonds: 1500000),
      OutfitDurationOption(days: 30, label: '30 days', priceDiamonds: 2800000),
    ],
    description: 'Ethereal crystal lavender wings with radiant starlight gem at the bottom center.',
    fallbackIcon: Icons.military_tech_rounded,
  ),
  OutfitItem(
    id: 'noble_crown',
    name: 'Noble Crown Frame',
    displayShort: 'Noble Cro...',
    category: 'frame',
    price: 10000000,
    isRestricted: false,
    imageAsset: 'assets/outfit/noble_crown_frame.jpg',
    cardGradient: [Color(0xFF6E46ED), Color(0xFF8356F5), Color(0xFFA87EFF)],
    durations: [
      OutfitDurationOption(days: 7, label: '7 days', priceDiamonds: 10000000),
      OutfitDurationOption(days: 15, label: '15 days', priceDiamonds: 20000000),
      OutfitDurationOption(days: 30, label: '30 days', priceDiamonds: 28000000),
    ],
    description: 'Imperial royal golden crown with ruby jewels, golden laurel wreath and sovereign wings.',
    fallbackIcon: Icons.workspace_premium_rounded,
  ),
  OutfitItem(
    id: 'dragon_emperor_frame',
    name: 'Dragon Emperor Frame',
    displayShort: 'Dragon Em...',
    category: 'frame',
    price: 8000000,
    isRestricted: false,
    imageAsset: 'assets/outfit/million_champion_frame.jpg',
    cardGradient: [Color(0xFF754EF4), Color(0xFF8D62FC), Color(0xFFB38AFF)],
    durations: [
      OutfitDurationOption(days: 7, label: '7 days', priceDiamonds: 8000000),
      OutfitDurationOption(days: 15, label: '15 days', priceDiamonds: 18000000),
      OutfitDurationOption(days: 30, label: '30 days', priceDiamonds: 32000000),
    ],
    description: 'Coiling golden azure dragon with mystic flames and dragon orb sovereign emblem.',
    fallbackIcon: Icons.shield_rounded,
  ),

  // ==========================================
  // 2. ENTRANCE VEHICLES (From User Screenshots)
  // ==========================================
  OutfitItem(
    id: 'cyber_sports_car',
    name: 'Cyber Sports Car',
    displayShort: 'Cyber Spo...',
    category: 'vehicle',
    price: 2700000,
    isRestricted: false,
    imageAsset: 'assets/outfit/cyber_sports_car.jpg',
    cardGradient: [Color(0xFF693FE6), Color(0xFF7D51F3), Color(0xFFAB80FF)],
    durations: [
      OutfitDurationOption(days: 7, label: '7 days', priceDiamonds: 1500000),
      OutfitDurationOption(days: 15, label: '15 days', priceDiamonds: 2700000),
      OutfitDurationOption(days: 30, label: '30 days', priceDiamonds: 5000000),
    ],
    description: 'Ultra-speed cybernetic hypercar with cyan & magenta light trails and dynamic engine sound.',
    fallbackIcon: Icons.directions_car_filled_rounded,
  ),
  OutfitItem(
    id: 'white_tiger',
    name: 'White Tiger',
    displayShort: 'White Tiger',
    category: 'vehicle',
    price: 15000000,
    isRestricted: true,
    restrictionReason: '⚡ Mythical White Tiger — Awarded to elite honorary members by Rana Husnain',
    imageAsset: 'assets/outfit/white_tiger.jpg',
    cardGradient: [Color(0xFF6A41E9), Color(0xFF8055F6), Color(0xFFAD84FF)],
    durations: [
      OutfitDurationOption(days: 7, label: '7 days', priceDiamonds: 8000000),
      OutfitDurationOption(days: 15, label: '15 days', priceDiamonds: 15000000),
      OutfitDurationOption(days: 30, label: '30 days', priceDiamonds: 28000000),
    ],
    description: 'Fierce mythical White Tiger roaring with electric lightning bolts and thunder roar.',
    fallbackIcon: Icons.pets_rounded,
  ),
  OutfitItem(
    id: 'lion_king',
    name: 'Lion King',
    displayShort: 'Lion King',
    category: 'vehicle',
    price: 16000000,
    isRestricted: false,
    imageAsset: 'assets/outfit/lion_king.jpg',
    cardGradient: [Color(0xFF6C43EB), Color(0xFF8155F5), Color(0xFFB087FF)],
    durations: [
      OutfitDurationOption(days: 7, label: '7 days', priceDiamonds: 8000000),
      OutfitDurationOption(days: 15, label: '15 days', priceDiamonds: 16000000),
      OutfitDurationOption(days: 30, label: '30 days', priceDiamonds: 30000000),
    ],
    description: 'Regal golden lion adorned with majestic angelic wings and celestial divine aura.',
    fallbackIcon: Icons.auto_awesome_rounded,
  ),
  OutfitItem(
    id: 'lion_car',
    name: 'Lion car',
    displayShort: 'Lion car',
    category: 'vehicle',
    price: 2000000,
    isRestricted: false,
    imageAsset: 'assets/outfit/lion_car.jpg',
    cardGradient: [Color(0xFF693FE6), Color(0xFF7E52F5), Color(0xFFAB81FF)],
    durations: [
      OutfitDurationOption(days: 7, label: '7 days', priceDiamonds: 1000000),
      OutfitDurationOption(days: 15, label: '15 days', priceDiamonds: 2000000),
      OutfitDurationOption(days: 30, label: '30 days', priceDiamonds: 3800000),
    ],
    description: 'Gleaming gold luxury sports car topped with a radiant glowing golden winged lion crest.',
    fallbackIcon: Icons.sports_motorsports_rounded,
  ),

  // ==========================================
  // 3. ROOM ENTRY EFFECTS
  // ==========================================
  OutfitItem(
    id: 'golden_dragon_banner',
    name: 'Golden Dragon Arrival',
    displayShort: 'Dragon Banner',
    category: 'effect',
    price: 1800000,
    isRestricted: true,
    restrictionReason: '🐉 Sovereign Dragon Entry — Official Owner-granted recognition badge',
    imageAsset: 'assets/outfit/lion_king.jpg',
    cardGradient: [Color(0xFF7048ED), Color(0xFF875BF8), Color(0xFFB28AFF)],
    durations: [
      OutfitDurationOption(days: 7, label: '7 days', priceDiamonds: 900000),
      OutfitDurationOption(days: 15, label: '15 days', priceDiamonds: 1800000),
      OutfitDurationOption(days: 30, label: '30 days', priceDiamonds: 3500000),
    ],
    description: 'Imperial golden dragon soaring across the room with explosive dragon flames.',
    fallbackIcon: Icons.wb_twilight_rounded,
  ),
  OutfitItem(
    id: 'cyber_matrix_warp',
    name: 'Cyber Matrix Warp',
    displayShort: 'Matrix Warp',
    category: 'effect',
    price: 1500000,
    isRestricted: false,
    imageAsset: 'assets/outfit/cyber_sports_car.jpg',
    cardGradient: [Color(0xFF693EE5), Color(0xFF8155F6), Color(0xFFAB80FF)],
    durations: [
      OutfitDurationOption(days: 7, label: '7 days', priceDiamonds: 800000),
      OutfitDurationOption(days: 15, label: '15 days', priceDiamonds: 1500000),
      OutfitDurationOption(days: 30, label: '30 days', priceDiamonds: 3000000),
    ],
    description: 'Holographic cyber grid warping the room entry with neon sound effect.',
    fallbackIcon: Icons.bolt_rounded,
  ),

  // ==========================================
  // 4. ROOM BACKGROUNDS
  // ==========================================
  OutfitItem(
    id: 'neon_tokyo_penthouse',
    name: 'Neon Tokyo Penthouse',
    displayShort: 'Tokyo Penthouse',
    category: 'background',
    price: 900000,
    isRestricted: false,
    imageAsset: 'assets/outfit/cyber_sports_car.jpg',
    cardGradient: [Color(0xFF6D45EA), Color(0xFF8358F6), Color(0xFFAE84FF)],
    durations: [
      OutfitDurationOption(days: 7, label: '7 days', priceDiamonds: 500000),
      OutfitDurationOption(days: 15, label: '15 days', priceDiamonds: 900000),
      OutfitDurationOption(days: 30, label: '30 days', priceDiamonds: 1800000),
    ],
    description: 'Futuristic penthouse suite overlooking the neon cyber city skyline.',
    fallbackIcon: Icons.wallpaper_rounded,
  ),
  OutfitItem(
    id: 'celestial_galaxy_void',
    name: 'Celestial Galaxy Void',
    displayShort: 'Galaxy Void',
    category: 'background',
    price: 1200000,
    isRestricted: true,
    restrictionReason: '🌌 Celestial Realm — Admin & Host of the Month exclusive theme',
    imageAsset: 'assets/outfit/lion_car.jpg',
    cardGradient: [Color(0xFF6B42E7), Color(0xFF8256F6), Color(0xFFAC82FF)],
    durations: [
      OutfitDurationOption(days: 7, label: '7 days', priceDiamonds: 650000),
      OutfitDurationOption(days: 15, label: '15 days', priceDiamonds: 1200000),
      OutfitDurationOption(days: 30, label: '30 days', priceDiamonds: 2400000),
    ],
    description: 'Deep cosmic nebula with floating starlight constellations and celestial aurora.',
    fallbackIcon: Icons.nights_stay_rounded,
  ),
];
