import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/user_model.dart';
import '../../providers/app_state.dart';
import '../../services/vip_service.dart';
import '../modals/wallet_recharge_sheet.dart';

/// Canonical VIP 1–7 visual definitions (strictly preserved tier entitlements).
const List<Map<String, dynamic>> kVipClubTiers = [
  {
    'tierNumber': 1,
    'name': 'Bronze VIP',
    'level': 'VIP 1',
    'color': Color(0xFFCD7F32),
    'secondaryColor': Color(0xFF5C2D0C),
    'icon': '🥉',
    'emblemIcon': Icons.shield_rounded,
    'perks': [
      'Bronze name glow in room chat',
      'Special bronze chat badge',
    ],
  },
  {
    'tierNumber': 2,
    'name': 'Silver VIP',
    'level': 'VIP 2',
    'color': Color(0xFFC0C0C0),
    'secondaryColor': Color(0xFF334155),
    'icon': '🥈',
    'emblemIcon': Icons.verified_rounded,
    'perks': [
      'Silver wings entrance banner',
      'Priority armchair seat queue',
    ],
  },
  {
    'tierNumber': 3,
    'name': 'Gold VIP',
    'level': 'VIP 3',
    'color': Color(0xFFF59E0B),
    'secondaryColor': Color(0xFF693105),
    'icon': '🥇',
    'emblemIcon': Icons.workspace_premium_rounded,
    'perks': [
      'Golden dragon avatar ring',
      'Private lounge hosting privileges',
    ],
  },
  {
    'tierNumber': 4,
    'name': 'Platinum VIP',
    'level': 'VIP 4',
    'color': Color(0xFF00E5FF),
    'secondaryColor': Color(0xFF0C4A6E),
    'icon': '💎',
    'emblemIcon': Icons.diamond_rounded,
    'perks': [
      'Cyber neon entrance wave',
      'Anti-kick protection in public rooms',
    ],
  },
  {
    'tierNumber': 5,
    'name': 'Diamond VIP',
    'level': 'VIP 5',
    'color': Color(0xFF3B82F6),
    'secondaryColor': Color(0xFF1E3A8A),
    'icon': '💠',
    'emblemIcon': Icons.auto_awesome_rounded,
    'perks': [
      'Diamond avatar crown',
      'Custom room background wallpaper',
    ],
  },
  {
    'tierNumber': 6,
    'name': 'Crown VIP',
    'level': 'VIP 6',
    'color': Color(0xFFA855F7),
    'secondaryColor': Color(0xFF4C1D95),
    'icon': '⚜️',
    'emblemIcon': Icons.military_tech_rounded,
    'perks': [
      'Imperial crown chat bubble',
      'Global gift send announcement banner',
    ],
  },
  {
    'tierNumber': 7,
    'name': 'Sovereign VIP',
    'level': 'VIP 7',
    'color': Color(0xFFFFD700),
    'secondaryColor': Color(0xFF581C87),
    'icon': '👑',
    'emblemIcon': Icons.emoji_events_rounded,
    'perks': [
      'Sovereign platform crown & golden aura',
      'White Tiger & Cyber Hypercar entrance',
      'Top priority broadcaster card glow',
      'Full immutable anti-kick protection across all stages',
    ],
  },
];

/// Dedicated Full-Screen VOX LIVE VIP Club (Tiers 1–7).
class VipClubScreen extends StatefulWidget {
  static const String routeName = '/vip-club';

  const VipClubScreen({super.key});

  @override
  State<VipClubScreen> createState() => _VipClubScreenState();
}

