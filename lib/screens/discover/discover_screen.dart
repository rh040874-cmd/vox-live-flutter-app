import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../providers/app_state.dart';
import '../../models/room_model.dart';
import '../../models/banner_model.dart';

class DiscoverScreen extends StatefulWidget {
  final Function(RoomModel) onOpenRoom;
  final VoidCallback onOpenHostCenter;

  const DiscoverScreen({
    super.key,
    required this.onOpenRoom,
    required this.onOpenHostCenter,
  });

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final PageController _bannerPageController = PageController();
  Timer? _autoSlideTimer;
  int _currentBannerPage = 0;

  final List<Map<String, dynamic>> _activities = const [
    {
      'title': 'VOX HONOURSHIP 👑',
      'subtitle': 'Imperial Hall of Prestige · Sovereign Entitlement',
      'badge': 'ROYAL',
      'reward': 'Throne Frame & 1,000,000 Coins',
      'endsIn': '2 Days 18 Hours',
      'gradient': [Color(0xFF2A1705), Color(0xFF4E2D09)],
      'accent': Color(0xFFFBBF24),
      'rules': 'Top 3 broadacasters receive lifetime Sovereign Owner Badges and custom animated frames.',
    },
    {
      'title': 'VOX ROYAL VIP ARENA 🦁',
      'subtitle': 'Imperial Lion Crest & Velvet Privilege',
      'badge': 'VIP',
      'reward': 'Golden Lion Entrance & 24K Avatar Ring',
      'endsIn': '4 Days 06 Hours',
      'gradient': [Color(0xFF3F160D), Color(0xFF632212)],
      'accent': Color(0xFFF59E0B),
      'rules': 'Awarded to top ranking broadcasters and supporters in seasonal lounge challenges.',
    },
    {
      'title': 'VOX CHARMING STAR ✨',
      'subtitle': 'Grand Stage Spotlight · Crowned Gala',
      'badge': 'STAR',
      'reward': 'Crowned Star Scepter & Violet Stage Aura',
      'endsIn': '1 Day 12 Hours',
      'gradient': [Color(0xFF290D3E), Color(0xFF49166E)],
      'accent': Color(0xFFE879F9),
      'rules': 'Hosts with maximum microphone stage hours and gifted roses receive featured banner promotion.',
    },
    {
      'title': 'Monthly Customized Gifts 🛡️',
      'subtitle': 'Golden Paladin Armor · Bespoke Treasure',
      'badge': 'LIMITED',
      'reward': 'Custom Animated Room Gift',
      'endsIn': '6 Days 22 Hours',
      'gradient': [Color(0xFF38200C), Color(0xFF5C3716)],
      'accent': Color(0xFFFDE68A),
      'rules': 'Winning Agency unlocks a custom 3D animated room gift with agency crest.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _startAutoSlideTimer();
  }

  void _startAutoSlideTimer() {
    _autoSlideTimer?.cancel();
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_bannerPageController.hasClients) return;
      final appState = context.read<AppState>();
      final activeBanners = appState.banners.where((b) => b.isCurrentlyActive()).toList();
      if (activeBanners.length <= 1) return;
      final nextPage = (_currentBannerPage + 1) % activeBanners.length;
      _bannerPageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _bannerPageController.dispose();
    super.dispose();
  }

