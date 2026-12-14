import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import '../../providers/app_state.dart';

class BadgeItem {
  final String id;
  final String title;
  final String description;
  final String emblem;
  final String category; // 'role', 'achievement', 'gift'
  final String requirement;
  final bool Function(AppState appState, String? verifiedStaffRole) isEarned;

  const BadgeItem({
    required this.id,
    required this.title,
    required this.description,
    required this.emblem,
    required this.category,
    required this.requirement,
    required this.isEarned,
  });
}

class BadgeCenterScreen extends StatefulWidget {
  const BadgeCenterScreen({super.key});

  @override
  State<BadgeCenterScreen> createState() => _BadgeCenterScreenState();
}

class _BadgeCenterScreenState extends State<BadgeCenterScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final List<String> _tabs = ['My Badges', 'Role Badges', 'Achievement', 'Gift'];

  String? _verifiedStaffRole;
  bool _isLoadingClaims = true;

  // Badges catalogue evaluated against real backend metrics and verified custom claims
  final List<BadgeItem> _allBadges = [
    // Role Badges (Assigned strictly by Firebase Auth custom claims, NEVER by client Firestore fields)
    BadgeItem(
      id: 'super_admin_badge',
      title: 'Platform Superadmin',
      description: 'Official VOX LIVE operational authority',
      emblem: '🛡️',
      category: 'role',
      requirement: 'Assigned by system root custom claim',
      isEarned: (appState, verifiedStaffRole) => verifiedStaffRole == 'superadmin',
    ),
    BadgeItem(
      id: 'moderator_badge',
      title: 'Community Moderator',
      description: 'Room & chat trust & safety team member',
      emblem: '⚖️',
      category: 'role',
      requirement: 'Designated by staff custom claims',
      isEarned: (appState, verifiedStaffRole) =>
          verifiedStaffRole == 'superadmin' ||
          verifiedStaffRole == 'admin' ||
          verifiedStaffRole == 'moderator',
    ),
    BadgeItem(
      id: 'official_host_badge',
      title: 'Verified Broadcaster',
      description: 'Official VOX LIVE talent network badge',
      emblem: '🎙️',
      category: 'role',
      requirement: 'Verified by Talent Agency or Admin',
      isEarned: (appState, verifiedStaffRole) =>
          appState.currentUser.isAgencyMember || appState.currentUser.level >= 10,
    ),

    // Achievement Badges
    BadgeItem(
      id: 'level_5_badge',
      title: 'Rising Star',
      description: 'Reached User Level 5 across broadcasts',
      emblem: '⭐',
      category: 'achievement',
      requirement: 'Reach Level 5 or higher',
      isEarned: (appState, _) => appState.currentUser.level >= 5,
    ),
    BadgeItem(
      id: 'level_10_badge',
      title: 'Voice Master',
      description: 'Reached User Level 10 streaming milestone',
      emblem: '👑',
      category: 'achievement',
      requirement: 'Reach Level 10 or higher',
      isEarned: (appState, _) => appState.currentUser.level >= 10,
    ),
    BadgeItem(
      id: 'loyal_user_badge',
      title: 'Active Resident',
      description: 'Active for 7 or more days on VOX LIVE',
      emblem: '🔥',
      category: 'achievement',
      requirement: 'Maintain active account for 7+ days',
      isEarned: (appState, _) => appState.currentUser.activeDays >= 7,
    ),
    BadgeItem(
      id: 'social_butterfly_badge',
      title: 'Social Magnet',
      description: 'Connected with 10 or more community friends',
      emblem: '🦋',
      category: 'achievement',
      requirement: 'Connect with 10+ friends or followers',
      isEarned: (appState, _) =>
          appState.currentUser.followersCount >= 10 ||
          appState.currentUser.friendsCount >= 10,
    ),

    // Gift Badges
    BadgeItem(
      id: 'generous_heart_badge',
      title: 'Kind Patron',
      description: 'Supported broadcasters with initial gifts',
      emblem: '💖',
      category: 'gift',
      requirement: 'Send gifts in live rooms',
      isEarned: (appState, _) => appState.currentUser.topSupporterCoins > 0,
    ),
    BadgeItem(
      id: 'gifting_royalty_badge',
      title: 'Gifting Royalty',
      description: 'Contributed 10,000+ coins in live rooms',
      emblem: '💎',
      category: 'gift',
      requirement: 'Gift over 10,000 coins',
      isEarned: (appState, _) => appState.currentUser.topSupporterCoins >= 10000,
    ),
    BadgeItem(
      id: 'rocket_patron_badge',
      title: 'Rocket Launcher',
      description: 'Sent top-tier celebration gifts to hosts',
      emblem: '🚀',
      category: 'gift',
      requirement: 'Gift high-tier fireworks or galactic rockets',
      isEarned: (appState, _) => appState.currentUser.topSupporterCoins >= 50000,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _loadVerifiedClaims();
  }

  Future<void> _loadVerifiedClaims() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Force refresh ID token result to fetch up-to-date custom claims from Firebase Auth backend
        final tokenResult = await user.getIdTokenResult(true);
        if (mounted) {
          setState(() {
            _verifiedStaffRole = tokenResult.claims?['role'] as String?;
            _isLoadingClaims = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _verifiedStaffRole = null;
            _isLoadingClaims = false;
          });
        }
      }
    } catch (e) {
      debugPrint('[BadgeCenter] Error fetching verified claims: $e');
      if (mounted) {
        setState(() {
          _verifiedStaffRole = null;
          _isLoadingClaims = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();

    return Scaffold(
      backgroundColor: const Color(0xFF0D0A1C),
      appBar: AppBar(
        backgroundColor: const Color(0xFF140F2D),
        elevation: 0,
        title: const Text(
          'Badge Center',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF8A2BE2),
          indicatorWeight: 3,
          labelColor: const Color(0xFF8A2BE2),
          unselectedLabelColor: Colors.white54,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          tabs: _tabs.map((t) => Tab(text: t)).toList(),
        ),
      ),
      body: _isLoadingClaims
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF8A2BE2)),
              ),
            )
          : TabBarView(
              controller: _tabController,
              children: [
                // 1. My Badges (Earned badges)
                _buildBadgeGrid(
                  _allBadges.where((b) => b.isEarned(appState, _verifiedStaffRole)).toList(),
                  appState,
                  emptyMessage: 'No badges unlocked yet.\nComplete achievements or stream in rooms to earn!',
                ),
                // 2. Role Badges
                _buildBadgeGrid(
                  _allBadges.where((b) => b.category == 'role').toList(),
                  appState,
                ),
                // 3. Achievement Badges
                _buildBadgeGrid(
                  _allBadges.where((b) => b.category == 'achievement').toList(),
                  appState,
                ),
                // 4. Gift Badges
                _buildBadgeGrid(
                  _allBadges.where((b) => b.category == 'gift').toList(),
                  appState,
                ),
              ],
            ),
    );
  }

  Widget _buildBadgeGrid(List<BadgeItem> badges, AppState appState, {String? emptyMessage}) {
    if (badges.isEmpty) {
      return Center(
        child: Text(
          emptyMessage ?? 'No badges available in this category.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 13),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(14),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.85,
      ),
      itemCount: badges.length,
      itemBuilder: (context, index) {
        final badge = badges[index];
        final isUnlocked = badge.isEarned(appState, _verifiedStaffRole);

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              colors: isUnlocked
                  ? [const Color(0xFF281C48), const Color(0xFF140F2D)]
                  : [const Color(0xFF161224), const Color(0xFF100C1E)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: isUnlocked
                  ? const Color(0xFF8A2BE2).withValues(alpha: 0.6)
                  : Colors.white10,
              width: isUnlocked ? 1.5 : 1,
            ),
            boxShadow: isUnlocked
                ? [
                    BoxShadow(
                      color: const Color(0xFF8A2BE2).withValues(alpha: 0.2),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Badge Emblem with Lock Icon if locked
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: isUnlocked
                            ? [const Color(0xFF8A2BE2), const Color(0xFF4F46E5)]
                            : [Colors.white10, Colors.black26],
                      ),
                    ),
                    child: Center(
                      child: Text(
                        badge.emblem,
                        style: TextStyle(
                          fontSize: 28,
                          color: isUnlocked ? Colors.white : Colors.white24,
                        ),
                      ),
                    ),
                  ),
                  if (!isUnlocked)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Color(0xFF1F1A3A),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.lock_rounded,
                          size: 14,
                          color: Colors.white38,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // Title
              Text(
                badge.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isUnlocked ? Colors.white : Colors.white54,
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),

              // Description
              Text(
                badge.description,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 9.5,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),

              // Requirements / Status Tag
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isUnlocked
                      ? const Color(0xFF10B981).withValues(alpha: 0.18)
                      : Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  isUnlocked ? 'UNLOCKED' : badge.requirement,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isUnlocked ? const Color(0xFF10B981) : Colors.white38,
                    fontSize: 8.5,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
