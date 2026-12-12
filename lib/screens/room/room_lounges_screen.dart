import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/room_model.dart';
import '../../providers/app_state.dart';
import '../../services/room_service.dart';
import '../../widgets/country_picker_sheet.dart';
import '../modals/create_room_sheet.dart';
import '../modals/room_leaderboard_dialog.dart';

class RoomLoungesScreen extends StatefulWidget {
  final Function(RoomModel) onOpenRoom;

  const RoomLoungesScreen({
    super.key,
    required this.onOpenRoom,
  });

  @override
  State<RoomLoungesScreen> createState() => _RoomLoungesScreenState();
}

class CountryOption {
  final String code; // 'ALL', 'PK', 'AE', 'SA', 'US', 'GB', 'IN', 'CA', 'TR', 'EG'
  final String name;
  final String flag;

  const CountryOption({required this.code, required this.name, required this.flag});
}

const List<CountryOption> countryOptions = [
  CountryOption(code: 'ALL', name: 'Worldwide', flag: '🌐'),
  // Middle East & North Africa
  CountryOption(code: 'PK', name: 'Pakistan', flag: '🇵🇰'),
  CountryOption(code: 'AE', name: 'United Arab Emirates', flag: '🇦🇪'),
  CountryOption(code: 'SA', name: 'Saudi Arabia', flag: '🇸🇦'),
  CountryOption(code: 'QA', name: 'Qatar', flag: '🇶🇦'),
  CountryOption(code: 'KW', name: 'Kuwait', flag: '🇰🇼'),
  CountryOption(code: 'OM', name: 'Oman', flag: '🇴🇲'),
  CountryOption(code: 'BH', name: 'Bahrain', flag: '🇧🇭'),
  CountryOption(code: 'IQ', name: 'Iraq', flag: '🇮🇶'),
  CountryOption(code: 'JO', name: 'Jordan', flag: '🇯🇴'),
  CountryOption(code: 'LB', name: 'Lebanon', flag: '🇱🇧'),
  CountryOption(code: 'EG', name: 'Egypt', flag: '🇪🇬'),
  CountryOption(code: 'MA', name: 'Morocco', flag: '🇲🇦'),
  CountryOption(code: 'DZ', name: 'Algeria', flag: '🇩🇿'),
  CountryOption(code: 'TN', name: 'Tunisia', flag: '🇹🇳'),
  CountryOption(code: 'LY', name: 'Libya', flag: '🇱🇾'),
  CountryOption(code: 'YE', name: 'Yemen', flag: '🇾🇪'),
  CountryOption(code: 'SD', name: 'Sudan', flag: '🇸🇩'),
  CountryOption(code: 'SY', name: 'Syria', flag: '🇸🇾'),
  CountryOption(code: 'PS', name: 'Palestine', flag: '🇵🇸'),
  CountryOption(code: 'TR', name: 'Turkey', flag: '🇹🇷'),
  CountryOption(code: 'IR', name: 'Iran', flag: '🇮🇷'),

  // South & Southeast Asia
  CountryOption(code: 'IN', name: 'India', flag: '🇮🇳'),
  CountryOption(code: 'BD', name: 'Bangladesh', flag: '🇧🇩'),
  CountryOption(code: 'ID', name: 'Indonesia', flag: '🇮🇩'),
  CountryOption(code: 'MY', name: 'Malaysia', flag: '🇲🇾'),
  CountryOption(code: 'PH', name: 'Philippines', flag: '🇵🇭'),
  CountryOption(code: 'SG', name: 'Singapore', flag: '🇸🇬'),
  CountryOption(code: 'TH', name: 'Thailand', flag: '🇹🇭'),
  CountryOption(code: 'VN', name: 'Vietnam', flag: '🇻🇳'),
  CountryOption(code: 'LK', name: 'Sri Lanka', flag: '🇱🇰'),
  CountryOption(code: 'NP', name: 'Nepal', flag: '🇳🇵'),
  CountryOption(code: 'AF', name: 'Afghanistan', flag: '🇦🇫'),
  CountryOption(code: 'MM', name: 'Myanmar', flag: '🇲🇲'),
  CountryOption(code: 'KH', name: 'Cambodia', flag: '🇰🇭'),
  CountryOption(code: 'LA', name: 'Laos', flag: '🇱🇦'),
  CountryOption(code: 'BN', name: 'Brunei', flag: '🇧🇳'),
  CountryOption(code: 'MV', name: 'Maldives', flag: '🇲🇻'),

  // East & Central Asia
  CountryOption(code: 'CN', name: 'China', flag: '🇨🇳'),
  CountryOption(code: 'JP', name: 'Japan', flag: '🇯🇵'),
  CountryOption(code: 'KR', name: 'South Korea', flag: '🇰🇷'),
  CountryOption(code: 'KZ', name: 'Kazakhstan', flag: '🇰🇿'),
  CountryOption(code: 'UZ', name: 'Uzbekistan', flag: '🇺🇿'),
  CountryOption(code: 'KG', name: 'Kyrgyzstan', flag: '🇰🇬'),
  CountryOption(code: 'TJ', name: 'Tajikistan', flag: '🇹🇯'),
  CountryOption(code: 'TM', name: 'Turkmenistan', flag: '🇹🇲'),
  CountryOption(code: 'AZ', name: 'Azerbaijan', flag: '🇦🇿'),
  CountryOption(code: 'GE', name: 'Georgia', flag: '🇬🇪'),
  CountryOption(code: 'AM', name: 'Armenia', flag: '🇦🇲'),
  CountryOption(code: 'MN', name: 'Mongolia', flag: '🇲🇳'),
  CountryOption(code: 'HK', name: 'Hong Kong', flag: '🇭🇰'),
  CountryOption(code: 'TW', name: 'Taiwan', flag: '🇹🇼'),

  // North America & Caribbean
  CountryOption(code: 'US', name: 'United States', flag: '🇺🇸'),
  CountryOption(code: 'CA', name: 'Canada', flag: '🇨🇦'),
  CountryOption(code: 'MX', name: 'Mexico', flag: '🇲🇽'),
  CountryOption(code: 'JM', name: 'Jamaica', flag: '🇯🇲'),
  CountryOption(code: 'TT', name: 'Trinidad and Tobago', flag: '🇹🇹'),
  CountryOption(code: 'DO', name: 'Dominican Republic', flag: '🇩🇴'),
  CountryOption(code: 'CR', name: 'Costa Rica', flag: '🇨🇷'),
  CountryOption(code: 'PA', name: 'Panama', flag: '🇵🇦'),
  CountryOption(code: 'GT', name: 'Guatemala', flag: '🇬🇹'),
  CountryOption(code: 'HN', name: 'Honduras', flag: '🇭🇳'),
  CountryOption(code: 'SV', name: 'El Salvador', flag: '🇸🇻'),
  CountryOption(code: 'NI', name: 'Nicaragua', flag: '🇳🇮'),

  // South America
  CountryOption(code: 'BR', name: 'Brazil', flag: '🇧🇷'),
  CountryOption(code: 'AR', name: 'Argentina', flag: '🇦🇷'),
  CountryOption(code: 'CO', name: 'Colombia', flag: '🇨🇴'),
  CountryOption(code: 'CL', name: 'Chile', flag: '🇨🇱'),
  CountryOption(code: 'PE', name: 'Peru', flag: '🇵🇪'),
  CountryOption(code: 'VE', name: 'Venezuela', flag: '🇻🇪'),
  CountryOption(code: 'EC', name: 'Ecuador', flag: '🇪🇨'),
  CountryOption(code: 'BO', name: 'Bolivia', flag: '🇧🇴'),
  CountryOption(code: 'PY', name: 'Paraguay', flag: '🇵🇾'),
  CountryOption(code: 'UY', name: 'Uruguay', flag: '🇺🇾'),
  CountryOption(code: 'GY', name: 'Guyana', flag: '🇬🇾'),
  CountryOption(code: 'SR', name: 'Suriname', flag: '🇸🇷'),

  // Europe
  CountryOption(code: 'GB', name: 'United Kingdom', flag: '🇬🇧'),
  CountryOption(code: 'DE', name: 'Germany', flag: '🇩🇪'),
  CountryOption(code: 'FR', name: 'France', flag: '🇫🇷'),
  CountryOption(code: 'IT', name: 'Italy', flag: '🇮🇹'),
  CountryOption(code: 'ES', name: 'Spain', flag: '🇪🇸'),
  CountryOption(code: 'NL', name: 'Netherlands', flag: '🇳🇱'),
  CountryOption(code: 'BE', name: 'Belgium', flag: '🇧🇪'),
  CountryOption(code: 'CH', name: 'Switzerland', flag: '🇨🇭'),
  CountryOption(code: 'AT', name: 'Austria', flag: '🇦🇹'),
  CountryOption(code: 'SE', name: 'Sweden', flag: '🇸🇪'),
  CountryOption(code: 'NO', name: 'Norway', flag: '🇳🇴'),
  CountryOption(code: 'DK', name: 'Denmark', flag: '🇩🇰'),
  CountryOption(code: 'FI', name: 'Finland', flag: '🇫🇮'),
  CountryOption(code: 'IE', name: 'Ireland', flag: '🇮🇪'),
  CountryOption(code: 'PT', name: 'Portugal', flag: '🇵🇹'),
  CountryOption(code: 'PL', name: 'Poland', flag: '🇵🇱'),
  CountryOption(code: 'CZ', name: 'Czech Republic', flag: '🇨🇿'),
  CountryOption(code: 'RO', name: 'Romania', flag: '🇷🇴'),
  CountryOption(code: 'GR', name: 'Greece', flag: '🇬🇷'),
  CountryOption(code: 'HU', name: 'Hungary', flag: '🇭🇺'),
  CountryOption(code: 'UA', name: 'Ukraine', flag: '🇺🇦'),
  CountryOption(code: 'RU', name: 'Russia', flag: '🇷🇺'),
  CountryOption(code: 'BG', name: 'Bulgaria', flag: '🇧🇬'),
  CountryOption(code: 'HR', name: 'Croatia', flag: '🇭🇷'),
  CountryOption(code: 'RS', name: 'Serbia', flag: '🇷🇸'),
  CountryOption(code: 'SK', name: 'Slovakia', flag: '🇸🇰'),
  CountryOption(code: 'SI', name: 'Slovenia', flag: '🇸🇮'),
  CountryOption(code: 'BA', name: 'Bosnia and Herzegovina', flag: '🇧🇦'),
  CountryOption(code: 'AL', name: 'Albania', flag: '🇦🇱'),
  CountryOption(code: 'MK', name: 'North Macedonia', flag: '🇲🇰'),
  CountryOption(code: 'CY', name: 'Cyprus', flag: '🇨🇾'),
  CountryOption(code: 'MT', name: 'Malta', flag: '🇲🇹'),
  CountryOption(code: 'LU', name: 'Luxembourg', flag: '🇱🇺'),
  CountryOption(code: 'IS', name: 'Iceland', flag: '🇮🇸'),
  CountryOption(code: 'EE', name: 'Estonia', flag: '🇪🇪'),
  CountryOption(code: 'LV', name: 'Latvia', flag: '🇱🇻'),
  CountryOption(code: 'LT', name: 'Lithuania', flag: '🇱🇹'),

  // Sub-Saharan Africa
  CountryOption(code: 'NG', name: 'Nigeria', flag: '🇳🇬'),
  CountryOption(code: 'ZA', name: 'South Africa', flag: '🇿🇦'),
  CountryOption(code: 'KE', name: 'Kenya', flag: '🇰🇪'),
  CountryOption(code: 'GH', name: 'Ghana', flag: '🇬🇭'),
  CountryOption(code: 'ET', name: 'Ethiopia', flag: '🇪🇹'),
  CountryOption(code: 'TZ', name: 'Tanzania', flag: '🇹🇿'),
  CountryOption(code: 'UG', name: 'Uganda', flag: '🇺🇬'),
  CountryOption(code: 'CM', name: 'Cameroon', flag: '🇨🇲'),
  CountryOption(code: 'CI', name: 'Ivory Coast', flag: '🇨🇮'),
  CountryOption(code: 'SN', name: 'Senegal', flag: '🇸🇳'),
  CountryOption(code: 'RW', name: 'Rwanda', flag: '🇷🇼'),
  CountryOption(code: 'AO', name: 'Angola', flag: '🇦🇴'),
  CountryOption(code: 'MZ', name: 'Mozambique', flag: '🇲🇿'),
  CountryOption(code: 'ZW', name: 'Zimbabwe', flag: '🇿🇼'),
  CountryOption(code: 'ZM', name: 'Zambia', flag: '🇿🇲'),
  CountryOption(code: 'BW', name: 'Botswana', flag: '🇧🇼'),
  CountryOption(code: 'NA', name: 'Namibia', flag: '🇳🇦'),
  CountryOption(code: 'MU', name: 'Mauritius', flag: '🇲🇺'),

  // Oceania
  CountryOption(code: 'AU', name: 'Australia', flag: '🇦🇺'),
  CountryOption(code: 'NZ', name: 'New Zealand', flag: '🇳🇿'),
  CountryOption(code: 'FJ', name: 'Fiji', flag: '🇫🇯'),
  CountryOption(code: 'PG', name: 'Papua New Guinea', flag: '🇵🇬'),
];

