import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../providers/app_state.dart';

class CpSpaceSheet extends StatefulWidget {
  const CpSpaceSheet({super.key});

  @override
  State<CpSpaceSheet> createState() => _CpSpaceSheetState();
}

class _CpSpaceSheetState extends State<CpSpaceSheet> {
  int _intimacyExp = 3840;
  final int _maxIntimacyExp = 5000;

  void _upgradeRing() {
    setState(() {
      _intimacyExp = (_intimacyExp + 500).clamp(0, _maxIntimacyExp);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sent 500 Love Crystals to upgrade your CP Ring! 💍✨')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final user = appState.currentUser;

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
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
                const Icon(Icons.favorite_rounded, color: Color(0xFFFF2E93), size: 22),
                const SizedBox(width: 10),
                const Text('CP Space & Couple Room', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Romantic Couple Banner Stage
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF4A1535), Color(0xFF260D2A), Color(0xFF140A1F)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      border: Border.all(color: const Color(0xFFFF2E93).withValues(alpha: 0.5)),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF2E93).withValues(alpha: 0.2),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        // Dual Avatars with Love Ring & Heart
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Current User
                            Column(
                              children: [
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: const Color(0xFFFF2E93), width: 2.5),
                                  ),
                                  child: ClipOval(child: Image.network(user.avatar, fit: BoxFit.cover)),
                                ),
                                const SizedBox(height: 6),
                                SizedBox(
                                  width: 88,
                                  child: Text(
                                    user.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            // Heart & Ring Emblem
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFFF2E93),
                                      shape: BoxShape.circle,
                                      boxShadow: [BoxShadow(color: Color(0xFFFF2E93), blurRadius: 10)],
                                    ),
                                    child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 20),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF59E0B),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text('Lv. ${user.cpLevel} CP', style: const TextStyle(color: Colors.black, fontSize: 9, fontWeight: FontWeight.w900)),
                                  ),
                                ],
                              ),
                            ),

                            // CP Partner
                            Column(
                              children: [
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: const Color(0xFFFF2E93), width: 2.5),
                                  ),
                                  child: ClipOval(child: Image.network(user.cpPartnerAvatar, fit: BoxFit.cover)),
                                ),
                                const SizedBox(height: 6),
                                Text(user.cpPartnerName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                              ],
                            ),
                          ],
                        ),

                        const SizedBox(height: 14),
                        Text(
                          'Together for ${user.cpDays} Days in Sweetheart Bond 💖',
                          style: const TextStyle(color: Color(0xFFF9A8D4), fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Love Ring & Intimacy Progress
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1742),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                '💍 Eternal Amethyst Love Ring',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '$_intimacyExp / $_maxIntimacyExp XP',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  color: Color(0xFFF59E0B),
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: _intimacyExp / _maxIntimacyExp,
                            backgroundColor: Colors.white12,
                            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF2E93)),
                            minHeight: 8,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            const SizedBox(
                              width: 190,
                              child: Text(
                                'Perk: Glowing Couple Entrance Aura in rooms',
                                softWrap: true,
                                style: TextStyle(
                                  color: Color(0xFF94A3B8),
                                  fontSize: 10,
                                ),
                              ),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFF2E93),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: _upgradeRing,
                              child: const Text('Upgrade Ring', style: TextStyle(color: Colors.white)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Enter CP Room Action
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF8A2BE2),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      icon: const Icon(Icons.meeting_room_rounded, color: Colors.white, size: 18),
                      label: const Text('Enter Private CP Voice Room', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      onPressed: () {
                        Navigator.pop(context);
                        if (appState.rooms.isNotEmpty) {
                          appState.enterRoom(appState.rooms[0]);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
