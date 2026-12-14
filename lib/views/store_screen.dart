import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/store_item_model.dart';
import '../models/wallet_model.dart';
import '../providers/app_state.dart';
import '../services/gift_service.dart';
import '../services/room_backend_api.dart';
import '../services/store_service.dart';
import '../services/wallet_service.dart';

/// Tabbed Outfit Store screen supporting Avatar Frames, Chat Bubbles, and Entry Effects
/// backed by server-authoritative Cloudflare Worker APIs and live `/users` inventory sync.
class StoreScreen extends StatefulWidget {
  final StoreService? storeService;
  final WalletService? walletService;

  const StoreScreen({
    super.key,
    this.storeService,
    this.walletService,
  });

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final StoreService _storeService;
  late final WalletService _walletService;

  String? _busyItemId;

  static const List<Map<String, String>> _tabs = [
    {'type': StoreItemTypes.frame, 'label': 'Avatar Frames'},
    {'type': StoreItemTypes.bubble, 'label': 'Chat Bubbles'},
    {'type': StoreItemTypes.entryEffect, 'label': 'Entry Effects'},
  ];

  @override
  void initState() {
    super.initState();
    _storeService = widget.storeService ?? StoreService();
    _walletService = widget.walletService ?? WalletService();
    _tabController = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _handlePurchase(String userId, StoreItemModel item) async {
    if (_busyItemId != null) return;
    setState(() => _busyItemId = item.itemId);
    final attemptKey = GiftService.generateClientUuid();

    try {
      final success = await _storeService.purchaseItem(
        userId: userId,
        item: item,
        idempotencyKey: attemptKey,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: success
              ? const Color(0xFF10B981)
              : const Color(0xFFEF4444),
          content: Text(
            success
                ? 'Purchased ${item.itemName} for ${item.durationDays} days!'
                : 'Insufficient Coins (${item.price} required).',
          ),
        ),
      );
    } on RoomBackendException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFEF4444),
          content: Text(e.message.isNotEmpty ? e.message : 'Purchase failed: ${e.code}'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFEF4444),
          content: Text('Purchase failed: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyItemId = null);
    }
  }

  Future<void> _handleEquip(
    String userId,
    StoreItemModel item,
    bool isEquipped,
  ) async {
    if (_busyItemId != null) return;
    setState(() => _busyItemId = item.itemId);

    try {
      final targetItemId = isEquipped
          ? (item.itemType == StoreItemTypes.frame
              ? 'default_frame'
              : (item.itemType == StoreItemTypes.bubble ? 'default_bubble' : ''))
          : item.itemId;

      await _storeService.equipItem(
        userId: userId,
        itemId: targetItemId,
        itemType: item.itemType,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E1742),
          content: Text(
            isEquipped
                ? 'Unequipped ${item.itemName}'
                : 'Equipped ${item.itemName}!',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFEF4444),
          content: Text('Failed to equip: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyItemId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final userId = appState.currentUser.id;

    return Scaffold(
      backgroundColor: const Color(0xFF0D0A1C),
      appBar: AppBar(
        backgroundColor: const Color(0xFF140F2D),
        elevation: 0,
        title: const Text(
          'Outfit & Frame Store',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 18,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: StreamBuilder<WalletModel>(
                stream: _walletService.streamWallet(userId),
                builder: (context, snapshot) {
                  final coins = snapshot.data?.coinBalance ?? 0;
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1742),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.monetization_on_rounded,
                          color: Color(0xFFF59E0B),
                          size: 15,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$coins',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF00E5FF),
          indicatorWeight: 3,
          labelColor: const Color(0xFF00E5FF),
          unselectedLabelColor: Colors.white60,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
          tabs: _tabs.map((t) => Tab(text: t['label'])).toList(),
        ),
      ),
      body: StreamBuilder<UserInventoryModel>(
        stream: _storeService.streamUserInventory(userId),
        builder: (context, invSnap) {
          final inventory = invSnap.data ?? UserInventoryModel.empty(userId);

          return TabBarView(
            controller: _tabController,
            children: _tabs.map((tab) {
              final itemType = tab['type']!;
              return StreamBuilder<List<StoreItemModel>>(
                stream: _storeService.streamStoreItems(itemType: itemType),
                builder: (context, itemsSnap) {
                  if (itemsSnap.connectionState == ConnectionState.waiting &&
                      !itemsSnap.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(color: Color(0xFF8A2BE2)),
                    );
                  }

                  final items = itemsSnap.data ?? const <StoreItemModel>[];
                  if (items.isEmpty) {
                    return const Center(
                      child: Text(
                        'No items available in this category yet.',
                        style: TextStyle(color: Colors.white54),
                      ),
                    );
                  }

                  return GridView.builder(
                    padding: const EdgeInsets.all(14),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.74,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final isOwned = inventory.ownsItem(item.itemId);
                      final isEquipped =
                          (item.itemType == StoreItemTypes.frame &&
                                  inventory.activeFrameId == item.itemId) ||
                              (item.itemType == StoreItemTypes.bubble &&
                                  inventory.activeBubbleId == item.itemId) ||
                              (item.itemType == StoreItemTypes.entryEffect &&
                                  inventory.activeEntryEffectId == item.itemId);
                      final expiry = inventory.expiryFor(item.itemId);
                      final daysLeft = expiry != null
                          ? expiry.difference(DateTime.now()).inDays.clamp(0, 9999)
                          : null;
                      final isBusy = _busyItemId == item.itemId;

                      return _StoreItemCard(
                        item: item,
                        isOwned: isOwned,
                        isEquipped: isEquipped,
                        daysLeft: daysLeft,
                        isBusy: isBusy,
                        onBuy: () => _handlePurchase(userId, item),
                        onToggleEquip: () =>
                            _handleEquip(userId, item, isEquipped),
                      );
                    },
                  );
                },
              );
            }).toList(),
          );
        },
      ),
    );
  }
}

