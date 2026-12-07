import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/app_state.dart';
import '../../../views/agency_dashboard_screen.dart';

class FamilyAgencySheet extends StatefulWidget {
  final int initialTab;
  final bool fullScreen;

  const FamilyAgencySheet({super.key, this.initialTab = 0, this.fullScreen = false});

  @override
  State<FamilyAgencySheet> createState() => _FamilyAgencySheetState();
}

class _FamilyAgencySheetState extends State<FamilyAgencySheet> {
  bool _claimedDailyChest = false;

  void _claimChest(AppState appState) {
    if (_claimedDailyChest) return;
    setState(() => _claimedDailyChest = true);
    appState.addCoins(5000);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Claimed 5,000 Guild Coins from Agency Daily Chest! 🪙🎁')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();

    return Container(
      height: widget.fullScreen ? double.infinity : MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: const Color(0xFF140F2D),
        borderRadius: widget.fullScreen ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          if (!widget.fullScreen)
            Container(
              margin: const EdgeInsets.only(top: 10, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.groups_rounded, color: Color(0xFF10B981), size: 22),
                const SizedBox(width: 10),
                const Text('Family & Talent Agency Portal', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white54),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          const Divider(color: Colors.white10, height: 1),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Agency Banner
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0F3D30), Color(0xFF0C241D), Color(0xFF071410)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: const Color(0xFF10B981).withOpacity(0.5)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF10B981).withOpacity(0.2),
                          border: Border.all(color: const Color(0xFF10B981), width: 2),
                        ),
                        child: const Icon(Icons.corporate_fare_rounded, color: Color(0xFF10B981), size: 28),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: const [
                                Text('Royal Phoenix Talent', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
                                SizedBox(width: 4),
                                Icon(Icons.verified_rounded, color: Color(0xFF10B981), size: 16),
                              ],
                            ),
                            const SizedBox(height: 2),
                            const Text('Official Agency #108 · Level 8 Elite', style: TextStyle(color: Color(0xFF10B981), fontSize: 11, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text('Founder: ${appState.currentUser.name} 👑', style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AgencyDashboardScreen()),
                      );
                    },
                    icon: const Icon(Icons.analytics_rounded, color: Colors.white, size: 18),
                    label: const Text(
                      'Open Agency Commission Dashboard',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Daily Agency Chest
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1742),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      const Text('🎁', style: TextStyle(fontSize: 28)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text('Daily Agency Chest Reward', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                            Text('+5,000 Coins & Agency Prestige EXP', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 10)),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _claimedDailyChest ? Colors.white12 : const Color(0xFFF59E0B),
                          foregroundColor: _claimedDailyChest ? Colors.white38 : Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _claimedDailyChest ? null : () => _claimChest(appState),
                        child: Text(_claimedDailyChest ? 'Claimed' : 'Claim 5,000'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Agency Members Roster
                const Text('Agency Broadcasters Roster (48 Active Hosts):', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),

                Column(
                  children: appState.allUsers.map((member) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1742),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundImage: NetworkImage(member.avatar),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(member.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                                    const SizedBox(width: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF10B981).withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text('BROADCASTER', style: TextStyle(color: Color(0xFF10B981), fontSize: 7, fontWeight: FontWeight.bold)),
                                    ),
                                  ],
                                ),
                                Text('ID: #${member.numericId} · Lv. ${member.level}', style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10)),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text('Online', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
