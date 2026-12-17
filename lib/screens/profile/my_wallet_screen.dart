import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../providers/app_state.dart';

/// Dedicated full-screen wallet overview. The recharge flow remains responsible
/// for all balance mutations and Google Play purchase verification.
class MyWalletScreen extends StatelessWidget {
  final VoidCallback onRecharge;

  const MyWalletScreen({super.key, required this.onRecharge});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppState>().currentUser;
    return Scaffold(
      backgroundColor: const Color(0xFF0F0C20),
      appBar: AppBar(
        backgroundColor: const Color(0xFF140F2D),
        title: const Text(
          'My Wallet',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF174C39),
                    Color(0xFF102B2D),
                    Color(0xFF17133D),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: const Color(0xFF10B981).withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TOTAL WALLET BALANCE',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Icon(
                        Icons.monetization_on_rounded,
                        color: Color(0xFFFBBF24),
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${user.coins}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const Text(
                              'Coins',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.diamond_rounded,
                        color: Color(0xFF67E8F9),
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${user.diamonds}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const Text(
                              'Diamonds',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: onRecharge,
                icon: const Icon(Icons.add_card_rounded),
                label: const Text(
                  'Recharge Wallet',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF8A2BE2),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Wallet Information',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 10),
            _infoTile(
              Icons.security_rounded,
              'Secure balance',
              'Coin and diamond changes are handled by server-verified wallet operations.',
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Recent Transactions',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                Text(
                  'Latest 30',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.55),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _transactionHistory(user.id),
          ],
        ),
      ),
    );
  }

  Widget _transactionHistory(String userId) {
    final cleanUserId = userId.trim();
    if (cleanUserId.isEmpty) {
      return _historyNotice(
        Icons.lock_outline_rounded,
        'Sign in to view your wallet history.',
      );
    }

    final historyStream = FirebaseFirestore.instance
        .collection('users')
        .doc(cleanUserId)
        .collection('transactions')
        .orderBy('timestamp', descending: true)
        .limit(30)
        .snapshots();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: historyStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _historyNotice(
            Icons.error_outline_rounded,
            'Wallet history is temporarily unavailable. Your balance is not affected.',
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return _historyNotice(
            Icons.hourglass_top_rounded,
            'Loading your secure wallet history…',
          );
        }

        final documents = snapshot.data?.docs ?? const [];
        if (documents.isEmpty) {
          return _historyNotice(
            Icons.receipt_long_rounded,
            'No wallet transactions yet. Your verified recharges and coin activity will appear here.',
          );
        }

        return Column(
          children: documents
              .map((document) => _transactionTile(context, document.data()))
              .toList(growable: false),
        );
      },
    );
  }

  Widget _transactionTile(
    BuildContext context,
    Map<String, dynamic> data,
  ) {
    final type = (data['type'] ?? 'wallet_activity')
        .toString()
        .trim()
        .toLowerCase();
    final coinsAmount = data['coinsAmount'] is num
        ? (data['coinsAmount'] as num).toInt()
        : 0;
    final diamondsAmount = data['diamondsAmount'] is num
        ? (data['diamondsAmount'] as num).toInt()
        : 0;
    final description = (data['description'] ?? '')
        .toString()
        .trim();
    final title = switch (type) {
      'recharge' => 'Coin recharge',
      'gift_sent' => 'Gift sent',
      'lucky_win' => 'Lucky reward',
      'vip_purchase' => 'VIP purchase',
      'store_purchase' => 'Store purchase',
      _ => 'Wallet activity',
    };
    final icon = switch (type) {
      'recharge' => Icons.add_card_rounded,
      'gift_sent' => Icons.card_giftcard_rounded,
      'lucky_win' => Icons.casino_rounded,
      'vip_purchase' => Icons.workspace_premium_rounded,
      'store_purchase' => Icons.shopping_bag_rounded,
      _ => Icons.receipt_long_rounded,
    };
    final amountColor = coinsAmount > 0 || diamondsAmount > 0
        ? const Color(0xFF34D399)
        : coinsAmount < 0 || diamondsAmount < 0
            ? const Color(0xFFFCA5A5)
            : Colors.white70;
    final amountParts = <String>[];
    if (coinsAmount != 0) {
      amountParts.add(
        '${coinsAmount > 0 ? '+' : ''}${coinsAmount} coins',
      );
    }
    if (diamondsAmount != 0) {
      amountParts.add(
        '${diamondsAmount > 0 ? '+' : ''}${diamondsAmount} diamonds',
      );
    }
    final amountLabel = amountParts.isEmpty
        ? 'Recorded'
        : amountParts.join(' · ');

    final rawTimestamp = data['timestamp'];
    final transactionDate = rawTimestamp is Timestamp
        ? rawTimestamp.toDate()
        : rawTimestamp is DateTime
            ? rawTimestamp
            : null;
    final dateLabel = transactionDate == null
        ? 'Date pending'
        : '${MaterialLocalizations.of(context).formatMediumDate(transactionDate)} · '
            '${TimeOfDay.fromDateTime(transactionDate).format(context)}';

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1742),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFF8A2BE2).withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: const Color(0xFFD8B4FE), size: 20),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description.isEmpty ? 'Wallet transaction' : description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  dateLabel,
                  style: const TextStyle(color: Colors.white38, fontSize: 10),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              amountLabel,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: amountColor,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _historyNotice(IconData icon, String message) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1742),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFC4B5FD), size: 21),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoTile(IconData icon, String title, String description) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1742),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF00E5FF), size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
