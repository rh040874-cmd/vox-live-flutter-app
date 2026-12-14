import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../providers/app_state.dart';
import '../../services/inventory_service.dart';
import '../../views/store_screen.dart';

class MyBagScreen extends StatefulWidget {
  const MyBagScreen({super.key});

  @override
  State<MyBagScreen> createState() => _MyBagScreenState();
}

class _MyBagScreenState extends State<MyBagScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final InventoryService _inventoryService = InventoryService();
  final List<String> _categories = ['All', 'Frames', 'Entry Effects', 'Vehicles', 'Chat Bubbles'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _categories.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _mapCategoryKey(int index) {
    switch (index) {
      case 1:
        return 'frame';
      case 2:
        return 'effect';
      case 3:
        return 'vehicle';
      case 4:
        return 'bubble';
      default:
        return 'all';
    }
  }

  bool _isItemExpired(Map<String, dynamic> item) {
    if (item['expiresAt'] == null) return false;
    final exp = item['expiresAt'];
    DateTime? expDate;
    if (exp is DateTime) {
      expDate = exp;
    } else if (exp.runtimeType.toString().contains('Timestamp')) {
      expDate = exp.toDate();
    }
    if (expDate == null) return false;
    return DateTime.now().isAfter(expDate);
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
          'My Bag',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'Open Outfit Store',
            icon: const Icon(Icons.storefront_rounded, color: Color(0xFF00E5FF)),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const StoreScreen()),
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: const Color(0xFF8A2BE2),
          indicatorWeight: 3,
          labelColor: const Color(0xFF8A2BE2),
          unselectedLabelColor: Colors.white54,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: _categories.map((c) => Tab(text: c)).toList(),
        ),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _inventoryService.streamFullInventory(userId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF8A2BE2)),
            );
          }

          final allItems = snapshot.data ?? [];

          return TabBarView(
            controller: _tabController,
            children: List.generate(_categories.length, (catIdx) {
              final catKey = _mapCategoryKey(catIdx);
              final filteredItems = catKey == 'all'
                  ? allItems
                  : allItems.where((it) {
                      final cat = (it['category'] as String?)?.toLowerCase() ?? '';
                      return cat == catKey || (catKey == 'effect' && cat.contains('effect'));
                    }).toList();

              if (filteredItems.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inventory_2_outlined, size: 64, color: Colors.white.withValues(alpha: 0.2)),
                      const SizedBox(height: 12),
                      Text(
                        'No items in this category',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Acquire frames and effects from the Store or VIP Club.',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 11),
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(14),
                itemCount: filteredItems.length,
                itemBuilder: (context, index) {
                  final item = filteredItems[index];
                  final itemId = item['id'] as String? ?? 'item';
                  final itemName = item['name'] as String? ?? 'Exclusive Outfit Item';
                  final itemCategory = item['category'] as String? ?? 'frame';
                  final adminRole = item['adminRole'] as String?;
                  final durationLabel = item['durationLabel'] as String? ?? 'Permanent';
                  final isExpired = _isItemExpired(item);
                  final normCategory = itemCategory.toLowerCase();
                  final isEquipped =
                      (normCategory == 'frame' && appState.currentUser.avatarFrame == itemId) ||
                      (normCategory == 'vehicle' && appState.currentUser.equippedVehicle == itemId) ||
                      ((normCategory == 'effect' || normCategory == 'entry_effect') &&
                          appState.currentUser.entranceEffect == itemId) ||
                      (normCategory == 'background' && appState.currentUser.equippedBackground == itemId) ||
                      (normCategory == 'bubble' && appState.currentUser.activeBubbleId == itemId);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF140F2D),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isEquipped
                            ? const Color(0xFF8A2BE2)
                            : (isExpired ? Colors.red.withValues(alpha: 0.3) : Colors.white10),
                        width: isEquipped ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        // Item Icon / Thumbnail
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E1742),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: Center(
                            child: Icon(
                              normCategory == 'frame'
                                  ? Icons.filter_vintage_rounded
                                  : (normCategory == 'vehicle'
                                      ? Icons.directions_car_rounded
                                      : (normCategory == 'bubble'
                                          ? Icons.chat_bubble_rounded
                                          : (normCategory == 'background'
                                              ? Icons.wallpaper_rounded
                                              : Icons.auto_awesome_rounded))),
                              color: isEquipped
                                  ? const Color(0xFFF59E0B)
                                  : const Color(0xFF00E5FF),
                              size: 26,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),

                        // Item Details
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      itemName,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  if (adminRole != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF59E0B),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'STAFF GRANT',
                                        style: const TextStyle(
                                          color: Colors.black,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 7.5,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 8,
                                runSpacing: 2,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Duration: $durationLabel',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFF94A3B8),
                                      fontSize: 11,
                                    ),
                                  ),
                                  if (isExpired)
                                    const Text(
                                      '• EXPIRED',
                                      style: TextStyle(
                                        color: Colors.redAccent,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    )
                                  else if (isEquipped)
                                    const Text(
                                      '• EQUIPPED',
                                      style: TextStyle(
                                        color: Color(0xFF10B981),
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // Action Button
                        if (!isExpired)
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isEquipped
                                  ? const Color(0xFF2D1B4E)
                                  : const Color(0xFF8A2BE2),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () async {
                              try {
                                await _inventoryService.toggleEquipOutfit(
                                  userId: userId,
                                  category: itemCategory,
                                  itemId: itemId,
                                  isCurrentlyEquipped: isEquipped,
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: const Color(0xFF1E1742),
                                      content: Text(
                                        isEquipped ? 'Unequipped $itemName' : 'Equipped $itemName',
                                        style: const TextStyle(color: Colors.white),
                                      ),
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: Colors.red.shade900,
                                      content: Text('Failed to update: $e'),
                                    ),
                                  );
                                }
                              }
                            },
                            child: Text(
                              isEquipped ? 'Unequip' : 'Equip',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              );
            }),
          );
        },
      ),
    );
  }
}