  void _handleBannerTap(BuildContext context, EventBannerModel banner, AppState appState) {
    final targetRoomId = banner.linkedRoomId.trim();
    if (targetRoomId.isNotEmpty) {
      final matched = appState.rooms.where((r) => r.id == targetRoomId).toList();
      if (matched.isNotEmpty) {
        widget.onOpenRoom(matched.first);
        return;
      }
      if (appState.rooms.isNotEmpty) {
        widget.onOpenRoom(appState.rooms.first);
        return;
      }
    }

    final actionUrl = banner.targetActionUrl?.trim() ?? '';
    if (actionUrl.startsWith('voxlive://room/')) {
      final roomId = actionUrl.replaceFirst('voxlive://room/', '');
      final matched = appState.rooms.where((r) => r.id == roomId).toList();
      if (matched.isNotEmpty) {
        widget.onOpenRoom(matched.first);
        return;
      }
    } else if (actionUrl == 'voxlive://host') {
      widget.onOpenHostCenter();
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF140F2D),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              banner.badgeTag,
              style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 11, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              banner.title,
              style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
            ),
            if (banner.subtitle.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(banner.subtitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
            if (actionUrl.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                actionUrl,
                style: const TextStyle(color: Color(0xFF00E5FF), fontSize: 11),
              ),
            ],
            const SizedBox(height: 16),
            if (appState.rooms.isNotEmpty)
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8A2BE2),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    widget.onOpenRoom(appState.rooms.first);
                  },
                  child: Text(banner.actionLabel, style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showActivityDetailSheet(BuildContext context, Map<String, dynamic> act, AppState appState) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF140F2D),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (act['accent'] as Color).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: act['accent'] as Color),
                  ),
                  child: Text(
                    act['badge'] as String,
                    style: TextStyle(color: act['accent'] as Color, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    act['title'] as String,
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              act['subtitle'] as String,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 16),

            // Time & Reward highlight box
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1742),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: (act['accent'] as Color).withValues(alpha: 0.3)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.timer_rounded, color: Color(0xFF00E5FF), size: 16),
                      const SizedBox(width: 6),
                      const Text('Countdown:', style: TextStyle(color: Colors.white54, fontSize: 11)),
                      const Spacer(),
                      Flexible(
                        child: Text(
                          act['endsIn'] as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            color: Color(0xFF00E5FF),
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(color: Colors.white10, height: 16),
                  Row(
                    children: [
                      const Icon(Icons.card_giftcard_rounded, color: Color(0xFFF59E0B), size: 16),
                      const SizedBox(width: 6),
                      const Text('Grand Prize:', style: TextStyle(color: Colors.white54, fontSize: 11)),
                      const Spacer(),
                      Flexible(
                        child: Text(
                          act['reward'] as String,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: act['accent'] as Color,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Event Rules
            const Text('Event Rules & Participation', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
            const SizedBox(height: 4),
            Text(
              act['rules'] as String,
              style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.4),
            ),
            const SizedBox(height: 20),

            // Enter Official Stage Button
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: act['accent'] as Color,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 6,
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  if (appState.rooms.isNotEmpty) {
                    widget.onOpenRoom(appState.rooms[0]);
                  }
                },
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.mic_rounded, size: 18),
                    SizedBox(width: 6),
                    Text('Join Event Voice Stage', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBannerCarousel(BuildContext context, AppState appState, List<EventBannerModel> banners) {
    if (banners.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      children: [
        SizedBox(
          height: 156,
          width: double.infinity,
          child: PageView.builder(
            controller: _bannerPageController,
            itemCount: banners.length,
            onPageChanged: (index) {
              setState(() {
                _currentBannerPage = index;
              });
            },
            itemBuilder: (ctx, index) {
              final banner = banners[index];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: GestureDetector(
                  onTap: () => _handleBannerTap(context, banner, appState),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF8A2BE2), Color(0xFF4F46E5), Color(0xFF00E5FF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF8A2BE2).withValues(alpha: 0.32),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (banner.imageUrl.isNotEmpty)
                          Image.network(
                            banner.imageUrl,
                            fit: BoxFit.cover,
                            cacheWidth: 900,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                        Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xCC0F0C20), Color(0x881A1235), Color(0x44000000)],
                              begin: Alignment.bottomLeft,
                              end: Alignment.topRight,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  banner.badgeTag,
                                  style: const TextStyle(color: Colors.black, fontSize: 9, fontWeight: FontWeight.w900),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                banner.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900),
                              ),
                              if (banner.subtitle.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  banner.subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                                ),
                              ],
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
        if (banners.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(banners.length, (idx) {
              final isSelected = idx == _currentBannerPage;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: isSelected ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF00E5FF) : Colors.white24,
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final activeBanners = appState.banners.where((b) => b.isCurrentlyActive()).toList();

    return RefreshIndicator(
      onRefresh: appState.refreshBanners,
      color: const Color(0xFF00E5FF),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Dynamic Firestore-Backed Discover Banner Carousel (Server-ordered + Cached)
            _buildBannerCarousel(context, appState, activeBanners),

            const SizedBox(height: 20),

            // VIP Activity Header
            Row(
              children: const [
                Icon(Icons.workspace_premium_rounded, color: Color(0xFFF59E0B), size: 20),
                SizedBox(width: 8),
                Text(
                  'Prestige & VIP Activities',
                  style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // VIP Activities List
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _activities.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (ctx, index) {
                final act = _activities[index];

                return GestureDetector(
                  onTap: () => _showActivityDetailSheet(context, act, appState),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        colors: act['gradient'] as List<Color>,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(color: (act['accent'] as Color).withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: (act['accent'] as Color).withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      act['badge'] as String,
                                      style: TextStyle(color: act['accent'] as Color, fontSize: 9, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      act['title'] as String,
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(act['subtitle'] as String, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                              const SizedBox(height: 4),
                              Text('🎁 Reward: ${act['reward']}', style: TextStyle(color: act['accent'] as Color, fontSize: 10, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: act['accent'] as Color,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => _showActivityDetailSheet(context, act, appState),
                          child: const Text('View'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
