import 'package:material_ui/material_ui.dart';
import '../models/couple_model.dart';
import '../services/couple_service.dart';

/// Reusable badge pill displaying a user's real-time Couple / CP tier and level.
/// Connects dynamically to `/couples` streams via [CoupleService].
class CoupleBadgeWidget extends StatelessWidget {
  final String userId;
  final CoupleModel? couple;
  final int fallbackLevel;
  final bool compact;
  final CoupleService? coupleService;

  const CoupleBadgeWidget({
    super.key,
    required this.userId,
    this.couple,
    this.fallbackLevel = 0,
    this.compact = false,
    this.coupleService,
  });

  @override
  Widget build(BuildContext context) {
    if (couple != null) {
      if (!couple!.isActive) return const SizedBox.shrink();
      return _buildBadge(couple!.badgeLevel, couple!.intimacyPoints);
    }

    final service = coupleService ?? CoupleService();
    return StreamBuilder<CoupleModel?>(
      stream: service.streamActiveCoupleForUser(userId),
      builder: (context, snapshot) {
        final activeCouple = snapshot.data;
        if (activeCouple != null && activeCouple.isActive) {
          return _buildBadge(
            activeCouple.badgeLevel,
            activeCouple.intimacyPoints,
          );
        }
        if (fallbackLevel > 0) {
          return _buildBadge(fallbackLevel, 0);
        }
        return const SizedBox.shrink();
      },
    );
  }

  Widget _buildBadge(int level, int intimacyPoints) {
    final tier = CoupleModel.tierForLevel(level);
    final primary = Color(tier.primaryColorHex);
    final secondary = Color(tier.secondaryColorHex);

    if (compact) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [primary, secondary]),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white54, width: 0.6),
          boxShadow: [
            BoxShadow(
              color: primary.withValues(alpha: 0.45),
              blurRadius: 4,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tier.emoji, style: const TextStyle(fontSize: 7.5)),
            const SizedBox(width: 2),
            Text(
              'CP$level',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 7,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [primary, secondary]),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white30, width: 0.8),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.35),
            blurRadius: 6,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(tier.emoji, style: const TextStyle(fontSize: 11)),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 116),
            child: Text(
              '${tier.title} · Lv.$level',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (intimacyPoints > 0) ...[
            const SizedBox(width: 4),
            Text(
              '(${intimacyPoints > 999999 ? "${(intimacyPoints / 1000000).toStringAsFixed(1)}M" : intimacyPoints > 9999 ? "${(intimacyPoints / 1000).toStringAsFixed(1)}K" : intimacyPoints})',
              maxLines: 1,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 9,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
