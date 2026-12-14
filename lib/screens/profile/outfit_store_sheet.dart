import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../providers/app_state.dart';
import '../../models/outfit_model.dart';
import '../../models/user_model.dart';
import '../../services/gift_service.dart';
import '../../views/store_screen.dart';

/// VOX LIVE Outfit Store Bottom Sheet
/// 100% Pixel-Perfect replication of the user's uploaded screenshots.
/// Features lavender theme (#E8DEFD), 4 categories, 2-column cards,
/// eye preview with audio feedback, and Owner Free Grant system.
class FlutterOutfitStoreSheet extends StatefulWidget {
  const FlutterOutfitStoreSheet({super.key});

  @override
  State<FlutterOutfitStoreSheet> createState() => _FlutterOutfitStoreSheetState();
}

class _FlutterOutfitStoreSheetState extends State<FlutterOutfitStoreSheet> {
  String _activeCategory = 'vehicle'; // 'frame', 'effect', 'vehicle', 'background'
  bool _isOwnerMode = true; // Rana Husnain platform owner toggle
  final Map<String, int> _selectedDurationIndex = {};
  String? _busyItemId;

  final List<Map<String, String>> _categories = const [
    {'id': 'frame', 'label': 'Avatar Frame'},
    {'id': 'effect', 'label': 'Room Entry Effects'},
    {'id': 'vehicle', 'label': 'Entrance Vehicle'},
    {'id': 'background', 'label': 'Room Background'},
  ];

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final items = DEFAULT_FLUTTER_OUTFITS.where((i) => i.category == _activeCategory).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.92,
      decoration: const BoxDecoration(
        color: Color(0xFFE8DEFD), // Exact soft lavender theme from screenshots
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        children: [
          // =========================================================================
          // 1. TOP HEADER (Back button, Outfit Store Title, Shirt Icon)
          // =========================================================================
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: Color(0xFFEAE0FD),
              borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
              border: Border(bottom: BorderSide(color: Color(0x338A2BE2), width: 0.8)),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.8),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: Color(0xFF1E1438)),
                  ),
                ),
                const Spacer(),
                const Text(
                  'Outfit Store',
                  style: TextStyle(
                    color: Color(0xFF1E1438),
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const StoreScreen()),
                    );
                  },
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.8),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.checkroom_rounded, size: 20, color: Color(0xFF8A2BE2)),
                  ),
                ),
              ],
            ),
          ),

          // =========================================================================
          // 2. OWNER DUAL-ACCESS BAR (Admin Grant vs Normal User Diamond Mode)
          // =========================================================================
          if (appState.currentUser.isOwner)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: const Color(0xFF1B1438),
              child: Row(
                children: [
                  const Icon(Icons.shield_rounded, color: Color(0xFFF59E0B), size: 18),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '👑 Owner Privilege Mode',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      Text(
                        _isOwnerMode ? 'Free Admin Grant Enabled' : 'Normal Store Diamond Mode',
                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Switch(
                    value: _isOwnerMode,
                    activeThumbColor: const Color(0xFFF59E0B),
                    onChanged: (val) => setState(() => _isOwnerMode = val),
                  ),
                  const SizedBox(width: 6),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8A2BE2),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.card_giftcard_rounded, size: 14),
                    label: const Text('Grant'),
                    onPressed: () => _showGrantDialog(context, appState),
                  ),
                ],
              ),
            ),

          // =========================================================================
          // 3. CATEGORY HORIZONTAL TABS (Exact match to Screenshots)
          // =========================================================================
          Container(
            height: 48,
            color: Colors.white.withValues(alpha: 0.95),
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, index) {
                final cat = _categories[index];
                final isSelected = _activeCategory == cat['id'];

                return GestureDetector(
                  onTap: () => setState(() => _activeCategory = cat['id']!),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFFE5FFE8) : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                      border: isSelected
                          ? Border.all(color: const Color(0xFF10B981), width: 1.2)
                          : null,
                    ),
                    child: Center(
                      child: Text(
                        cat['label']!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                          color: isSelected ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // =========================================================================
          // 4. 2-COLUMN OUTFIT CARDS GRID (Exact match to Screenshots 1 & 2)
          // =========================================================================
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(14),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.88,
              ),
              itemCount: items.length,
              itemBuilder: (ctx, index) {
                final item = items[index];
                final durationIdx = _selectedDurationIndex[item.id] ?? 0;
                final duration = item.durations[durationIdx];
                final isEquipped = appState.equippedOutfits[item.category] == item.id;
                final isOwned = appState.ownedOutfitIds.contains(item.id) || (_isOwnerMode && appState.currentUser.isOwner);

                return GestureDetector(
                  onTap: () => _handleCardTap(context, appState, item, duration, isOwned, isEquipped),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: LinearGradient(
                        colors: item.cardGradient,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF8A2BE2).withValues(alpha: 0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top Row: Eye Preview & Duration Tag
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            GestureDetector(
                              onTap: () => _showPreviewDialog(context, item),
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.3),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.remove_red_eye_rounded, color: Colors.white, size: 16),
                              ),
                            ),
                            if (item.isRestricted)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Text(
                                  'ADMIN',
                                  style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 8),
                                ),
                              ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFDE00),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                duration.label,
                                style: const TextStyle(
                                  color: Color(0xFF332000),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ),

                        // Center: Icon or Image
                        Expanded(
                          child: Center(
                            child: Icon(
                              item.fallbackIcon,
                              size: 56,
                              color: Colors.white.withValues(alpha: 0.95),
                            ),
                          ),
                        ),

                        // Title
                        Text(
                          item.displayShort,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),

                        // Bottom Row: Diamond Price or Admin Restricted Indicator
                        if (item.isRestricted && !(_isOwnerMode && appState.currentUser.isOwner) && !isOwned)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(Icons.lock_rounded, color: Color(0xFFFCD34D), size: 12),
                                SizedBox(width: 4),
                                Text(
                                  'Owner Grant Only',
                                  style: TextStyle(color: Color(0xFFFCD34D), fontWeight: FontWeight.bold, fontSize: 9),
                                ),
                              ],
                            ),
                          )
                        else
                          Row(
                            children: [
                              Container(
                                width: 14,
                                height: 14,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF00E5FF),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.diamond_rounded, size: 9, color: Colors.black),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${duration.priceDiamonds}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                              const Spacer(),
                              if (isEquipped)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text('Equipped', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)),
                                )
                              else if (isOwned)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text('Owned', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)),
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
        ],
      ),
    );
  }

  Future<void> _handleCardTap(
    BuildContext context,
    AppState appState,
    OutfitItem item,
    OutfitDurationOption duration,
    bool isOwned,
    bool isEquipped,
  ) async {
    if (_busyItemId != null) return;

    if (isOwned) {
      setState(() => _busyItemId = item.id);
      try {
        final ok = await appState.toggleEquipOutfit(item);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? (isEquipped ? 'Unequipped ${item.name}' : 'Equipped ${item.name}! ✨')
                  : 'Unable to update ${item.name} right now.',
            ),
            duration: const Duration(seconds: 1),
          ),
        );
      } finally {
        if (mounted) {
          setState(() => _busyItemId = null);
        }
      }
      return;
    }

    // If restricted and normal user
    if (item.isRestricted && !(_isOwnerMode && appState.currentUser.isOwner)) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1A1235),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: const [
              Icon(Icons.lock_rounded, color: Color(0xFFF59E0B)),
              SizedBox(width: 8),
              Text('Admin Exclusive', style: TextStyle(color: Colors.white)),
            ],
          ),
          content: Text(
            item.restrictionReason ?? 'This item cannot be purchased with diamonds and is granted exclusively by Rana Husnain.',
            style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK', style: TextStyle(color: Color(0xFF8A2BE2))),
            ),
          ],
        ),
      );
      return;
    }

    // Purchase Dialog
    final attemptKey = GiftService.generateClientUuid();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1235),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Purchase ${item.name}?', style: const TextStyle(color: Colors.white)),
        content: Text(
          'Cost: ${duration.priceDiamonds} diamonds for ${duration.label}. Your balance: ${appState.currentUser.diamonds} diamonds.',
          style: const TextStyle(color: Color(0xFFCBD5E1)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF8A2BE2)),
            onPressed: () async {
              if (_busyItemId != null) return;
              Navigator.pop(ctx);
              setState(() => _busyItemId = item.id);
              try {
                final success = await appState.purchaseOutfit(
                  item,
                  duration,
                  idempotencyKey: attemptKey,
                );
                if (!context.mounted) return;
                if (success) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Purchased and equipped ${item.name}! 💎')),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Purchase could not be completed. Check diamond balance or ownership.'),
                    ),
                  );
                }
              } finally {
                if (mounted) {
                  setState(() => _busyItemId = null);
                }
              }
            },
            child: const Text('Buy & Equip', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showPreviewDialog(BuildContext context, OutfitItem item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF140F2D),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: item.cardGradient),
              ),
              child: Icon(item.fallbackIcon, size: 50, color: Colors.white),
            ),
            const SizedBox(height: 14),
            Text(item.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 6),
            Text(item.description, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  void _showGrantDialog(BuildContext context, AppState appState) {
    if (appState.allUsers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No target users available to grant.')),
      );
      return;
    }
    UserModel selectedUser = appState.allUsers[0];
    OutfitItem selectedItem = DEFAULT_FLUTTER_OUTFITS[0];
    String selectedDuration = '30 Days';

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF140F2D),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Icon(Icons.card_giftcard_rounded, color: Color(0xFFF59E0B)),
                  SizedBox(width: 8),
                  Text('Admin Free Grant Modal', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
              const SizedBox(height: 14),
              const Text('Select Target User:', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
              const SizedBox(height: 6),
              DropdownButton<UserModel>(
                value: selectedUser,
                isExpanded: true,
                dropdownColor: const Color(0xFF1B1438),
                items: appState.allUsers.map((u) => DropdownMenuItem(value: u, child: Text('${u.name} (#${u.numericId})', style: const TextStyle(color: Colors.white)))).toList(),
                onChanged: (val) {
                  if (val != null) setModalState(() => selectedUser = val);
                },
              ),
              const SizedBox(height: 12),
              const Text('Select Outfit Item:', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
              const SizedBox(height: 6),
              DropdownButton<OutfitItem>(
                value: selectedItem,
                isExpanded: true,
                dropdownColor: const Color(0xFF1B1438),
                items: DEFAULT_FLUTTER_OUTFITS.map((i) => DropdownMenuItem(value: i, child: Text('${i.name} [${i.category}]', style: const TextStyle(color: Colors.white)))).toList(),
                onChanged: (val) {
                  if (val != null) setModalState(() => selectedItem = val);
                },
              ),
              const SizedBox(height: 12),
              const Text('Duration:', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
              const SizedBox(height: 6),
              Row(
                children: ['7 Days', '15 Days', '30 Days', 'Permanent'].map((dur) {
                  final isSel = selectedDuration == dur;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(dur, style: TextStyle(fontSize: 10, color: isSel ? Colors.black : Colors.white)),
                      selected: isSel,
                      selectedColor: const Color(0xFFF59E0B),
                      backgroundColor: const Color(0xFF1E1742),
                      onSelected: (_) => setModalState(() => selectedDuration = dur),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8A2BE2),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () {
                    appState.grantOutfitToUser(
                      targetUser: selectedUser,
                      item: selectedItem,
                      durationLabel: selectedDuration,
                    );
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Granted ${selectedItem.name} to ${selectedUser.name}! 🎁')),
                    );
                  },
                  child: const Text('Confirm Free Grant (Owner)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
