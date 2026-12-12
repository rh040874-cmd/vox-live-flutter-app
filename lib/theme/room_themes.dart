import 'package:material_ui/material_ui.dart';

class RoomTheme {
  final String id;
  final String name;
  final String tagline;
  final String badge;
  final String icon;
  final List<Color> previewColors;
  final List<Color> stageGradients;
  final Color stageBorderColor;
  final List<Color> headerGradients;
  final Color headerBorderColor;
  final Color accentColor;
  final Color glowColor;
  final Color seatOccupiedRing;
  final Color seatEmptyBorder;
  final String particleEffect; // 'neon-lasers', 'golden-embers', 'aurora-waves', 'fire-sparks', 'stardust', 'matrix-rain'
  final String soundFxPreview;
  final String description;

  const RoomTheme({
    required this.id,
    required this.name,
    required this.tagline,
    required this.badge,
    required this.icon,
    required this.previewColors,
    required this.stageGradients,
    required this.stageBorderColor,
    required this.headerGradients,
    required this.headerBorderColor,
    required this.accentColor,
    required this.glowColor,
    required this.seatOccupiedRing,
    required this.seatEmptyBorder,
    required this.particleEffect,
    required this.soundFxPreview,
    required this.description,
  });
}

class RoomThemesData {
  static const List<RoomTheme> allThemes = [
    // 1. Midnight Club
    RoomTheme(
      id: 'midnight-club',
      name: 'Midnight Club',
      tagline: 'Electric violet strobe & underground bass lounge',
      badge: 'CLUB VIBE',
      icon: '⚡',
      previewColors: [Color(0xFF7C3AED), Color(0xFFC026D3), Color(0xFF0F172A)],
      stageGradients: [
        Color(0xFF1E1145),
        Color(0xFF2A0845),
        Color(0xFF0A0718),
      ],
      stageBorderColor: Color(0xFF9333EA),
      headerGradients: [
        Color(0xFF2E1065),
        Color(0xFF3B0764),
        Color(0xFF0F172A),
      ],
      headerBorderColor: Color(0xFF7E22CE),
      accentColor: Color(0xFFE879F9),
      glowColor: Color(0x66C026D3),
      seatOccupiedRing: Color(0xFFA855F7),
      seatEmptyBorder: Color(0x669333EA),
      particleEffect: 'neon-lasers',
      soundFxPreview: 'warp',
      description: 'Pulsing neon laser lines with deep violet spotlight aura.',
    ),

    // 2. Golden Stage
    RoomTheme(
      id: 'golden-stage',
      name: 'Golden Stage',
      tagline: 'Imperial champagne gold, royal velvet & VIP prestige',
      badge: 'ROYAL VIP',
      icon: '👑',
      previewColors: [Color(0xFFF59E0B), Color(0xFFD97706), Color(0xFF451A03)],
      stageGradients: [
        Color(0xFF351C07),
        Color(0xFF452405),
        Color(0xFF0C0702),
      ],
      stageBorderColor: Color(0xFFF59E0B),
      headerGradients: [
        Color(0xFF451A03),
        Color(0xFF78350F),
        Color(0xFF1C1004),
      ],
      headerBorderColor: Color(0xFFD97706),
      accentColor: Color(0xFFFBBF24),
      glowColor: Color(0x66F59E0B),
      seatOccupiedRing: Color(0xFFFBBF24),
      seatEmptyBorder: Color(0x66F59E0B),
      particleEffect: 'golden-embers',
      soundFxPreview: 'fanfare',
      description: 'Shimmering floating gold stardust embers with imperial warm illumination.',
    ),

    // 3. Cyber Synthwave
    RoomTheme(
      id: 'cyber-synthwave',
      name: 'Cyber Synthwave',
      tagline: 'Electric cyan & hot magenta retro synthwave horizon',
      badge: 'SYNTHWAVE',
      icon: '🕹️',
      previewColors: [Color(0xFF06B6D4), Color(0xFFEC4899), Color(0xFF020617)],
      stageGradients: [
        Color(0xFF08283B),
        Color(0xFF280B35),
        Color(0xFF040612),
      ],
      stageBorderColor: Color(0xFF06B6D4),
      headerGradients: [
        Color(0xFF083344),
        Color(0xFF500724),
        Color(0xFF020617),
      ],
      headerBorderColor: Color(0xFF0891B2),
      accentColor: Color(0xFF22D3EE),
      glowColor: Color(0x6606B6D4),
      seatOccupiedRing: Color(0xFF22D3EE),
      seatEmptyBorder: Color(0x6606B6D4),
      particleEffect: 'neon-lasers',
      soundFxPreview: 'engine',
      description: 'Electrified neon horizon grids with high-voltage cyan pulses.',
    ),

    // 4. Cosmic Aurora
    RoomTheme(
      id: 'cosmic-aurora',
      name: 'Cosmic Aurora',
      tagline: 'Ethereal boreal emerald ribbons dancing across deep space',
      badge: 'BOREAL LIGHT',
      icon: '🌌',
      previewColors: [Color(0xFF10B981), Color(0xFF06B6D4), Color(0xFF052E16)],
      stageGradients: [
        Color(0xFF062B20),
        Color(0xFF082736),
        Color(0xFF020C09),
      ],
      stageBorderColor: Color(0xFF10B981),
      headerGradients: [
        Color(0xFF064E3B),
        Color(0xFF0E4A56),
        Color(0xFF031A12),
      ],
      headerBorderColor: Color(0xFF059669),
      accentColor: Color(0xFF34D399),
      glowColor: Color(0x6610B981),
      seatOccupiedRing: Color(0xFF34D399),
      seatEmptyBorder: Color(0x6610B981),
      particleEffect: 'aurora-waves',
      soundFxPreview: 'chime',
      description: 'Silky emerald aurora borealis waves and calming stellar atmosphere.',
    ),

    // 5. Ruby Royale
    RoomTheme(
      id: 'ruby-royale',
      name: 'Ruby Royale',
      tagline: 'Dramatic crimson theater spotlight & deep passion velvet',
      badge: 'VELVET STAGE',
      icon: '🌹',
      previewColors: [Color(0xFFE11D48), Color(0xFF881337), Color(0xFF0F0508)],
      stageGradients: [
        Color(0xFF3B0B19),
        Color(0xFF2B0712),
        Color(0xFF0E0206),
      ],
      stageBorderColor: Color(0xFFE11D48),
      headerGradients: [
        Color(0xFF4C0519),
        Color(0xFF380716),
        Color(0xFF120308),
      ],
      headerBorderColor: Color(0xFFBE123C),
      accentColor: Color(0xFFFB7185),
      glowColor: Color(0x66E11D48),
      seatOccupiedRing: Color(0xFFFB7185),
      seatEmptyBorder: Color(0x66E11D48),
      particleEffect: 'fire-sparks',
      soundFxPreview: 'applause',
      description: 'Rising crimson sparks with dramatic theatrical ruby warmth.',
    ),

    // 6. Sunset Lounge
    RoomTheme(
      id: 'sunset-lounge',
      name: 'Sunset Lounge',
      tagline: 'Warm dusk breeze, golden peach glow & acoustic bliss',
      badge: 'WARM DUSK',
      icon: '🌅',
      previewColors: [Color(0xFFF97316), Color(0xFFDB2777), Color(0xFF2A081D)],
      stageGradients: [
        Color(0xFF381408),
        Color(0xFF310B22),
        Color(0xFF0D040A),
      ],
      stageBorderColor: Color(0xFFF97316),
      headerGradients: [
        Color(0xFF431407),
        Color(0xFF500724),
        Color(0xFF1A0612),
      ],
      headerBorderColor: Color(0xFFEA580C),
      accentColor: Color(0xFFFB923C),
      glowColor: Color(0x66F97316),
      seatOccupiedRing: Color(0xFFFB923C),
      seatEmptyBorder: Color(0x66F97316),
      particleEffect: 'stardust',
      soundFxPreview: 'chime',
      description: 'Twinkling evening stardust with warm peach-coral dusk luminescence.',
    ),

    // 7. Obsidian Stealth
    RoomTheme(
      id: 'obsidian-stealth',
      name: 'Obsidian Stealth',
      tagline: 'Hyper-minimalist carbon fiber & precision studio monitoring',
      badge: 'STUDIO PRO',
      icon: '🎙️',
      previewColors: [Color(0xFF64748B), Color(0xFF334155), Color(0xFF020617)],
      stageGradients: [
        Color(0xFF181E29),
        Color(0xFF11151F),
        Color(0xFF07090E),
      ],
      stageBorderColor: Color(0xFF475569),
      headerGradients: [
        Color(0xFF1E293B),
        Color(0xFF0F172A),
        Color(0xFF020617),
      ],
      headerBorderColor: Color(0xFF334155),
      accentColor: Color(0xFFCBD5E1),
      glowColor: Color(0x4494A3B8),
      seatOccupiedRing: Color(0xFFCBD5E1),
      seatEmptyBorder: Color(0x55475569),
      particleEffect: 'matrix-rain',
      soundFxPreview: 'pop',
      description: 'Ultra-clean dark carbon sheen with acoustic monitoring aesthetic.',
    ),
  ];

  static RoomTheme get defaultTheme => allThemes[0];

  static RoomTheme getById(String? id) {
    if (id == null) return defaultTheme;
    return allThemes.firstWhere(
      (t) => t.id == id,
      orElse: () => defaultTheme,
    );
  }
}
