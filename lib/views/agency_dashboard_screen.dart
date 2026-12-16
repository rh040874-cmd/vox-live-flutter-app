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

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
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
    final uidController = TextEditingController();
    final targetController = TextEditingController(text: '100000');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: VoxTheme.surface,
        title: const Text('Register Broadcaster Host', style: TextStyle(color: Colors.white)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: uidController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Host User ID (UID)',
                  labelStyle: TextStyle(color: Colors.white70),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'The host name and profile picture will be read from the verified VOX account profile.',
                style: TextStyle(color: Colors.white54, fontSize: 11),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: targetController,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Monthly Diamond Target',
                  labelStyle: TextStyle(color: Colors.white70),
                ),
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
              final hostUid = uidController.text.trim();
              final target = int.tryParse(targetController.text.trim()) ?? 0;
              if (hostUid.isEmpty || target <= 0) return;
              Navigator.pop(ctx);
              setState(() => _isBusy = true);
              try {
                await appState.agencyService.registerHostToAgency(
                  agencyId: agency.agencyId,
                  hostUserId: hostUid,
                  monthlyTarget: target,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Registered host $hostUid to ${agency.agencyName}')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to register host: $e')),
                  );
                }
              } finally {
                if (mounted) setState(() => _isBusy = false);
              }
            },
            child: const Text('Register', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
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
                    Tab(text: 'Payouts'),
                  ],
                ),

                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildHostsTab(appState, agency),
                      _buildApplicationsTab(appState, agency),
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