class _VipClubScreenState extends State<VipClubScreen> {
  int _selectedTierIndex = 2; // Gold VIP preview when user has no active tier
  bool _initializedSelection = false;
  final ScrollController _tierScrollController = ScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initializedSelection) return;
    _initializedSelection = true;
    final appState = context.read<AppState>();
    final int currentLevel = _resolveCurrentVipLevel(
      appState.currentUser,
      appState.vipClubStatus?.membership,
    );
    if (currentLevel >= 1 && currentLevel <= kVipClubTiers.length) {
      _selectedTierIndex = currentLevel - 1;
    }
    unawaited(appState.loadVipStatus());
  }

  @override
  void dispose() {
    _tierScrollController.dispose();
    super.dispose();
  }

  int _resolveCurrentVipLevel(
    UserModel user,
    VipMembershipStatus? serverMembership,
  ) {
    if (serverMembership != null) {
      if (!serverMembership.active || serverMembership.isExpired) return 0;
      if (serverMembership.tierLevel >= 1 &&
          serverMembership.tierLevel <= kVipClubTiers.length) {
        return serverMembership.tierLevel;
      }
    }
    return user.activeVipTierLevel;
  }

  String _formatExpiryDate(DateTime dt) {
    final local = dt.toLocal();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final m = months[local.month - 1];
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$m ${local.day}, ${local.year} · $hh:$mm';
  }

  String _formatVipSource(String? source) {
    switch (source) {
      case 'coin_purchase':
        return 'Coin Purchase';
      case 'verified_recharge':
        return 'Verified Coin Recharge';
      case 'owner_grant':
        return 'Owner Grant';
      case 'owner_revoked':
        return 'Revoked';
      default:
        return 'Server Verified';
    }
  }

  String _buildMembershipStatusText({
    required UserModel user,
    required VipMembershipStatus? serverMembership,
    required int currentVipLevel,
  }) {
    final bool isExpired = serverMembership?.isExpired ??
        (user.isVip &&
            user.vipExpiresAt != null &&
            !user.vipExpiresAt!.isAfter(DateTime.now()));
    if (isExpired) {
      return 'Current Status: Expired';
    }
    if (currentVipLevel >= 1 && currentVipLevel <= kVipClubTiers.length) {
      final activeAccountTier = kVipClubTiers[currentVipLevel - 1];
      return 'Current Status: Active (${activeAccountTier['level']} · ${activeAccountTier['name']})';
    }
    return 'Current Status: Locked (Standard Member)';
  }

  IconData _resolvePerkIcon(String perk) {
    final lower = perk.toLowerCase();
    if (lower.contains('anti-kick') || lower.contains('protection')) {
      return Icons.shield_rounded;
    }
    if (lower.contains('tiger') ||
        lower.contains('hypercar') ||
        lower.contains('entrance') ||
        lower.contains('wings')) {
      return Icons.flight_takeoff_rounded;
    }
    if (lower.contains('seat') || lower.contains('queue')) {
      return Icons.event_seat_rounded;
    }
    if (lower.contains('lounge') ||
        lower.contains('wallpaper') ||
        lower.contains('background')) {
      return Icons.meeting_room_rounded;
    }
    if (lower.contains('announcement') || lower.contains('banner')) {
      return Icons.campaign_rounded;
    }
    if (lower.contains('chat') ||
        lower.contains('bubble') ||
        lower.contains('glow')) {
      return Icons.auto_awesome_rounded;
    }
    if (lower.contains('crown') ||
        lower.contains('ring') ||
        lower.contains('badge')) {
      return Icons.workspace_premium_rounded;
    }
    return Icons.stars_rounded;
  }

  void _openCoinRecharge() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const WalletRechargeSheet(),
    );
  }

  Future<void> _handleCoinPurchase(
    BuildContext context,
    Map<String, dynamic> activeTier,
    VipTierEconomyInfo? tierEconomy,
  ) async {
    final appState = context.read<AppState>();
    final int selectedLevel = activeTier['tierNumber'] as int;
    final String tierName = activeTier['name'] as String;

    final receipt = await appState.purchaseVipWithCoins(selectedLevel);
    if (!mounted) return;

    if (receipt != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1F1635),
          content: Text(
            receipt.replayed
                ? '${receipt.tierName} (VIP ${receipt.tierLevel}) confirmed active.'
                : 'Activated $tierName (VIP $selectedLevel)! -${receipt.coinsPaid} Coins.',
            style: const TextStyle(
              color: Color(0xFFF59E0B),
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
    } else if (appState.vipErrorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade900,
          content: Text(
            appState.vipErrorMessage!,
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final user = appState.currentUser;
    final VipClubStatePayload? clubStatus = appState.vipClubStatus;
    final VipMembershipStatus? serverMembership = clubStatus?.membership;

    final activeTier = kVipClubTiers[_selectedTierIndex];
    final Color tierColor = activeTier['color'] as Color;
    final Color tierSecondary = activeTier['secondaryColor'] as Color;
    final int selectedLevel = activeTier['tierNumber'] as int;
    final int currentVipLevel = _resolveCurrentVipLevel(user, serverMembership);
    final VipTierEconomyInfo? tierEconomy = clubStatus?.tierForLevel(selectedLevel);
    final List<String> perks =
        (tierEconomy != null && tierEconomy.perks.isNotEmpty)
            ? tierEconomy.perks
            : (activeTier['perks'] as List<String>);

    final bool hasActiveMembership = currentVipLevel >= 1;
    final bool isSelectedTierUnlocked =
        hasActiveMembership && currentVipLevel >= selectedLevel;
    final bool isSelectedTierExactActive =
        hasActiveMembership && currentVipLevel == selectedLevel;
    final bool isHigherTierActive =
        hasActiveMembership && currentVipLevel > selectedLevel;
    final bool isAvailableUpgrade =
        hasActiveMembership && selectedLevel > currentVipLevel;

    final DateTime? effectiveExpiry =
        serverMembership?.vipExpiresAt ?? user.vipExpiresAt;
    final String? effectiveSource =
        serverMembership?.vipSource ?? user.vipSource;
    final int qualifyingRechargeCoins =
        serverMembership?.qualifyingRechargeCoins ??
            user.vipQualifyingRechargeCoins;

    final String statusText = _buildMembershipStatusText(
      user: user,
      serverMembership: serverMembership,
      currentVipLevel: currentVipLevel,
    );

    final String cardStatusBadge = isSelectedTierExactActive
        ? 'ACTIVE VIP'
        : isSelectedTierUnlocked
            ? 'UNLOCKED'
            : isAvailableUpgrade
                ? 'AVAILABLE UPGRADE'
                : 'LOCKED VIP';

    final bool canPurchaseCoins = tierEconomy?.pricingConfigured == true &&
        !isSelectedTierExactActive &&
        !isHigherTierActive &&
        !appState.isPurchasingVip;

    final Color buttonTextColor =
        ThemeData.estimateBrightnessForColor(tierColor) == Brightness.dark
            ? Colors.white
            : Colors.black;

    return Scaffold(
      backgroundColor: const Color(0xFF0C071E),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF22114D),
              Color(0xFF140F2D),
              Color(0xFF0C071E),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Top Full-Screen Navigation & Ornate Royal Crown Header
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 12, 10),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      tooltip: 'Back to Mine',
                      onPressed: () => Navigator.maybePop(context),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 34,
                            width: 196,
                            child: CustomPaint(
                              painter: OrnateRoyalCrownWingsPainter(),
                            ),
                          ),
                          const SizedBox(height: 2),
                          ShaderMask(
                            shaderCallback: (bounds) => const LinearGradient(
                              colors: [
                                Color(0xFFFFF3C4),
                                Color(0xFFF59E0B),
                                Color(0xFFFFD700),
                              ],
                            ).createShader(bounds),
                            child: const Text(
                              'VOX LIVE VIP CLUB',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'VIP Club (Tiers 1–7)',
                            style: TextStyle(
                              color: Color(0xFFC4B5FD),
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: appState.isLoadingVipStatus
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFFF59E0B),
                              ),
                            )
                          : const Icon(
                              Icons.refresh_rounded,
                              color: Color(0xFFC4B5FD),
                              size: 21,
                            ),
                      tooltip: 'Refresh VIP Status',
                      onPressed: appState.isLoadingVipStatus
                          ? null
                          : () => appState.loadVipStatus(),
                    ),
                  ],
                ),
              ),

              Divider(color: Colors.white.withValues(alpha: 0.10), height: 1),

              // Seven Distinct VIP Tier Badges (Horizontal Selector)
              Container(
                height: 68,
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: ListView.separated(
                  controller: _tierScrollController,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: kVipClubTiers.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (ctx, index) {
                    final tier = kVipClubTiers[index];
                    final Color chipColor = tier['color'] as Color;
                    final Color chipSecondary = tier['secondaryColor'] as Color;
                    final bool isSel = _selectedTierIndex == index;
                    final int chipLevel = tier['tierNumber'] as int;
                    final bool chipOwned =
                        hasActiveMembership && currentVipLevel >= chipLevel;

                    return GestureDetector(
                      onTap: () => setState(() => _selectedTierIndex = index),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          gradient: isSel
                              ? LinearGradient(
                                  colors: [
                                    chipColor.withValues(alpha: 0.32),
                                    chipSecondary.withValues(alpha: 0.65),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                )
                              : null,
                          color: isSel ? null : const Color(0xFF1E1742),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isSel ? chipColor : Colors.white12,
                            width: isSel ? 1.6 : 1.0,
                          ),
                          boxShadow: isSel
                              ? [
                                  BoxShadow(
                                    color: chipColor.withValues(alpha: 0.30),
                                    blurRadius: 12,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: chipColor.withValues(alpha: isSel ? 0.28 : 0.14),
                                border: Border.all(
                                  color: chipColor.withValues(alpha: isSel ? 0.9 : 0.45),
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  tier['icon'] as String,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      tier['level'] as String,
                                      style: TextStyle(
                                        color: isSel
                                            ? chipColor
                                            : const Color(0xFF94A3B8),
                                        fontWeight: FontWeight.w800,
                                        fontSize: 9.5,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                    if (chipOwned) ...[
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.verified_rounded,
                                        size: 11,
                                        color: chipColor,
                                      ),
                                    ],
                                  ],
                                ),
                                Text(
                                  tier['name'] as String,
                                  style: TextStyle(
                                    color: isSel
                                        ? Colors.white
                                        : const Color(0xFFCBD5E1),
                                    fontWeight: isSel
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Main Responsive Scrollable Content
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    // Selected VIP Membership Card + Real Server Status & Expiry
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: LinearGradient(
                          colors: [
                            tierColor.withValues(alpha: 0.42),
                            const Color(0xFF23154E),
                            tierSecondary.withValues(alpha: 0.85),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                          color: tierColor.withValues(alpha: 0.75),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: tierColor.withValues(alpha: 0.24),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            right: -14,
                            top: -12,
                            child: Icon(
                              activeTier['emblemIcon'] as IconData,
                              size: 118,
                              color: tierColor.withValues(alpha: 0.10),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.30),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                            color: tierColor.withValues(alpha: 0.65)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            activeTier['emblemIcon'] as IconData,
                                            size: 13,
                                            color: tierColor,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            activeTier['level'] as String,
                                            style: TextStyle(
                                              color: tierColor,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: isSelectedTierUnlocked
                                            ? tierColor.withValues(alpha: 0.22)
                                            : isAvailableUpgrade
                                                ? const Color(0xFF00E5FF)
                                                    .withValues(alpha: 0.16)
                                                : Colors.white.withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: isSelectedTierUnlocked
                                              ? tierColor.withValues(alpha: 0.8)
                                              : isAvailableUpgrade
                                                  ? const Color(0xFF00E5FF)
                                                      .withValues(alpha: 0.6)
                                                  : Colors.white24,
                                        ),
                                      ),
                                      child: Text(
                                        cardStatusBadge,
                                        style: TextStyle(
                                          color: isSelectedTierUnlocked
                                              ? tierColor
                                              : isAvailableUpgrade
                                                  ? const Color(0xFF00E5FF)
                                                  : Colors.white70,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 9.5,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  width: 82,
                                  height: 82,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [
                                        tierColor.withValues(alpha: 0.36),
                                        const Color(0xFF140F2D)
                                            .withValues(alpha: 0.85),
                                      ],
                                    ),
                                    border:
                                        Border.all(color: tierColor, width: 2),
                                    boxShadow: [
                                      BoxShadow(
                                        color: tierColor.withValues(alpha: 0.38),
                                        blurRadius: 18,
                                      ),
                                    ],
                                  ),
                                  child: Center(
                                    child: Text(
                                      activeTier['icon'] as String,
                                      style: const TextStyle(fontSize: 42),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  '${activeTier['level']} — ${activeTier['name']}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 19,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF140F2D)
                                        .withValues(alpha: 0.68),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                        color: tierColor.withValues(alpha: 0.35)),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        statusText,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: tierColor,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                      if (effectiveExpiry != null) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          hasActiveMembership
                                              ? 'Expires: ${_formatExpiryDate(effectiveExpiry)}'
                                              : 'Expired on: ${_formatExpiryDate(effectiveExpiry)}',
                                          style: const TextStyle(
                                            color: Color(0xFFCBD5E1),
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ] else if (hasActiveMembership &&
                                          effectiveSource != null) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          'Source: ${_formatVipSource(effectiveSource)} · No Expiry',
                                          style: const TextStyle(
                                            color: Color(0xFFCBD5E1),
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // VIP Tier Progression (1–7)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1742),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.trending_up_rounded,
                                color: tierColor,
                                size: 17,
                              ),
                              const SizedBox(width: 6),
                              const Expanded(
                                child: Text(
                                  'VIP Tier Progression',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  currentVipLevel > 0
                                      ? 'Your Tier: VIP $currentVipLevel / 7'
                                      : 'Viewing: ${activeTier['level']} / VIP 7',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: TextStyle(
                                    color: tierColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: (currentVipLevel > 0
                                      ? currentVipLevel
                                      : selectedLevel) /
                                  kVipClubTiers.length,
                              minHeight: 7,
                              backgroundColor: Colors.white12,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(tierColor),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children:
                                List.generate(kVipClubTiers.length, (i) {
                              final t = kVipClubTiers[i];
                              final Color nodeColor = t['color'] as Color;
                              final int nodeLevel = t['tierNumber'] as int;
                              final bool isCurrent =
                                  currentVipLevel >= nodeLevel;
                              final bool isSelected =
                                  _selectedTierIndex == i;
                              return GestureDetector(
                                onTap: () =>
                                    setState(() => _selectedTierIndex = i),
                                child: Column(
                                  children: [
                                    Container(
                                      width: 26,
                                      height: 26,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isSelected
                                            ? nodeColor
                                            : (isCurrent
                                                ? nodeColor.withValues(alpha: 0.28)
                                                : const Color(0xFF140F2D)),
                                        border: Border.all(
                                          color: isSelected || isCurrent
                                              ? nodeColor
                                              : Colors.white24,
                                          width: isSelected ? 1.8 : 1,
                                        ),
                                      ),
                                      child: Center(
                                        child: Text(
                                          '$nodeLevel',
                                          style: TextStyle(
                                            color: isSelected
                                                ? (ThemeData.estimateBrightnessForColor(
                                                            nodeColor) ==
                                                        Brightness.dark
                                                    ? Colors.white
                                                    : Colors.black)
                                                : Colors.white70,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'V$nodeLevel',
                                      style: TextStyle(
                                        color: isSelected
                                            ? nodeColor
                                            : Colors.white54,
                                        fontSize: 9,
                                        fontWeight: isSelected
                                            ? FontWeight.bold
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Box-Style Entitlements Grid Header
                    Row(
                      children: [
                        Icon(Icons.workspace_premium_rounded,
                            color: tierColor, size: 18),
                        const SizedBox(width: 6),
                        const Text(
                          'Unlocked VIP Entitlements:',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: tierColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                            border:
                                Border.all(color: tierColor.withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            '${perks.length} Privileges',
                            style: TextStyle(
                              color: tierColor,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Box-Style Responsive Entitlement Cards Grid
                    LayoutBuilder(
                      builder: (ctx, constraints) {
                        final int columns =
                            constraints.maxWidth < 340 ? 1 : 2;
                        final double aspectRatio =
                            columns == 1 ? 3.2 : 1.38;

                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: columns,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            childAspectRatio: aspectRatio,
                          ),
                          itemCount: perks.length,
                          itemBuilder: (ctx, i) {
                            final String perk = perks[i];
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    const Color(0xFF23194F),
                                    const Color(0xFF140F2D),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: isSelectedTierUnlocked
                                      ? tierColor.withValues(alpha: 0.55)
                                      : tierColor.withValues(alpha: 0.24),
                                  width: isSelectedTierUnlocked ? 1.3 : 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: tierColor.withValues(alpha: 0.08),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: tierColor.withValues(alpha: 0.18),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                              color:
                                                  tierColor.withValues(alpha: 0.45)),
                                        ),
                                        child: Icon(
                                          _resolvePerkIcon(perk),
                                          color: tierColor,
                                          size: 20,
                                        ),
                                      ),
                                      Icon(
                                        isSelectedTierUnlocked
                                            ? Icons.check_circle_rounded
                                            : Icons.lock_outline_rounded,
                                        color: isSelectedTierUnlocked
                                            ? tierColor
                                            : Colors.white38,
                                        size: 16,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    perk,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      height: 1.25,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),

                    const SizedBox(height: 16),

                    // Error Banner if Backend Reported Issue
                    if (appState.vipErrorMessage != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.redAccent),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline_rounded,
                                color: Colors.redAccent, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                appState.vipErrorMessage!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close_rounded,
                                  color: Colors.white60, size: 16),
                              onPressed: appState.clearVipError,
                            ),
                          ],
                        ),
                      ),

                    // Real Coin Purchase Section (Server-Configured Pricing Only)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A133B),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: tierColor.withValues(alpha: 0.32)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.monetization_on_rounded,
                                  color: tierColor, size: 18),
                              const SizedBox(width: 6),
                              const Text(
                                'VIP Membership Activation',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'Wallet: ${user.coins} Coins',
                                style: const TextStyle(
                                  color: Color(0xFFF59E0B),
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (tierEconomy != null &&
                              tierEconomy.pricingConfigured &&
                              tierEconomy.coinPrice != null &&
                              tierEconomy.durationDays != null) ...[
                            Text(
                              'Server Price: ${tierEconomy.coinPrice} Coins · ${tierEconomy.durationDays} Days',
                              style: const TextStyle(
                                color: Color(0xFFE2E8F0),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ] else ...[
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF140F2D),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white12),
                              ),
                              child: const Text(
                                'Owner VIP coin pricing is not configured yet for this tier (system_metadata/vip_config). Direct coin unlock is unavailable until configured by the platform owner.',
                                style: TextStyle(
                                  color: Color(0xFFCBD5E1),
                                  fontSize: 11,
                                  height: 1.35,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: canPurchaseCoins
                                    ? tierColor
                                    : const Color(0xFF281F4D),
                                foregroundColor: canPurchaseCoins
                                    ? buttonTextColor
                                    : Colors.white60,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: canPurchaseCoins
                                  ? () => _handleCoinPurchase(
                                      context, activeTier, tierEconomy)
                                  : null,
                              child: appState.isPurchasingVip
                                  ? SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: buttonTextColor,
                                      ),
                                    )
                                  : Text(
                                      isSelectedTierExactActive
                                          ? '${activeTier['name']} Active'
                                          : isHigherTierActive
                                              ? 'VIP $currentVipLevel Already Active'
                                              : tierEconomy?.pricingConfigured ==
                                                      true
                                                  ? '${isAvailableUpgrade ? 'Upgrade to' : 'Unlock'} ${activeTier['name']} (${tierEconomy!.coinPrice} Coins)'
                                                  : 'Owner Pricing Configuration Required',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 12.5,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Verified Coin Recharge Qualification Progress
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A133B),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.verified_user_rounded,
                                  color: Color(0xFF10B981), size: 17),
                              const SizedBox(width: 6),
                              const Text(
                                'Verified Coin Recharge Qualification',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Verified Qualifying Recharges: $qualifyingRechargeCoins Coins',
                            style: const TextStyle(
                              color: Color(0xFF10B981),
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          if (tierEconomy != null &&
                              tierEconomy.rechargeThresholdConfigured &&
                              tierEconomy.qualifyingRechargeCoins != null) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: (qualifyingRechargeCoins /
                                        tierEconomy.qualifyingRechargeCoins!)
                                    .clamp(0.0, 1.0),
                                minHeight: 7,
                                backgroundColor: Colors.white12,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                    Color(0xFF10B981)),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Target for ${activeTier['name']}: ${tierEconomy.qualifyingRechargeCoins} verified Coins (${tierEconomy.rechargeDurationDays} Days)',
                              style: const TextStyle(
                                color: Color(0xFFCBD5E1),
                                fontSize: 11,
                              ),
                            ),
                          ] else ...[
                            const Text(
                              'Automatic VIP qualification triggers on completed Google Play purchases once owner thresholds are set in system_metadata/vip_config.',
                              style: TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 11,
                                height: 1.35,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFF59E0B),
                              side: const BorderSide(color: Color(0xFFF59E0B)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _openCoinRecharge,
                            icon: const Icon(
                                Icons.account_balance_wallet_rounded,
                                size: 16),
                            label: const Text(
                              'Open Coin Recharge',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          ),
                        ],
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
}

class OrnateRoyalCrownWingsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width / 2;
    final double cy = size.height / 2 + 2;

    final Paint wingPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFDE68A), Color(0xFFF59E0B), Color(0xFFB45309)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round;

    for (final double dir in [-1.0, 1.0]) {
      final Path outerWing = Path()
        ..moveTo(cx + dir * 20, cy + 4)
        ..quadraticBezierTo(cx + dir * 48, cy - 14, cx + dir * 82, cy - 8)
        ..quadraticBezierTo(cx + dir * 64, cy + 2, cx + dir * 26, cy + 7);
      canvas.drawPath(outerWing, wingPaint);

      final Path midWing = Path()
        ..moveTo(cx + dir * 22, cy + 6)
        ..quadraticBezierTo(cx + dir * 46, cy - 4, cx + dir * 68, cy + 1)
        ..quadraticBezierTo(cx + dir * 50, cy + 9, cx + dir * 24, cy + 9);
      canvas.drawPath(midWing, wingPaint);

      final Path innerWing = Path()
        ..moveTo(cx + dir * 20, cy + 9)
        ..quadraticBezierTo(cx + dir * 38, cy + 5, cx + dir * 52, cy + 9);
      canvas.drawPath(innerWing, wingPaint);
    }

    final Paint crownFill = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFFF7D6), Color(0xFFFFD700), Color(0xFFD97706)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(
          Rect.fromCenter(center: Offset(cx, cy), width: 34, height: 24))
      ..style = PaintingStyle.fill;

    final Path crown = Path()
      ..moveTo(cx - 14, cy + 9)
      ..lineTo(cx - 17, cy - 6)
      ..lineTo(cx - 7, cy + 1)
      ..lineTo(cx, cy - 12)
      ..lineTo(cx + 7, cy + 1)
      ..lineTo(cx + 17, cy - 6)
      ..lineTo(cx + 14, cy + 9)
      ..close();

    canvas.drawPath(crown, crownFill);

    final Paint jewelPaint = Paint()..color = const Color(0xFFA855F7);
    canvas.drawCircle(Offset(cx, cy + 2), 2.3, jewelPaint);
    canvas.drawCircle(Offset(cx - 9, cy + 3), 1.6, jewelPaint);
    canvas.drawCircle(Offset(cx + 9, cy + 3), 1.6, jewelPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
