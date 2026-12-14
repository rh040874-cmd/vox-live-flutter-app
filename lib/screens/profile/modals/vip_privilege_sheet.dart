import 'package:material_ui/material_ui.dart';
import '../vip_club_screen.dart';

/// Backward-compatible full-screen VIP Club entry wrapper.
/// All VIP 1–7 tier metadata lives in [VipClubScreen] (`VIP Club (Tiers 1–7)`).
class VipPrivilegeSheet extends StatelessWidget {
  const VipPrivilegeSheet({super.key});

  static const String title = 'VIP Club (Tiers 1–7)';
  static const List<String> supportedTierLevels = [
    'VIP 1',
    'VIP 2',
    'VIP 3',
    'VIP 4',
    'VIP 5',
    'VIP 6',
    'VIP 7',
  ];

  @override
  Widget build(BuildContext context) {
    return const VipClubScreen();
  }
}
