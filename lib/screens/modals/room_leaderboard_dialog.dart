import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../theme/vox_theme.dart';

class RoomLeaderboardDialog extends StatefulWidget {
  const RoomLeaderboardDialog({super.key});

  @override
  State<RoomLeaderboardDialog> createState() => _RoomLeaderboardDialogState();
}

class _RoomLeaderboardDialogState extends State<RoomLeaderboardDialog> {
  int _activeTab = 0; // 0 = Star Hosts, 1 = Rich Givers, 2 = Agencies
  bool _isLoading = false;
  List<Map<String, dynamic>> _liveHosts = [];
  List<Map<String, dynamic>> _liveGivers = [];

  @override
  void initState() {
    super.initState();
    _loadLiveLeaderboards();
  }

  Future<void> _loadLiveLeaderboards() async {
    setState(() => _isLoading = true);
    try {
      final roomsSnap = await FirebaseFirestore.instance
          .collection('rooms')
          .orderBy('heatScore', descending: true)
          .limit(10)
          .get();

      if (roomsSnap.docs.isNotEmpty) {
        _liveHosts = roomsSnap.docs.asMap().entries.map((entry) {
          final data = entry.value.data();
          return {
            'rank': entry.key + 1,
            'name': data['hostName'] ?? 'Host',
            'avatar': data['hostAvatar'] ?? 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=240',
            'score': '${data['diamondsCount'] ?? 0} Beans',
            'level': data['roomLevel'] ?? 1,
            'badge': data['roomBadge'] ?? 'V1',
          };
        }).toList();
      }

      final profilesSnap = await FirebaseFirestore.instance
          .collection('publicProfiles')
          .orderBy('level', descending: true)
          .limit(10)
          .get();

      if (profilesSnap.docs.isNotEmpty) {
        _liveGivers = profilesSnap.docs.asMap().entries.map((entry) {
          final data = entry.value.data();
          return {
            'rank': entry.key + 1,
            'name': data['name'] ?? 'User',
            'avatar': data['avatar'] ?? 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=240',
            'score': 'Level ${data['level'] ?? 1}',
            'level': data['level'] ?? 1,
            'badge': data['avatarFrame'] ?? 'VIP',
          };
        }).toList();
      }
    } catch (e) {
      debugPrint('[RoomLeaderboard] Using fallback rankings: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  final List<Map<String, dynamic>> _agencies = const [
    {
      'rank': 1,
      'name': 'Royal Phoenix Talent Agency',
      'agencyId': '#108',
      'score': '24,500,000 Points',
      'members': '48 Broadcasters',
      'icon': '🦅',
    },
    {
      'rank': 2,
      'name': 'Imperial Sovereign Guild',
      'agencyId': '#001',
      'score': '18,200,000 Points',
      'members': '36 Broadcasters',
      'icon': '👑',
    },
    {
      'rank': 3,
      'name': 'Neon Cyber Squad Asia',
      'agencyId': '#077',
      'score': '12,900,000 Points',
      'members': '29 Broadcasters',
      'icon': '⚡',
    },
  ];

  Color _getRankColor(int rank) {
    switch (rank) {
      case 1:
        return const Color(0xFFF59E0B);
      case 2:
        return const Color(0xFF94A3B8);
      case 3:
        return const Color(0xFFD97706);
      default:
        return Colors.white54;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF140F2D),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Color(0xFF8A2BE2), width: 1.5),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 520),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Title Bar
            Row(
              children: [
                const Icon(Icons.emoji_events_rounded, color: Color(0xFFF59E0B), size: 24),
                const SizedBox(width: 8),
                const Text(
                  'VOX Weekly Hall of Fame',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Tab bar
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1742),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  _buildTabItem(0, 'Star Hosts'),
                  _buildTabItem(1, 'Top Givers'),
                  _buildTabItem(2, 'Agencies'),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Rankings List
            Expanded(
              child: _activeTab == 2 ? _buildAgencyList() : _buildUserRankList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabItem(int index, String title) {
    final isSel = _activeTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _activeTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSel ? VoxTheme.primaryPurple : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(
              title,
              style: TextStyle(
                color: isSel ? Colors.white : Colors.white60,
                fontSize: 11,
                fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUserRankList() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFF59E0B)),
      );
    }
    final list = _activeTab == 0 ? _liveHosts : _liveGivers;
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.military_tech_outlined, color: Colors.white24, size: 40),
            SizedBox(height: 8),
            Text(
              'No rankings recorded yet.',
              style: TextStyle(color: Colors.white54, fontSize: 13, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 4),
            Text(
              'Broadcast live or send gifts to appear on the leaderboard!',
              style: TextStyle(color: Colors.white38, fontSize: 10),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (ctx, index) {
        final item = list[index];
        final rank = item['rank'] as int;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1742),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: rank == 1 ? const Color(0xFFF59E0B).withValues(alpha: 0.5) : Colors.white10),
          ),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: _getRankColor(rank).withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    '$rank',
                    style: TextStyle(color: _getRankColor(rank), fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CircleAvatar(
                radius: 18,
                backgroundImage: NetworkImage(item['avatar'] as String),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['name'] as String,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                      maxLines: 1,
                    ),
                    Text(
                      item['score'] as String,
                      style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 10, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF8A2BE2).withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  item['badge'] as String,
                  style: const TextStyle(color: Color(0xFFC084FC), fontSize: 9, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAgencyList() {
    return ListView.separated(
      itemCount: _agencies.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (ctx, index) {
        final item = _agencies[index];
        final rank = item['rank'] as int;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1742),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: rank == 1 ? const Color(0xFFF59E0B).withValues(alpha: 0.5) : Colors.white10),
          ),
          child: Row(
            children: [
              Text(
                item['icon'] as String,
                style: const TextStyle(fontSize: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['name'] as String,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                      maxLines: 1,
                    ),
                    Text(
                      '${item['agencyId']} · ${item['members']}',
                      style: const TextStyle(color: Colors.white54, fontSize: 10),
                    ),
                  ],
                ),
              ),
              Text(
                item['score'] as String,
                style: const TextStyle(color: Color(0xFF00E5FF), fontSize: 10, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        );
      },
    );
  }
}
