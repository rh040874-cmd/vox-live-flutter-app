import 'package:material_ui/material_ui.dart';

class VisitorsSheet extends StatelessWidget {
  const VisitorsSheet({super.key});

  final List<Map<String, dynamic>> _visitors = const [
    {
      'name': 'Ayesha Malik',
      'id': '992811',
      'avatar': 'https://images.unsplash.com/photo-1517841905240-472988babdf9?w=150',
      'time': '12 mins ago',
      'level': 28,
      'isFollowing': true,
      'badge': 'Top Supporter',
      'badgeColor': Color(0xFFF59E0B),
    },
    {
      'name': 'Zayn Shah',
      'id': '448102',
      'avatar': 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150',
      'time': '1 hour ago',
      'level': 35,
      'isFollowing': true,
      'badge': 'Guardian',
      'badgeColor': Color(0xFF00E5FF),
    },
    {
      'name': 'Zoya Queen',
      'id': '772911',
      'avatar': 'https://images.unsplash.com/photo-1524504388940-b1c1722653e1?w=150',
      'time': '3 hours ago',
      'level': 24,
      'isFollowing': false,
      'badge': 'CP Partner',
      'badgeColor': Color(0xFFFF2E93),
    },
    {
      'name': 'DJ Shadow PK',
      'id': '331902',
      'avatar': 'https://images.unsplash.com/photo-1570295999919-56ceb5ecca61?w=150',
      'time': 'Yesterday',
      'level': 42,
      'isFollowing': true,
      'badge': 'VIP Broadcaster',
      'badgeColor': Color(0xFF8A2BE2),
    },
    {
      'name': 'CyberKnight ⚡',
      'id': '332901',
      'avatar': 'https://images.unsplash.com/photo-1539571696357-5a69c17a67c6?w=150',
      'time': '2 days ago',
      'level': 38,
      'isFollowing': false,
      'badge': 'PK Champ',
      'badgeColor': Color(0xFF10B981),
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Color(0xFF140F2D),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.visibility_rounded, color: Color(0xFF00E5FF), size: 22),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text('Profile Visitors', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                    Text('69 people viewed your profile recently', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
                  ],
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white54),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          const Divider(color: Colors.white10, height: 1),

          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: _visitors.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (ctx, index) {
                final visitor = _visitors[index];

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1742),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundImage: NetworkImage(visitor['avatar'] as String),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    visitor['name'] as String,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: (visitor['badgeColor'] as Color).withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    visitor['badge'] as String,
                                    style: TextStyle(color: visitor['badgeColor'] as Color, fontSize: 8, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Wrap(
                              spacing: 8,
                              runSpacing: 2,
                              children: [
                                Text(
                                  'ID: #${visitor['id']}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF94A3B8),
                                    fontSize: 10,
                                  ),
                                ),
                                Text(
                                  visitor['time'] as String,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: (visitor['isFollowing'] as bool) ? Colors.white12 : const Color(0xFF8A2BE2),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Interacted with ${visitor['name']}! 👋')),
                          );
                        },
                        child: Text((visitor['isFollowing'] as bool) ? 'Mutual' : 'Follow'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
