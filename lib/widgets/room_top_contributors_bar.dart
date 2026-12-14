import 'package:material_ui/material_ui.dart';
import '../models/room_leaderboard_model.dart';
import '../services/room_service.dart';
import 'couple_badge_widget.dart';

/// Room Header Top Contributors Strip displaying Gold (#1), Silver (#2), and Bronze (#3)
/// medal badges for the room's leading gift contributors, with a modal sheet for the full Top 10.
class RoomTopContributorsBar extends StatelessWidget {
  final String roomId;
  final RoomService? roomService;

  const RoomTopContributorsBar({
    super.key,
    required this.roomId,
    this.roomService,
  });

  static Color _medalColor(int rank) {
    switch (rank) {
      case 1:
        return const Color(0xFFFFD700); // Gold
      case 2:
        return const Color(0xFFE2E8F0); // Silver
      case 3:
        return const Color(0xFFCD7F32); // Bronze
      default:
        return Colors.white54;
    }
  }

  static String _medalEmoji(int rank) {
    switch (rank) {
      case 1:
        return '🥇';
      case 2:
        return '🥈';
      case 3:
        return '🥉';
      default:
        return '#$rank';
    }
  }

  void _openTop10Sheet(
    BuildContext context,
    List<RoomContributorModel> contributors,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF140F2D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            const Row(
              children: [
                Icon(
                  Icons.emoji_events_rounded,
                  color: Color(0xFFFFD700),
                  size: 20,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Room Top 10 Contributors',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (contributors.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Text(
                  'Send the first virtual gift to claim #1 Gold!',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 340),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: contributors.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final item = contributors[index];
                    final rank = item.rank > 0 ? item.rank : index + 1;
                    final badgeColor = _medalColor(rank);

                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1742),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: rank <= 3
                              ? badgeColor.withValues(alpha: 0.55)
                              : Colors.white10,
                        ),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 28,
                            child: Text(
                              _medalEmoji(rank),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: badgeColor,
                                fontSize: rank <= 3 ? 16 : 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.all(1.5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: rank <= 3 ? badgeColor : Colors.white24,
                                width: rank <= 3 ? 1.8 : 1,
                              ),
                            ),
                            child: CircleAvatar(
                              radius: 16,
                              backgroundImage: NetworkImage(item.userAvatar),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        item.userName,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    CoupleBadgeWidget(
                                      userId: item.userId,
                                      compact: true,
                                    ),
                                  ],
                                ),
                                Text(
                                  'Lv.${item.userLevel}',
                                  style: const TextStyle(
                                    color: Color(0xFFC084FC),
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.monetization_on_rounded,
                                  color: Color(0xFFF59E0B), size: 13),
                              const SizedBox(width: 3),
                              Text(
                                '${item.totalGiftsSent}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: rank <= 3
                                      ? badgeColor
                                      : const Color(0xFFF59E0B),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = roomService ?? RoomService();

    return StreamBuilder<List<RoomContributorModel>>(
      stream: service.streamRoomLeaderboard(roomId, limit: 10),
      builder: (context, snapshot) {
        final contributors = snapshot.data ?? const <RoomContributorModel>[];
        final topThree = contributors.take(3).toList();

        return GestureDetector(
          onTap: () => _openTop10Sheet(context, contributors),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.28),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              children: [
                const Icon(Icons.emoji_events_rounded,
                    color: Color(0xFFFFD700), size: 14),
                const SizedBox(width: 5),
                const Expanded(
                  child: Text(
                    'Top Contributors',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (topThree.isEmpty)
                  const Text(
                    'Be #1 🥇',
                    style: TextStyle(
                      color: Color(0xFFFFD700),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: topThree.asMap().entries.map((entry) {
                      final rank = entry.key + 1;
                      final c = entry.value;
                      final medalColor = _medalColor(rank);

                      return Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.bottomRight,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(1.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: medalColor,
                                  width: 1.8,
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 11,
                                backgroundImage: NetworkImage(c.userAvatar),
                              ),
                            ),
                            Positioned(
                              bottom: -2,
                              right: -3,
                              child: Container(
                                width: 13,
                                height: 13,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: medalColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFF140F2D),
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  '$rank',
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontSize: 7.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded,
                    color: Colors.white54, size: 15),
              ],
            ),
          ),
        );
      },
    );
  }
}