class _RoomLoungesScreenState extends State<RoomLoungesScreen> {
  bool _isSearchOpen = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Filter: 'Hot', 'Following'
  String _activeFilter = 'Hot';
  CountryOption _selectedCountry = countryOptions.first;

  // Promotional Banner Carousel
  final PageController _bannerPageController = PageController();
  int _currentBannerIndex = 0;
  Timer? _bannerAutoScrollTimer;

  final List<Map<String, dynamic>> _carouselBanners = const [
    {
      'title': 'VOX ROYAL VIP LOUNGE 👑',
      'subtitle': 'Imperial Crown · Exclusive Chat Badges & Stage Presence',
      'tag': 'PRESTIGE',
      'accent': Color(0xFFF59E0B),
      'colors': [Color(0xFF3F160D), Color(0xFF632212), Color(0xFF200702)],
      'icon': '👑',
    },
    {
      'title': 'GLOBAL VOICE ARENA 🏆',
      'subtitle': '15-Seat Ultra Clear Audio & Lucky Gifting Multipliers',
      'tag': 'HOT EVENT',
      'accent': Color(0xFF00E5FF),
      'colors': [Color(0xFF1E1742), Color(0xFF4F46E5), Color(0xFF0A041A)],
      'icon': '💎',
    },
    {
      'title': 'ROYAL BROADCASTER PK ⚔️',
      'subtitle': 'Top Broadcaster Clash · Stage Glory & Heat Multipliers',
      'tag': 'LIVE BATTLE',
      'accent': Color(0xFFFF2E93),
      'colors': [Color(0xFF4A0E2E), Color(0xFF8A2BE2), Color(0xFF1B0314)],
      'icon': '⚔️',
    },
  ];

