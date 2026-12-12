import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../models/gift_model.dart';
import '../../../providers/app_state.dart';
import '../../profile/my_bag_screen.dart';

/// VOX LIVE Gifting Modal Sheet
/// Features:
/// - Live Firestore Gift Catalog synchronized with Super Admin Gift Studio
/// - 7 Categorized Tabs: All, Popular, Luxury, Lucky, Country, CP, Customize
/// - Recipient selector pill bar (Host + occupied stage seats)
/// - Fixed Gift Bag button at the far right of the tab row
/// - Quantity Selector Pills: x1, x5, x10, x99 beside Send
/// - Per-gift Premium Combo gating (`gift.premiumComboEffect`) + recoverable outbox retry
class GiftSelectionSheet extends StatefulWidget {
  final String recipientName;
  final String recipientId;
  final VoidCallback onRechargeRequest;

  const GiftSelectionSheet({
    super.key,
    required this.recipientName,
    required this.recipientId,
    required this.onRechargeRequest,
  });

  @override
  State<GiftSelectionSheet> createState() => _GiftSelectionSheetState();
}

class _GiftSelectionSheetState extends State<GiftSelectionSheet> {
  final List<String> _tabs = [
    'All',
    'Popular',
    'Luxury',
    'Lucky',
    'Country',
    'CP',
    'Customize',
  ];

  String _activeTab = 'All';
  GiftModel? _selectedGift;
  int _selectedQuantity = 1;
  final List<int> _quantityOptions = [1, 5, 10, 99];

  late String _selectedRecipientId;
  late String _selectedRecipientName;

  // Combo state
  int _comboCount = 0;
  String? _comboGiftId;
  Timer? _comboTimer;

  @override
  void initState() {
    super.initState();
    _selectedRecipientId = widget.recipientId;
    _selectedRecipientName = widget.recipientName;
  }

  @override
  void dispose() {
    _comboTimer?.cancel();
    super.dispose();
  }

  List<GiftModel> _getDisplayedGifts(AppState appState) {
    final source = appState.isAuthenticated
        ? appState.giftCatalog
        : (appState.giftCatalog.isNotEmpty ? appState.giftCatalog : defaultGifts);

    final activeOnly = source.where((g) => !g.isArchived && g.isActive).toList();
    if (_activeTab == 'All') return activeOnly;
    final catKey = _activeTab.toLowerCase();
    return activeOnly.where((g) => g.category.toLowerCase() == catKey).toList();
  }

  List<({String id, String name, String avatar, bool isHost})> _getRecipients(AppState appState) {
    final room = appState.activeRoom;
    if (room == null) {
      return [
        (
          id: _selectedRecipientId,
          name: _selectedRecipientName,
          avatar: '',
          isHost: true,
        )
      ];
    }

    final list = <({String id, String name, String avatar, bool isHost})>[
      (
        id: room.host.id,
        name: room.host.name,
        avatar: room.host.avatar,
        isHost: true,
      ),
    ];
    final seen = <String>{room.host.id};
    for (final seat in room.seats) {
      final occ = seat.occupant;
      if (occ != null && !seen.contains(occ.id)) {
        seen.add(occ.id);
        list.add((
          id: occ.id,
          name: occ.name,
          avatar: occ.avatar,
          isHost: false,
        ));
      }
    }
    return list;
  }

