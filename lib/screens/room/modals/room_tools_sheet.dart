import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../models/room_model.dart';
import '../../../providers/app_state.dart';
import '../../../theme/vox_theme.dart';
import '../../modals/report_modal_sheet.dart';
import 'audio_settings_sheet.dart';
import '../../../services/media_upload_service.dart';

class RoomToolsSheet extends StatelessWidget {
  final VoidCallback onOpenThemePicker;

  const RoomToolsSheet({
    super.key,
    required this.onOpenThemePicker,
  });

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final room = appState.activeRoom;

    if (room == null) return const SizedBox.shrink();

    final myRole = room.roleForUser(appState.currentUser.id);
    final isHost = myRole == 'host' || room.hostId == appState.currentUser.id;
    final isCoHostOrHost = isHost || myRole == 'co_host';

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).padding.bottom + 20,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF140F2D),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: Color(0xFF8A2BE2), width: 1.5)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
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
            const SizedBox(height: 14),

            // Header Title with Room Badge
            Row(
              children: [
                const Icon(Icons.tune_rounded, color: Color(0xFF00E5FF), size: 22),
                const SizedBox(width: 8),
                const Text(
                  'Room Tools & Settings',
                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8A2BE2).withOpacity(0.3),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF8A2BE2)),
                  ),
                  child: Text(
                    'Level ${room.roomBadge}',
                    style: const TextStyle(color: Color(0xFFC084FC), fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Manage audio controls, room rewards, security modes & live stage soundboard',
              style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 11),
            ),
            const SizedBox(height: 18),

            // Active Room Tools Grid
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 3,
              mainAxisSpacing: 14,
              crossAxisSpacing: 10,
              childAspectRatio: 1.05,
              children: [
                // 1. Request Mic / Raise Hand
                _buildToolItem(
                  icon: Icons.mic_rounded,
                  color: const Color(0xFF10B981),
                  label: room.isRoomLocked ? 'Raise Hand' : 'Request Mic',
                  subtitle: room.isRoomLocked ? 'Queue Seat' : 'Take Seat',
                  onTap: () async {
                    Navigator.pop(context);
                    try {
                      await appState.requestMic();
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

                // 2. Emoji
                _buildToolItem(
                  icon: Icons.sentiment_satisfied_alt_rounded,
                  color: const Color(0xFFF59E0B),
                  label: 'Emoji',
                  subtitle: 'Express',
                  onTap: () {
                    Navigator.pop(context);
                    _showEmojiPicker(context, appState);
                  },
                ),

                // 3. Share Room
                _buildToolItem(
                  icon: Icons.share_rounded,
                  color: const Color(0xFF00E5FF),
                  label: 'Share Room',
                  subtitle: 'Invite Stage',
                  onTap: () {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Room link copied: voxlive://room/${room.id}'),
                        backgroundColor: const Color(0xFF1E1742),
                      ),
                    );
                  },
                ),

                // 4. Speaker / Mute All Stage Guests
                _buildToolItem(
                  icon: room.isMicMutedAll ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                  color: room.isMicMutedAll ? Colors.redAccent : const Color(0xFF8A2BE2),
                  label: 'Speaker',
                  subtitle: room.isMicMutedAll ? 'Guests Muted' : 'Stage Audio',
                  onTap: () {
                    if (isCoHostOrHost) {
                      appState.toggleMuteAllGuests();
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Only Host or Co-Hosts can mute all stage microphones.'),
                          backgroundColor: Color(0xFF1E1742),
                        ),
                      );
                    }
                    Navigator.pop(context);
                  },
                ),

                // 5. Soundboard
                _buildToolItem(
                  icon: Icons.music_note_rounded,
                  color: const Color(0xFFE879F9),
                  label: 'Soundboard',
                  subtitle: 'Stage SFX',
                  onTap: () => _showSoundEffectSheet(context, appState),
                ),

                // 6. Report
                _buildToolItem(
                  icon: Icons.shield_outlined,
                  color: const Color(0xFFEF4444),
                  label: 'Report',
                  subtitle: 'Safety Center',
                  onTap: () {
                    Navigator.pop(context);
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => ReportModalSheet(
                        targetType: 'room',
                        targetId: room.id,
                        targetName: room.title,
                      ),
                    );
                  },
                ),

                if (isCoHostOrHost) ...[
                  _buildToolItem(
                    icon: room.isRoomLocked ? Icons.lock_open_rounded : Icons.lock_rounded,
                    color: room.isRoomLocked ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                    label: room.isRoomLocked ? 'Unlock Room' : 'Lock Room',
                    subtitle: room.isRoomLocked ? 'Open Access' : 'Queue Only',
                    onTap: () async {
                      if (!room.isRoomLocked) {
                        _showRoomPinDialog(context, appState);
                        return;
                      }
                      Navigator.pop(context);
                      try {
                        await appState.toggleRoomLock();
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
                  _buildToolItem(
                    icon: Icons.pan_tool_alt_rounded,
                    color: const Color(0xFFF59E0B),
                    label: 'Seat Queue',
                    subtitle: '${appState.seatRequests.length} Pending',
                    onTap: () {
                      Navigator.pop(context);
                      _showSeatQueueModal(context, appState);
                    },
                  ),
                  _buildToolItem(
                    icon: Icons.event_seat_rounded,
                    color: const Color(0xFF38BDF8),
                    label: 'Seat Mode',
                    subtitle: '${room.seatCount} Seats',
                    onTap: () => _showSeatModeDialog(context, appState),
                  ),
                ],

                if (isHost) ...[
                  _buildToolItem(
                    icon: Icons.palette_rounded,
                    color: const Color(0xFFE879F9),
                    label: 'Room Theme',
                    subtitle: 'Change Background',
                    onTap: () {
                      Navigator.pop(context);
                      onOpenThemePicker();
                    },
                  ),
                  _buildToolItem(
                    icon: Icons.admin_panel_settings_rounded,
                    color: const Color(0xFFC084FC),
                    label: 'Roles',
                    subtitle: 'Co-Host / Mod',
                    onTap: () {
                      Navigator.pop(context);
                      _showManageRolesModal(context, appState);
                    },
                  ),
                  _buildToolItem(
                    icon: Icons.swap_horiz_rounded,
                    color: const Color(0xFFF59E0B),
                    label: 'Transfer Host',
                    subtitle: 'Handover Stage',
                    onTap: () {
                      Navigator.pop(context);
                      _showTransferHostModal(context, appState);
                    },
                  ),
                  _buildToolItem(
                    icon: Icons.settings_rounded,
                    color: Colors.white70,
                    label: 'Settings',
                    subtitle: 'Room Config',
                    onTap: () => _showSettingsDialog(context, appState),
                  ),
                ],
              ],
            ),

            const SizedBox(height: 14),

            if (isHost) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFEF4444).withOpacity(0.15),
                    foregroundColor: const Color(0xFFEF4444),
                    side: const BorderSide(color: Color(0xFFEF4444)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.power_settings_new_rounded, size: 18),
                  label: const Text(
                    'Leave Room (Keep Live)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    _confirmEndBroadcast(context, appState);
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _confirmEndBroadcast(BuildContext context, AppState appState) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: const [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444)),
            SizedBox(width: 8),
            Text('Leave Your Room?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: const Text(
          'Your room will remain saved and live. Remaining members stay connected.',
          style: TextStyle(color: Colors.white70, fontSize: 12),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await appState.leaveRoomAsHost();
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

  Widget _buildToolItem({
    required IconData icon,
    required Color color,
    required String label,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFF1E1742),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withOpacity(0.35), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.18),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            subtitle,
            style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 9),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  void _showEmojiPicker(BuildContext context, AppState appState) {
    const emojis = ['👏', '🔥', '🎉', '❤️', '😂', '👑', '🚀', '💯', '✨', '💎', '🥳', '🙌'];
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF140F2D),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Stage Reactions',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: emojis.map((emoji) {
                return GestureDetector(
                  onTap: () {
                    Navigator.pop(ctx);
                    appState.sendChatMessage(emoji);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1742),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(emoji, style: const TextStyle(fontSize: 28)),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  // --- 1. Room Reward Modal ---
  void _showRewardDialog(BuildContext context, AppState appState) {
    Navigator.pop(context);
    final room = appState.activeRoom;
    if (room == null) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: const [
            Icon(Icons.card_giftcard_rounded, color: Color(0xFFF59E0B)),
            SizedBox(width: 8),
            Text('Room Reward Pool', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF140F2D),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.3)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Current Room Tier:', style: TextStyle(color: Colors.white70, fontSize: 12)),
                      Text('Level ${room.roomLevel} [${room.roomBadge}]', style: const TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Room Exp Progress:', style: TextStyle(color: Colors.white70, fontSize: 12)),
                      Text('${room.roomExp} XP', style: const TextStyle(color: Color(0xFF00E5FF), fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Diamond Pool:', style: TextStyle(color: Colors.white70, fontSize: 12)),
                      Text('💎 ${room.diamondsCount}', style: const TextStyle(color: Color(0xFFE879F9), fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Broadcasters and room members unlock higher beans settlement splits as room reaches higher levels (up to V10).',
              style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.3),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF59E0B),
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              appState.claimRoomReward();
            },
            child: const Text('Claim 2,500 Beans', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showRoomPinDialog(BuildContext context, AppState appState) {
    final pinController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Set Room PIN', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Create a four-digit PIN. The room will not lock until all 4 digits are entered.', style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 14),
            TextField(
              controller: pinController,
              autofocus: true,
              keyboardType: TextInputType.number,
              maxLength: 4,
              obscureText: true,
              style: const TextStyle(color: Colors.white, letterSpacing: 10, fontSize: 20, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                counterText: '',
                hintText: '••••',
                hintStyle: const TextStyle(color: Colors.white24),
                filled: true,
                fillColor: const Color(0xFF140F2D),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () async {
              final pin = pinController.text.trim();
              if (!RegExp(r'^\\d{4}
  void _showSeatModeDialog(BuildContext context, AppState appState) {
    Navigator.pop(context);
    final room = appState.activeRoom;
    if (room == null) return;

    const capacities = [10, 15, 20];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Seat Mode',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: capacities.map((count) {
            final selected = room.seatCount == count;
            return ListTile(
              leading: Icon(
                Icons.event_seat_rounded,
                color: selected ? const Color(0xFF00E5FF) : Colors.white54,
              ),
              title: Text(
                '$count Seats',
                style: TextStyle(
                  color: selected ? const Color(0xFF00E5FF) : Colors.white,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              trailing: selected ? const Icon(Icons.check_rounded, color: Color(0xFF00E5FF)) : null,
              onTap: () {
                Navigator.pop(ctx);
                try {
                  appState.updateRoomSettings(
                    title: room.title,
                    mode: room.roomMode,
                    theme: room.activeTheme,
                    seatCount: count,
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(e.toString().replaceAll('Exception: ', '')),
                      backgroundColor: const Color(0xFFEF4444),
                    ),
                  );
                }
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  // --- 6. Clear Chat Confirmation ---
  void _confirmClearChat(BuildContext context, AppState appState) {
    Navigator.pop(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Clear Chat Stream?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
        content: const Text('This will purge all previous live messages from this room stream for all active participants.', style: TextStyle(color: Colors.white70, fontSize: 12)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              appState.clearChat();
            },
            child: const Text('Clear Now', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // --- 7. Live Sound Effect Soundboard ---
  void _showSoundEffectSheet(BuildContext context, AppState appState) {
    Navigator.pop(context);

    final sfxList = const [
      {'name': 'Audience Applause', 'emoji': '👏', 'color': Color(0xFFF59E0B)},
      {'name': 'Stadium Cheer', 'emoji': '🎉', 'color': Color(0xFF00E5FF)},
      {'name': 'Imperial Fanfare', 'emoji': '🎺', 'color': Color(0xFFFF2E93)},
      {'name': 'Drum Roll', 'emoji': '🥁', 'color': Color(0xFF8A2BE2)},
      {'name': 'Laughter Track', 'emoji': '😂', 'color': Color(0xFF10B981)},
      {'name': 'Victory Bell', 'emoji': '🔔', 'color': Color(0xFFFFD700)},
    ];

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
                Icon(Icons.music_note_rounded, color: Color(0xFFE879F9)),
                SizedBox(width: 8),
                Text('Broadcast Soundboard', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            const SizedBox(height: 6),
            const Text('Play instant atmosphere audio SFX across the 15-armchair stage', style: TextStyle(color: Colors.white54, fontSize: 11)),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.15,
              ),
              itemCount: sfxList.length,
              itemBuilder: (ctx, index) {
                final sfx = sfxList[index];
                return GestureDetector(
                  onTap: () {
                    Navigator.pop(ctx);
                    appState.triggerSoundEffect(sfx['name'] as String, sfx['emoji'] as String);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1742),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: (sfx['color'] as Color).withOpacity(0.4)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(sfx['emoji'] as String, style: const TextStyle(fontSize: 26)),
                        const SizedBox(height: 4),
                        Text(
                          sfx['name'] as String,
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // --- Room Settings: title, seat capacity, theme, and room cover ---
  void _showSettingsDialog(BuildContext context, AppState appState) {
    Navigator.pop(context);
    final room = appState.activeRoom;
    if (room == null) return;

    final titleCtrl = TextEditingController(text: room.title);
    int selectedSeatCount = room.seatCount;
    String selectedTheme = room.activeTheme;
    String? selectedThumbnail = room.thumbnail;
    bool isUploadingRoomImage = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E1742),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            'Room Settings',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Room Title', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF140F2D),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: TextField(
                    controller: titleCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                    decoration: const InputDecoration(border: InputBorder.none),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Room Picture', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: selectedThumbnail == null
                            ? const ColoredBox(
                                color: Color(0xFF140F2D),
                                child: Icon(Icons.image_rounded, color: Colors.white54),
                              )
                            : Image.network(selectedThumbnail!, fit: BoxFit.cover),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: isUploadingRoomImage
                            ? null
                            : () async {
                                setDialogState(() => isUploadingRoomImage = true);
                                try {
                                  final url = await MediaUploadService().pickAndUploadImage(
                                    uid: appState.currentUser.id,
                                    folder: 'room-covers',
                                  );
                                  if (url != null) {
                                    setDialogState(() => selectedThumbnail = url);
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
                                } finally {
                                  if (dialogCtx.mounted) {
                                    setDialogState(() => isUploadingRoomImage = false);
                                  }
                                }
                              },
                        icon: isUploadingRoomImage
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.upload_rounded, size: 15),
                        label: const Text('Upload New Picture', style: TextStyle(fontSize: 10)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('Seat Mode', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [10, 15, 20].map((count) {
                    final isSelected = selectedSeatCount == count;
                    return ChoiceChip(
                      label: Text('$count Seats', style: TextStyle(fontSize: 10, color: isSelected ? Colors.white : Colors.white70)),
                      selected: isSelected,
                      selectedColor: VoxTheme.primaryPurple,
                      backgroundColor: const Color(0xFF140F2D),
                      onSelected: (value) {
                        if (value) setDialogState(() => selectedSeatCount = count);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                const Text('Atmosphere Lighting', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    {'id': 'midnight-club', 'name': '🌌 Midnight'},
                    {'id': 'golden-stage', 'name': '👑 Golden'},
                    {'id': 'cyber-neon', 'name': '⚡ Cyber'},
                    {'id': 'purple-haze', 'name': '💜 Purple'},
                    {'id': 'emerald-lounge', 'name': '🌿 Emerald'},
                    {'id': 'ruby-palace', 'name': '💎 Ruby'},
                  ].map((th) {
                    final isSelected = selectedTheme == th['id'];
                    return ChoiceChip(
                      label: Text(th['name']!, style: TextStyle(fontSize: 10, color: isSelected ? Colors.white : Colors.white70)),
                      selected: isSelected,
                      selectedColor: const Color(0xFF8A2BE2),
                      backgroundColor: const Color(0xFF140F2D),
                      onSelected: (value) {
                        if (value) setDialogState(() => selectedTheme = th['id']!);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF8A2BE2),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: isUploadingRoomImage
                  ? null
                  : () {
                      appState.updateRoomSettings(
                        title: titleCtrl.text,
                        mode: room.roomMode,
                        theme: selectedTheme,
                        seatCount: selectedSeatCount,
                        thumbnailUrl: selectedThumbnail,
                      );
                      Navigator.pop(dialogCtx);
                    },
              child: const Text('Save Settings', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _showSeatQueueModal(BuildContext context, AppState appState) {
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
                Text(
                  'Stage Seat Requests (${requests.length})',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 12),
                if (requests.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: Text('No pending seat requests.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: requests.length,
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
                            req.preferredSeatIndex != null ? 'Seat #${req.preferredSeatIndex! + 1}' : 'Any open guest seat',
                            style: const TextStyle(color: Colors.white54, fontSize: 11),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.close_rounded, color: Color(0xFFEF4444)),
                                onPressed: () => liveState.reviewSeatRequest(requesterUid: req.uid, decision: 'reject'),
                              ),
                              IconButton(
                                icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981)),
                                onPressed: () => liveState.reviewSeatRequest(
                                  requesterUid: req.uid,
                                  decision: 'approve',
                                  seatIndex: req.preferredSeatIndex,
                                ),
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

  void _showManageRolesModal(BuildContext context, AppState appState) {
    final eligible = appState.roomMembers
        .where((m) => m.status == 'active' && m.uid != appState.currentUser.id && m.role != 'host')
        .toList();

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
            const Text('Manage Room Roles', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 6),
            const Text('Promote members to Co-Host / Moderator or remove access.', style: TextStyle(color: Colors.white54, fontSize: 11)),
            const SizedBox(height: 12),
            if (eligible.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(child: Text('No other active members in this room.', style: TextStyle(color: Colors.white54, fontSize: 12))),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: eligible.length,
                  itemBuilder: (_, idx) {
                    final RoomMemberModel m = eligible[idx];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundImage: m.avatar.isNotEmpty ? NetworkImage(m.avatar) : null,
                        child: m.avatar.isEmpty ? const Icon(Icons.person) : null,
                      ),
                      title: Text(m.name, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                      subtitle: Text('Role: ${m.role.toUpperCase()}', style: const TextStyle(color: Color(0xFFC084FC), fontSize: 11)),
                      trailing: PopupMenuButton<String>(
                        color: const Color(0xFF1E1742),
                        icon: const Icon(Icons.more_horiz_rounded, color: Colors.white70),
                        onSelected: (action) async {
                          Navigator.pop(ctx);
                          try {
                            if (action == 'kick_room') {
                              await appState.kickParticipantFromRoom(m.uid);
                            } else {
                              await appState.manageRoomRole(targetUserId: m.uid, role: action);
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: const Color(0xFFEF4444)),
                              );
                            }
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'co_host', child: Text('Make Co-Host', style: TextStyle(color: Colors.white, fontSize: 13))),
                          PopupMenuItem(value: 'moderator', child: Text('Make Moderator', style: TextStyle(color: Colors.white, fontSize: 13))),
                          PopupMenuItem(value: 'audience', child: Text('Set Audience', style: TextStyle(color: Colors.white70, fontSize: 13))),
                          PopupMenuItem(value: 'kick_room', child: Text('Kick from Room', style: TextStyle(color: Color(0xFFEF4444), fontSize: 13))),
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

  void _showTransferHostModal(BuildContext context, AppState appState) {
    final eligible = appState.roomMembers
        .where((m) => m.status == 'active' && m.uid != appState.currentUser.id && m.role != 'host')
        .toList();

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
            const Text('Atomic Host Transfer', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 6),
            const Text('Select an active room member to assume Armchair #1 (Host).', style: TextStyle(color: Colors.white54, fontSize: 11)),
            const SizedBox(height: 12),
            if (eligible.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(child: Text('No eligible active members to transfer host to.', style: TextStyle(color: Colors.white54, fontSize: 12))),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: eligible.length,
                  itemBuilder: (_, idx) {
                    final m = eligible[idx];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundImage: m.avatar.isNotEmpty ? NetworkImage(m.avatar) : null,
                        child: m.avatar.isEmpty ? const Icon(Icons.person) : null,
                      ),
                      title: Text(m.name, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        m.seatIndex != null ? 'Seat #${m.seatIndex! + 1} · ${m.role}' : m.role,
                        style: const TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF59E0B),
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          try {
                            await appState.transferRoomHost(newHostUid: m.uid);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('👑 Transferred Host to ${m.name}.')),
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
                        child: const Text('Transfer', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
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
}
).hasMatch(pin)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Enter all four digits to lock the room.')),
                );
                return;
              }
              Navigator.pop(dialogContext);
              Navigator.pop(context);
              try {
                await appState.toggleRoomLock(pin: pin);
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
            child: const Text('Lock Room'),
          ),
        ],
      ),
    ).whenComplete(pinController.dispose);
  }

  // --- Seat Mode: persistent room capacity selector ---
  void _showSeatModeDialog(BuildContext context, AppState appState) {
    Navigator.pop(context);
    final room = appState.activeRoom;
    if (room == null) return;

    const capacities = [10, 15, 20];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Seat Mode',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: capacities.map((count) {
            final selected = room.seatCount == count;
            return ListTile(
              leading: Icon(
                Icons.event_seat_rounded,
                color: selected ? const Color(0xFF00E5FF) : Colors.white54,
              ),
              title: Text(
                '$count Seats',
                style: TextStyle(
                  color: selected ? const Color(0xFF00E5FF) : Colors.white,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              trailing: selected ? const Icon(Icons.check_rounded, color: Color(0xFF00E5FF)) : null,
              onTap: () {
                Navigator.pop(ctx);
                try {
                  appState.updateRoomSettings(
                    title: room.title,
                    mode: room.roomMode,
                    theme: room.activeTheme,
                    seatCount: count,
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(e.toString().replaceAll('Exception: ', '')),
                      backgroundColor: const Color(0xFFEF4444),
                    ),
                  );
                }
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  // --- 6. Clear Chat Confirmation ---
  void _confirmClearChat(BuildContext context, AppState appState) {
    Navigator.pop(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Clear Chat Stream?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
        content: const Text('This will purge all previous live messages from this room stream for all active participants.', style: TextStyle(color: Colors.white70, fontSize: 12)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              appState.clearChat();
            },
            child: const Text('Clear Now', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // --- 7. Live Sound Effect Soundboard ---
  void _showSoundEffectSheet(BuildContext context, AppState appState) {
    Navigator.pop(context);

    final sfxList = const [
      {'name': 'Audience Applause', 'emoji': '👏', 'color': Color(0xFFF59E0B)},
      {'name': 'Stadium Cheer', 'emoji': '🎉', 'color': Color(0xFF00E5FF)},
      {'name': 'Imperial Fanfare', 'emoji': '🎺', 'color': Color(0xFFFF2E93)},
      {'name': 'Drum Roll', 'emoji': '🥁', 'color': Color(0xFF8A2BE2)},
      {'name': 'Laughter Track', 'emoji': '😂', 'color': Color(0xFF10B981)},
      {'name': 'Victory Bell', 'emoji': '🔔', 'color': Color(0xFFFFD700)},
    ];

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
                Icon(Icons.music_note_rounded, color: Color(0xFFE879F9)),
                SizedBox(width: 8),
                Text('Broadcast Soundboard', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
            const SizedBox(height: 6),
            const Text('Play instant atmosphere audio SFX across the 15-armchair stage', style: TextStyle(color: Colors.white54, fontSize: 11)),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.15,
              ),
              itemCount: sfxList.length,
              itemBuilder: (ctx, index) {
                final sfx = sfxList[index];
                return GestureDetector(
                  onTap: () {
                    Navigator.pop(ctx);
                    appState.triggerSoundEffect(sfx['name'] as String, sfx['emoji'] as String);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1742),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: (sfx['color'] as Color).withOpacity(0.4)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(sfx['emoji'] as String, style: const TextStyle(fontSize: 26)),
                        const SizedBox(height: 4),
                        Text(
                          sfx['name'] as String,
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // --- Room Settings: title, seat capacity, theme, and room cover ---
  void _showSettingsDialog(BuildContext context, AppState appState) {
    Navigator.pop(context);
    final room = appState.activeRoom;
    if (room == null) return;

    final titleCtrl = TextEditingController(text: room.title);
    int selectedSeatCount = room.seatCount;
    String selectedTheme = room.activeTheme;
    String? selectedThumbnail = room.thumbnail;
    bool isUploadingRoomImage = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E1742),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            'Room Settings',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Room Title', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF140F2D),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: TextField(
                    controller: titleCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                    decoration: const InputDecoration(border: InputBorder.none),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Room Picture', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: selectedThumbnail == null
                            ? const ColoredBox(
                                color: Color(0xFF140F2D),
                                child: Icon(Icons.image_rounded, color: Colors.white54),
                              )
                            : Image.network(selectedThumbnail!, fit: BoxFit.cover),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: isUploadingRoomImage
                            ? null
                            : () async {
                                setDialogState(() => isUploadingRoomImage = true);
                                try {
                                  final url = await MediaUploadService().pickAndUploadImage(
                                    uid: appState.currentUser.id,
                                    folder: 'room-covers',
                                  );
                                  if (url != null) {
                                    setDialogState(() => selectedThumbnail = url);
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
                                } finally {
                                  if (dialogCtx.mounted) {
                                    setDialogState(() => isUploadingRoomImage = false);
                                  }
                                }
                              },
                        icon: isUploadingRoomImage
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.upload_rounded, size: 15),
                        label: const Text('Upload New Picture', style: TextStyle(fontSize: 10)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('Seat Mode', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [10, 15, 20].map((count) {
                    final isSelected = selectedSeatCount == count;
                    return ChoiceChip(
                      label: Text('$count Seats', style: TextStyle(fontSize: 10, color: isSelected ? Colors.white : Colors.white70)),
                      selected: isSelected,
                      selectedColor: VoxTheme.primaryPurple,
                      backgroundColor: const Color(0xFF140F2D),
                      onSelected: (value) {
                        if (value) setDialogState(() => selectedSeatCount = count);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                const Text('Atmosphere Lighting', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    {'id': 'midnight-club', 'name': '🌌 Midnight'},
                    {'id': 'golden-stage', 'name': '👑 Golden'},
                    {'id': 'cyber-neon', 'name': '⚡ Cyber'},
                    {'id': 'purple-haze', 'name': '💜 Purple'},
                    {'id': 'emerald-lounge', 'name': '🌿 Emerald'},
                    {'id': 'ruby-palace', 'name': '💎 Ruby'},
                  ].map((th) {
                    final isSelected = selectedTheme == th['id'];
                    return ChoiceChip(
                      label: Text(th['name']!, style: TextStyle(fontSize: 10, color: isSelected ? Colors.white : Colors.white70)),
                      selected: isSelected,
                      selectedColor: const Color(0xFF8A2BE2),
                      backgroundColor: const Color(0xFF140F2D),
                      onSelected: (value) {
                        if (value) setDialogState(() => selectedTheme = th['id']!);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF8A2BE2),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: isUploadingRoomImage
                  ? null
                  : () {
                      appState.updateRoomSettings(
                        title: titleCtrl.text,
                        mode: room.roomMode,
                        theme: selectedTheme,
                        seatCount: selectedSeatCount,
                        thumbnailUrl: selectedThumbnail,
                      );
                      Navigator.pop(dialogCtx);
                    },
              child: const Text('Save Settings', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _showSeatQueueModal(BuildContext context, AppState appState) {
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
                Text(
                  'Stage Seat Requests (${requests.length})',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 12),
                if (requests.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: Text('No pending seat requests.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: requests.length,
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
                            req.preferredSeatIndex != null ? 'Seat #${req.preferredSeatIndex! + 1}' : 'Any open guest seat',
                            style: const TextStyle(color: Colors.white54, fontSize: 11),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.close_rounded, color: Color(0xFFEF4444)),
                                onPressed: () => liveState.reviewSeatRequest(requesterUid: req.uid, decision: 'reject'),
                              ),
                              IconButton(
                                icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981)),
                                onPressed: () => liveState.reviewSeatRequest(
                                  requesterUid: req.uid,
                                  decision: 'approve',
                                  seatIndex: req.preferredSeatIndex,
                                ),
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

  void _showManageRolesModal(BuildContext context, AppState appState) {
    final eligible = appState.roomMembers
        .where((m) => m.status == 'active' && m.uid != appState.currentUser.id && m.role != 'host')
        .toList();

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
            const Text('Manage Room Roles', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 6),
            const Text('Promote members to Co-Host / Moderator or remove access.', style: TextStyle(color: Colors.white54, fontSize: 11)),
            const SizedBox(height: 12),
            if (eligible.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(child: Text('No other active members in this room.', style: TextStyle(color: Colors.white54, fontSize: 12))),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: eligible.length,
                  itemBuilder: (_, idx) {
                    final RoomMemberModel m = eligible[idx];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundImage: m.avatar.isNotEmpty ? NetworkImage(m.avatar) : null,
                        child: m.avatar.isEmpty ? const Icon(Icons.person) : null,
                      ),
                      title: Text(m.name, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                      subtitle: Text('Role: ${m.role.toUpperCase()}', style: const TextStyle(color: Color(0xFFC084FC), fontSize: 11)),
                      trailing: PopupMenuButton<String>(
                        color: const Color(0xFF1E1742),
                        icon: const Icon(Icons.more_horiz_rounded, color: Colors.white70),
                        onSelected: (action) async {
                          Navigator.pop(ctx);
                          try {
                            if (action == 'kick_room') {
                              await appState.kickParticipantFromRoom(m.uid);
                            } else {
                              await appState.manageRoomRole(targetUserId: m.uid, role: action);
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: const Color(0xFFEF4444)),
                              );
                            }
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'co_host', child: Text('Make Co-Host', style: TextStyle(color: Colors.white, fontSize: 13))),
                          PopupMenuItem(value: 'moderator', child: Text('Make Moderator', style: TextStyle(color: Colors.white, fontSize: 13))),
                          PopupMenuItem(value: 'audience', child: Text('Set Audience', style: TextStyle(color: Colors.white70, fontSize: 13))),
                          PopupMenuItem(value: 'kick_room', child: Text('Kick from Room', style: TextStyle(color: Color(0xFFEF4444), fontSize: 13))),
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

  void _showTransferHostModal(BuildContext context, AppState appState) {
    final eligible = appState.roomMembers
        .where((m) => m.status == 'active' && m.uid != appState.currentUser.id && m.role != 'host')
        .toList();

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
            const Text('Atomic Host Transfer', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 6),
            const Text('Select an active room member to assume Armchair #1 (Host).', style: TextStyle(color: Colors.white54, fontSize: 11)),
            const SizedBox(height: 12),
            if (eligible.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(child: Text('No eligible active members to transfer host to.', style: TextStyle(color: Colors.white54, fontSize: 12))),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: eligible.length,
                  itemBuilder: (_, idx) {
                    final m = eligible[idx];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundImage: m.avatar.isNotEmpty ? NetworkImage(m.avatar) : null,
                        child: m.avatar.isEmpty ? const Icon(Icons.person) : null,
                      ),
                      title: Text(m.name, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        m.seatIndex != null ? 'Seat #${m.seatIndex! + 1} · ${m.role}' : m.role,
                        style: const TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF59E0B),
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          try {
                            await appState.transferRoomHost(newHostUid: m.uid);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('👑 Transferred Host to ${m.name}.')),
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
                        child: const Text('Transfer', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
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
}
