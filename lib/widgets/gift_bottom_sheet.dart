import 'package:material_ui/material_ui.dart';
import '../models/gift_model.dart';
import '../models/wallet_model.dart';
import '../services/couple_service.dart';
import '../services/gift_service.dart';
import '../services/wallet_service.dart';
import '../screens/modals/wallet_recharge_sheet.dart';

/// Modal bottom sheet for atomic virtual gift sending backed by [WalletService].
class GiftBottomSheet extends StatefulWidget {
  final String senderId;
  final String receiverId;
  final String roomId;
  final String receiverName;
  final VoidCallback? onTopUpPressed;
  final WalletService? walletService;
  final CoupleService? coupleService;
  final void Function(GiftModel gift)? onGiftSent;

  const GiftBottomSheet({
    super.key,
    required this.senderId,
    required this.receiverId,
    required this.roomId,
    this.receiverName = 'Host',
    this.onTopUpPressed,
    this.walletService,
    this.coupleService,
    this.onGiftSent,
  });

  /// Convenience helper to present the [GiftBottomSheet].
  static Future<void> show(
    BuildContext context, {
    required String senderId,
    required String receiverId,
    required String roomId,
    String receiverName = 'Host',
    VoidCallback? onTopUpPressed,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GiftBottomSheet(
        senderId: senderId,
        receiverId: receiverId,
        roomId: roomId,
        receiverName: receiverName,
        onTopUpPressed: onTopUpPressed,
      ),
    );
  }

  @override
  State<GiftBottomSheet> createState() => _GiftBottomSheetState();
}

class _GiftBottomSheetState extends State<GiftBottomSheet> {
  final List<String> _categories = const <String>[
    'All',
    'Popular',
    'Luxury',
    'Lucky',
    'Country',
    'CP',
    'Customize',
  ];
  String _activeCategory = 'All';

  late final WalletService _walletService;
  GiftModel? _selectedGift;
  bool _isSending = false;
  int _optimisticCoinDelta = 0;
  int? _expectedPostTxBalance;

  @override
  void initState() {
    super.initState();
    _walletService = widget.walletService ?? WalletService();
    _selectedGift = defaultGifts.isNotEmpty ? defaultGifts.first : null;
  }

  void _handleTopUp() {
    if (widget.onTopUpPressed != null) {
      Navigator.pop(context);
      widget.onTopUpPressed!();
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const WalletRechargeSheet(),
    );
  }

