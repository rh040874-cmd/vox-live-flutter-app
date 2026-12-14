import 'package:material_ui/material_ui.dart';
import '../models/room_model.dart';
import '../models/store_item_model.dart';
import '../services/store_service.dart';

/// Dynamically renders a room chat message styled by the sender's active
/// `activeBubbleId` streamed in real time from `/userInventory/{userId}`.
class ChatBubbleWidget extends StatelessWidget {
  final ChatMessage message;
  final StoreService? storeService;

  const ChatBubbleWidget({
    super.key,
    required this.message,
    this.storeService,
  });

  @override
  Widget build(BuildContext context) {
    final cleanSenderId = (message.senderId ?? '').trim();
    if (cleanSenderId.isEmpty || message.isSystem) {
      return _buildBubble(context, message.senderBubbleId ?? 'default_bubble');
    }

    final service = storeService ?? StoreService();
    return StreamBuilder<UserInventoryModel>(
      stream: service.streamUserInventory(cleanSenderId),
      builder: (context, snapshot) {
        final liveBubble = snapshot.data?.activeBubbleId;
        final resolvedBubble =
            (liveBubble != null && liveBubble.isNotEmpty && liveBubble != 'default_bubble')
                ? liveBubble
                : (message.senderBubbleId ?? 'default_bubble');
        return _buildBubble(context, resolvedBubble);
      },
    );
  }

  Widget _buildBubble(BuildContext context, String bubbleId) {
    final style = _resolveBubbleStyle(bubbleId, isSystem: message.isSystem);
    final hasCustomStyling =
        bubbleId != 'default_bubble' && !message.isSystem && style.borderColor != null;

    if (!hasCustomStyling) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 1.5),
        child: RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: '${message.senderName}: ',
                style: TextStyle(
                  color: message.isSystem
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFF00E5FF),
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
              TextSpan(
                text: message.text,
                style: const TextStyle(color: Colors.white, fontSize: 11),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        gradient: style.gradient,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: style.borderColor!, width: 1),
      ),
      child: RichText(
        text: TextSpan(
          children: [
            if (style.badgeEmoji != null)
              TextSpan(
                text: '${style.badgeEmoji} ',
                style: const TextStyle(fontSize: 10),
              ),
            TextSpan(
              text: '${message.senderName}: ',
              style: TextStyle(
                color: style.nameColor,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
            TextSpan(
              text: message.text,
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  static _BubbleStyle _resolveBubbleStyle(
    String bubbleId, {
    required bool isSystem,
  }) {
    if (isSystem) {
      return const _BubbleStyle(
        nameColor: Color(0xFFF59E0B),
      );
    }
    switch (bubbleId) {
      case 'bubble_neon_pulse':
        return _BubbleStyle(
          gradient: LinearGradient(
            colors: [
              const Color(0xFF00E5FF).withValues(alpha: 0.22),
              const Color(0xFF3B82F6).withValues(alpha: 0.18),
            ],
          ),
          borderColor: const Color(0xFF00E5FF).withValues(alpha: 0.65),
          nameColor: const Color(0xFF67E8F9),
          badgeEmoji: '⚡',
        );
      case 'bubble_royal_gold':
        return _BubbleStyle(
          gradient: LinearGradient(
            colors: [
              const Color(0xFFF59E0B).withValues(alpha: 0.25),
              const Color(0xFFFFD700).withValues(alpha: 0.18),
            ],
          ),
          borderColor: const Color(0xFFFFD700).withValues(alpha: 0.75),
          nameColor: const Color(0xFFFDE68A),
          badgeEmoji: '👑',
        );
      case 'bubble_sakura_mist':
        return _BubbleStyle(
          gradient: LinearGradient(
            colors: [
              const Color(0xFFFF2E93).withValues(alpha: 0.22),
              const Color(0xFFE879F9).withValues(alpha: 0.18),
            ],
          ),
          borderColor: const Color(0xFFFF2E93).withValues(alpha: 0.7),
          nameColor: const Color(0xFFF9A8D4),
          badgeEmoji: '🌸',
        );
      case 'bubble_cyber_matrix':
        return _BubbleStyle(
          gradient: LinearGradient(
            colors: [
              const Color(0xFF10B981).withValues(alpha: 0.22),
              const Color(0xFF06B6D4).withValues(alpha: 0.18),
            ],
          ),
          borderColor: const Color(0xFF10B981).withValues(alpha: 0.7),
          nameColor: const Color(0xFF6EE7B7),
          badgeEmoji: '🛡️',
        );
      case 'default_bubble':
      default:
        return const _BubbleStyle(
          nameColor: Color(0xFF00E5FF),
        );
    }
  }
}

class _BubbleStyle {
  final Gradient? gradient;
  final Color? borderColor;
  final Color nameColor;
  final String? badgeEmoji;

  const _BubbleStyle({
    this.gradient,
    this.borderColor,
    required this.nameColor,
    this.badgeEmoji,
  });
}
