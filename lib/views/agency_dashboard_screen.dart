import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/agency_model.dart';
import '../providers/app_state.dart';
import '../theme/vox_theme.dart';
import 'host_center_application.dart';

/// Phase 5 Module 1: Agency Owner Dashboard for monitoring registered hosts,
/// real-time monthly diamond targets, atomic earnings settlements, and payout logs.
class AgencyDashboardScreen extends StatefulWidget {
  final String? agencyId;

  const AgencyDashboardScreen({super.key, this.agencyId});

  @override
  State<AgencyDashboardScreen> createState() => _AgencyDashboardScreenState();
}

class _AgencyDashboardScreenState extends State<AgencyDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _isBusy = false;
  final Set<String> _promptedJoinRequestIds = <String>{};
  final List<AgencyJoinRequest> _joinRequestPopupQueue = <AgencyJoinRequest>[];
  bool _isJoinRequestPopupOpen = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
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

  String _formatTimestamp(DateTime dt) {
    final local = dt.toLocal();
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '${local.year}-$m-$d $h:$min';
  }

  Future<void> _showRegisterHostDialog(AppState appState, AgencyModel agency) async {
    final hostIdController = TextEditingController();
    final targetController = TextEditingController(text: '100000');
    Map<String, dynamic>? selectedHost;
    var isSearching = false;
    var isSending = false;

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            backgroundColor: const Color(0xFF17112D),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: const BorderSide(color: Color(0x555B35A4)),
            ),
            title: const Text(
              'Invite Host to Agency',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${agency.agencyName}  ·  ID: ${agency.agencyId}',
                    style: const TextStyle(color: Color(0xFFB77BFF), fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  const Text('Host VOX ID', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 7),
                  TextField(
                    controller: hostIdController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Enter host VOX ID number',
                      hintStyle: const TextStyle(color: Colors.white38),
                      filled: true,
                      fillColor: const Color(0xFF241D3C),
                      suffixIcon: IconButton(
                        tooltip: 'Find Host',
                        onPressed: isSearching ? null : () async {
                          final id = hostIdController.text.trim();
                          if (id.isEmpty) return;
                          setDialogState(() => isSearching = true);
                          try {
                            final profile = await appState.agencyService.findPublicProfileByNumericId(id);
                            if (!dialogContext.mounted) return;
                            setDialogState(() => selectedHost = profile);
                          } catch (error) {
                            if (dialogContext.mounted) {
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                SnackBar(content: Text(error.toString().replaceFirst('Bad state: ', ''))),
                              );
                              setDialogState(() => selectedHost = null);
                            }
                          } finally {
                            if (dialogContext.mounted) setDialogState(() => isSearching = false);
                          }
                        },
                        icon: isSearching
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.search_rounded, color: Color(0xFFB77BFF)),
                      ),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Colors.white12)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF9C55F5))),
                    ),
                    onChanged: (_) => setDialogState(() => selectedHost = null),
                  ),
                  if (selectedHost != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF251A43),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0x889B5CF6)),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 23,
                            backgroundColor: const Color(0xFF39245B),
                            backgroundImage: (selectedHost!['avatar'] as String?)?.isNotEmpty == true
                                ? NetworkImage(selectedHost!['avatar'] as String)
                                : null,
                            child: (selectedHost!['avatar'] as String?)?.isNotEmpty == true
                                ? null
                                : const Icon(Icons.person_rounded, color: Colors.white70),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (selectedHost!['name'] ?? 'VOX User').toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'VOX ID: #${selectedHost!['numericId']}',
                                  style: const TextStyle(color: Color(0xFFB77BFF), fontSize: 10, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.verified_rounded, color: Color(0xFF34D399), size: 20),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  const Text('Monthly Diamond Target', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 7),
                  TextField(
                    controller: targetController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: '100000',
                      hintStyle: const TextStyle(color: Colors.white38),
                      filled: true,
                      fillColor: const Color(0xFF241D3C),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'The host will receive an invitation popup with your Agency Name and ID. They must accept before you can finalize membership.',
                    style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 10, height: 1.45),
                  ),
                ],
              ),
            ),
            actionsPadding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
            actions: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: isSending ? null : () => Navigator.pop(dialogContext),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: isSending || selectedHost == null ? null : () async {
                        final target = int.tryParse(targetController.text.trim()) ?? 0;
                        if (target <= 0) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            const SnackBar(content: Text('Enter a valid monthly diamond target.')),
                          );
                          return;
                        }
                        setDialogState(() => isSending = true);
                        try {
                          await appState.agencyService.createHostInvitation(
                            agency: agency,
                            agencyOwnerUid: appState.currentUser.id,
                            agencyOwnerName: appState.currentUser.name,
                            hostUid: selectedHost!['uid'].toString(),
                            hostNumericId: selectedHost!['numericId'].toString(),
                            hostName: selectedHost!['name'].toString(),
                            hostAvatar: (selectedHost!['avatar'] ?? '').toString(),
                            monthlyTarget: target,
                          );
                          if (!dialogContext.mounted) return;
                          Navigator.pop(dialogContext);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Invitation sent to ${selectedHost!['name']}.')),
                          );
                        } catch (error) {
                          if (dialogContext.mounted) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              SnackBar(content: Text('Could not send invitation: $error')),
                            );
                            setDialogState(() => isSending = false);
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: VoxTheme.primaryPurple,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: isSending
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text('Send Invitation', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    } finally {
      hostIdController.dispose();
      targetController.dispose();
    }
  }

  Future<void> _showUpdateTargetDialog(
    AppState appState,
    HostEarningsModel host,
  ) async {
    final targetController = TextEditingController(text: '${host.monthlyTarget}');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: VoxTheme.surface,
        title: Text('Monthly Target: ${host.hostName}', style: const TextStyle(color: Colors.white, fontSize: 16)),
        content: TextField(
          controller: targetController,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            labelText: 'Target Diamonds',
            labelStyle: TextStyle(color: Colors.white70),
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
              final parsed = int.tryParse(targetController.text.trim()) ?? 0;
              if (parsed <= 0) return;
              Navigator.pop(ctx);
              try {
                await appState.agencyService.updateHostMonthlyTarget(
                  hostUserId: host.hostUserId,
                  monthlyTarget: parsed,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Updated target for ${host.hostName} to ${_formatNumber(parsed)} 💎')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Update failed: $e')),
                  );
                }
              }
            },
            child: const Text('Save', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _showSettleEarningsDialog(
    AppState appState,
    AgencyModel agency,
    HostEarningsModel host,
  ) async {
    // Require an explicit amount; never prefill a settlement value.
    final amountController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final gross = int.tryParse(amountController.text.trim()) ?? 0;
          final agencyCut = (gross * agency.normalizedCommissionRate).round();
          final hostNet = gross - agencyCut;

          return AlertDialog(
            backgroundColor: VoxTheme.surface,
            title: Text('Settle Earnings: ${host.hostName}', style: const TextStyle(color: Colors.white, fontSize: 16)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white),
                  onChanged: (_) => setDialogState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Gross Diamond Amount',
                    labelStyle: TextStyle(color: Colors.white70),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: VoxTheme.surfaceLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Agency Split (${agency.commissionPercent}%): +${_formatNumber(agencyCut)} 💎',
                        style: const TextStyle(color: VoxTheme.goldAccent, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Host Net Credit: +${_formatNumber(hostNet)} 💎',
                        style: const TextStyle(color: VoxTheme.emeraldGreen, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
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
                style: ElevatedButton.styleFrom(backgroundColor: VoxTheme.emeraldGreen),
                onPressed: gross <= 0
                    ? null
                    : () async {
                        Navigator.pop(ctx);
                        setState(() => _isBusy = true);
                        try {
                          final payout = await appState.agencyService.settleHostEarnings(
                            hostUserId: host.hostUserId,
                            diamondAmount: gross,
                            agencyId: agency.agencyId,
                          );
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Settled ${_formatNumber(payout.grossDiamonds)} 💎 '
                                  '(Host: +${_formatNumber(payout.hostShareDiamonds)}, '
                                  'Agency: +${_formatNumber(payout.agencyCutDiamonds)})',
                                ),
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Settlement failed: $e')),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _isBusy = false);
                        }
                      },
                child: const Text('Confirm Settlement', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final ownerUid = appState.currentUser.id;
    final requestedAgencyId = widget.agencyId?.trim() ?? '';
    final linkedAgencyId = appState.currentUser.hasVerifiedAgency
        ? (appState.currentUser.agencyId?.trim() ?? '')
        : '';
    final effectiveAgencyId = requestedAgencyId.isNotEmpty
        ? requestedAgencyId
        : linkedAgencyId;
    final agencyStream = effectiveAgencyId.isNotEmpty
        ? appState.agencyService.streamAgency(effectiveAgencyId)
        : appState.agencyByOwnerStream(ownerUid);

    return Scaffold(
      backgroundColor: VoxTheme.backgroundStart,
      appBar: AppBar(
        title: const Text('Host Center'),
        backgroundColor: VoxTheme.backgroundStart,
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: VoxTheme.backgroundGradient),
        child: StreamBuilder<AgencyModel?>(
          stream: agencyStream,
          builder: (context, agencySnap) {
            if (agencySnap.connectionState == ConnectionState.waiting &&
                !agencySnap.hasData) {
              return const Center(child: CircularProgressIndicator(color: VoxTheme.emeraldGreen));
            }

            final agency = agencySnap.data;
            _currentAgencyForPopup = agency;
            if (agency == null) {
              return HostCenterApplication(appState: appState);
            }

            if (agency.ownerUserId != ownerUid) {
              return _buildMemberAgencyView(appState, agency);
            }

            return Column(
              children: [
                // Overview Card
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0F3D30), Color(0xFF140F2D)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: VoxTheme.emeraldGreen.withValues(alpha: 0.45)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: VoxTheme.emeraldGreen.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.corporate_fare_rounded, color: VoxTheme.emeraldGreen, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  agency.agencyName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Host Agency ID: ${agency.agencyId} · Commission: ${agency.commissionPercent}%',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: VoxTheme.emeraldGreen,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Copy Host Agency ID',
                                      visualDensity: VisualDensity.compact,
                                      constraints: const BoxConstraints.tightFor(width: 30, height: 30),
                                      padding: EdgeInsets.zero,
                                      onPressed: () async {
                                        await Clipboard.setData(ClipboardData(text: agency.agencyId));
                                        if (mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Host Agency ID copied.')),
                                          );
                                        }
                                      },
                                      icon: const Icon(Icons.copy_rounded, size: 15, color: VoxTheme.emeraldGreen),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: VoxTheme.primaryPurple,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: _isBusy ? null : () => _showRegisterHostDialog(appState, agency),
                            icon: const Icon(Icons.person_add_rounded, size: 15, color: Colors.white),
                            label: const Text('Add Host', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          _buildKpiTile('Registered Hosts', '${agency.totalHosts}', VoxTheme.neonCyan),
                          const SizedBox(width: 8),
                          _buildKpiTile('Agency Revenue', '${_formatNumber(agency.accumulatedRevenue)} 💎', VoxTheme.goldAccent),
                          const SizedBox(width: 8),
                          _buildKpiTile('Gross Volume', '${_formatNumber(agency.totalDiamondsVolume)} 💎', VoxTheme.emeraldGreen),
                        ],
                      ),
                    ],
                  ),
                ),

                if (_isBusy)
                  const LinearProgressIndicator(
                    minHeight: 2,
                    color: VoxTheme.emeraldGreen,
                    backgroundColor: Colors.transparent,
                  ),

                // Tabs
                TabBar(
                  controller: _tabController,
                  indicatorColor: VoxTheme.emeraldGreen,
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white54,
                  tabs: const [
                    Tab(text: 'Hosts & Targets'),
                    Tab(text: 'Join Requests'),
                    Tab(text: 'Host Invitations'),
                    Tab(text: 'Payouts'),
                  ],
                ),

                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildHostsTab(appState, agency),
                      _buildApplicationsTab(appState, agency),
                      _buildHostInvitationsTab(appState, agency),
                      _buildPayoutsTab(appState, agency),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _queueNewJoinRequestPopups(List<AgencyJoinRequest> requests) {
    for (final request in requests) {
      if (request.status == 'pending' && _promptedJoinRequestIds.add(request.requestId)) {
        _joinRequestPopupQueue.add(request);
      }
    }
    if (_joinRequestPopupQueue.isNotEmpty && !_isJoinRequestPopupOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showNextJoinRequestPopup());
    }
  }

  Future<void> _showNextJoinRequestPopup() async {
    if (!mounted || _isJoinRequestPopupOpen || _joinRequestPopupQueue.isEmpty) return;
    _isJoinRequestPopupOpen = true;
    final request = _joinRequestPopupQueue.removeAt(0);
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => Dialog(
          backgroundColor: const Color(0xFF17112D),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: Color(0x667C4DDB)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFB14EFF), Color(0xFF6336E8)]),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('HOST JOIN REQUEST', style: TextStyle(color: Color(0xFFC4A5FF), fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1)),
                          SizedBox(height: 3),
                          Text('New Host Application', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close_rounded, color: Colors.white54),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: const Color(0xFF241A40),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: const Color(0xFF3C285A),
                        backgroundImage: request.applicantAvatar.isNotEmpty ? NetworkImage(request.applicantAvatar) : null,
                        child: request.applicantAvatar.isEmpty ? const Icon(Icons.person_rounded, color: Colors.white70) : null,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(request.applicantName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 4),
                            Text('HOST VOX ID  #${request.applicantNumericId}', style: const TextStyle(color: Color(0xFFB77BFF), fontSize: 10, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _requestInfoTile(Icons.business_rounded, 'HOST AGENCY', request.agencyName, 'Agency ID: ${request.agencyId}'),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFF211A36),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.schedule_rounded, color: Color(0xFF9A83C9), size: 16),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Received: ${_formatTimestamp(request.createdAt)}', style: const TextStyle(color: Color(0xFFB2A8C8), fontSize: 10))),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Review this application before adding the host to your roster.', style: TextStyle(color: Color(0xFF9CA3AF), fontSize: 10, height: 1.4)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isBusy ? null : () async {
                          await _reviewJoinApplication(context.read<AppState>(), _currentAgencyForPopup!, request, approve: false);
                          if (dialogContext.mounted) Navigator.pop(dialogContext);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFF87171),
                          side: const BorderSide(color: Color(0x88EF4444)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text('Reject', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFFB14EFF), Color(0xFF6336E8)]),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ElevatedButton(
                          onPressed: _isBusy ? null : () async {
                            await _reviewJoinApplication(context.read<AppState>(), _currentAgencyForPopup!, request, approve: true);
                            if (dialogContext.mounted) Navigator.pop(dialogContext);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: const Text('Approve & Add', style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      _isJoinRequestPopupOpen = false;
      if (mounted && _joinRequestPopupQueue.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _showNextJoinRequestPopup());
      }
    }
  }

  AgencyModel? _currentAgencyForPopup;

  Widget _statusChip(String status) {
    final normalized = status.trim().toLowerCase();
    final Color accent = switch (normalized) {
      'accepted_by_host' || 'registered' || 'approved' => VoxTheme.emeraldGreen,
      'rejected' || 'rejected_by_host' || 'cancelled' => const Color(0xFFEF4444),
      _ => const Color(0xFFB77BFF),
    };
    final label = normalized.replaceAll('_', ' ').toUpperCase();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: accent,
          fontSize: 8,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _requestInfoTile(IconData icon, String label, String value, String caption) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF211A36),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFB77BFF), size: 18),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 0.7)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                Text(caption, style: const TextStyle(color: Color(0xFF8B83A4), fontSize: 8)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _reviewJoinApplication(
    AppState appState,
    AgencyModel agency,
    AgencyJoinRequest request, {
    required bool approve,
  }) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await appState.agencyService.reviewJoinRequest(
        request: request,
        agencyId: agency.agencyId,
        reviewerUid: appState.currentUser.id,
        approve: approve,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approve
                  ? '${request.applicantName} has been approved and added as a host.'
                  : 'Application from ${request.applicantName} was rejected.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not review application: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Widget _buildApplicationsTab(AppState appState, AgencyModel agency) {
    return StreamBuilder<List<AgencyJoinRequest>>(
      stream: appState.agencyService.streamJoinRequests(agency.agencyId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: VoxTheme.emeraldGreen),
          );
        }
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Unable to load host applications.',
              style: TextStyle(color: Color(0xFF94A3B8)),
            ),
          );
        }

        final requests = snapshot.data ?? const <AgencyJoinRequest>[];
        _queueNewJoinRequestPopups(requests);
        final pendingCount = requests.where((request) => request.status == 'pending').length;
        if (requests.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.inbox_outlined, color: Color(0xFF9B5CF6), size: 42),
                  SizedBox(height: 10),
                  Text(
                    'No host applications yet',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Requests sent using your Host Agency ID will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                  ),
                ],
              ),
            ),
          );
        }

        requests.sort((a, b) {
          if (a.status == 'pending' && b.status != 'pending') return -1;
          if (b.status == 'pending' && a.status != 'pending') return 1;
          return b.createdAt.compareTo(a.createdAt);
        });

        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          children: [
            Text(
              '$pendingCount pending request${pendingCount == 1 ? '' : 's'}',
              style: const TextStyle(color: Color(0xFFB77BFF), fontSize: 11, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            ...requests.map((request) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: VoxTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: const Color(0xFF35204F),
                        backgroundImage: request.applicantAvatar.isNotEmpty
                            ? NetworkImage(request.applicantAvatar)
                            : null,
                        child: request.applicantAvatar.isEmpty
                            ? const Icon(Icons.person_rounded, color: Colors.white70)
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              request.applicantName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'VOX ID: #${request.applicantNumericId}',
                              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          color: request.status == 'pending'
                              ? const Color(0xFF8B5CF6).withValues(alpha: 0.18)
                              : request.status == 'approved'
                                  ? const Color(0xFF10B981).withValues(alpha: 0.18)
                                  : const Color(0xFFEF4444).withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          request.status.toUpperCase(),
                          style: TextStyle(
                            color: request.status == 'pending'
                                ? const Color(0xFFC4A5FF)
                                : request.status == 'approved'
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFF87171),
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (request.status == 'pending') ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _isBusy
                                ? null
                                : () => _reviewJoinApplication(appState, agency, request, approve: false),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFF87171),
                              side: const BorderSide(color: Color(0x66EF4444)),
                            ),
                            child: const Text('Reject'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _isBusy
                                ? null
                                : () => _reviewJoinApplication(appState, agency, request, approve: true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: VoxTheme.primaryPurple,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Approve & Add Host'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            )),
          ],
        );
      },
    );
  }

  Widget _buildHostInvitationsTab(AppState appState, AgencyModel agency) {
    return StreamBuilder<List<AgencyHostInvitation>>(
      stream: appState.agencyService.streamAgencyHostInvitations(agency.agencyId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: VoxTheme.emeraldGreen));
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Unable to load host invitations.', style: TextStyle(color: Color(0xFF94A3B8))));
        }
        final invitations = snapshot.data ?? const <AgencyHostInvitation>[];
        if (invitations.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Host invitations will appear here. Hosts must accept before you can add them to the agency roster.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, height: 1.5)),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          children: invitations.map((invite) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: VoxTheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: const Color(0xFF35204F),
                      backgroundImage: invite.hostAvatar.isNotEmpty ? NetworkImage(invite.hostAvatar) : null,
                      child: invite.hostAvatar.isEmpty ? const Icon(Icons.person_rounded, color: Colors.white70) : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(invite.hostName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 3),
                          Text('HOST VOX ID  #${invite.hostNumericId}', style: const TextStyle(color: Color(0xFFB77BFF), fontSize: 10, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    _statusChip(invite.status),
                  ],
                ),
                const SizedBox(height: 10),
                _requestInfoTile(Icons.business_rounded, 'HOST AGENCY', invite.agencyName, 'Agency ID: ${invite.agencyId}'),
                if (invite.status == 'accepted_by_host') ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isBusy ? null : () async {
                        setState(() => _isBusy = true);
                        try {
                          await appState.agencyService.finalizeAcceptedHostInvitation(
                            invitation: invite,
                            agencyOwnerUid: appState.currentUser.id,
                          );
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${invite.hostName} added to your agency.')));
                          }
                        } catch (error) {
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not add host: $error')));
                        } finally {
                          if (mounted) setState(() => _isBusy = false);
                        }
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: VoxTheme.primaryPurple, foregroundColor: Colors.white),
                      child: const Text('Approve & Add Host'),
                    ),
                  ),
                ],
              ],
            ),
          )).toList(),
        );
      },
    );
  }

  Widget _buildKpiTile(String label, String value, Color accent) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: VoxTheme.surfaceLight,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10)),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMemberAgencyView(AppState appState, AgencyModel agency) {
    final uid = appState.currentUser.id;
    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              colors: [Color(0xFF0F3D30), Color(0xFF140F2D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: VoxTheme.emeraldGreen.withValues(alpha: 0.45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.corporate_fare_rounded, color: VoxTheme.emeraldGreen, size: 24),
              const SizedBox(height: 10),
              Text(
                agency.agencyName,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17),
              ),
              const SizedBox(height: 4),
              Text(
                'Agency member · ' + agency.commissionPercent.toString() + '% commission arrangement',
                style: const TextStyle(color: VoxTheme.emeraldGreen, fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<HostEarningsModel?>(
            stream: appState.agencyService.streamHostEarnings(uid),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator(color: VoxTheme.emeraldGreen));
              }
              final host = snapshot.data;
              if (host == null) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Your agency membership record is not available. Please contact the agency owner.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                    ),
                  ),
                );
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: VoxTheme.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('My Agency Progress', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            _buildKpiTile('My Diamonds', _formatNumber(host.totalDiamondsEarned), VoxTheme.neonCyan),
                            const SizedBox(width: 8),
                            _buildKpiTile('Monthly Target', _formatNumber(host.monthlyTarget), VoxTheme.goldAccent),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: host.targetProgress,
                            minHeight: 9,
                            backgroundColor: Colors.white10,
                            color: host.targetProgress >= 1.0 ? VoxTheme.goldAccent : VoxTheme.emeraldGreen,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          host.targetCompletionPercent.toString() + '% of monthly target',
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildHostsTab(AppState appState, AgencyModel agency) {
    return StreamBuilder<List<HostEarningsModel>>(
      stream: appState.agencyService.streamAgencyHosts(agency.agencyId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: VoxTheme.emeraldGreen));
        }

        final hosts = snapshot.data ?? const <HostEarningsModel>[];
        if (hosts.isEmpty) {
          return const Center(
            child: Text(
              'No hosts registered yet. Tap "Add Host" above to onboard a broadcaster.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(14),
          itemCount: hosts.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final host = hosts[index];
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: VoxTheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: VoxTheme.surfaceLight,
                        backgroundImage: host.hostAvatar.isNotEmpty ? NetworkImage(host.hostAvatar) : null,
                        child: host.hostAvatar.isEmpty
                            ? Text(
                                host.hostName.isNotEmpty ? host.hostName[0].toUpperCase() : 'H',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              host.hostName,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            Text(
                              'UID: ${host.hostUserId} · Agency Cut: ${_formatNumber(host.commissionCut)} 💎',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${host.targetCompletionPercent}%',
                        style: const TextStyle(color: VoxTheme.emeraldGreen, fontWeight: FontWeight.w900, fontSize: 14),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: host.targetProgress,
                      minHeight: 8,
                      backgroundColor: Colors.white10,
                      color: host.targetProgress >= 1.0 ? VoxTheme.goldAccent : VoxTheme.emeraldGreen,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      Text(
                        'Earned: ${_formatNumber(host.totalDiamondsEarned)} 💎',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                      Text(
                        'Target: ${_formatNumber(host.monthlyTarget)} 💎',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: VoxTheme.neonCyan,
                          side: const BorderSide(color: VoxTheme.neonCyan),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        ),
                        onPressed: () => _showUpdateTargetDialog(appState, host),
                        child: const Text('Edit Target', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: VoxTheme.emeraldGreen,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        ),
                        onPressed: _isBusy ? null : () => _showSettleEarningsDialog(appState, agency, host),
                        child: const Text('Settle Earnings', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPayoutsTab(AppState appState, AgencyModel agency) {
    return StreamBuilder<List<AgencyPayoutModel>>(
      stream: appState.agencyService.streamPayoutHistory(agency.agencyId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: VoxTheme.emeraldGreen));
        }

        final payouts = snapshot.data ?? const <AgencyPayoutModel>[];
        if (payouts.isEmpty) {
          return const Center(
            child: Text(
              'No commission payout settlements recorded yet.',
              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(14),
          itemCount: payouts.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final p = payouts[index];
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: VoxTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white10),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: VoxTheme.emeraldGreen.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.receipt_long_rounded, color: VoxTheme.emeraldGreen, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${p.hostName} · Gross ${_formatNumber(p.grossDiamonds)} 💎',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Host Net: +${_formatNumber(p.hostShareDiamonds)} 💎 · Agency Cut: +${_formatNumber(p.agencyCutDiamonds)} 💎 (${(p.commissionRate * 100).round()}%)',
                          style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_formatTimestamp(p.timestamp)} · Status: ${p.status.toUpperCase()}',
                          style: const TextStyle(color: Colors.white38, fontSize: 10),
                        ),
                      ],
                    ),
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