  Future<void> _handleSendGift(int displayedBalance, int rawStreamBalance) async {
    final gift = _selectedGift;
    if (gift == null || _isSending) return;

    if (displayedBalance < gift.coinPrice) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Insufficient balance: need ${gift.coinPrice} coins, you have $displayedBalance.',
          ),
          backgroundColor: const Color(0xFFEF4444),
          action: SnackBarAction(
            label: 'Top Up',
            textColor: Colors.white,
            onPressed: _handleTopUp,
          ),
        ),
      );
      return;
    }

    // Optimistic UI update: deduct coins immediately before Firestore confirmation
    setState(() {
      _isSending = true;
      _optimisticCoinDelta -= gift.coinPrice;
      _expectedPostTxBalance = rawStreamBalance - gift.coinPrice;
    });

    final attemptIdempotencyKey = GiftService.generateClientUuid();

    try {
      final success = await _walletService.sendVirtualGift(
        senderId: widget.senderId,
        receiverId: widget.receiverId,
        gift: gift,
        roomId: widget.roomId,
        receiverName: widget.receiverName,
        idempotencyKey: attemptIdempotencyKey,
      );

      if (!mounted) return;

      if (!success) {
        // Rollback optimistic deduction when transaction returns false
        setState(() {
          _optimisticCoinDelta += gift.coinPrice;
          _expectedPostTxBalance = null;
          _isSending = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Insufficient coin balance — balance restored.'),
            backgroundColor: Color(0xFFEF4444),
          ),
        );
        return;
      }

      // Worker /v1/gifts/send updates active couple intimacy atomically inside the transaction.
      widget.onGiftSent?.call(gift);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sent ${gift.giftName} (${gift.coinPrice} coins) to ${widget.receiverName}!',
          ),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      // Rollback optimistic deduction cleanly on network/transaction failure
      setState(() {
        _optimisticCoinDelta += gift.coinPrice;
        _expectedPostTxBalance = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Failed to send gift (reverted): ${e.toString().replaceAll('Exception: ', '')}',
          ),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.72,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF140F2D),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: Color(0xFF8A2BE2), width: 1.2),
        ),
      ),
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),

          // Header
          Row(
            children: [
              const Icon(Icons.card_giftcard_rounded,
                  color: Color(0xFFF59E0B), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Send Gift to ${widget.receiverName}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white54),
                onPressed: () => Navigator.pop(context),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Category Tabs
          SizedBox(
            height: 28,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final isActive = _activeCategory == cat;
                return GestureDetector(
                  onTap: () => setState(() => _activeCategory = cat),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isActive ? const Color(0xFF8A2BE2) : Colors.white10,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      cat,
                      style: TextStyle(
                        color: isActive ? Colors.white : Colors.white70,
                        fontSize: 11,
                        fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),

          // Responsive Gift Grid
          Expanded(
            child: StreamBuilder<List<GiftModel>>(
              stream: _walletService.streamGifts(),
              initialData: defaultGifts,
              builder: (context, snapshot) {
                final rawGifts = (snapshot.data ?? defaultGifts)
                    .where((g) => !g.isArchived && g.isActive)
                    .toList();
                final gifts = _activeCategory == 'All'
                    ? rawGifts
                    : rawGifts
                        .where((g) =>
                            g.category.toLowerCase() ==
                            _activeCategory.toLowerCase())
                        .toList();
                if (gifts.isEmpty) {
                  return const Center(
                    child: Text(
                      'No virtual gifts available right now.',
                      style: TextStyle(color: Colors.white54),
                    ),
                  );
                }

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final crossAxisCount = constraints.maxWidth >= 480 ? 4 : 3;
                    return GridView.builder(
                      itemCount: gifts.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 0.92,
                      ),
                      itemBuilder: (context, index) {
                        final gift = gifts[index];
                        final isSelected = _selectedGift?.giftId == gift.giftId;

                        return GestureDetector(
                          onTap: () => setState(() => _selectedGift = gift),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFF2B1C54)
                                  : const Color(0xFF1E1742),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isSelected
                                    ? const Color(0xFF00E5FF)
                                    : Colors.white12,
                                width: isSelected ? 1.8 : 1,
                              ),
                            ),
                            child: Stack(
                              children: [
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Center(
                                        child: _GiftIconPreview(gift: gift),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      gift.giftName,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.monetization_on_rounded,
                                          color: Color(0xFFF59E0B),
                                          size: 12,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          '${gift.coinPrice}',
                                          style: const TextStyle(
                                            color: Color(0xFFF59E0B),
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                if (gift.premiumComboEffect)
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFF2E93)
                                            .withValues(alpha: 0.85),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text('🔥',
                                          style: TextStyle(fontSize: 8)),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),

          if (_selectedGift != null && _selectedGift!.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _selectedGift!.description,
              style: const TextStyle(color: Colors.white54, fontSize: 10),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],

          const SizedBox(height: 12),

          // Live Wallet Balance (with instant optimistic delta & stream reconciliation)
          StreamBuilder<WalletModel>(
            stream: _walletService.streamWallet(widget.senderId),
            initialData: WalletModel.empty(widget.senderId),
            builder: (context, walletSnap) {
              final wallet = walletSnap.data ?? WalletModel.empty(widget.senderId);
              if (!_isSending &&
                  _expectedPostTxBalance != null &&
                  wallet.coinBalance <= _expectedPostTxBalance!) {
                // Firestore stream caught up with confirmed deduction
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    setState(() {
                      _optimisticCoinDelta = 0;
                      _expectedPostTxBalance = null;
                    });
                  }
                });
              }
              final effectiveBalance =
                  (wallet.coinBalance + _optimisticCoinDelta).clamp(0, 1 << 60);

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1742),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white10),
                ),
                child: Row(
                  children: [
                    // Live / optimistic coin balance
                    const Icon(
                      Icons.account_balance_wallet_rounded,
                      color: Color(0xFFF59E0B),
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Coin Balance',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white54, fontSize: 10),
                          ),
                          Text(
                            '$effectiveBalance',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Placeholder Top-Up action button
                    TextButton(
                      onPressed: _handleTopUp,
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF00E5FF),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        'Top Up +',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),

                    const Spacer(),

                    // Send Gift button with loading state
                    ElevatedButton(
                      onPressed: (_selectedGift == null || _isSending)
                          ? null
                          : () => _handleSendGift(effectiveBalance, wallet.coinBalance),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF2E93),
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.white12,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 10),
                      ),
                      child: _isSending
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Send',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _GiftIconPreview extends StatelessWidget {
  final GiftModel gift;

  const _GiftIconPreview({required this.gift});

  @override
  Widget build(BuildContext context) {
    final url = gift.iconUrl.trim();
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return Image.network(
        url,
        width: 40,
        height: 40,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Text(
          gift.icon.isNotEmpty ? gift.icon : '🎁',
          style: const TextStyle(fontSize: 30),
        ),
      );
    }
    return Text(
      gift.icon.isNotEmpty ? gift.icon : '🎁',
      style: const TextStyle(fontSize: 30),
    );
  }
}
