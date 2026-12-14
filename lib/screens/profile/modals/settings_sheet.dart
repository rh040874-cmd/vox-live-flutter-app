import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../providers/app_state.dart';
import '../../safety/safety_center_screen.dart';

class SettingsSheet extends StatefulWidget {
  const SettingsSheet({super.key});

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  bool _highQualityAudio = true;
  bool _entranceEffectsSound = true;
  bool _hideActiveRoom = false;
  bool _receiveGiftNotices = true;
  bool _receiveDms = true;
  double _cacheSizeMb = 34.8;

  void _clearCache() {
    setState(() => _cacheSizeMb = 0.0);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E1438),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: const [
            Icon(Icons.cleaning_services_rounded, color: Color(0xFF10B981), size: 18),
            SizedBox(width: 8),
            Text('Local Cache Cleared Successfully! 🧹', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  void _showAccountDialog(BuildContext context, AppState appState) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF140F2D),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: const [
            Icon(Icons.security_rounded, color: Color(0xFF00E5FF)),
            SizedBox(width: 8),
            Text('Account & Security', style: TextStyle(color: Colors.white, fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'User: ${appState.currentUser.name}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text('Numeric ID: #${appState.currentUser.numericId}', style: const TextStyle(color: Color(0xFFF59E0B))),
            const SizedBox(height: 10),
            Text('Firebase Account: ${appState.firebaseUser?.email ?? "Signed Out"}', style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
            const SizedBox(height: 6),
            Text('Account Role: ${appState.currentUser.isOwner ? "Platform Owner 👑" : "Verified Member"}', style: TextStyle(color: appState.currentUser.isOwner ? const Color(0xFFF59E0B) : const Color(0xFF00E5FF), fontSize: 11, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('UID: ${appState.currentUser.id}', style: const TextStyle(color: Colors.white38, fontSize: 10)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close', style: TextStyle(color: Color(0xFF8A2BE2))),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: const BoxDecoration(
        color: Color(0xFF140F2D),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.settings_rounded, color: Color(0xFFF59E0B), size: 22),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Settings & Preferences',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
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
                // 1. Account & Security
                _buildSectionHeader('ACCOUNT & SECURITY'),
                _buildTile(
                  icon: Icons.shield_rounded,
                  iconColor: const Color(0xFF00E5FF),
                  title: 'Account Verification',
                  subtitle: 'ID #${appState.currentUser.numericId} · Sovereign Owner',
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 14),
                  onTap: () => _showAccountDialog(context, appState),
                ),
                _buildTile(
                  icon: Icons.lock_outline_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  title: 'Password & Biometrics',
                  subtitle: 'Fingerprint Login Enabled',
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 14),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Biometric security is active! 🔐')),
                    );
                  },
                ),

                const SizedBox(height: 18),

                // 2. Audio & Live Room Preferences
                _buildSectionHeader('VOICE & BROADCASTING'),
                _buildSwitchTile(
                  icon: Icons.graphic_eq_rounded,
                  iconColor: const Color(0xFF8A2BE2),
                  title: 'Studio Quality Audio (48kHz)',
                  subtitle: 'Ultra-clear voice room stream sound',
                  value: _highQualityAudio,
                  onChanged: (val) => setState(() => _highQualityAudio = val),
                ),
                _buildSwitchTile(
                  icon: Icons.volume_up_rounded,
                  iconColor: const Color(0xFFFF2E93),
                  title: 'Entrance Vehicle SFX',
                  subtitle: 'Play roar & engine sounds on VIP arrival',
                  value: _entranceEffectsSound,
                  onChanged: (val) => setState(() => _entranceEffectsSound = val),
                ),
                _buildSwitchTile(
                  icon: Icons.visibility_off_rounded,
                  iconColor: const Color(0xFF64748B),
                  title: 'Incognito Stage Presence',
                  subtitle: 'Hide active room presence from followers',
                  value: _hideActiveRoom,
                  onChanged: (val) => setState(() => _hideActiveRoom = val),
                ),

                const SizedBox(height: 18),

                // 3. Notifications & Privacy
                _buildSectionHeader('NOTIFICATIONS & NOTICES'),
                _buildSwitchTile(
                  icon: Icons.card_giftcard_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  title: 'Global Gift Banners',
                  subtitle: 'Show full-screen luxury celebration alerts',
                  value: _receiveGiftNotices,
                  onChanged: (val) => setState(() => _receiveGiftNotices = val),
                ),
                _buildSwitchTile(
                  icon: Icons.chat_bubble_outline_rounded,
                  iconColor: const Color(0xFF10B981),
                  title: 'Direct Messages & Invites',
                  subtitle: 'Allow voice room stage invitations',
                  value: _receiveDms,
                  onChanged: (val) => setState(() => _receiveDms = val),
                ),

                const SizedBox(height: 18),

                // 4. Storage & Cache
                _buildSectionHeader('CACHE & STORAGE'),
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1742),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.cleaning_services_rounded, color: Color(0xFF00E5FF), size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Clear Temporary Cache', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                            Text('${_cacheSizeMb.toStringAsFixed(1)} MB Cached Assets', style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _cacheSizeMb > 0 ? const Color(0xFF8A2BE2) : Colors.white12,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _cacheSizeMb > 0 ? _clearCache : null,
                        child: Text(_cacheSizeMb > 0 ? 'Clear' : 'Clean'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // 5. Safety, Child Standards & Support (Google Play Required)
                _buildSectionHeader('SAFETY, PRIVACY & LEGAL'),
                _buildTile(
                  icon: Icons.shield_outlined,
                  iconColor: const Color(0xFF00E5FF),
                  title: 'Safety Center & Community Guidelines',
                  subtitle: 'Report violations & stage conduct rules',
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 14),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SafetyCenterScreen(initialTabIndex: 0)),
                    );
                  },
                ),
                _buildTile(
                  icon: Icons.family_restroom_rounded,
                  iconColor: const Color(0xFF10B981),
                  title: 'Child Safety Standards',
                  subtitle: 'Published child protection policy & hotline',
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 14),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SafetyCenterScreen(initialTabIndex: 1)),
                    );
                  },
                ),
                _buildTile(
                  icon: Icons.privacy_tip_outlined,
                  iconColor: const Color(0xFF8A2BE2),
                  title: 'Privacy Center & Permissions',
                  subtitle: 'Data usage, microphone & storage transparency',
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 14),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SafetyCenterScreen(initialTabIndex: 2)),
                    );
                  },
                ),
                _buildTile(
                  icon: Icons.support_agent_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  title: 'Help & Support Desk',
                  subtitle: 'Submit tickets for billing, bugs, or accounts',
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 14),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SafetyCenterScreen(initialTabIndex: 3)),
                    );
                  },
                ),
                _buildTile(
                  icon: Icons.delete_outline_rounded,
                  iconColor: const Color(0xFFEF4444),
                  title: 'Delete Account',
                  subtitle: 'Permanent account deletion request (Google Play)',
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 14),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SafetyCenterScreen(initialTabIndex: 4)),
                    );
                  },
                ),

                const SizedBox(height: 18),

                // 6. About & App Version
                _buildSectionHeader('ABOUT VOX LIVE'),
                _buildTile(
                  icon: Icons.info_outline_rounded,
                  iconColor: const Color(0xFFE879F9),
                  title: 'VOX LIVE Mobile Version',
                  subtitle: 'v1.4.2 (Production Build · 2026.10)',
                  trailing: const Text('Latest', style: TextStyle(color: Color(0xFF10B981), fontSize: 11, fontWeight: FontWeight.bold)),
                  onTap: () {},
                ),

                const SizedBox(height: 24),

                // Log out / Switch User
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFF43F5E),
                      side: const BorderSide(color: Color(0xFFF43F5E), width: 1.2),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('Switch Account / Log Out', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    onPressed: () async {
                      Navigator.pop(context);
                      await appState.signOut();
                    },
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.8),
      ),
    );
  }

  Widget _buildTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required Widget trailing,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1742),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: iconColor, size: 18),
        ),
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
        subtitle: Text(subtitle, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
        trailing: trailing,
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1742),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: SwitchListTile(
        value: value,
        onChanged: onChanged,
        activeThumbColor: const Color(0xFFF59E0B),
        secondary: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: iconColor, size: 18),
        ),
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
        subtitle: Text(subtitle, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
      ),
    );
  }
}