  void _openMyBag() {
    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MyBagScreen()),
    );
  }

  Future<void> _handleSendGift(AppState appState, GiftModel? activeGift) async {
    if (activeGift == null) return;
    final totalCost = activeGift.coinsPrice * _selectedQuantity;

    if (appState.effectiveCoins < totalCost) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Insufficient coins! Needs $totalCost 🪙, you have ${appState.effectiveCoins} 🪙.',
          ),
          backgroundColor: const Color(0xFFEF4444),
          action: SnackBarAction(
            label: 'Recharge',
            textColor: Colors.white,
            onPressed: () {
              Navigator.pop(context);
              widget.onRechargeRequest();
            },
          ),
        ),
      );
      return;
    }

    final int nextStreak = (_comboGiftId == activeGift.id)
        ? (_comboCount + _selectedQuantity)
        : _selectedQuantity;
    // Strict per-gift Premium Combo gating: never request premium aura if disabled on catalog item.
    final bool comboRequested =
        activeGift.premiumComboEffect && nextStreak >= 10;

    final success = await appState.sendGift(
      activeGift,
      _selectedRecipientName,
      targetRecipientId: _selectedRecipientId,
      quantity: _selectedQuantity,
      comboRequested: comboRequested,
      comboCount: nextStreak,
    );

    if (!mounted) return;

    if (success) {
      setState(() {
        _comboGiftId = activeGift.id;
        _comboCount = nextStreak;
      });
      _comboTimer?.cancel();
      _comboTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) {
          setState(() {
            _comboCount = 0;
            _comboGiftId = null;
          });
        }
      });
    } else {
      final errMsg =
          appState.lastGiftError ?? 'Unable to send ${activeGift.name}. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errMsg),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final userCoins = appState.effectiveCoins;
    final displayedGifts = _getDisplayedGifts(appState);
    final recipients = _getRecipients(appState);

    GiftModel? selectedGift = _selectedGift;
    if (selectedGift != null && !displayedGifts.any((g) => g.id == selectedGift!.id)) {
      selectedGift = displayedGifts.isNotEmpty ? displayedGifts.first : null;
    } else if (selectedGift == null && displayedGifts.isNotEmpty) {
      selectedGift = displayedGifts.first;
    }

    final isComboForSelected =
        _comboCount > 0 && selectedGift != null && _comboGiftId == selectedGift.id;
    final isPremiumCombo =
        (selectedGift?.premiumComboEffect == true) && isComboForSelected && (_comboCount >= 10);
    final recoverableActions = appState.recoverableGiftActions;

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF140F2D),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: Color(0xFF8A2BE2), width: 1.2)),
      ),
      padding: EdgeInsets.only(
        left: 14,
        right: 14,
        top: 12,
        bottom: MediaQuery.of(context).padding.bottom + 12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Wrap header controls on compact screens instead of overflowing.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.card_giftcard_rounded,
                    color: Color(0xFFF59E0B),
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(
                      'Send to $_selectedRecipientName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),

              // Combo celebration indicator (premium aura only when enabled by catalog).
              if (isComboForSelected)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: isPremiumCombo
                        ? const LinearGradient(
                            colors: [Color(0xFFFF2E93), Color(0xFFF59E0B)],
                          )
                        : const LinearGradient(
                            colors: [Color(0xFF8A2BE2), Color(0xFF00E5FF)],
                          ),
                    boxShadow: [
                      BoxShadow(
                        color: (isPremiumCombo
                                ? const Color(0xFFFF2E93)
                                : const Color(0xFF8A2BE2))
                            .withValues(alpha: 0.6),
                        blurRadius: isPremiumCombo ? 10 : 6,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isPremiumCombo ? '🔥' : '⚡',
                        style: const TextStyle(fontSize: 10),
                      ),
                      const SizedBox(width: 2),
                      Text(
                        'x$_comboCount COMBO',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),

              // Coin balance pill and recharge shortcut.
              GestureDetector(
                onTap: () {
                  Navigator.pop(context);
                  widget.onRechargeRequest();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1742),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFF59E0B)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 100),
                        child: Text(
                          '🪙 $userCoins',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFF59E0B),
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.add_circle_rounded,
                        color: Color(0xFFF59E0B),
                        size: 14,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Recipient Selector Strip (when multiple occupants are on stage)
          if (recipients.length > 1) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 28,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: recipients.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (ctx, idx) {
                  final rec = recipients[idx];
                  final isRecSelected = _selectedRecipientId == rec.id;
                  return GestureDetector(
                    onTap: () => setState(() {
                      _selectedRecipientId = rec.id;
                      _selectedRecipientName = rec.name;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isRecSelected ? const Color(0xFF2B1C54) : const Color(0xFF1E1742),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isRecSelected ? const Color(0xFF00E5FF) : Colors.white12,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (rec.avatar.isNotEmpty) ...[
                            CircleAvatar(
                              radius: 8,
                              backgroundImage: NetworkImage(rec.avatar),
                            ),
                            const SizedBox(width: 5),
                          ],
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 112),
                            child: Text(
                              rec.isHost ? '${rec.name} (Host)' : rec.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isRecSelected ? Colors.white : Colors.white70,
                                fontSize: 10,
                                fontWeight: isRecSelected ? FontWeight.bold : FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],

          // Pending recoverable outbox banner (allows manual idempotent retry)
          if (recoverableActions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF332010),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.6)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.sync_problem_rounded, color: Color(0xFFF59E0B), size: 15),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${recoverableActions.length} interrupted gift(s) saved safely for idempotent retry.',
                      style: const TextStyle(color: Colors.amberAccent, fontSize: 10),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: appState.isSendingGift
                        ? null
                        : () => appState.retryRecoverableGiftAction(recoverableActions.first),
                    child: const Text(
                      'Retry',
                      style: TextStyle(
                        color: Color(0xFF00E5FF),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 10),

          // Tab Bar with fixed Gift Bag at the far right
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _tabs.map((tab) {
                      final isSelected = _activeTab == tab;
                      return GestureDetector(
                        onTap: () => setState(() => _activeTab = tab),
                        child: Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: isSelected ? const Color(0xFF8A2BE2) : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected ? const Color(0xFF8A2BE2) : Colors.white12,
                            ),
                          ),
                          child: Text(
                            tab,
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.white60,
                              fontSize: 11,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

              // Fixed Gift Bag button at the far right
              Container(
                margin: const EdgeInsets.only(left: 6),
                child: GestureDetector(
                  onTap: _openMyBag,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1742),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF00E5FF)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.backpack_rounded, color: Color(0xFF00E5FF), size: 14),
                        SizedBox(width: 4),
                        Text(
                          'Bag',
                          style: TextStyle(
                            color: Color(0xFF00E5FF),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Gift Grid with explicit loading, error, and empty states
          SizedBox(
            height: 220,
            child: appState.isLoadingGifts && displayedGifts.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: Color(0xFF8A2BE2), strokeWidth: 2.5),
                        SizedBox(height: 10),
                        Text(
                          'Loading live gift catalog...',
                          style: TextStyle(color: Colors.white54, fontSize: 11),
                        ),
                      ],
                    ),
                  )
                : appState.giftsError != null && displayedGifts.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.cloud_off_rounded, color: Color(0xFFEF4444), size: 28),
                            const SizedBox(height: 6),
                            Text(
                              appState.giftsError!,
                              style: const TextStyle(color: Colors.white70, fontSize: 11),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: appState.refreshGiftCatalog,
                              child: const Text('Retry Catalog'),
                            ),
                          ],
                        ),
                      )
                    : displayedGifts.isEmpty
                        ? const Center(
                            child: Text(
                              'No active gifts available in this category',
                              style: TextStyle(color: Colors.white54, fontSize: 12),
                            ),
                          )
                        : GridView.builder(
                            itemCount: displayedGifts.length,
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                              childAspectRatio: 0.84,
                            ),
                            itemBuilder: (ctx, index) {
                              final gift = displayedGifts[index];
                              final isSelected = selectedGift?.id == gift.id;

                              return GestureDetector(
                                onTap: () => setState(() => _selectedGift = gift),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFF261D52)
                                        : const Color(0xFF1A133A),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isSelected
                                          ? const Color(0xFFF59E0B)
                                          : Colors.white12,
                                      width: isSelected ? 1.8 : 1,
                                    ),
                                    boxShadow: isSelected
                                        ? [
                                            BoxShadow(
                                              color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                                              blurRadius: 8,
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Stack(
                                    children: [
                                      Center(
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            _buildGiftGlyph(gift),
                                            const SizedBox(height: 4),
                                            Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 2),
                                              child: Text(
                                                gift.name,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '🪙 ${gift.coinsPrice}',
                                              style: const TextStyle(
                                                color: Color(0xFFF59E0B),
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (gift.premiumComboEffect)
                                        Positioned(
                                          top: 4,
                                          right: 4,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 3.5, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFF2E93).withValues(alpha: 0.85),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              '🔥',
                                              style: TextStyle(fontSize: 7.5),
                                            ),
                                          ),
                                        ),
                                      if (gift.isLucky)
                                        Positioned(
                                          top: 4,
                                          left: 4,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 3.5, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF10B981).withValues(alpha: 0.9),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              '🍀',
                                              style: TextStyle(fontSize: 7.5),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),

          if (selectedGift != null && selectedGift.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              selectedGift.description,
              style: const TextStyle(color: Colors.white54, fontSize: 10),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],

          const SizedBox(height: 10),

          // Bottom Action Bar: Quantity Selector + Send Button
          Row(
            children: [
              // Quantity Selectors (x1, x5, x10, x99)
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1742),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                padding: const EdgeInsets.all(2),
                child: Row(
                  children: _quantityOptions.map((qty) {
                    final isSel = _selectedQuantity == qty;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedQuantity = qty),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSel ? const Color(0xFF8A2BE2) : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'x$qty',
                          style: TextStyle(
                            color: isSel ? Colors.white : Colors.white70,
                            fontSize: 11,
                            fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(width: 10),

              // Total Cost Preview
              if (selectedGift != null)
                Expanded(
                  child: Text(
                    'Total: ${selectedGift.coinsPrice * _selectedQuantity} 🪙',
                    style: const TextStyle(
                      color: Color(0xFFF59E0B),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.right,
                  ),
                )
              else
                const Spacer(),

              const SizedBox(width: 10),

              // Send Button
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF2E93),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 4,
                ),
                onPressed: (appState.isSendingGift || selectedGift == null)
                    ? null
                    : () => _handleSendGift(appState, selectedGift),
                child: appState.isSendingGift
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text(
                        'Send',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGiftGlyph(GiftModel gift) {
    final url = gift.iconUrl.trim();
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return Image.network(
        url,
        width: 30,
        height: 30,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Text(gift.icon, style: const TextStyle(fontSize: 26)),
      );
    }
    return Text(gift.icon, style: const TextStyle(fontSize: 26));
  }
}
