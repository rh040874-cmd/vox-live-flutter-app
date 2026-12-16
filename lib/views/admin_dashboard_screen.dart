import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/admin_model.dart';
import '../models/agency_model.dart';
import '../models/banner_model.dart';
import '../models/gift_model.dart';
import '../models/room_model.dart';
import '../models/safety_report_model.dart';
import '../providers/app_state.dart';
import '../theme/vox_theme.dart';

/// Phase 5 Module 2: Web & Mobile Admin Dashboard Module
/// Role-guarded administrative console providing real-time economy circulation metrics,
/// live room priority overrides, flagged report moderation/bans, gift & banner management,
/// audit log inspection, and global feature toggles.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String? _verifiedTokenRole;
  bool _isActionLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _resolveTokenRole();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _resolveTokenRole() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final tokenResult = await user.getIdTokenResult();
      final role = (tokenResult.claims?['role'] as String?)?.trim().toLowerCase();
      if (mounted && role != null && role.isNotEmpty) {
        setState(() => _verifiedTokenRole = role);
      }
    } catch (_) {
      // Fall back cleanly to profile role/isOwner checks
    }
  }

  bool _isAuthorizedAdmin(AppState appState) {
    final profileRole = appState.currentUser.role.trim().toLowerCase();
    final claimRole = (_verifiedTokenRole ?? '').trim().toLowerCase();
    const allowed = <String>{'admin', 'superadmin', 'super_admin'};
    return appState.currentUser.isOwner ||
        allowed.contains(profileRole) ||
        allowed.contains(claimRole);
  }

  String _formatNumber(int value) {
    final str = value.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      final reverseIndex = str.length - 1 - i;
      buffer.write(str[i]);
      if (reverseIndex > 0 && reverseIndex % 3 == 0) {
        buffer.write(',');
      }
    }
    return buffer.toString();
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '${local.year}-$m-$d $h:$min';
  }

  Future<void> _showRoomPriorityDialog(AppState appState, RoomModel room) async {
    bool isPinned = room.isPinned;
    final scoreController = TextEditingController(text: '${room.priorityScore}');
    final tagController = TextEditingController(text: room.tag);

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: VoxTheme.surface,
          title: Text('Room Priority: ${room.title}', style: const TextStyle(color: Colors.white, fontSize: 15)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Pin Room to Discovery Top', style: TextStyle(color: Colors.white, fontSize: 13)),
                value: isPinned,
                activeThumbColor: VoxTheme.goldAccent,
                onChanged: (val) => setDialogState(() => isPinned = val),
              ),
              TextField(
                controller: scoreController,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Priority Boost Score (0 - 100000)',
                  labelStyle: TextStyle(color: Colors.white70),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: tagController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Discovery Tag (e.g. PINNED, HOT, VIP)',
                  labelStyle: TextStyle(color: Colors.white70),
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
              style: ElevatedButton.styleFrom(backgroundColor: VoxTheme.primaryPurple),
              onPressed: () async {
                final score = int.tryParse(scoreController.text.trim()) ?? 0;
                final tag = tagController.text.trim();
                Navigator.pop(ctx);
                setState(() => _isActionLoading = true);
                try {
                  await appState.adminService.overrideRoomPriority(
                    roomId: room.id,
                    isPinned: isPinned,
                    priorityScore: score,
                    tag: tag,
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Updated priority for "${room.title}"')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Room priority override failed: $e')),
                    );
                  }
                } finally {
                  if (mounted) setState(() => _isActionLoading = false);
                }
              },
              child: const Text('Apply Override', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showGiftEditorDialog(AppState appState, {GiftModel? existing}) async {
    final idController = TextEditingController(text: existing?.giftId ?? '');
    final nameController = TextEditingController(text: existing?.giftName ?? '');
    final priceController = TextEditingController(text: '${existing?.coinPrice ?? 100}');
    final iconController = TextEditingController(text: existing?.icon ?? '🎁');
    final iconUrlController = TextEditingController(text: existing?.iconUrl ?? '');
    final animationUrlController = TextEditingController(text: existing?.animationUrl ?? '');
    final orderController = TextEditingController(text: '${existing?.orderIndex ?? 1}');
    final descriptionController = TextEditingController(text: existing?.description ?? '');
    String category = existing?.category ?? 'popular';
    bool isLucky = existing?.isLucky ?? false;
    bool premiumComboEffect = existing?.premiumComboEffect ?? false;
    bool isActive = existing?.isActive ?? true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: VoxTheme.surface,
          title: Text(
            existing == null ? 'Add Catalog Gift' : 'Edit ${existing.giftName}',
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: idController,
                  enabled: existing == null,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Gift ID (slug)',
                    labelStyle: TextStyle(color: Colors.white70),
                  ),
                ),
                TextField(
                  controller: nameController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Gift Display Name',
                    labelStyle: TextStyle(color: Colors.white70),
                  ),
                ),
                TextField(
                  controller: priceController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Coin Price',
                    labelStyle: TextStyle(color: Colors.white70),
                  ),
                ),
                TextField(
                  controller: orderController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Display Order',
                    labelStyle: TextStyle(color: Colors.white70),
                  ),
                ),
                TextField(
                  controller: iconController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Icon Emoji',
                    labelStyle: TextStyle(color: Colors.white70),
                  ),
                ),
                TextField(
                  controller: iconUrlController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Icon Image URL (Optional https://...)',
                    labelStyle: TextStyle(color: Colors.white70),
                  ),
                ),
                TextField(
                  controller: animationUrlController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Animation URL (Optional https://...)',
                    labelStyle: TextStyle(color: Colors.white70),
                  ),
                ),
                TextField(
                  controller: descriptionController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    labelStyle: TextStyle(color: Colors.white70),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  dropdownColor: VoxTheme.surfaceLight,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    labelStyle: TextStyle(color: Colors.white70),
                  ),
                  items: const ['popular', 'luxury', 'lucky', 'country', 'cp', 'customize']
                      .map((c) => DropdownMenuItem(value: c, child: Text(c.toUpperCase())))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => category = val);
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active in Catalog', style: TextStyle(color: Colors.white, fontSize: 13)),
                  value: isActive,
                  onChanged: (v) => setDialogState(() => isActive = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Premium Combo Effect (Flame Aura >= 10)', style: TextStyle(color: Colors.white, fontSize: 13)),
                  value: premiumComboEffect,
                  onChanged: (v) => setDialogState(() => premiumComboEffect = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Lucky Multiplier Gift', style: TextStyle(color: Colors.white, fontSize: 13)),
                  value: isLucky,
                  onChanged: (v) => setDialogState(() => isLucky = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: VoxTheme.primaryPurple),
              onPressed: () async {
                final giftId = idController.text.trim().toLowerCase();
                final giftName = nameController.text.trim();
                final price = int.tryParse(priceController.text.trim()) ?? 0;
                final order = int.tryParse(orderController.text.trim()) ?? 1;
                final icon = iconController.text.trim();
                if (giftId.isEmpty || giftName.isEmpty || price <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Valid Gift ID, name, and positive price are required.')),
                  );
                  return;
                }

                Navigator.pop(ctx);
                setState(() => _isActionLoading = true);
                try {
                  final gift = GiftModel(
                    id: giftId,
                    name: giftName,
                    icon: icon.isEmpty ? '🎁' : icon,
                    iconUrl: iconUrlController.text.trim(),
                    animationUrl: animationUrlController.text.trim(),
                    coinCost: price,
                    diamondValue: price,
                    category: category,
                    isLucky: isLucky,
                    premiumComboEffect: premiumComboEffect,
                    isActive: isActive,
                    isArchived: existing?.isArchived ?? false,
                    orderIndex: order < 0 ? 0 : order,
                    description: descriptionController.text.trim(),
                  );
                  await appState.adminService.upsertDefaultGift(gift);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Saved gift "$giftName" to catalog')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Gift update failed: $e')),
                    );
                  }
                } finally {
                  if (mounted) setState(() => _isActionLoading = false);
                }
              },
              child: const Text('Save Gift', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmSoftArchiveGift(AppState appState, GiftModel gift) async {
    final isArchived = gift.isArchived;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: VoxTheme.surface,
        title: Text(
          isArchived ? 'Restore "${gift.giftName}"?' : 'Soft-Archive "${gift.giftName}"?',
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: Text(
          isArchived
              ? 'Restoring makes this gift active again inside the Gift Studio and Room Gift Sheet.'
              : 'Soft-archiving hides this gift from live room pickers and rejects new sends while preserving all historical receipts and transactions.',
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isArchived ? VoxTheme.emeraldGreen : VoxTheme.roseBadge,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              isArchived ? 'Restore' : 'Soft-Archive',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isActionLoading = true);
    try {
      if (isArchived) {
        await appState.adminService.restoreCatalogGift(gift.giftId);
      } else {
        await appState.adminService.archiveCatalogGift(gift.giftId);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isArchived
                  ? 'Restored "${gift.giftName}" to catalog.'
                  : 'Soft-archived "${gift.giftName}". Historical transactions preserved.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Catalog archive update failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _showDirectModerationDialog(AppState appState) async {
    final uidController = TextEditingController();
    final reasonController = TextEditingController(text: 'Violation of VOX LIVE community guidelines');
    bool banAccount = true;
    String duration = 'permanent';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: VoxTheme.surface,
          title: const Text('Direct User Account Moderation', style: TextStyle(color: Colors.white, fontSize: 16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: uidController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Target User UID',
                  labelStyle: TextStyle(color: Colors.white70),
                ),
              ),
              TextField(
                controller: reasonController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Enforcement Reason',
                  labelStyle: TextStyle(color: Colors.white70),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  banAccount ? 'Action: Ban / Suspend Account' : 'Action: Reinstate Account',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
                value: banAccount,
                activeThumbColor: VoxTheme.roseBadge,
                onChanged: (v) => setDialogState(() => banAccount = v),
              ),
              if (banAccount)
                DropdownButtonFormField<String>(
                  initialValue: duration,
                  dropdownColor: VoxTheme.surfaceLight,
                  style: const TextStyle(color: Colors.white),
                  items: const [
                    DropdownMenuItem(value: '1h', child: Text('1 Hour')),
                    DropdownMenuItem(value: '24h', child: Text('24 Hours')),
                    DropdownMenuItem(value: '7d', child: Text('7 Days')),
                    DropdownMenuItem(value: 'permanent', child: Text('Permanent Ban')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => duration = v);
                  },
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: banAccount ? VoxTheme.roseBadge : VoxTheme.emeraldGreen,
              ),
              onPressed: () async {
                final uid = uidController.text.trim();
                final reason = reasonController.text.trim();
                if (uid.isEmpty || reason.isEmpty) return;
                Navigator.pop(ctx);
                setState(() => _isActionLoading = true);
                try {
                  await appState.adminService.suspendOrBanUser(
                    targetUserId: uid,
                    banned: banAccount,
                    reason: reason,
                    duration: duration,
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(banAccount
                            ? 'Account $uid enforced ($duration).'
                            : 'Account $uid reinstated.'),
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Moderation action failed: $e')),
                    );
                  }
                } finally {
                  if (mounted) setState(() => _isActionLoading = false);
                }
              },
              child: Text(banAccount ? 'Execute Enforcement' : 'Reinstate', style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    if (!_isAuthorizedAdmin(appState)) {
      return Scaffold(
        backgroundColor: VoxTheme.backgroundStart,
        appBar: AppBar(title: const Text('Admin Dashboard')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.gpp_bad_rounded, color: VoxTheme.roseBadge, size: 54),
                SizedBox(height: 14),
                Text(
                  'Administrator Role Required',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                ),
                SizedBox(height: 8),
                Text(
                  'Access to live economy monitoring, gift catalog management, user bans, and platform settings is restricted to verified Admin or Super Admin accounts.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: VoxTheme.backgroundStart,
      appBar: AppBar(
        title: const Text('VOX Admin Control Center'),
        backgroundColor: VoxTheme.backgroundStart,
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: VoxTheme.goldAccent,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white54,
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Reports'),
            Tab(text: 'Gifts & Banners'),
            Tab(text: 'Audit Logs'),
            Tab(text: 'Settings'),
            Tab(text: 'Agency Assign'),
          ],
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: VoxTheme.backgroundGradient),
        child: Column(
          children: [
            if (_isActionLoading)
              const LinearProgressIndicator(
                minHeight: 2,
                color: VoxTheme.goldAccent,
                backgroundColor: Colors.transparent,
              ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildOverviewTab(appState),
                  _buildReportsTab(appState),
                  _buildCatalogAndBannersTab(appState),
                  _buildAuditLogsTab(appState),
                  _GlobalSettingsTab(
                    appState: appState,
                    onBusyChanged: (busy) => setState(() => _isActionLoading = busy),
                  ),
                  _AgencyAssignmentTab(
                    appState: appState,
                    onBusyChanged: (busy) => setState(() => _isActionLoading = busy),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewTab(AppState appState) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        StreamBuilder<SystemCirculationMetrics>(
          stream: appState.adminService.streamSystemCirculation(),
          builder: (context, snapshot) {
            final metrics = snapshot.data ?? SystemCirculationMetrics.empty();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'LIVE ECONOMY & CONCURRENCY',
                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 0.8),
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.75,
                  children: [
                    _metricCard(
                      'Coins in Circulation',
                      '${_formatNumber(metrics.totalCoinsInCirculation)} 🪙',
                      '${metrics.totalWallets} active wallets',
                      VoxTheme.goldAccent,
                    ),
                    _metricCard(
                      'Diamonds Circulation',
                      '${_formatNumber(metrics.totalDiamondsInCirculation)} 💎',
                      'Revenue: ${_formatNumber(metrics.totalRevenueDiamonds)} 💎',
                      VoxTheme.neonCyan,
                    ),
                    _metricCard(
                      'Active Voice Rooms',
                      '${metrics.activeRoomCount} Live',
                      '${_formatNumber(metrics.totalListenersOnline)} listeners online',
                      VoxTheme.emeraldGreen,
                    ),
                    _metricCard(
                      'Moderation & Banners',
                      '${metrics.pendingReportsCount} Pending',
                      '${metrics.activeBannersCount} active banners',
                      metrics.pendingReportsCount > 0 ? VoxTheme.roseBadge : VoxTheme.primaryPurple,
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        const Text(
          'ACTIVE VOICE ROOMS · PRIORITY OVERRIDES',
          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 0.8),
        ),
        const SizedBox(height: 10),
        StreamBuilder<List<RoomModel>>(
          stream: appState.adminService.streamLiveRooms(),
          builder: (context, snapshot) {
            final rooms = snapshot.data ?? const <RoomModel>[];
            if (rooms.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: VoxTheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white10),
                ),
                child: const Text('No active voice rooms currently live.', style: TextStyle(color: Colors.white54)),
              );
            }

            return Column(
              children: rooms.map((room) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: VoxTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: room.isPinned ? VoxTheme.goldAccent.withValues(alpha: 0.55) : Colors.white10,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (room.isPinned)
                                  const Padding(
                                    padding: EdgeInsets.only(right: 6),
                                    child: Icon(Icons.push_pin_rounded, color: VoxTheme.goldAccent, size: 14),
                                  ),
                                Expanded(
                                  child: Text(
                                    room.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Host: ${room.host.name} · Listeners: ${room.listenersCount} · Priority: ${room.priorityScore} · [${room.tag}]',
                              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: VoxTheme.primaryPurple,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        ),
                        onPressed: () => _showRoomPriorityDialog(appState, room),
                        child: const Text('Priority', style: TextStyle(color: Colors.white, fontSize: 11)),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _metricCard(String title, String primary, String subtitle, Color accent) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: VoxTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(title, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
          const SizedBox(height: 4),
          Text(
            primary,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 16),
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 10)),
        ],
      ),
    );
  }

  Widget _buildReportsTab(AppState appState) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'FLAGGED USER & ROOM REPORTS',
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.w900),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: VoxTheme.roseBadge),
                onPressed: () => _showDirectModerationDialog(appState),
                icon: const Icon(Icons.gavel_rounded, size: 15, color: Colors.white),
                label: const Text('Ban / Unban UID', style: TextStyle(color: Colors.white, fontSize: 11)),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<SafetyReport>>(
            stream: appState.adminService.streamFlaggedReports(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator(color: VoxTheme.roseBadge));
              }
              final reports = snapshot.data ?? const <SafetyReport>[];
              if (reports.isEmpty) {
                return const Center(
                  child: Text('No flagged reports in queue.', style: TextStyle(color: Color(0xFF94A3B8))),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: reports.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final rep = reports[index];
                  final isPending = rep.status == 'pending';
                  return Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: VoxTheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${rep.reason.toUpperCase()} (${rep.targetType})',
                              style: const TextStyle(color: VoxTheme.roseBadge, fontWeight: FontWeight.bold, fontSize: 11),
                            ),
                            Text(
                              rep.status.toUpperCase(),
                              style: TextStyle(
                                color: isPending ? VoxTheme.goldAccent : VoxTheme.emeraldGreen,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Target: ${rep.targetName.isNotEmpty ? rep.targetName : rep.reportedUserId} (${rep.reportedUserId})',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        if (rep.description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(rep.description, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                        ],
                        if (isPending) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: VoxTheme.roseBadge),
                                onPressed: () async {
                                  setState(() => _isActionLoading = true);
                                  try {
                                    await appState.adminService.suspendOrBanUser(
                                      targetUserId: rep.reportedUserId,
                                      banned: true,
                                      reason: rep.reason,
                                      duration: 'permanent',
                                    );
                                    await appState.adminService.resolveReport(
                                      reportId: rep.id,
                                      status: 'action_taken',
                                      actionTaken: 'permanent_ban',
                                    );
                                  } finally {
                                    if (mounted) setState(() => _isActionLoading = false);
                                  }
                                },
                                child: const Text('Ban Permanent', style: TextStyle(color: Colors.white, fontSize: 11)),
                              ),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.orangeAccent,
                                  side: const BorderSide(color: Colors.orangeAccent),
                                ),
                                onPressed: () async {
                                  setState(() => _isActionLoading = true);
                                  try {
                                    await appState.adminService.suspendOrBanUser(
                                      targetUserId: rep.reportedUserId,
                                      banned: true,
                                      reason: rep.reason,
                                      duration: '1h',
                                    );
                                    await appState.adminService.resolveReport(
                                      reportId: rep.id,
                                      status: 'action_taken',
                                      actionTaken: 'suspended_1h',
                                    );
                                  } finally {
                                    if (mounted) setState(() => _isActionLoading = false);
                                  }
                                },
                                child: const Text('Suspend 1h', style: TextStyle(fontSize: 11)),
                              ),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: VoxTheme.goldAccent,
                                  side: const BorderSide(color: VoxTheme.goldAccent),
                                ),
                                onPressed: () async {
                                  setState(() => _isActionLoading = true);
                                  try {
                                    await appState.adminService.suspendOrBanUser(
                                      targetUserId: rep.reportedUserId,
                                      banned: true,
                                      reason: rep.reason,
                                      duration: '24h',
                                    );
                                    await appState.adminService.resolveReport(
                                      reportId: rep.id,
                                      status: 'action_taken',
                                      actionTaken: 'suspended_24h',
                                    );
                                  } finally {
                                    if (mounted) setState(() => _isActionLoading = false);
                                  }
                                },
                                child: const Text('Suspend 24h', style: TextStyle(fontSize: 11)),
                              ),
                              TextButton(
                                onPressed: () => appState.adminService.resolveReport(
                                  reportId: rep.id,
                                  status: 'dismissed',
                                  actionTaken: 'dismissed',
                                ),
                                child: const Text('Dismiss', style: TextStyle(color: Colors.white54, fontSize: 11)),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCatalogAndBannersTab(AppState appState) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            const Text(
              'DEFAULT GIFTS CATALOG',
              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.w900),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: () async {
                    setState(() => _isActionLoading = true);
                    try {
                      await appState.adminService.seedDefaultGiftsCatalog();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Synced defaultGifts catalog to Firestore')),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => _isActionLoading = false);
                    }
                  },
                  child: const Text('Seed Defaults', style: TextStyle(color: VoxTheme.neonCyan, fontSize: 11)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: VoxTheme.primaryPurple),
                  onPressed: () => _showGiftEditorDialog(appState),
                  child: const Text('+ Add Gift', style: TextStyle(color: Colors.white, fontSize: 11)),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        StreamBuilder<List<GiftModel>>(
          stream: appState.adminService.streamGiftCatalog(),
          builder: (context, snapshot) {
            final gifts = snapshot.data ?? defaultGifts;
            return Column(
              children: gifts.map((gift) {
                final statusLabel = gift.isArchived
                    ? 'ARCHIVED'
                    : (gift.isActive ? 'ACTIVE' : 'DISABLED');
                final statusColor = gift.isArchived
                    ? Colors.white38
                    : (gift.isActive ? VoxTheme.emeraldGreen : VoxTheme.roseBadge);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: VoxTheme.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: gift.isArchived ? Colors.white10 : Colors.white12,
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(gift.icon, style: const TextStyle(fontSize: 22)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    gift.giftName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  statusLabel,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (gift.premiumComboEffect) ...[
                                  const SizedBox(width: 4),
                                  const Text('🔥', style: TextStyle(fontSize: 10)),
                                ],
                              ],
                            ),
                            Text(
                              '#${gift.orderIndex} · ID: ${gift.giftId} · ${gift.coinPrice} Coins · ${gift.category.toUpperCase()}',
                              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_rounded, color: VoxTheme.neonCyan, size: 18),
                        onPressed: () => _showGiftEditorDialog(appState, existing: gift),
                      ),
                      IconButton(
                        icon: Icon(
                          gift.isArchived
                              ? Icons.restore_from_trash_rounded
                              : Icons.archive_outlined,
                          color: gift.isArchived ? VoxTheme.emeraldGreen : VoxTheme.roseBadge,
                          size: 18,
                        ),
                        tooltip: gift.isArchived ? 'Restore Gift' : 'Soft-Archive Gift',
                        onPressed: () => _confirmSoftArchiveGift(appState, gift),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 18),
        const Text(
          'DISCOVER PROMOTIONAL BANNERS',
          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        StreamBuilder<List<EventBannerModel>>(
          stream: appState.adminService.streamAllBanners(),
          builder: (context, snapshot) {
            final banners = snapshot.data ?? const <EventBannerModel>[];
            if (banners.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: VoxTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white10),
                ),
                child: const Text('No promotional banners configured.', style: TextStyle(color: Colors.white54)),
              );
            }
            return Column(
              children: banners.map((banner) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: VoxTheme.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: SwitchListTile(
                    value: banner.isActive,
                    activeThumbColor: VoxTheme.emeraldGreen,
                    onChanged: (next) async {
                      setState(() => _isActionLoading = true);
                      try {
                        await appState.adminService.toggleBannerStatus(
                          bannerId: banner.id,
                          isActive: next,
                        );
                      } finally {
                        if (mounted) setState(() => _isActionLoading = false);
                      }
                    },
                    title: Text(banner.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                    subtitle: Text(
                      'Order #${banner.displayOrder} · Tag: ${banner.badgeTag}',
                      style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildAuditLogsTab(AppState appState) {
    return StreamBuilder<List<AdminAuditLogModel>>(
      stream: appState.adminService.streamAuditLogs(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: VoxTheme.goldAccent));
        }
        final logs = snapshot.data ?? const <AdminAuditLogModel>[];
        if (logs.isEmpty) {
          return const Center(
            child: Text('No administrative audit logs recorded yet.', style: TextStyle(color: Color(0xFF94A3B8))),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(14),
          itemCount: logs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final log = logs[index];
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: VoxTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          log.actionType,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: VoxTheme.goldAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _formatDate(log.timestamp),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Actor: ${log.adminUid} (${log.adminRole}) · Target: ${log.targetId.isEmpty ? "global" : log.targetId}',
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _GlobalSettingsTab extends StatefulWidget {
  final AppState appState;
  final ValueChanged<bool> onBusyChanged;

  const _GlobalSettingsTab({
    required this.appState,
    required this.onBusyChanged,
  });

  @override
  State<_GlobalSettingsTab> createState() => _GlobalSettingsTabState();
}

class _GlobalSettingsTabState extends State<_GlobalSettingsTab> {
  GlobalAppSettingsModel? _draft;
  final TextEditingController _announcementController = TextEditingController();
  final TextEditingController _minWithdrawController = TextEditingController();

  @override
  void dispose() {
    _announcementController.dispose();
    _minWithdrawController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<GlobalAppSettingsModel>(
      stream: widget.appState.adminService.streamGlobalAppSettings(),
      builder: (context, snapshot) {
        final serverSettings = snapshot.data ?? GlobalAppSettingsModel.defaults();
        final current = _draft ?? serverSettings;

        if (_draft == null) {
          _announcementController.text = current.globalAnnouncement;
          _minWithdrawController.text = '${current.minWithdrawDiamonds}';
        }

        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            const Text(
              'GLOBAL FEATURE TOGGLES & MAINTENANCE',
              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            _flagSwitch(
              'Maintenance Mode',
              'Temporarily restrict non-admin logins during upgrades',
              current.maintenanceMode,
              VoxTheme.roseBadge,
              (val) => setState(() => _draft = current.copyWith(maintenanceMode: val)),
            ),
            _flagSwitch(
              'Virtual Gifting Engine',
              'Enable room coin-to-diamond gifting transactions',
              current.giftingEnabled,
              VoxTheme.goldAccent,
              (val) => setState(() => _draft = current.copyWith(giftingEnabled: val)),
            ),
            _flagSwitch(
              'Outfit Store Purchases',
              'Enable cosmetic frame, bubble & entrance vehicle store',
              current.storePurchasesEnabled,
              VoxTheme.primaryPurple,
              (val) => setState(() => _draft = current.copyWith(storePurchasesEnabled: val)),
            ),
            _flagSwitch(
              'Agency Commission Settlements',
              'Allow host-to-agency diamond commission settlements',
              current.agencySettlementsEnabled,
              VoxTheme.emeraldGreen,
              (val) => setState(() => _draft = current.copyWith(agencySettlementsEnabled: val)),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _minWithdrawController,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Minimum Withdraw Threshold (Diamonds)',
                labelStyle: TextStyle(color: Colors.white70),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _announcementController,
              maxLines: 2,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Global Platform Marquee Announcement',
                labelStyle: TextStyle(color: Colors.white70),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: VoxTheme.emeraldGreen,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.save_rounded, color: Colors.white),
              label: const Text('Save Global Settings', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              onPressed: () async {
                final minWithdraw = int.tryParse(_minWithdrawController.text.trim()) ?? current.minWithdrawDiamonds;
                final updated = current.copyWith(
                  minWithdrawDiamonds: minWithdraw,
                  globalAnnouncement: _announcementController.text.trim(),
                );
                widget.onBusyChanged(true);
                try {
                  await widget.appState.adminService.updateGlobalAppSettings(updated);
                  setState(() => _draft = null);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Global platform settings saved & audited.')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to update settings: $e')),
                    );
                  }
                } finally {
                  widget.onBusyChanged(false);
                }
              },
            ),
          ],
        );
      },
    );
  }

  Widget _flagSwitch(
    String title,
    String subtitle,
    bool value,
    Color activeColor,
    ValueChanged<bool> onChanged,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: VoxTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: SwitchListTile(
        value: value,
        activeThumbColor: activeColor,
        onChanged: onChanged,
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
        subtitle: Text(subtitle, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
      ),
    );
  }
}


/// Admin-only form for assigning an agency identity to a selected VOX account.
/// The recipient gets a consent popup and must accept before the agency is created.
class _AgencyAssignmentTab extends StatefulWidget {
  final AppState appState;
  final ValueChanged<bool> onBusyChanged;

  const _AgencyAssignmentTab({
    required this.appState,
    required this.onBusyChanged,
  });

  @override
  State<_AgencyAssignmentTab> createState() => _AgencyAssignmentTabState();
}

class _AgencyAssignmentTabState extends State<_AgencyAssignmentTab> {
  final _agencyIdController = TextEditingController();
  final _agencyNameController = TextEditingController();
  final _targetVoxIdController = TextEditingController();
  Map<String, dynamic>? _targetProfile;
  bool _searching = false;
  bool _sending = false;

  @override
  void dispose() {
    _agencyIdController.dispose();
    _agencyNameController.dispose();
    _targetVoxIdController.dispose();
    super.dispose();
  }

  Future<void> _findTarget() async {
    final id = _targetVoxIdController.text.trim();
    if (id.isEmpty) {
      _message('Enter the recipient VOX ID first.');
      return;
    }
    setState(() => _searching = true);
    try {
      final profile = await widget.appState.agencyService.findPublicProfileByNumericId(id);
      if (mounted) setState(() => _targetProfile = profile);
    } catch (error) {
      if (mounted) {
        setState(() => _targetProfile = null);
        _message(error.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _sendAssignment() async {
    final agencyId = _agencyIdController.text.trim();
    final agencyName = _agencyNameController.text.trim();
    if (agencyId.isEmpty || agencyName.isEmpty || _targetProfile == null) {
      _message('Enter Agency ID, Agency Name and find the recipient VOX ID.');
      return;
    }
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(agencyId)) {
      _message('Agency ID can use letters, numbers, _ and - only.');
      return;
    }

    setState(() => _sending = true);
    widget.onBusyChanged(true);
    try {
      await widget.appState.agencyService.createAgencyAssignmentRequest(
        agencyId: agencyId,
        agencyName: agencyName,
        targetOwnerUid: _targetProfile!['uid'].toString(),
        targetOwnerNumericId: _targetProfile!['numericId'].toString(),
        targetOwnerName: _targetProfile!['name'].toString(),
        requestedByUid: widget.appState.currentUser.id,
        requestedByName: widget.appState.currentUser.name,
      );
      if (!mounted) return;
      _message('Agency assignment request sent. The selected user must approve it.');
      _agencyIdController.clear();
      _agencyNameController.clear();
      _targetVoxIdController.clear();
      setState(() => _targetProfile = null);
    } catch (error) {
      if (mounted) _message('Could not send assignment: $error');
    } finally {
      if (mounted) setState(() => _sending = false);
      widget.onBusyChanged(false);
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value), backgroundColor: VoxTheme.surface),
    );
  }

  InputDecoration _decoration(String label, String hint) => InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: const TextStyle(color: Colors.white70, fontSize: 12),
        hintStyle: const TextStyle(color: Colors.white30, fontSize: 12),
        filled: true,
        fillColor: const Color(0xFF211A36),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Colors.white10),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: VoxTheme.primaryPurple),
        ),
      );

  Widget _sectionTitle(String title, String subtitle) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14)),
            const SizedBox(height: 3),
            Text(subtitle, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10, height: 1.4)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            color: VoxTheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x667C4DDB)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFFB14EFF), Color(0xFF6336E8)]),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(Icons.business_center_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Assign Host Agency', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
                        SizedBox(height: 3),
                        Text('Send an approval request to a VOX account', style: TextStyle(color: Color(0xFFB5A9CC), fontSize: 10)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 17),
              _sectionTitle('01  AGENCY INFORMATION', 'The name and ID appear in the recipient approval popup.'),
              TextField(
                controller: _agencyNameController,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: _decoration('Agency Name', 'Enter the exact Host Agency name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _agencyIdController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: _decoration('Agency ID / Number', 'Enter the Agency ID'),
              ),
              const SizedBox(height: 18),
              _sectionTitle('02  ASSIGN TO VOX ACCOUNT', 'Search by the user-facing numeric VOX ID, not Firebase UID.'),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _targetVoxIdController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: _decoration('Recipient VOX ID', 'Enter user ID number'),
                      onChanged: (_) => setState(() => _targetProfile = null),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _searching ? null : _findTarget,
                      style: ElevatedButton.styleFrom(backgroundColor: VoxTheme.primaryPurple, foregroundColor: Colors.white),
                      child: _searching
                          ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.search_rounded),
                    ),
                  ),
                ],
              ),
              if (_targetProfile != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF241A40),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: const Color(0x887C4DDB)),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: const Color(0xFF3A2857),
                        backgroundImage: (_targetProfile!['avatar'] as String?)?.isNotEmpty == true
                            ? NetworkImage(_targetProfile!['avatar'] as String)
                            : null,
                        child: (_targetProfile!['avatar'] as String?)?.isNotEmpty == true
                            ? null
                            : const Icon(Icons.person_rounded, color: Colors.white70),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_targetProfile!['name'].toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                            const SizedBox(height: 3),
                            Text('VOX ID  #${_targetProfile!['numericId']}', style: const TextStyle(color: Color(0xFFB77BFF), fontSize: 10, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      const Icon(Icons.verified_rounded, color: Color(0xFF34D399)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _sending ? null : _sendAssignment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VoxTheme.primaryPurple,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: _sending
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded, size: 17),
                  label: const Text('Send Agency Assignment Request', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(height: 9),
              const Text(
                'The agency will not be activated on the recipient account until that user approves the popup. On approval, the account creates the agency through the trusted backend.',
                style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 9, height: 1.45),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _sectionTitle('RECENT AGENCY ASSIGNMENTS', 'Track requests sent by the platform team.'),
        StreamBuilder<List<AgencyAssignmentRequest>>(
          stream: widget.appState.agencyService.streamAllAgencyAssignmentRequests(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('Unable to load assignment history.', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11));
            }
            final requests = snapshot.data ?? const <AgencyAssignmentRequest>[];
            if (requests.isEmpty) {
              return const Text('No agency assignments have been sent.', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11));
            }
            return Column(
              children: requests.map((request) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: VoxTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.apartment_rounded, color: Color(0xFFB77BFF), size: 20),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(request.agencyName, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 3),
                          Text('Agency ID: ${request.agencyId}  ·  User: #${request.targetOwnerNumericId}', style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 9)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(color: request.status == 'approved' ? const Color(0x2234D399) : request.status == 'rejected' ? const Color(0x22EF4444) : const Color(0x227C4DDB), borderRadius: BorderRadius.circular(12)),
                      child: Text(request.status.toUpperCase(), style: const TextStyle(color: Colors.white70, fontSize: 8, fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
              )).toList(),
            );
          },
        ),
      ],
    );
  }
}
