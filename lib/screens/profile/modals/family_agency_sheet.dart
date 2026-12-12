import 'package:material_ui/material_ui.dart';

import '../../../views/agency_dashboard_screen.dart';

/// Legacy bridge kept for older navigation call sites.
///
/// Family membership and Agency rewards must never be represented by local demo
/// state. The dedicated full-screen Family Center and Agency Dashboard are the
/// supported destinations.
class FamilyAgencySheet extends StatelessWidget {
  final int initialTab;
  final bool fullScreen;

  const FamilyAgencySheet({
    super.key,
    this.initialTab = 0,
    this.fullScreen = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF140F2D),
      appBar: AppBar(
        backgroundColor: const Color(0xFF140F2D),
        foregroundColor: Colors.white,
        title: const Text(
          'Family & Talent Agency',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 480),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1742),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.white12),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.groups_rounded,
                    color: Color(0xFFE879F9),
                    size: 48,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Use the dedicated VOX LIVE portals',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Family membership is not connected to a live Family backend yet. Agency information and rewards must come from verified records, so this legacy screen no longer shows sample members, invented agency details, or locally granted coins.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white60,
                      fontSize: 12,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AgencyDashboardScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.analytics_rounded),
                      label: const Text(
                        'Open Agency Dashboard',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.maybePop(context),
                    child: const Text(
                      'Close',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
