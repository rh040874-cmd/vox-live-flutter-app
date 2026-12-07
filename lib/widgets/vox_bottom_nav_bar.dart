import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../controllers/vox_navigation_controller.dart';
import '../theme/vox_theme.dart';

/// The 4-Tab Bottom Navigation Bar for VOX LIVE
/// Matches the web React app navigation with dark violet gradient (#0F0C20 to #1A1235),
/// badge counters, and animated highlights.
class VoxBottomNavBar extends StatelessWidget {
  final VoxNavigationController controller;

  const VoxBottomNavBar({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              decoration: const BoxDecoration(
                gradient: VoxTheme.bottomNavGradient,
                border: Border(
                  top: BorderSide(color: Color(0x1FFFFFFF), width: 0.8),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black54,
                    blurRadius: 20,
                    offset: Offset(0, -6),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      // 1. Discover Tab
                      _buildNavItem(
                        tab: VoxNavTab.discover,
                        label: 'Discover',
                        icon: Icons.explore_outlined,
                        activeIcon: Icons.explore,
                        isActive: controller.currentTab == VoxNavTab.discover,
                        accentColor: VoxTheme.goldAccent,
                        isSpecialActive: true,
                        onTap: () {
                          controller.setTab(VoxNavTab.discover);
                        },
                      ),

                      // 2. Room Tab (Voice Lounges / Home)
                      _buildNavItem(
                        tab: VoxNavTab.room,
                        label: 'Room',
                        icon: Icons.meeting_room_outlined,
                        activeIcon: Icons.meeting_room,
                        isActive: controller.currentTab == VoxNavTab.room,
                        accentColor: VoxTheme.primaryPurple,
                        showPulseIndicator: controller.isLiveRoomActive,
                        onTap: () {
                          controller.setTab(VoxNavTab.room);
                        },
                      ),

                      // 3. Message Tab
                      _buildNavItem(
                        tab: VoxNavTab.message,
                        label: 'Message',
                        icon: Icons.chat_bubble_outline_rounded,
                        activeIcon: Icons.chat_bubble_rounded,
                        isActive: controller.currentTab == VoxNavTab.message,
                        accentColor: VoxTheme.goldAccent,
                        badgeCount: controller.unreadMessagesCount,
                        onTap: () {
                          controller.setTab(VoxNavTab.message);
                        },
                      ),

                      // 4. Mine Tab (Profile & Outfit Store)
                      _buildNavItem(
                        tab: VoxNavTab.mine,
                        label: 'Mine',
                        icon: Icons.person_outline_rounded,
                        activeIcon: Icons.person_rounded,
                        isActive: controller.currentTab == VoxNavTab.mine,
                        accentColor: VoxTheme.primaryPurple,
                        badgeCount: controller.mineBadgeCount,
                        onTap: () {
                          controller.setTab(VoxNavTab.mine);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildNavItem({
    required VoxNavTab tab,
    required String label,
    required IconData icon,
    required IconData activeIcon,
    required bool isActive,
    required Color accentColor,
    required VoidCallback onTap,
    int badgeCount = 0,
    bool showPulseIndicator = false,
    bool isSpecialActive = false,
  }) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icon Container with Badges
            SizedBox(
              height: 30,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  // Discover Circular Gold Accent (Exact match to React Web App)
                  if (isActive && isSpecialActive)
                    Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [Color(0xFFF59E0B), Color(0xFFFBBF24)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x66F59E0B),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.explore,
                          size: 18,
                          color: Color(0xFF0F0C20),
                        ),
                      ),
                    )
                  else
                    AnimatedScale(
                      scale: isActive ? 1.15 : 1.0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutBack,
                      child: Icon(
                        isActive ? activeIcon : icon,
                        size: 24,
                        color: isActive ? accentColor : const Color(0xFF94A3B8),
                      ),
                    ),

                  // Room Active Live Radar Pulse Dot
                  if (showPulseIndicator)
                    Positioned(
                      top: 0,
                      right: 20,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: VoxTheme.emeraldGreen,
                          shape: BoxShape.circle,
                          border: Border.all(color: VoxTheme.backgroundStart, width: 1.5),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x9910B981),
                              blurRadius: 6,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Notification Badge (Red pill badge with number or dot)
                  if (badgeCount > 0)
                    Positioned(
                      top: -2,
                      right: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                        decoration: BoxDecoration(
                          color: VoxTheme.roseBadge,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: VoxTheme.backgroundStart, width: 1.5),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x66F43F5E),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            '$badgeCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 2),

            // Tab Text Label
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
                color: isActive ? (isSpecialActive ? VoxTheme.goldAccent : accentColor) : const Color(0xFF94A3B8),
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