class _StoreItemCard extends StatelessWidget {
  final StoreItemModel item;
  final bool isOwned;
  final bool isEquipped;
  final int? daysLeft;
  final bool isBusy;
  final VoidCallback onBuy;
  final VoidCallback onToggleEquip;

  const _StoreItemCard({
    required this.item,
    required this.isOwned,
    required this.isEquipped,
    required this.daysLeft,
    required this.isBusy,
    required this.onBuy,
    required this.onToggleEquip,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Color(item.primaryColorValue);
    final secondary = Color(item.secondaryColorValue);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF140F2D),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isEquipped
              ? const Color(0xFF00E5FF)
              : primary.withValues(alpha: 0.35),
          width: isEquipped ? 1.8 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${item.durationDays}d',
                  style: TextStyle(
                    color: primary,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (isEquipped)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'ACTIVE',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),

          // Preview Visual
          Expanded(
            child: Center(
              child: item.itemType == StoreItemTypes.bubble
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            primary.withValues(alpha: 0.35),
                            secondary.withValues(alpha: 0.25),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: primary, width: 1.5),
                      ),
                      child: Text(
                        '${item.badgeEmoji} Hi Stage!',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    )
                  : Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(colors: [primary, secondary]),
                        boxShadow: [
                          BoxShadow(
                            color: primary.withValues(alpha: 0.45),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          item.badgeEmoji,
                          style: const TextStyle(fontSize: 28),
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 8),

          Text(
            item.itemName,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            isOwned && daysLeft != null
                ? 'Expires in $daysLeft days'
                : '${item.price} Coins',
            style: TextStyle(
              color: isOwned ? const Color(0xFF34D399) : const Color(0xFFF59E0B),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),

          SizedBox(
            width: double.infinity,
            height: 34,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: isOwned
                    ? (isEquipped
                        ? const Color(0xFF2D1B4E)
                        : const Color(0xFF00E5FF))
                    : const Color(0xFF8A2BE2),
                foregroundColor:
                    isOwned && !isEquipped ? Colors.black : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: EdgeInsets.zero,
              ),
              onPressed: isBusy ? null : (isOwned ? onToggleEquip : onBuy),
              child: isBusy
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      isOwned ? (isEquipped ? 'Unequip' : 'Equip') : 'Buy',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 11.5,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
