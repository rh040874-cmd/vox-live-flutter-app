import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../models/room_model.dart';
import '../controllers/vox_navigation_controller.dart';
import '../theme/vox_theme.dart';
import '../widgets/vox_bottom_nav_bar.dart';
import 'discover/discover_screen.dart';
import 'room/room_lounges_screen.dart';
import 'room/live_audio_stage_overlay.dart';
import 'message/message_screen.dart';
import 'profile/profile_screen.dart';
import 'modals/wallet_recharge_sheet.dart';
import 'auth/auth_screen.dart';
import 'auth/complete_profile_screen.dart';

class MainShellScreen extends StatelessWidget {
  const MainShellScreen({super.key});

  void _showRechargeModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const WalletRechargeSheet(),
    );
  }

  Future<void> _openRoomWithPinGate(
    BuildContext context,
    AppState appState,
    VoxNavigationController navController,
    RoomModel room,
  ) async {
    final isOwner = room.hostId == appState.currentUser.id;
    if (room.isRoomLocked && !isOwner) {
      final controller = TextEditingController();
      final pin = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1E1742),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Locked Room', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Enter the four-digit room PIN to continue.', style: TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                obscureText: true,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, letterSpacing: 10, fontSize: 20),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: '••••',
                  filled: true,
                  fillColor: const Color(0xFF140F2D),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              onPressed: () {
                final value = controller.text.trim();
                if (RegExp(r'^\\d{4}
    BuildContext context,
    AppState appState,
    VoxNavigationController navController,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: const [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444)),
            SizedBox(width: 8),
            Text('End Live Broadcast?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: const Text(
          'Closing this lounge will archive the stage and end the broadcast for all 15 armchairs.',
          style: TextStyle(color: Colors.white70, fontSize: 13),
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
                await appState.closeRoom();
                navController.setLiveRoomActive(false);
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
            child: const Text('End Broadcast', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final navController = context.watch<VoxNavigationController>();

    // Authentication Loading State
    if (appState.isLoadingAuth) {
      return Scaffold(
        backgroundColor: const Color(0xFF0F0C20),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF8A2BE2), Color(0xFF00E5FF)],
                  ),
                ),
                child: const Icon(Icons.radio_rounded, color: Colors.white, size: 28),
              ),
              const SizedBox(height: 20),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF8A2BE2)),
              ),
              const SizedBox(height: 16),
              const Text(
                'VOX LIVE',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Connecting to audio services...',
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
              ),
            ],
          ),
        ),
      );
    }

    // Unauthenticated State: Route to AuthScreen
    if (!appState.isAuthenticated) {
      return const AuthScreen();
    }

    // Authenticated without Firestore profile & without recovery record
    if (appState.needsProfileCompletion) {
      return const CompleteProfileScreen();
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(
          gradient: VoxTheme.backgroundGradient, // #0F0C20 to #1A1235
        ),
        child: Stack(
          children: [
            // Ambient Neon Halo matching VOX LIVE web atmosphere
            Positioned(
              top: -80,
              left: MediaQuery.of(context).size.width / 2 - 150,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: VoxTheme.primaryPurple.withOpacity(0.18),
                ),
              ),
            ),

            SafeArea(
              bottom: false,
              child: IndexedStack(
                index: navController.currentIndex,
                children: [
                  // Tab 0: Discover & VIP Activities
                  DiscoverScreen(
                    onOpenRoom: (room) {
                      _openRoomWithPinGate(context, appState, navController, room);
                    },
                    onOpenHostCenter: () => navController.setTab(VoxNavTab.mine),
                  ),

                  // Tab 1: Room Discovery / Lounges Grid (Home)
                  RoomLoungesScreen(
                    onOpenRoom: (room) {
                      _openRoomWithPinGate(context, appState, navController, room);
                    },
                  ),

                  // Tab 2: Notice & Message Center
                  const MessageScreen(),

                  // Tab 3: Mine Profile & Outfit Store Center
                  ProfileScreen(
                    onOpenRecharge: () => _showRechargeModal(context),
                    onOpenMyRoom: () {
                      if (appState.rooms.isNotEmpty) {
                        _openRoomWithPinGate(context, appState, navController, appState.rooms[0]);
                      }
                    },
                  ),
                ],
              ),
            ),

            // Live Voice Audio Stage Overlay (Full-screen viewport)
            if (appState.activeRoom != null && !appState.isStageMinimized)
              LiveAudioStageOverlay(
                room: appState.activeRoom!,
                onLeaveRoom: () {
                  appState.leaveRoomAndVacateSeat();
                  navController.setLiveRoomActive(false);
                },
                onRechargeRequest: () => _showRechargeModal(context),
              ),

            // Floating Mini Stage Dock when minimized
            if (appState.activeRoom != null && appState.isStageMinimized)
              Positioned(
                left: 12,
                right: 12,
                bottom: 68,
                child: _buildMiniStageDock(context, appState, navController),
              ),
          ],
        ),
      ),

      // 4-Tab Bottom Navigation Bar (Visible when outside room or minimized)
      bottomNavigationBar: (appState.activeRoom == null || appState.isStageMinimized)
          ? VoxBottomNavBar(
              controller: navController,
            )
          : null,
    );
  }

  Widget _buildMiniStageDock(
    BuildContext context,
    AppState appState,
    VoxNavigationController navController,
  ) {
    final room = appState.activeRoom!;
    return GestureDetector(
      onTap: () {
        appState.setStageMinimized(false);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1438).withOpacity(0.95),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF8A2BE2), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8A2BE2).withOpacity(0.4),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Host Avatar with Equalizer indicator
            Stack(
              alignment: Alignment.center,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundImage: NetworkImage(room.host.avatar),
                ),
                Positioned(
                  bottom: -2,
                  right: -2,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Color(0xFF10B981),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.graphic_eq_rounded, size: 10, color: Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),

            // Room Title & Listener Count
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    room.title,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFF8A2BE2).withOpacity(0.3),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          room.category,
                          style: const TextStyle(color: Color(0xFFC084FC), fontSize: 8, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.headset_rounded, color: Colors.white70, size: 9),
                      const SizedBox(width: 2),
                      Text(
                        '${room.listenersCount}',
                        style: const TextStyle(color: Colors.white70, fontSize: 9),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Mic Toggle
            IconButton(
              icon: Icon(
                appState.isMicMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                color: appState.isMicMuted ? Colors.redAccent : const Color(0xFF10B981),
                size: 20,
              ),
              onPressed: appState.toggleMic,
            ),

            // Maximize / Expand button
            IconButton(
              icon: const Icon(Icons.fullscreen_rounded, color: Colors.white, size: 22),
              tooltip: 'Expand Stage',
              onPressed: () => appState.setStageMinimized(false),
            ),

            // Close Room button
            IconButton(
              icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 18),
              tooltip: (appState.activeRoom?.host.id == appState.currentUser.id) ? 'End Broadcast' : 'Leave Room',
              onPressed: () {
                final isHost = appState.activeRoom?.host.id == appState.currentUser.id;
                if (isHost) {
                  _showHostMiniDockEndBroadcastDialog(context, appState, navController);
                } else {
                  appState.leaveRoomAndVacateSeat();
                  navController.setLiveRoomActive(false);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

).hasMatch(value)) {
                  Navigator.pop(ctx, value);
                } else {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('A four-digit PIN is required.')),
                  );
                }
              },
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (pin == null || !context.mounted) return;

      try {
        final verified = await appState.verifyRoomPin(roomId: room.id, pin: pin);
        if (!verified) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Incorrect room PIN.'), backgroundColor: Color(0xFFEF4444)),
          );
          return;
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: const Color(0xFFEF4444)),
        );
        return;
      }
    }

    if (!context.mounted) return;
    appState.enterRoom(room);
    navController.setLiveRoomActive(true, room.id);
  }

  void _showHostMiniDockEndBroadcastDialog(
    BuildContext context,
    AppState appState,
    VoxNavigationController navController,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: const [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444)),
            SizedBox(width: 8),
            Text('End Live Broadcast?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: const Text(
          'Closing this lounge will archive the stage and end the broadcast for all 15 armchairs.',
          style: TextStyle(color: Colors.white70, fontSize: 13),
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
                await appState.closeRoom();
                navController.setLiveRoomActive(false);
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
            child: const Text('End Broadcast', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final navController = context.watch<VoxNavigationController>();

    // Authentication Loading State
    if (appState.isLoadingAuth) {
      return Scaffold(
        backgroundColor: const Color(0xFF0F0C20),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF8A2BE2), Color(0xFF00E5FF)],
                  ),
                ),
                child: const Icon(Icons.radio_rounded, color: Colors.white, size: 28),
              ),
              const SizedBox(height: 20),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF8A2BE2)),
              ),
              const SizedBox(height: 16),
              const Text(
                'VOX LIVE',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Connecting to audio services...',
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
              ),
            ],
          ),
        ),
      );
    }

    // Unauthenticated State: Route to AuthScreen
    if (!appState.isAuthenticated) {
      return const AuthScreen();
    }

    // Authenticated without Firestore profile & without recovery record
    if (appState.needsProfileCompletion) {
      return const CompleteProfileScreen();
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(
          gradient: VoxTheme.backgroundGradient, // #0F0C20 to #1A1235
        ),
        child: Stack(
          children: [
            // Ambient Neon Halo matching VOX LIVE web atmosphere
            Positioned(
              top: -80,
              left: MediaQuery.of(context).size.width / 2 - 150,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: VoxTheme.primaryPurple.withOpacity(0.18),
                ),
              ),
            ),

            SafeArea(
              bottom: false,
              child: IndexedStack(
                index: navController.currentIndex,
                children: [
                  // Tab 0: Discover & VIP Activities
                  DiscoverScreen(
                    onOpenRoom: (room) {
                      appState.enterRoom(room);
                      navController.setLiveRoomActive(true, room.id);
                    },
                    onOpenHostCenter: () => navController.setTab(VoxNavTab.mine),
                  ),

                  // Tab 1: Room Discovery / Lounges Grid (Home)
                  RoomLoungesScreen(
                    onOpenRoom: (room) {
                      appState.enterRoom(room);
                      navController.setLiveRoomActive(true, room.id);
                    },
                  ),

                  // Tab 2: Notice & Message Center
                  const MessageScreen(),

                  // Tab 3: Mine Profile & Outfit Store Center
                  ProfileScreen(
                    onOpenRecharge: () => _showRechargeModal(context),
                    onOpenMyRoom: () {
                      if (appState.rooms.isNotEmpty) {
                        appState.enterRoom(appState.rooms[0]);
                        navController.setLiveRoomActive(true, appState.rooms[0].id);
                      }
                    },
                  ),
                ],
              ),
            ),

            // Live Voice Audio Stage Overlay (Full-screen viewport)
            if (appState.activeRoom != null && !appState.isStageMinimized)
              LiveAudioStageOverlay(
                room: appState.activeRoom!,
                onLeaveRoom: () {
                  appState.leaveRoomAndVacateSeat();
                  navController.setLiveRoomActive(false);
                },
                onRechargeRequest: () => _showRechargeModal(context),
              ),

            // Floating Mini Stage Dock when minimized
            if (appState.activeRoom != null && appState.isStageMinimized)
              Positioned(
                left: 12,
                right: 12,
                bottom: 68,
                child: _buildMiniStageDock(context, appState, navController),
              ),
          ],
        ),
      ),

      // 4-Tab Bottom Navigation Bar (Visible when outside room or minimized)
      bottomNavigationBar: (appState.activeRoom == null || appState.isStageMinimized)
          ? VoxBottomNavBar(
              controller: navController,
            )
          : null,
    );
  }

  Widget _buildMiniStageDock(
    BuildContext context,
    AppState appState,
    VoxNavigationController navController,
  ) {
    final room = appState.activeRoom!;
    return GestureDetector(
      onTap: () {
        appState.setStageMinimized(false);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1438).withOpacity(0.95),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF8A2BE2), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8A2BE2).withOpacity(0.4),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Host Avatar with Equalizer indicator
            Stack(
              alignment: Alignment.center,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundImage: NetworkImage(room.host.avatar),
                ),
                Positioned(
                  bottom: -2,
                  right: -2,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: Color(0xFF10B981),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.graphic_eq_rounded, size: 10, color: Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),

            // Room Title & Listener Count
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    room.title,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFF8A2BE2).withOpacity(0.3),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          room.category,
                          style: const TextStyle(color: Color(0xFFC084FC), fontSize: 8, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.headset_rounded, color: Colors.white70, size: 9),
                      const SizedBox(width: 2),
                      Text(
                        '${room.listenersCount}',
                        style: const TextStyle(color: Colors.white70, fontSize: 9),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Mic Toggle
            IconButton(
              icon: Icon(
                appState.isMicMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                color: appState.isMicMuted ? Colors.redAccent : const Color(0xFF10B981),
                size: 20,
              ),
              onPressed: appState.toggleMic,
            ),

            // Maximize / Expand button
            IconButton(
              icon: const Icon(Icons.fullscreen_rounded, color: Colors.white, size: 22),
              tooltip: 'Expand Stage',
              onPressed: () => appState.setStageMinimized(false),
            ),

            // Close Room button
            IconButton(
              icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 18),
              tooltip: (appState.activeRoom?.host.id == appState.currentUser.id) ? 'End Broadcast' : 'Leave Room',
              onPressed: () {
                final isHost = appState.activeRoom?.host.id == appState.currentUser.id;
                if (isHost) {
                  _showHostMiniDockEndBroadcastDialog(context, appState, navController);
                } else {
                  appState.leaveRoomAndVacateSeat();
                  navController.setLiveRoomActive(false);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

