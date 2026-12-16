import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';
import '../../providers/app_state.dart';
import 'my_bag_screen.dart';
import 'badge_center_screen.dart';
import 'user_profile_detail_screen.dart';
import 'modals/settings_sheet.dart';
import 'modals/visitors_sheet.dart';
import 'vip_club_screen.dart';
import 'my_wallet_screen.dart';
import 'family_center_screen.dart';
import 'couple_center_screen.dart';
import '../../views/agency_dashboard_screen.dart';
import '../../widgets/avatar_frame_widget.dart';
import '../../widgets/couple_badge_widget.dart';
import '../../services/social_service.dart';
import 'social_connections_screen.dart';

class ProfileScreen extends StatelessWidget {
  final VoidCallback onOpenRecharge;
  final VoidCallback onOpenMyRoom;

  const ProfileScreen({
    super.key,
    required this.onOpenRecharge,
    required this.onOpenMyRoom,
  });

  void _openMyBag(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MyBagScreen()),
    );
  }

  void _openBadgeCenter(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BadgeCenterScreen()),
    );
  }

  void _showVipClub(BuildContext context) {
    Navigator.pushNamed(context, VipClubScreen.routeName);
  }

  void _openFullProfile(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const UserProfileDetailScreen()),
    );
  }

  void _showSettings(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const SettingsSheet(),
    );
  }

  void _showVisitors(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const VisitorsSheet(),
    );
  }

  void _showFamily(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const FamilyCenterScreen()),
    );
  }

  void _showHostCenter(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AgencyDashboardScreen()),
    );
  }

    @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final user = appState.currentUser;

    final currentXp = user.userExp;
    final nextLevelXp = user.nextLevelExp > 0 ? user.nextLevelExp : (user.level * 1000);
    final xpNeeded = (nextLevelXp - currentXp).clamp(0, nextLevelXp);
    final progressFraction = nextLevelXp > 0 ? (currentXp / nextLevelXp).clamp(0.0, 1.0) : 0.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // =========================================================================
          // 1. USER PROFILE ROW: Avatar, Name, Vox ID, Level Badge, Edit Profile
          // =========================================================================
          GestureDetector(
            onTap: () => _openFullProfile(context),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E1742), Color(0xFF140F2D)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  // Server-backed AvatarFrameWidget
                  AvatarFrameWidget(
                    avatarUrl: user.avatar,
                    frameId: user.avatarFrame,
                    size: 58,
                    showBadge: user.isOwner,
                  ),
                  const SizedBox(width: 14),

                  // Name & IDs
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                user.name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            if (user.isOwner)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'OWNER',
                                  style: TextStyle(
                                    color: Colors.black,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 8,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            GestureDetector(
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: user.id));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Account UID copied')),
                                );
                              },
                              child: Tooltip(
                                message: 'Tap to copy your account UID for Family or CP invites',
                                child: Text(
                                  'ID: #${user.numericId}  ⧉',
                                  style: const TextStyle(
                                    color: Color(0xFF94A3B8),
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF8A2BE2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Lv. ${user.level}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CoupleCenterScreen(userId: user.id),
                                ),
                              ),
                              child: CoupleBadgeWidget(
                                userId: user.id,
                                fallbackLevel: user.cpLevel,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 14),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // =========================================================================
          // 2. SOCIAL GRAPH COUNTS: Friends, Followers, Following
          // =========================================================================
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: const Color(0xFF140F2D),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                SocialStatButton(socialService: appState.socialService, userId: user.id, label: 'Friends', type: SocialConnectionType.friends, initialCount: user.friendsCount),
                Container(height: 24, width: 1, color: Colors.white10),
                SocialStatButton(socialService: appState.socialService, userId: user.id, label: 'Followers', type: SocialConnectionType.followers, initialCount: user.followersCount),
                Container(height: 24, width: 1, color: Colors.white10),
                SocialStatButton(socialService: appState.socialService, userId: user.id, label: 'Following', type: SocialConnectionType.following, initialCount: user.followingCount),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // =========================================================================
          // 3. SEPARATE LEVEL CARD: Level, Current XP, Progress Bar, XP to Next Level
          // =========================================================================
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                colors: [Color(0xFF20164A), Color(0xFF140F2D)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: const Color(0xFF8A2BE2).withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.military_tech_rounded, color: Color(0xFFF59E0B), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Level ${user.level} Broadcaster',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '$currentXp / $nextLevelXp XP',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          color: Color(0xFF94A3B8),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // XP Progress Bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progressFraction,
                    minHeight: 8,
                    backgroundColor: Colors.white12,
                    valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF8A2BE2)),
                  ),
                ),
                const SizedBox(height: 8),

                Text(
                  '$xpNeeded XP needed for Level ${user.level + 1}',
                  style: const TextStyle(
                    color: Color(0xFF00E5FF),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // =========================================================================
          // 4. WALLET BALANCES (Coins & Diamonds with Recharge action)
          // =========================================================================
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: const Color(0xFF140F2D),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              children: [
                // Coins
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.monetization_on, color: Color(0xFFF59E0B), size: 22),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Coins', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 10)),
                          Text(
                            '${user.coins}',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Diamonds
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.diamond_rounded, color: Color(0xFF00E5FF), size: 22),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Diamonds', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 10)),
                          Text(
                            '${user.diamonds}',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Recharge Button
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: onOpenRecharge,
                  child: const Text('Recharge'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // =========================================================================
          // 5. VIEWED ME & MY ROOM CAPSULES
          // =========================================================================
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => _showVisitors(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: const Color(0xFF140F2D),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.visibility_rounded, color: Color(0xFF00E5FF), size: 16),
                        SizedBox(width: 6),
                        Text(
                          'Viewed Me',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: onOpenMyRoom,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: const Color(0xFF140F2D),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.meeting_room_rounded, color: Color(0xFFF59E0B), size: 16),
                        SizedBox(width: 6),
                        Text(
                          'My Room',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // =========================================================================
          // 6. MAIN ACTION LIST (Approved Mine Layout)
          // =========================================================================
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: const Color(0xFF140F2D),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              children: [
                // 1. VIP Club (VIP 1–7)
                _buildListTile(
                  icon: Icons.workspace_premium_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  leadingWidget: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFF4C1D95), Color(0xFF23154E)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.85),
                        width: 1.2,
                      ),
                    ),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 16,
                        child: CustomPaint(painter: _MineVipCrownPainter()),
                      ),
                    ),
                  ),
                  title: 'VIP Club',
                  subtitle: 'VIP 1–7 Exclusive Tiers & Privileges',
                  trailingBadge: user.hasActiveVip
                      ? user.vipTier.toUpperCase()
                      : 'VIP 1-7',
                  onTap: () => _showVipClub(context),
                ),
                const Divider(color: Colors.white10, height: 1),

                // 2. My Wallet
                _buildListTile(
                  icon: Icons.account_balance_wallet_rounded,
                  iconColor: const Color(0xFF10B981),
                  title: 'My Wallet',
                  subtitle: '${user.coins} Coins · ${user.diamonds} Diamonds',
                  trailingBadge: 'RECHARGE',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MyWalletScreen(onRecharge: onOpenRecharge),
                    ),
                  ),
                ),
                const Divider(color: Colors.white10, height: 1),

                // 3. My Gifts
                _buildListTile(
                  icon: Icons.card_giftcard_rounded,
                  iconColor: const Color(0xFFFF2E93),
                  title: 'My Gifts',
                  subtitle: 'Gift Backpack & Received Collection',
                  onTap: () => _openMyBag(context),
                ),
                const Divider(color: Colors.white10, height: 1),

                // 4. My Badges (Opens Badge Center with My Badges, Role, Achievement, Gift tabs)
                _buildListTile(
                  icon: Icons.military_tech_rounded,
                  iconColor: const Color(0xFF00E5FF),
                  title: 'My Badges',
                  subtitle: 'Role, Achievement & Gifting Badges',
                  onTap: () => _openBadgeCenter(context),
                ),
                const Divider(color: Colors.white10, height: 1),

                // 5. Family
                _buildListTile(
                  icon: Icons.groups_rounded,
                  iconColor: const Color(0xFF8A2BE2),
                  title: 'Family',
                  subtitle: 'Social Family & Community Club',
                  onTap: () => _showFamily(context),
                ),
                const Divider(color: Colors.white10, height: 1),

                // 6. Agency
                _buildListTile(
                  icon: Icons.business_center_rounded,
                  iconColor: const Color(0xFF38BDF8),
                  title: 'Host Center',
                  subtitle: 'Join or manage a Host Agency',
                  onTap: () => _showHostCenter(context),
                ),
                const Divider(color: Colors.white10, height: 1),

                // 7. Settings (Absolute bottom of Mine menu)
                _buildListTile(
                  icon: Icons.settings_rounded,
                  iconColor: const Color(0xFF94A3B8),
                  title: 'Settings',
                  subtitle: 'Account, Safety Center & Privacy Rights',
                  onTap: () => _showSettings(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildListTile({
    required IconData icon,
    required Color iconColor,
    Widget? leadingWidget,
    required String title,
    required String subtitle,
    String? trailingBadge,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: leadingWidget ??
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
      title: Text(
        title,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingBadge != null)
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFF8A2BE2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                trailingBadge,
                style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
              ),
            ),
          const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 13),
        ],
      ),
    );
  }
}

class _MineVipCrownPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint crownFill = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFFF3C4), Color(0xFFFFD700), Color(0xFFF59E0B)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    final double w = size.width;
    final double h = size.height;
    final Path crown = Path()
      ..moveTo(w * 0.14, h * 0.84)
      ..lineTo(w * 0.06, h * 0.24)
      ..lineTo(w * 0.34, h * 0.56)
      ..lineTo(w * 0.50, h * 0.10)
      ..lineTo(w * 0.66, h * 0.56)
      ..lineTo(w * 0.94, h * 0.24)
      ..lineTo(w * 0.86, h * 0.84)
      ..close();

    canvas.drawPath(crown, crownFill);

    final Paint baseBand = Paint()..color = const Color(0xFFB45309);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.16, h * 0.78, w * 0.68, h * 0.14),
        const Radius.circular(2),
      ),
      baseBand,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

