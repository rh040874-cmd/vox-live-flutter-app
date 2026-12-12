import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/room_model.dart';
import '../../models/user_model.dart';
import '../../providers/app_state.dart';
import '../../services/voice_service.dart';
import 'modals/room_tools_sheet.dart';
import 'modals/gift_selection_sheet.dart';
import '../modals/report_modal_sheet.dart';
import '../../widgets/avatar_frame_widget.dart';
import '../../widgets/room_top_contributors_bar.dart';
import '../../widgets/couple_badge_widget.dart';
import '../../widgets/chat_bubble_widget.dart';

class LiveAudioStageOverlay extends StatefulWidget {
  final RoomModel room;
  final VoidCallback onLeaveRoom;
  final VoidCallback onRechargeRequest;

  const LiveAudioStageOverlay({
    super.key,
    required this.room,
    required this.onLeaveRoom,
    required this.onRechargeRequest,
  });

  @override
  State<LiveAudioStageOverlay> createState() => _LiveAudioStageOverlayState();
}

class _LiveAudioStageOverlayState extends State<LiveAudioStageOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  final TextEditingController _chatController = TextEditingController();

  static const List<Map<String, String>> _stageThemes = [
    {'id': 'midnight-club', 'name': 'Midnight Club 🌌', 'accent': '#8A2BE2'},
    {'id': 'golden-stage', 'name': 'Golden Sovereign 👑', 'accent': '#F59E0B'},
    {'id': 'cyber-neon', 'name': 'Cyber Neon ⚡', 'accent': '#00E5FF'},
    {'id': 'purple-haze', 'name': 'Purple Haze 💜', 'accent': '#C084FC'},
    {'id': 'emerald-lounge', 'name': 'Emerald Lounge 🌿', 'accent': '#10B981'},
    {'id': 'ruby-palace', 'name': 'Ruby Palace 💎', 'accent': '#EF4444'},
    {'id': 'sapphire-dream', 'name': 'Sapphire Dream 🌊', 'accent': '#3B82F6'},
  ];

  bool _hasHandledRoomClosed = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _chatController.dispose();
    super.dispose();
  }

  Future<void> _submitChatMessage(AppState appState) async {
    final text = _chatController.text.trim();
    if (text.isEmpty || appState.isSendingChatMessage) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    final sent = await appState.sendChatMessage(text);
    if (!mounted) return;

    if (sent) {
      _chatController.clear();
    } else {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            appState.chatSendError ?? 'Message was not sent. Please try again.',
          ),
          backgroundColor: const Color(0xFFB91C1C),
        ),
      );
    }
  }

  LinearGradient _getThemeGradient(String themeKey) {
    switch (themeKey) {
      case 'golden-stage':
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3D2A08), Color(0xFF1E1404), Color(0xFF0D0A03)],
        );
      case 'cyber-neon':
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF09313D), Color(0xFF081822), Color(0xFF040B10)],
        );
      case 'purple-haze':
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3B1540), Color(0xFF1C0A22), Color(0xFF0A040D)],
        );
      case 'emerald-lounge':
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF063323), Color(0xFF041C13), Color(0xFF020E0A)],
        );
      case 'ruby-palace':
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3F0B1E), Color(0xFF220510), Color(0xFF0F0207)],
        );
      case 'sapphire-dream':
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0C244A), Color(0xFF071328), Color(0xFF030812)],
        );
      case 'midnight-club':
      default:
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2E1A47), Color(0xFF140E24), Color(0xFF08060F)],
        );
    }
  }

  void _showRoomTools(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => RoomToolsSheet(
        onOpenThemePicker: () => _showThemePickerSheet(context, context.read<AppState>()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final currentRoom = appState.activeRoom ?? widget.room;
    final activeTheme = currentRoom.activeTheme;
    final myRole = currentRoom.roleForUser(appState.currentUser.id);
    final isHostOrCoHost = myRole == 'host' || myRole == 'co_host';
    final isSeated = currentRoom.seats.any((s) => s.occupant?.id == appState.currentUser.id);

    if (appState.roomExitNotice != null) {
      final notice = appState.roomExitNotice!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        appState.clearRoomExitNotice();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(notice),
              backgroundColor: const Color(0xFFEF4444),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      });
    }

    if ((currentRoom.status == 'closed' || currentRoom.lifecycleState == 'closed') && !_hasHandledRoomClosed) {
      _hasHandledRoomClosed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('📢 This live audio lounge has been closed by the host.'),
              backgroundColor: Color(0xFFEF4444),
              duration: Duration(seconds: 3),
            ),
          );
          // Vacate occupied seat while activeRoom reference is still preserved
          widget.onLeaveRoom();
        }
      });
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Container(
        decoration: BoxDecoration(
          gradient: _getThemeGradient(activeTheme),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // =========================================================================
              // ROOM HEADER: Host Info, Room Level Badge (V1-V10), Mode & Controls
              // =========================================================================
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: [
                    // Host Avatar with Crown
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundImage: NetworkImage(currentRoom.host.avatar),
                        ),
                        Positioned(
                          top: -3,
                          child: Container(
                            padding: const EdgeInsets.all(1.5),
                            decoration: const BoxDecoration(
                              color: Color(0xFFF59E0B),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.star_rounded, size: 8, color: Colors.black),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 8),

                    // Room Title & Metadata
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  currentRoom.title,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              // Dynamic Room Level Badge (V1 to V10)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFFF59E0B), Color(0xFFFF2E93)],
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  currentRoom.roomBadge,
                                  style: const TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w900),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: 6,
                            runSpacing: 3,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${currentRoom.derivedFlag} #${currentRoom.host.numericId}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 9.5, fontWeight: FontWeight.bold),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.chair_alt_rounded, color: Colors.white70, size: 9),
                                  const SizedBox(width: 2),
                                  Text(
                                    '${currentRoom.occupiedSeatsCount}/${currentRoom.seatCount}',
                                    style: const TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.groups_rounded, color: Colors.white70, size: 10),
                                  const SizedBox(width: 2),
                                  Text(
                                    '${currentRoom.memberCount}',
                                    style: const TextStyle(color: Colors.white70, fontSize: 9),
                                  ),
                                ],
                              ),
                              // Room Mode indicator
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: currentRoom.isRoomLocked ? const Color(0xFFEF4444).withValues(alpha: 0.25) : Colors.white12,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (currentRoom.isRoomLocked) ...[
                                      const Icon(Icons.lock_rounded, color: Color(0xFFEF4444), size: 8),
                                      const SizedBox(width: 2),
                                    ],
                                    Text(
                                      currentRoom.isRoomLocked ? 'Locked' : currentRoom.roomMode,
                                      style: TextStyle(
                                        color: currentRoom.isRoomLocked ? const Color(0xFFFCA5A5) : const Color(0xFF00E5FF),
                                        fontSize: 8,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (myRole == 'co_host' || myRole == 'moderator')
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF8A2BE2).withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    myRole == 'co_host' ? 'CO-HOST' : 'MOD',
                                    style: const TextStyle(color: Color(0xFFE9D5FF), fontSize: 7.5, fontWeight: FontWeight.bold),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Seat Requests Queue button for Host/Co-Host or Raise Hand for Audience
                    if (isHostOrCoHost)
                      GestureDetector(
                        onTap: () => _showSeatRequestsDialog(context, appState),
                        child: Container(
                          margin: const EdgeInsets.only(right: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                          decoration: BoxDecoration(
                            color: appState.seatRequests.isNotEmpty
                                ? const Color(0xFFF59E0B).withValues(alpha: 0.22)
                                : Colors.white10,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: appState.seatRequests.isNotEmpty ? const Color(0xFFF59E0B) : Colors.white24,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.pan_tool_alt_rounded,
                                size: 12,
                                color: appState.seatRequests.isNotEmpty ? const Color(0xFFFBBF24) : Colors.white70,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '${appState.seatRequests.length}',
                                style: TextStyle(
                                  color: appState.seatRequests.isNotEmpty ? const Color(0xFFFBBF24) : Colors.white70,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else if (!isSeated)
                      GestureDetector(
                        onTap: () async {
                          try {
                            await appState.requestStageSeat();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Stage seat request sent to Host & Co-Hosts.'),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(e.toString().replaceAll('Exception: ', '')),
                                  backgroundColor: const Color(0xFFEF4444),
                                ),
                              );
                            }
                          }
                        },
                        child: Container(
                          margin: const EdgeInsets.only(right: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF00E5FF).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.6)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.pan_tool_alt_rounded, size: 12, color: Color(0xFF00E5FF)),
                              SizedBox(width: 3),
                              Text(
                                'Join Stage',
                                style: TextStyle(color: Color(0xFF00E5FF), fontSize: 9.5, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Minimize Button (Docks stage into bottom mini-player)
                    IconButton(
                      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 24),
                      tooltip: 'Minimize Stage',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: () => appState.setStageMinimized(true),
                    ),

                    // Leave / Close Room Button
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white, size: 20),
                      tooltip: (currentRoom.host.id == appState.currentUser.id) ? 'Leave Room (Keep Live)' : 'Leave Room',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: () => _handleCloseOrLeave(context, appState, currentRoom),
                    ),
                  ],
                ),
              ),

              // Keep variable-height stage content scrollable. This prevents
              // larger seat modes from overflowing between the fixed header and chat bar.
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
              if (appState.voiceService.status == VoiceConnectionStatus.reconnecting ||
                  appState.voiceService.externalBlockedMessage != null)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: appState.voiceService.status == VoiceConnectionStatus.reconnecting
                        ? const Color(0xFFF59E0B).withValues(alpha: 0.18)
                        : const Color(0xFFEF4444).withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: appState.voiceService.status == VoiceConnectionStatus.reconnecting
                          ? const Color(0xFFF59E0B)
                          : const Color(0xFFEF4444),
                      width: 0.9,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        appState.voiceService.status == VoiceConnectionStatus.reconnecting
                            ? Icons.sync_rounded
                            : Icons.volume_off_rounded,
                        size: 13,
                        color: appState.voiceService.status == VoiceConnectionStatus.reconnecting
                            ? const Color(0xFFFBBF24)
                            : const Color(0xFFFCA5A5),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          appState.voiceService.status == VoiceConnectionStatus.reconnecting
                              ? 'Reconnecting live audio stage...'
                              : (appState.voiceService.externalBlockedMessage ?? ''),
                          style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),

              // =========================================================================
              // AUTOMATED TOP CONTRIBUTORS BAR (#1 Gold, #2 Silver, #3 Bronze)
              // =========================================================================
              RoomTopContributorsBar(roomId: currentRoom.id),

              // =========================================================================
              // ACTIVE GIFT BANNER (Server-confirmed celebration & queue display)
              // =========================================================================
              if (appState.activeGiftBanner != null)
                Builder(
                  builder: (context) {
                    final banner = appState.activeGiftBanner!;
                    final hasPremiumFlame = banner.premiumComboEffectApplied;
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: LinearGradient(
                          colors: hasPremiumFlame
                              ? const [Color(0xFFFF2E93), Color(0xFFF59E0B)]
                              : const [Color(0xFF8A2BE2), Color(0xFFFF2E93)],
                        ),
                        border: hasPremiumFlame
                            ? Border.all(color: const Color(0xFFFDE047), width: 1.2)
                            : null,
                        boxShadow: [
                          BoxShadow(
                            color: (hasPremiumFlame
                                    ? const Color(0xFFF59E0B)
                                    : const Color(0xFFFF2E93))
                                .withValues(alpha: 0.45),
                            blurRadius: hasPremiumFlame ? 14 : 10,
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          if (banner.iconUrl.startsWith('http://') ||
                              banner.iconUrl.startsWith('https://'))
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                banner.iconUrl,
                                width: 26,
                                height: 26,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Text(
                                  banner.gift.icon,
                                  style: const TextStyle(fontSize: 22),
                                ),
                              ),
                            )
                          else
                            Text(banner.gift.icon, style: const TextStyle(fontSize: 22)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${banner.sender.name} sent ${banner.giftName} to ${banner.recipientName}!',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (banner.luckyCoinsWon > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFDE047),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${banner.luckyMultiplier}x +${banner.luckyCoinsWon}',
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 9.5,
                                ),
                              ),
                            ),
                          ],
                          if (banner.comboCount > 1 || hasPremiumFlame) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black38,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: hasPremiumFlame ? const Color(0xFFFDE047) : Colors.white24,
                                ),
                              ),
                              child: Text(
                                hasPremiumFlame
                                    ? '🔥 x${banner.comboCount}'
                                    : 'x${banner.comboCount}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                          if (appState.queuedGiftCount > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black26,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '+${appState.queuedGiftCount}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),

              const SizedBox(height: 4),

              // =========================================================================
              // 15 ARMCHAIR SEATS GRID (3 ROWS OF 5 SEATS)
              // =========================================================================
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 5,
                      childAspectRatio: 0.76,
                      crossAxisSpacing: 6,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: currentRoom.seatCount,
                    itemBuilder: (ctx, index) {
                      final seat = currentRoom.seats.length > index ? currentRoom.seats[index] : null;
                      final isOccupied = seat?.occupant != null;
                      final isLocked = seat?.isLocked ?? false;
                      final isMe = seat?.occupant?.id == appState.currentUser.id;
                      final isSpeaking = (seat?.isSpeaking ?? false) && !currentRoom.isMicMutedAll;

                      return GestureDetector(
                        onTap: () => _handleSeatTap(context, appState, index, seat),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              alignment: Alignment.center,
                              clipBehavior: Clip.none,
                              children: [
                                // Speaking Soundwave Pulse
                                if (isSpeaking)
                                  AnimatedBuilder(
                                    animation: _pulseController,
                                    builder: (ctx, _) => Container(
                                      width: 44 + (_pulseController.value * 8),
                                      height: 44 + (_pulseController.value * 8),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: const Color(0xFF00E5FF).withValues(alpha: 0.8 - _pulseController.value * 0.5),
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                  ),

                                // Seat Circle Avatar / Empty Chair / Lock Icon
                                isOccupied
                                    ? AvatarFrameWidget(
                                        avatarUrl: seat!.occupant!.avatar,
                                        frameId: seat.occupant!.avatarFrame,
                                        size: 38,
                                        showBadge: index == 0,
                                        userId: seat.occupant!.id,
                                      )
                                    : Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isLocked ? const Color(0xFF261218) : const Color(0xFF1B1438),
                                          border: Border.all(
                                            color: isLocked ? const Color(0xFFEF4444) : const Color(0x33FFFFFF),
                                            width: isLocked ? 2 : 1.2,
                                          ),
                                        ),
                                        child: isLocked
                                            ? const Icon(Icons.lock_rounded, color: Color(0xFFEF4444), size: 18)
                                            : const Icon(Icons.chair_rounded, color: Colors.white24, size: 20),
                                      ),

                                // Seat Number Badge (#1 to #15)
                                Positioned(
                                  top: -4,
                                  left: -3,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: index == 0 ? const Color(0xFFF59E0B) : const Color(0xFF0E0B1A),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: index == 0 ? const Color(0xFFF59E0B) : Colors.white24,
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Text(
                                      '${index + 1}',
                                      style: TextStyle(
                                        color: index == 0 ? Colors.black : Colors.white70,
                                        fontSize: 7.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),

                                // Host Star on Seat 0 (#1)
                                if (index == 0)
                                  Positioned(
                                    top: -6,
                                    right: -3,
                                    child: Container(
                                      padding: const EdgeInsets.all(1.5),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFF59E0B),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.star_rounded, size: 9, color: Colors.black),
                                    ),
                                  ),

                                // Muted Microphone Badge
                                if (seat?.isMuted == true)
                                  Positioned(
                                    bottom: -2,
                                    right: -2,
                                    child: Container(
                                      padding: const EdgeInsets.all(2.5),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFEF4444),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.mic_off_rounded, size: 8.5, color: Colors.white),
                                    ),
                                  ),

                                // "YOU" pill if current user is seated
                                if (isMe)
                                  Positioned(
                                    bottom: -3,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF00E5FF),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text('YOU', style: TextStyle(color: Colors.black, fontSize: 6.5, fontWeight: FontWeight.bold)),
                                    ),
                                  ),

                                // Live Couple Status Badge on occupied stage seats
                                if (isOccupied)
                                  Positioned(
                                    bottom: -2,
                                    left: -3,
                                    child: CoupleBadgeWidget(
                                      userId: seat!.occupant!.id,
                                      compact: true,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            // Occupant Name or Seat Status
                            Text(
                              isOccupied
                                  ? (isMe ? 'You' : seat!.occupant!.name)
                                  : (isLocked ? 'Locked' : 'Seat ${index + 1}'),
                              style: TextStyle(
                                color: isLocked
                                    ? const Color(0xFFEF4444)
                                    : (isOccupied
                                        ? (isMe ? const Color(0xFF00E5FF) : Colors.white)
                                        : Colors.white38),
                                fontSize: 8.5,
                                fontWeight: isOccupied ? FontWeight.bold : FontWeight.normal,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),

                    ],
                  ),
                ),
              ),

              // =========================================================================
              // LIVE CHAT STREAM
              // =========================================================================
              Container(
                height: 125,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: ListView.builder(
                  itemCount: appState.chatMessages.length,
                  itemBuilder: (ctx, index) {
                    final msg = appState.chatMessages[index];
                    return ChatBubbleWidget(message: msg);
                  },
                ),
              ),

              // =========================================================================
              // BOTTOM TOOLBAR: Mic Toggle, Chat Input, 3-Lines Room Tools Menu, Gift
              // =========================================================================
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                color: const Color(0xFF0E0B1A),
                child: Row(
                  children: [
                    // Mic Toggle
                    IconButton(
                      icon: Icon(
                        appState.isMicMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                        color: appState.isMicMuted ? Colors.redAccent : const Color(0xFF10B981),
                        size: 22,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      onPressed: appState.toggleMic,
                    ),

                    // Chat Input
                    Expanded(
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: TextField(
                          controller: _chatController,
                          style: const TextStyle(color: Colors.white, fontSize: 12),
                          decoration: const InputDecoration(
                            hintText: 'Say something nice...',
                            hintStyle: TextStyle(color: Colors.white38, fontSize: 11),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          onSubmitted: (_) => _submitChatMessage(appState),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),

                    // Send text button
                    IconButton(
                      icon: appState.isSendingChatMessage
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFFC084FC),
                              ),
                            )
                          : const Icon(
                              Icons.send_rounded,
                              color: Color(0xFFC084FC),
                              size: 18,
                            ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: appState.isSendingChatMessage
                          ? null
                          : () => _submitChatMessage(appState),
                    ),

                    // =====================================================================
                    // 3-LINES ROOM TOOLS & SETTINGS MENU BUTTON
                    // =====================================================================
                    IconButton(
                      icon: const Icon(Icons.menu_rounded, color: Colors.white, size: 24),
                      tooltip: 'Room Tools & Settings',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      onPressed: () => _showRoomTools(context),
                    ),
                    const SizedBox(width: 6),

                    // Luxury Gift Launcher
                    GestureDetector(
                      onTap: () => _showGiftSheet(context, appState),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [Color(0xFF8A2BE2), Color(0xFFFF2E93)],
                          ),
                        ),
                        child: const Icon(Icons.card_giftcard_rounded, color: Colors.white, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Room Leave Handling: leaving never closes the persistent room ---
  void _handleCloseOrLeave(BuildContext context, AppState appState, RoomModel currentRoom) {
    final isHost = currentRoom.host.id == appState.currentUser.id;

    if (!isHost) {
      appState.leaveRoomAndVacateSeat();
      widget.onLeaveRoom();
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Leave Your Room?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: const Text(
          'Your room will remain live. Other members will stay connected, and host control will be handed to an eligible active member when possible.',
          style: TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Stay in Room', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF8A2BE2),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await appState.leaveRoomAsHost();
                if (context.mounted) widget.onLeaveRoom();
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(e.toString().replaceAll('Exception: ', '')),
                      backgroundColor: const Color(0xFFEF4444),
                    ),
                  );
                }
              }
            },
            child: const Text('Leave Room', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // --- Seat Interaction Handling for configured room capacity ---
  void _handleSeatTap(BuildContext context, AppState appState, int seatIndex, VoiceSeat? seat) {
    final currentRoom = appState.activeRoom ?? widget.room;
    final myRole = currentRoom.roleForUser(appState.currentUser.id);
    final canManageSeats = myRole == 'host' || myRole == 'co_host';

    if (seat == null || seat.occupant == null) {
      if (seat?.isLocked ?? false) {
        if (canManageSeats && seatIndex != 0) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: const Color(0xFF1E1742),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Text('Armchair #${seatIndex + 1} is Locked', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
              content: const Text('Unlock this stage seat so participants can join.', style: TextStyle(color: Colors.white70, fontSize: 13)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    try {
                      await appState.toggleSeatLock(seatIndex);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('🔓 Armchair #${seatIndex + 1} unlocked.'),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(e.toString().replaceAll('Exception: ', '')),
                            backgroundColor: const Color(0xFFEF4444),
                          ),
                        );
                      }
                    }
                  },
                  child: const Text('Unlock Seat', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('🔒 Armchair #${seatIndex + 1} has been locked by stage leadership.'),
              backgroundColor: const Color(0xFF1E1742),
              duration: const Duration(seconds: 2),
            ),
          );
        }
        return;
      }

      if (seatIndex == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Armchair #1 is reserved exclusively for the Room Host.'),
            backgroundColor: Color(0xFF1E1742),
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }

      // Empty guest seat (1..14)
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1E1742),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('Armchair #${seatIndex + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          content: Text(
            canManageSeats
                ? 'Take this voice seat or lock it for guests.'
                : (currentRoom.isRoomLocked
                    ? 'Room is locked. Request stage admission from the host or co-host.'
                    : 'Take this armchair to join the live audio stream and speak on stage.'),
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          actions: [
            if (canManageSeats && seatIndex != 0)
              TextButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    await appState.toggleSeatLock(seatIndex);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('🔒 Armchair #${seatIndex + 1} locked.'),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(e.toString().replaceAll('Exception: ', '')),
                          backgroundColor: const Color(0xFFEF4444),
                        ),
                      );
                    }
                  }
                },
                child: const Text('Lock Seat', style: TextStyle(color: Color(0xFFEF4444))),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            if (!canManageSeats && currentRoom.isRoomLocked)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF59E0B),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    await appState.requestStageSeat(preferredSeatIndex: seatIndex);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Requested Armchair #${seatIndex + 1}.')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(e.toString().replaceAll('Exception: ', '')),
                          backgroundColor: const Color(0xFFEF4444),
                        ),
                      );
                    }
                  }
                },
                child: const Text('Request Seat', style: TextStyle(fontWeight: FontWeight.bold)),
              )
            else
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00E5FF),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    await appState.claimSeat(seatIndex);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('🎉 Claimed Armchair #${seatIndex + 1}!'),
                          backgroundColor: const Color(0xFF10B981),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(e.toString().replaceAll('Exception: ', '')),
                          backgroundColor: const Color(0xFFEF4444),
                          duration: const Duration(seconds: 4),
                        ),
                      );
                    }
                  }
                },
                child: const Text('Take Seat', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
          ],
        ),
      );
    } else if (seat.occupant?.id == appState.currentUser.id) {
      // My Seat: Prompt to leave seat or mute (host cannot vacate seat 0 without transferring host or closing)
      showModalBottomSheet(
        context: context,
        backgroundColor: const Color(0xFF1E1742),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Your Armchair #${seatIndex + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 16),
              ListTile(
                leading: Icon(appState.isMicMuted ? Icons.mic_rounded : Icons.mic_off_rounded, color: const Color(0xFF00E5FF)),
                title: Text(appState.isMicMuted ? 'Unmute My Microphone' : 'Mute My Microphone', style: const TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  appState.toggleMic();
                },
              ),
              if (seatIndex != 0)
                ListTile(
                  leading: const Icon(Icons.exit_to_app_rounded, color: Colors.redAccent),
                  title: const Text('Leave Voice Seat', style: TextStyle(color: Colors.redAccent)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      await appState.releaseSeat(seatIndex);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Vacated Armchair #${seatIndex + 1}.'),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(e.toString().replaceAll('Exception: ', '')),
                            backgroundColor: const Color(0xFFEF4444),
                          ),
                        );
                      }
                    }
                  },
                ),
            ],
          ),
        ),
      );
    } else {
      // Other User Seat: Show profile card dialog with role-aware moderation & Host Transfer
      final occupant = seat.occupant!;
      final targetRole = currentRoom.roleForUser(occupant.id, isSeated: true);
      final canModerateTarget = myRole == 'host' ||
          (myRole == 'co_host' && targetRole != 'host' && targetRole != 'co_host') ||
          (myRole == 'moderator' && targetRole == 'participant');
      final isAntiKickProtected = occupant.hasUniversalAntiKickProtection ||
          (currentRoom.roomMode == 'Public' && occupant.hasPublicRoomAntiKickProtection);
      final canKickTarget = canModerateTarget && !isAntiKickProtected;
      final canHostActOnTarget = myRole == 'host' && occupant.id != appState.currentUser.id;

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1E1742),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const SizedBox(width: 32),
                  AvatarFrameWidget(
                    avatarUrl: occupant.avatar,
                    frameId: occupant.avatarFrame,
                    size: 64,
                    showBadge: occupant.isOwner || targetRole == 'host',
                    userId: occupant.id,
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert_rounded, color: Colors.white70),
                    color: const Color(0xFF140F2D),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    onSelected: (val) async {
                      Navigator.pop(ctx);
                      if (val == 'block') {
                        await appState.blockUser(occupant.id, occupant.name);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Blocked ${occupant.name}.')),
                          );
                        }
                      } else if (val == 'report') {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => ReportModalSheet(
                            targetType: 'user',
                            targetId: occupant.id,
                            targetName: occupant.name,
                          ),
                        );
                      } else if (val == 'kick_room') {
                        try {
                          await appState.kickParticipantFromRoom(occupant.id);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Removed ${occupant.name} from the room.')),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(e.toString().replaceAll('Exception: ', '')),
                                backgroundColor: const Color(0xFFEF4444),
                              ),
                            );
                          }
                        }
                      }
                    },
                    itemBuilder: (pCtx) => [
                      if (canKickTarget && seatIndex != 0)
                        PopupMenuItem(
                          value: 'kick_room',
                          child: Row(
                            children: const [
                              Icon(Icons.exit_to_app_rounded, color: Color(0xFFEF4444), size: 18),
                              SizedBox(width: 8),
                              Text('Kick from Room', style: TextStyle(color: Color(0xFFEF4444), fontSize: 13)),
                            ],
                          ),
                        ),
                      PopupMenuItem(
                        value: 'report',
                        child: Row(
                          children: const [
                            Icon(Icons.flag_rounded, color: Color(0xFFF59E0B), size: 18),
                            SizedBox(width: 8),
                            Text('Report User', style: TextStyle(color: Colors.white, fontSize: 13)),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'block',
                        child: Row(
                          children: const [
                            Icon(Icons.block_rounded, color: Color(0xFFEF4444), size: 18),
                            SizedBox(width: 8),
                            Text('Block User', style: TextStyle(color: Color(0xFFEF4444), fontSize: 13)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(occupant.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 4),
              Text('ID: #${occupant.numericId} · Armchair #${seatIndex + 1}', style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF8A2BE2).withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF8A2BE2)),
                    ),
                    child: Text(
                      'Lv. ${occupant.level} · ${targetRole.toUpperCase().replaceAll('_', '-')}',
                      style: const TextStyle(color: Color(0xFFC084FC), fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                  CoupleBadgeWidget(
                    userId: occupant.id,
                    fallbackLevel: occupant.cpLevel,
                  ),
                  if (seat.isMuted)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFEF4444)),
                      ),
                      child: const Text('🔇 Muted', style: TextStyle(color: Color(0xFFEF4444), fontSize: 10, fontWeight: FontWeight.bold)),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF2E93),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.card_giftcard_rounded, size: 16),
                    label: const Text('Send Gift'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showGiftSheet(context, appState, targetUser: occupant.name, targetUserId: occupant.id);
                    },
                  ),
                  if (canModerateTarget && seatIndex != 0) ...[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: seat.isMuted ? const Color(0xFF10B981) : Colors.orangeAccent,
                        side: BorderSide(color: seat.isMuted ? const Color(0xFF10B981) : Colors.orangeAccent),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: Icon(seat.isMuted ? Icons.mic_rounded : Icons.mic_off_rounded, size: 16),
                      label: Text(seat.isMuted ? 'Unmute' : 'Mute'),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        try {
                          await appState.muteSeat(seatIndex, !seat.isMuted);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(seat.isMuted ? 'Unmuted ${occupant.name}.' : 'Muted ${occupant.name}.')),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(e.toString().replaceAll('Exception: ', '')),
                                backgroundColor: const Color(0xFFEF4444),
                              ),
                            );
                          }
                        }
                      },
                    ),
                    if (canKickTarget)
                      OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        side: const BorderSide(color: Colors.redAccent),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.person_remove_rounded, size: 16),
                      label: const Text('Kick Seat'),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        try {
                          await appState.kickOccupant(seatIndex, occupant.id);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Removed ${occupant.name} from Armchair #${seatIndex + 1}.')),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(e.toString().replaceAll('Exception: ', '')),
                                backgroundColor: const Color(0xFFEF4444),
                              ),
                            );
                          }
                        }
                      },
                    ),
                  ],
                  if (canHostActOnTarget) ...[
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF00E5FF),
                        side: const BorderSide(color: Color(0xFF00E5FF)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        final nextRole = targetRole == 'co_host' ? 'audience' : 'co_host';
                        try {
                          await appState.manageRoomRole(targetUserId: occupant.id, role: nextRole);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(nextRole == 'co_host' ? '${occupant.name} promoted to Co-Host.' : '${occupant.name} removed from Co-Host.')),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: const Color(0xFFEF4444)),
                            );
                          }
                        }
                      },
                      child: Text(targetRole == 'co_host' ? 'Demote Co-Host' : 'Make Co-Host'),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFC084FC),
                        side: const BorderSide(color: Color(0xFFC084FC)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        final nextRole = targetRole == 'moderator' ? 'audience' : 'moderator';
                        try {
                          await appState.manageRoomRole(targetUserId: occupant.id, role: nextRole);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(nextRole == 'moderator' ? '${occupant.name} appointed Moderator.' : '${occupant.name} removed from Moderator.')),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: const Color(0xFFEF4444)),
                            );
                          }
                        }
                      },
                      child: Text(targetRole == 'moderator' ? 'Remove Mod' : 'Make Mod'),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF59E0B),
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.workspace_premium_rounded, size: 16),
                      label: const Text('Make Host'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _confirmTransferHost(context, appState, occupant);
                      },
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    }
  }

  void _confirmTransferHost(BuildContext context, AppState appState, UserModel occupant) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Transfer Room Host?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
        content: Text(
          'Transferring host privileges moves ${occupant.name} into Armchair #1 and places you in a guest seat (or audience if full).',
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF59E0B),
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await appState.transferRoomHost(newHostUid: occupant.id);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('👑 ${occupant.name} is now the Host of this room.')),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(e.toString().replaceAll('Exception: ', '')),
                      backgroundColor: const Color(0xFFEF4444),
                    ),
                  );
                }
              }
            },
            child: const Text('Transfer Host', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showSeatRequestsDialog(BuildContext context, AppState appState) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF140F2D),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Consumer<AppState>(
        builder: (sheetCtx, liveState, _) {
          final requests = liveState.seatRequests;
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.pan_tool_alt_rounded, color: Color(0xFFF59E0B)),
                    const SizedBox(width: 8),
                    Text(
                      'Stage Admission Queue (${requests.length})',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (requests.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text('No pending seat requests right now.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: requests.length,
                      separatorBuilder: (_, __) => const Divider(color: Colors.white12),
                      itemBuilder: (_, idx) {
                        final req = requests[idx];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundImage: req.avatar.isNotEmpty ? NetworkImage(req.avatar) : null,
                            child: req.avatar.isEmpty ? const Icon(Icons.person) : null,
                          ),
                          title: Text(req.name, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                          subtitle: Text(
                            req.preferredSeatIndex != null
                                ? 'Lv.${req.level} · Requested Armchair #${req.preferredSeatIndex! + 1}'
                                : 'Lv.${req.level} · Any open seat',
                            style: const TextStyle(color: Colors.white54, fontSize: 11),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.close_rounded, color: Color(0xFFEF4444)),
                                onPressed: () => liveState.reviewSeatRequest(
                                  requesterUid: req.uid,
                                  decision: 'reject',
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981)),
                                onPressed: () async {
                                  try {
                                    await liveState.reviewSeatRequest(
                                      requesterUid: req.uid,
                                      decision: 'approve',
                                      seatIndex: req.preferredSeatIndex,
                                    );
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(e.toString().replaceAll('Exception: ', '')),
                                          backgroundColor: const Color(0xFFEF4444),
                                        ),
                                      );
                                    }
                                  }
                                },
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
        },
      ),
    );
  }

  // --- Dynamic Room Theme Picker Sheet ---
  void _showThemePickerSheet(BuildContext context, AppState appState) {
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
            Row(
              children: const [
                Icon(Icons.palette_rounded, color: Color(0xFFC084FC)),
                SizedBox(width: 8),
                Text('Select Stage Atmosphere', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            const SizedBox(height: 6),
            const Text('Change the shared background ambience for everyone in this room', style: TextStyle(color: Colors.white54, fontSize: 11)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _stageThemes.map((theme) {
                final isCurrent = (appState.activeRoom?.activeTheme ?? widget.room.activeTheme) == theme['id'];
                return GestureDetector(
                  onTap: () {
                    appState.changeRoomTheme(theme['id']!);
                    Navigator.pop(ctx);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isCurrent ? const Color(0xFF8A2BE2) : const Color(0xFF1E1742),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: isCurrent ? const Color(0xFF00E5FF) : Colors.white12),
                    ),
                    child: Text(
                      theme['name']!,
                      style: TextStyle(
                        color: isCurrent ? Colors.white : Colors.white70,
                        fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                        fontSize: 12,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  // --- Send Luxury Gift Sheet ---
  void _showGiftSheet(BuildContext context, AppState appState, {String? targetUser, String? targetUserId}) {
    final recipient = targetUser ?? widget.room.host.name;
    final recipientId = targetUserId ?? widget.room.host.id;
    // Passes targetRecipientId: recipientId to appState.sendGift via GiftSelectionSheet
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => GiftSelectionSheet(
        recipientName: recipient,
        recipientId: recipientId,
        onRechargeRequest: widget.onRechargeRequest,
      ),
    );
  }
}