  @override
  void initState() {
    super.initState();
    // Auto-rotate promotional carousel every 4 seconds
    _bannerAutoScrollTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (_bannerPageController.hasClients) {
        final nextPage = (_currentBannerIndex + 1) % _carouselBanners.length;
        _bannerPageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    _bannerAutoScrollTimer?.cancel();
    _bannerPageController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _showCreateRoomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CreateRoomSheet(
        onRoomCreated: (newRoom) => widget.onOpenRoom(newRoom),
      ),
    );
  }

  void _showLeaderboardDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => const RoomLeaderboardDialog(),
    );
  }

  void _showLobbyDialog(BuildContext context, AppState appState) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: const [
            Icon(Icons.apartment_rounded, color: Color(0xFF00E5FF)),
            SizedBox(width: 8),
            Text('VOX Lobby Hub', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${appState.rooms.length} Active Voice Lounges Live',
              style: const TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 6),
            const Text(
              'Rooms are dynamically ranked based on live gifting heat score. Har 3.5 minute baad ranking auto-evaluate hoti hai.',
              style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.4),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildLobbyStatBadge('🇵🇰 Pakistan', '3 Rooms'),
                const SizedBox(width: 8),
                _buildLobbyStatBadge('🇦🇪 UAE', '1 Room'),
                const SizedBox(width: 8),
                _buildLobbyStatBadge('🇸🇦 KSA', '1 Room'),
              ],
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF8A2BE2),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildLobbyStatBadge(String title, String count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF140F2D),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
          Text(count, style: const TextStyle(color: Color(0xFF00E5FF), fontSize: 8)),
        ],
      ),
    );
  }

  String _formatListeners(int count) {
    if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return count.toString();
  }

  BoxDecoration _getCardFrameDecoration(String frameType) {
    switch (frameType) {
      case 'gold':
        return BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFFFD700), width: 1.6),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFFD700).withValues(alpha: 0.35),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        );
      case 'silver':
        return BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1.4),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFE2E8F0).withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        );
      case 'neon':
        return BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF00E5FF), width: 1.4),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00E5FF).withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        );
      case 'purple':
      default:
        return BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFC084FC), width: 1.4),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8A2BE2).withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();

    // Dynamic Gifting-Sorted Rooms (real-time stream + extra cursor-paginated rooms)
    final allRooms = List<RoomModel>.from(appState.rooms);
    final seenIds = allRooms.map((r) => r.id).toSet();
    for (final pagedRoom in appState.discoveredPagedRooms) {
      if (!seenIds.contains(pagedRoom.id)) {
        allRooms.add(pagedRoom);
        seenIds.add(pagedRoom.id);
      }
    }

    // Filter by Active Status, Active Filter (Hot / Following), Country Selector, and Search Query
    final filteredRooms = allRooms.where((r) {
      if (!r.isLive) return false;

      if (_activeFilter == 'Following') {
        if (!appState.isFollowing(r.host.id)) return false;
      }

      if (_selectedCountry.code != 'ALL') {
        final codeMatches = r.countryCode.toUpperCase() == _selectedCountry.code.toUpperCase();
        final flagMatches = r.countryFlag == _selectedCountry.flag;
        final nameMatches = r.countryName.toLowerCase() == _selectedCountry.name.toLowerCase() ||
            r.title.toLowerCase().contains(_selectedCountry.name.toLowerCase()) ||
            r.category.toLowerCase().contains(_selectedCountry.name.toLowerCase());
        if (!codeMatches && !flagMatches && !nameMatches) return false;
      }

      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        return r.title.toLowerCase().contains(q) ||
            r.host.name.toLowerCase().contains(q) ||
            r.host.numericId.contains(q);
      }

      return true; // Hot shows all sorted by dynamic heat
    }).toList();

    return Column(
      children: [
        // =========================================================================
        // 1. TOP HEADER SECTION: Voice Lounges + Icons (Lobby, Search, Add)
        // =========================================================================
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: const BoxDecoration(
            color: Color(0xFF0F0C20),
            border: Border(bottom: BorderSide(color: Color(0x1AFFFFFF), width: 0.8)),
          ),
          child: Row(
            children: [
              Row(
                children: const [
                  Icon(Icons.meeting_room_rounded, color: Color(0xFF8A2BE2), size: 22),
                  SizedBox(width: 8),
                  Text(
                    'Voice Lounges',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),

              const Spacer(),

              // Top-Right Icon Buttons: House/Lobby, Search, Add/Create Room
              // 1. Lobby/House Icon
              IconButton(
                icon: const Icon(Icons.apartment_rounded, color: Colors.white, size: 22),
                tooltip: 'Lobby Hub',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () => _showLobbyDialog(context, appState),
              ),
              const SizedBox(width: 6),

              // 2. Search Icon (🔍)
              IconButton(
                icon: Icon(
                  _isSearchOpen ? Icons.close_rounded : Icons.search_rounded,
                  color: _isSearchOpen ? const Color(0xFF00E5FF) : Colors.white,
                  size: 22,
                ),
                tooltip: 'Search Rooms',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () {
                  setState(() {
                    _isSearchOpen = !_isSearchOpen;
                    if (!_isSearchOpen) {
                      _searchController.clear();
                      _searchQuery = '';
                    }
                  });
                },
              ),
              const SizedBox(width: 6),

              // 3. Add/Create Room Icon (➕)
              IconButton(
                icon: Icon(
                  appState.myRoom != null ? Icons.meeting_room_rounded : Icons.add_circle_outline_rounded,
                  color: appState.myRoom != null ? const Color(0xFF00E5FF) : const Color(0xFFF59E0B),
                  size: 24,
                ),
                tooltip: appState.myRoom != null ? 'Open My Room' : 'Create Live Stage',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () {
                  final ownRoom = appState.myRoom;
                  if (ownRoom != null) {
                    widget.onOpenRoom(ownRoom);
                  } else {
                    _showCreateRoomSheet(context);
                  }
                },
              ),
            ],
          ),
        ),

        // Optional Expandable Search Input
        if (_isSearchOpen)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: const Color(0xFF140F2D),
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1742),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF8A2BE2)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, color: Color(0xFF00E5FF), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      autofocus: true,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: const InputDecoration(
                        hintText: 'Search by room title, host name, or ID...',
                        hintStyle: TextStyle(color: Colors.white38, fontSize: 12),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val.trim()),
                    ),
                  ),
                  if (_searchQuery.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      child: const Icon(Icons.close_rounded, color: Colors.white54, size: 16),
                    ),
                ],
              ),
            ),
          ),

        // =========================================================================
        // SCROLLABLE BODY: Banner Carousel, Rankings Cards, Filter Pills, Room Grid
        // =========================================================================
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),

                // =====================================================================
                // 2. PROMOTIONAL BANNER CAROUSEL (VIP & Live Event Banners)
                // =====================================================================
                Container(
                  height: 110,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      PageView.builder(
                        controller: _bannerPageController,
                        onPageChanged: (idx) => setState(() => _currentBannerIndex = idx),
                        itemCount: _carouselBanners.length,
                        itemBuilder: (ctx, index) {
                          final banner = _carouselBanners[index];
                          return Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: LinearGradient(
                                colors: banner['colors'] as List<Color>,
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(
                                color: (banner['accent'] as Color).withValues(alpha: 0.6),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: (banner['accent'] as Color).withValues(alpha: 0.3),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: (banner['accent'] as Color).withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: banner['accent'] as Color, width: 0.8),
                                        ),
                                        child: Text(
                                          banner['tag'] as String,
                                          style: TextStyle(
                                            color: banner['accent'] as Color,
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        banner['title'] as String,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        banner['subtitle'] as String,
                                        style: const TextStyle(color: Colors.white70, fontSize: 10),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                // Big Icon Graphic
                                Text(
                                  banner['icon'] as String,
                                  style: const TextStyle(fontSize: 42),
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                      // Carousel Dot Indicators
                      Positioned(
                        bottom: 6,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(_carouselBanners.length, (idx) {
                            final isSel = idx == _currentBannerIndex;
                            return Container(
                              margin: const EdgeInsets.symmetric(horizontal: 2.5),
                              width: isSel ? 16 : 5,
                              height: 4,
                              decoration: BoxDecoration(
                                color: isSel ? const Color(0xFFF59E0B) : Colors.white30,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            );
                          }),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // =====================================================================
                // 3. TOP RANKINGS CATEGORY CARDS (Wealth, Charm, Room)
                // =====================================================================
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Builder(
                    builder: (context) {
                      final liveHostAvatars = appState.rooms
                          .where((r) => r.host.avatar.isNotEmpty)
                          .map((r) => r.host.avatar)
                          .take(3)
                          .toList();

                      return Row(
                        children: [
                          // 1. Wealth Card (Orange/Yellow gradient)
                          Expanded(
                            child: _buildRankingCategoryCard(
                              title: 'Wealth',
                              subtitle: 'Top Donors',
                              gradient: const LinearGradient(
                                colors: [Color(0xFFF59E0B), Color(0xFFEA580C)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              accentColor: const Color(0xFFFDE68A),
                              avatars: const <String>[],
                              onTap: () => _showLeaderboardDialog(context),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // 2. Charm Card (Pink/Magenta gradient)
                          Expanded(
                            child: _buildRankingCategoryCard(
                              title: 'Charm',
                              subtitle: 'Star Hosts',
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFF2E93), Color(0xFFC026D3)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              accentColor: const Color(0xFFFBCFE8),
                              avatars: liveHostAvatars,
                              onTap: () => _showLeaderboardDialog(context),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // 3. Room Card (Cyan/Green gradient)
                          Expanded(
                            child: _buildRankingCategoryCard(
                              title: 'Room',
                              subtitle: 'Live Stages',
                              gradient: const LinearGradient(
                                colors: [Color(0xFF00E5FF), Color(0xFF10B981)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              accentColor: const Color(0xFFA7F3D0),
                              avatars: liveHostAvatars,
                              onTap: () => _showLeaderboardDialog(context),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),

                const SizedBox(height: 12),

                // =====================================================================
                // ADMIN-PINNED GLOBAL ROOMS SECTION (Above Filters)
                // =====================================================================
                _buildAdminPinnedSection(context, allRooms),

                const SizedBox(height: 12),

                // =====================================================================
                // FILTER PILLS: 'Hot' 🔥, 'Following' 👤, Country Selector 🌐
                // =====================================================================
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildFilterPill('Hot', icon: Icons.local_fire_department_rounded, iconColor: const Color(0xFFFF5722)),
                              const SizedBox(width: 8),
                              _buildFilterPill('Following', icon: Icons.person_rounded, iconColor: const Color(0xFF00E5FF)),
                              const SizedBox(width: 8),
                              _buildCountrySelectorPill(context),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Auto-Ranking Selector (Activity Heat / Daily Gifts / Hourly Gifts)
                      PopupMenuButton<RoomRankingMetric>(
                        initialValue: appState.roomRankingMetric,
                        color: const Color(0xFF1E1742),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: Colors.white12),
                        ),
                        onSelected: (metric) => appState.setRoomRankingMetric(metric),
                        itemBuilder: (ctx) => RoomRankingMetric.values.map((m) {
                          final isSelected = appState.roomRankingMetric == m;
                          return PopupMenuItem<RoomRankingMetric>(
                            value: m,
                            child: Row(
                              children: [
                                Icon(
                                  m == RoomRankingMetric.dailyGiftingVolume
                                      ? Icons.today_rounded
                                      : (m == RoomRankingMetric.hourlyGiftingVolume
                                          ? Icons.schedule_rounded
                                          : Icons.bolt_rounded),
                                  size: 14,
                                  color: isSelected
                                      ? const Color(0xFFF59E0B)
                                      : Colors.white70,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  m.label,
                                  style: TextStyle(
                                    color: isSelected
                                        ? const Color(0xFFF59E0B)
                                        : Colors.white,
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.bolt_rounded, color: Color(0xFFF59E0B), size: 12),
                              const SizedBox(width: 2),
                              Text(
                                appState.roomRankingMetric.label,
                                style: const TextStyle(
                                  color: Color(0xFFF59E0B),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const Icon(
                                Icons.arrow_drop_down_rounded,
                                color: Color(0xFFF59E0B),
                                size: 14,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                // =====================================================================
                // 4. DYNAMIC ROOM CARDS GRID (Auto-Ranking 2-Column Grid)
                // =====================================================================
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: appState.isLoadingRooms && allRooms.isEmpty
                      ? Container(
                          padding: const EdgeInsets.symmetric(vertical: 48),
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              SizedBox(
                                width: 28,
                                height: 28,
                                child: CircularProgressIndicator(
                                  color: Color(0xFF8A2BE2),
                                  strokeWidth: 2.5,
                                ),
                              ),
                              SizedBox(height: 12),
                              Text(
                                'Syncing live voice lounges...',
                                style: TextStyle(color: Colors.white70, fontSize: 12),
                              ),
                            ],
                          ),
                        )
                      : (appState.roomsError != null && allRooms.isEmpty)
                          ? Container(
                              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                              alignment: Alignment.center,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.cloud_off_rounded, color: Color(0xFFEF4444), size: 36),
                                  const SizedBox(height: 10),
                                  Text(
                                    appState.roomsError!,
                                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                    textAlign: TextAlign.center,
                                  ),
                                  if (appState.roomsError!.contains('permission-denied')) ...[
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Firestore rules in Firebase Console (vox-live-48978) are blocking /rooms reads. Publish the updated firestore.rules in Firebase Console.',
                                      style: TextStyle(color: Color(0xFFFCA5A5), fontSize: 11),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                  const SizedBox(height: 14),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF8A2BE2),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    icon: const Icon(Icons.refresh_rounded, size: 16),
                                    label: const Text('Retry Connection'),
                                    onPressed: () => appState.refreshRooms(),
                                  ),
                                ],
                              ),
                            )
                          : filteredRooms.isEmpty
                              ? Container(
                                  margin: const EdgeInsets.symmetric(vertical: 24),
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF140F2D),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: Colors.white12),
                                  ),
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 52,
                                        height: 52,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: const Color(0xFF8A2BE2).withValues(alpha: 0.2),
                                          border: Border.all(color: const Color(0xFF8A2BE2)),
                                        ),
                                        child: const Icon(Icons.radio_rounded, color: Color(0xFF00E5FF), size: 26),
                                      ),
                                      const SizedBox(height: 12),
                                      const Text(
                                        'No Live Audio Lounges',
                                        style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(height: 6),
                                      const Text(
                                        'Be the first broadcaster to host a 15-armchair voice lounge!',
                                        style: TextStyle(color: Colors.white54, fontSize: 11),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 16),
                                      ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF8A2BE2),
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                        ),
                                        icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                                        label: const Text('Start Live Stage', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                        onPressed: () => _showCreateRoomSheet(context),
                                      ),
                                    ],
                                  ),
                                )
                              : GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    crossAxisSpacing: 10,
                                    mainAxisSpacing: 12,
                                    childAspectRatio: 0.88,
                                  ),
                                  itemCount: filteredRooms.length,
                                  itemBuilder: (ctx, index) {
                            final room = filteredRooms[index];
                            final rank = index + 1;

                            return GestureDetector(
                              onTap: () => widget.onOpenRoom(room),
                              child: Container(
                                decoration: _getCardFrameDecoration(room.frameType),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Stack(
                                    children: [
                                      // Room Cover Image Thumbnail (safe fallback when avatar/thumbnail empty)
                                      Positioned.fill(
                                        child: Builder(
                                          builder: (_) {
                                            final coverUrl = _resolveRoomCoverUrl(room);
                                            if (coverUrl == null) {
                                              return _buildRoomCoverFallback(room);
                                            }
                                            return Image.network(
                                              coverUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  _buildRoomCoverFallback(room),
                                            );
                                          },
                                        ),
                                      ),

                                      // Gradient scrim for contrast
                                      Positioned.fill(
                                        child: Container(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                Colors.black.withValues(alpha: 0.4),
                                                Colors.transparent,
                                                Colors.black.withValues(alpha: 0.85),
                                              ],
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              stops: const [0.0, 0.4, 1.0],
                                            ),
                                          ),
                                        ),
                                      ),

                                      // Top Header inside card: Rank Badge & Listener Count
                                      Positioned(
                                        top: 8,
                                        left: 8,
                                        right: 8,
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            // Auto-Rank Badge (#1, #2, #3, ...)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                gradient: rank == 1
                                                    ? const LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFF59E0B)])
                                                    : (rank == 2
                                                        ? const LinearGradient(colors: [Color(0xFFE2E8F0), Color(0xFF94A3B8)])
                                                        : const LinearGradient(colors: [Color(0xFF8A2BE2), Color(0xFF4F46E5)])),
                                                borderRadius: BorderRadius.circular(8),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.black.withValues(alpha: 0.4),
                                                    blurRadius: 4,
                                                  ),
                                                ],
                                              ),
                                              child: Text(
                                                'TOP $rank',
                                                style: const TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w900),
                                              ),
                                            ),

                                            // Listener count pill with Equalizer wave
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.black.withValues(alpha: 0.65),
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Row(
                                                children: [
                                                  const Icon(Icons.graphic_eq_rounded, color: Color(0xFF00E5FF), size: 10),
                                                  const SizedBox(width: 3),
                                                  Text(
                                                    _formatListeners(room.listenersCount),
                                                    style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Center Floating Tag if PK
                                      if (room.tag == 'PK')
                                        Positioned(
                                          top: 36,
                                          left: 8,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFF2E93),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: const Text('PK BATTLE', style: TextStyle(color: Colors.white, fontSize: 7.5, fontWeight: FontWeight.w900)),
                                          ),
                                        ),

                                      // Bottom Info: Host Avatar, Flag, Room Title, and Gifting Heat
                                      Positioned(
                                        bottom: 8,
                                        left: 8,
                                        right: 8,
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Row(
                                              children: [
                                                // Host Avatar with glowing ring
                                                Container(
                                                  width: 24,
                                                  height: 24,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
                                                  ),
                                                  child: ClipOval(
                                                    child: _isValidNetworkUrl(room.host.avatar)
                                                        ? Image.network(
                                                            room.host.avatar.trim(),
                                                            fit: BoxFit.cover,
                                                            errorBuilder: (_, __, ___) =>
                                                                _buildHostAvatarFallback(room.host.name),
                                                          )
                                                        : _buildHostAvatarFallback(room.host.name),
                                                  ),
                                                ),
                                                const SizedBox(width: 5),

                                                // Country Flag
                                                Text(
                                                  room.countryFlag,
                                                  style: const TextStyle(fontSize: 12),
                                                ),
                                                const SizedBox(width: 4),

                                                // Host Name
                                                Expanded(
                                                  child: Text(
                                                    room.host.name,
                                                    style: const TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.w500),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),

                                            // Room Title
                                            Text(
                                              room.title,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                height: 1.2,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 3),

                                            // Gifting Heat Score Pill
                                            Row(
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFFF59E0B).withValues(alpha: 0.25),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: Text(
                                                    appState.roomRankingMetric == RoomRankingMetric.dailyGiftingVolume
                                                        ? '🎁 ${room.dailyGiftingVolume} 24h'
                                                        : (appState.roomRankingMetric == RoomRankingMetric.hourlyGiftingVolume
                                                            ? '⚡ ${room.hourlyGiftingVolume} 1h'
                                                            : '🔥 ${room.heatScore ~/ 1000}K Heat'),
                                                    style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 8, fontWeight: FontWeight.bold),
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFF8A2BE2).withValues(alpha: 0.3),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: Text(
                                                    room.roomBadge,
                                                    style: const TextStyle(color: Color(0xFFC084FC), fontSize: 8, fontWeight: FontWeight.bold),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),

                if (appState.hasMoreDiscoverRooms)
                  Padding(
                    padding: const EdgeInsets.only(top: 14, left: 14, right: 14),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF00E5FF),
                          side: BorderSide(
                            color: const Color(0xFF00E5FF).withValues(alpha: 0.45),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                        onPressed: appState.isLoadingMoreRooms
                            ? null
                            : () => appState.loadDiscoverRoomsPage(loadMore: true),
                        icon: appState.isLoadingMoreRooms
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFF00E5FF),
                                ),
                              )
                            : const Icon(Icons.expand_more_rounded, size: 18),
                        label: Text(
                          appState.isLoadingMoreRooms
                              ? 'Loading More Rooms...'
                              : 'Load More Live Rooms',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // --- Helper Widget: 3 Gradient Category Cards (Wealth, Charm, Room) ---
  Widget _buildRankingCategoryCard({
    required String title,
    required String subtitle,
    required LinearGradient gradient,
    required Color accentColor,
    required List<String> avatars,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 82,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: gradient,
          boxShadow: [
            BoxShadow(
              color: gradient.colors.first.withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900),
                ),
                Text(
                  subtitle,
                  style: TextStyle(color: accentColor, fontSize: 8.5, fontWeight: FontWeight.bold),
                ),
              ],
            ),

            // Top 3 Overlapping Avatars or clean podium label
            SizedBox(
              height: 24,
              child: avatars.isNotEmpty
                  ? Stack(
                      children: [
                        for (int i = 0; i < avatars.length && i < 3; i++)
                          Positioned(
                            left: i * 14.0,
                            child: _buildRankAvatar(
                              avatars[i],
                              '#${i + 1}',
                              i == 0
                                  ? const Color(0xFFFFD700)
                                  : (i == 1 ? const Color(0xFFE2E8F0) : const Color(0xFFD97706)),
                            ),
                          ),
                      ],
                    )
                  : Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'LIVE BOARD',
                            style: TextStyle(
                              color: accentColor,
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRankAvatar(String url, String rankLabel, Color ringColor) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ringColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 4,
          ),
        ],
      ),
      child: ClipOval(
        child: url.startsWith('http')
            ? Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: const Color(0xFF1E1742),
                  child: Center(
                    child: Text(
                      rankLabel,
                      style: TextStyle(color: ringColor, fontSize: 7, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              )
            : Container(
                color: const Color(0xFF1E1742),
                child: Center(
                  child: Text(
                    rankLabel,
                    style: TextStyle(color: ringColor, fontSize: 7, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
      ),
    );
  }

  // --- Helper Widget: Filter Pills ---
  Widget _buildFilterPill(String label, {required IconData icon, required Color iconColor}) {
    final isSel = _activeFilter == label;
    return GestureDetector(
      onTap: () => setState(() => _activeFilter = label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSel ? const Color(0xFF1E1742) : Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSel ? const Color(0xFFC084FC) : Colors.white12,
            width: isSel ? 1.2 : 0.8,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: 12),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: isSel ? Colors.white : Colors.white70,
                fontSize: 11,
                fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- Helper Widget: Searchable Country Selector Pill ---
  Widget _buildCountrySelectorPill(BuildContext context) {
    return GestureDetector(
      onTap: () => _showCountryPickerBottomSheet(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1742),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFF00E5FF).withValues(alpha: 0.6),
            width: 1.0,
          ),
        ),
        child: Row(
          children: [
            Text(_selectedCountry.flag, style: const TextStyle(fontSize: 12)),
            const SizedBox(width: 4),
            Text(
              _selectedCountry.code == 'ALL' ? 'Worldwide' : _selectedCountry.code,
              style: const TextStyle(
                color: Color(0xFF00E5FF),
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 2),
            const Icon(Icons.arrow_drop_down_rounded, color: Color(0xFF00E5FF), size: 16),
          ],
        ),
      ),
    );
  }

  // --- Searchable Country Picker Bottom Sheet (Full 249 ISO-3166 + Worldwide) ---
  Future<void> _showCountryPickerBottomSheet(BuildContext context) async {
    final appState = context.read<AppState>();
    final picked = await CountryPickerSheet.show(
      context,
      selectedCode: _selectedCountry.code,
      allowWorldwide: true,
      title: 'Filter Rooms by Country / Region',
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedCountry = CountryOption(
          code: picked.code,
          name: picked.name,
          flag: picked.flagEmoji,
        );
      });
      appState.setCountryFilter(picked.code);
    }
  }

  // --- Admin-Pinned Global Rooms Section ---
  Widget _buildAdminPinnedSection(BuildContext context, List<RoomModel> allRooms) {
    final pinned = allRooms.where((r) => r.isPinned || r.tag == 'PINNED').toList();
    if (pinned.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.push_pin_rounded, color: Color(0xFFF59E0B), size: 15),
              SizedBox(width: 5),
              Text(
                'ADMIN PINNED LOUNGES',
                style: TextStyle(
                  color: Color(0xFFF59E0B),
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 94,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: pinned.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (ctx, idx) {
                final room = pinned[idx];
                return GestureDetector(
                  onTap: () => widget.onOpenRoom(room),
                  child: Container(
                    width: 240,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2E174D), Color(0xFF1E133A)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFF59E0B), width: 1.2),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.25),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Stack(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFF2E174D),
                              ),
                              child: ClipOval(
                                child: _isValidNetworkUrl(room.host.avatar)
                                    ? Image.network(
                                        room.host.avatar.trim(),
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            _buildHostAvatarFallback(room.host.name),
                                      )
                                    : _buildHostAvatarFallback(room.host.name),
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFF59E0B),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.push_pin_rounded, size: 9, color: Colors.black),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                room.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${room.countryFlag} Host: ${room.host.name}',
                                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF8A2BE2).withValues(alpha: 0.35),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '🔥 ${room.heatScore}',
                                      style: const TextStyle(color: Color(0xFFC084FC), fontSize: 9, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${_formatListeners(room.listenersCount)} live',
                                    style: const TextStyle(color: Color(0xFF00E5FF), fontSize: 9, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  bool _isValidNetworkUrl(String? raw) {
    final trimmed = raw?.trim() ?? '';
    return trimmed.startsWith('https://') || trimmed.startsWith('http://');
  }

  String? _resolveRoomCoverUrl(RoomModel room) {
    if (_isValidNetworkUrl(room.thumbnail)) return room.thumbnail!.trim();
    if (_isValidNetworkUrl(room.host.avatar)) return room.host.avatar.trim();
    return null;
  }

  Widget _buildRoomCoverFallback(RoomModel room) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF2B1754), Color(0xFF140F2D), Color(0xFF0F172A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(
          Icons.spatial_audio_off_rounded,
          color: const Color(0xFF00E5FF).withValues(alpha: 0.45),
          size: 40,
        ),
      ),
    );
  }

  Widget _buildHostAvatarFallback(String name) {
    final initial = name.trim().isNotEmpty ? name.trim().substring(0, 1).toUpperCase() : 'V';
    return Container(
      color: const Color(0xFF2E174D),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: const TextStyle(
          color: Color(0xFFFFD700),
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
