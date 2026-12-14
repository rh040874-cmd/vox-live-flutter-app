import 'package:material_ui/material_ui.dart';
import '../models/store_item_model.dart';
import '../services/store_service.dart';

/// Standard Avatar Frame Widget supporting consistent decorative borders across
/// Mine Screen, Public Profile, Occupied Mic Seats, and Mini Profile sheets.
/// When [userId] is supplied, dynamically streams `/userInventory/{userId}`
/// to render `activeFrameId` updates in real time.
class AvatarFrameWidget extends StatelessWidget {
  final String avatarUrl;
  final String frameId;
  final String? userId;
  final double size;
  final VoidCallback? onTap;
  final bool showBadge;

  const AvatarFrameWidget({
    super.key,
    required this.avatarUrl,
    this.frameId = 'default_frame',
    this.userId,
    this.size = 60,
    this.onTap,
    this.showBadge = true,
  });

  @override
  Widget build(BuildContext context) {
    final cleanUid = userId?.trim() ?? '';
    if (cleanUid.isEmpty) {
      return _buildFramedAvatar(frameId);
    }

    return StreamBuilder<UserInventoryModel>(
      stream: StoreService().streamUserInventory(cleanUid),
      builder: (context, snapshot) {
        final activeId = snapshot.data?.activeFrameId;
        final resolvedId =
            (activeId != null && activeId.isNotEmpty && activeId != 'default_frame')
                ? activeId
                : frameId;
        return _buildFramedAvatar(resolvedId);
      },
    );
  }

  Widget _buildFramedAvatar(String resolvedFrameId) {
    final frameData = _resolveFrameStyle(resolvedFrameId);

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: size + 16,
        height: size + 16,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // Outer Frame Glow/Ring
            Container(
              width: size + 8,
              height: size + 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: frameData.gradient,
                boxShadow: frameData.glowColor != null
                    ? [
                        BoxShadow(
                          color: frameData.glowColor!,
                          blurRadius: 10,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
            ),

            // Inner Ring Background Gap
            Container(
              width: size + 2,
              height: size + 2,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF140F2D),
              ),
            ),

            // Circular Avatar Image
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                image: DecorationImage(
                  image: NetworkImage(avatarUrl),
                  fit: BoxFit.cover,
                  onError: (_, __) {},
                ),
              ),
            ),

            // Frame Badge / Top Crown / Ornament
            if (showBadge && frameData.badgeEmoji != null)
              Positioned(
                top: -4,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF140F2D),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: frameData.borderColor ?? Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    frameData.badgeEmoji!,
                    style: TextStyle(fontSize: size * 0.22),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static _FrameVisual _resolveFrameStyle(String frameId) {
    switch (frameId) {
      case 'million_champion':
        return _FrameVisual(
          gradient: const LinearGradient(
            colors: [Color(0xFFFFD700), Color(0xFFFFA500), Color(0xFFFFE082)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          glowColor: const Color(0xFFFFD700).withValues(alpha: 0.5),
          badgeEmoji: '👑',
          borderColor: const Color(0xFFFFD700),
        );
      case 'noble_crown':
        return _FrameVisual(
          gradient: const LinearGradient(
            colors: [Color(0xFF8A2BE2), Color(0xFFFF2E93), Color(0xFFE879F9)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          glowColor: const Color(0xFF8A2BE2).withValues(alpha: 0.5),
          badgeEmoji: '💎',
          borderColor: const Color(0xFFE879F9),
        );
      case 'dragon_emperor_frame':
        return _FrameVisual(
          gradient: const LinearGradient(
            colors: [Color(0xFFEF4444), Color(0xFFF59E0B), Color(0xFFFFD700)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          glowColor: const Color(0xFFEF4444).withValues(alpha: 0.55),
          badgeEmoji: '🐉',
          borderColor: const Color(0xFFF59E0B),
        );
      case 'neon_cyber_ring':
      case 'cyber_sports_car':
        return _FrameVisual(
          gradient: const LinearGradient(
            colors: [Color(0xFF00E5FF), Color(0xFF10B981), Color(0xFF0072FF)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          glowColor: const Color(0xFF00E5FF).withValues(alpha: 0.55),
          badgeEmoji: '⚡',
          borderColor: const Color(0xFF00E5FF),
        );
      case 'default_frame':
      default:
        return _FrameVisual(
          gradient: const LinearGradient(
            colors: [Color(0xFF8A2BE2), Color(0xFF4A148C)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          glowColor: const Color(0xFF8A2BE2).withValues(alpha: 0.2),
          badgeEmoji: null,
          borderColor: null,
        );
    }
  }
}

class _FrameVisual {
  final Gradient gradient;
  final Color? glowColor;
  final String? badgeEmoji;
  final Color? borderColor;

  const _FrameVisual({
    required this.gradient,
    this.glowColor,
    this.badgeEmoji,
    this.borderColor,
  });
}
