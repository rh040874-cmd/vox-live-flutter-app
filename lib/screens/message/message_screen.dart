import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../providers/app_state.dart';
import '../../services/direct_chat_service.dart';
import '../../theme/vox_theme.dart';

class MessageScreen extends StatefulWidget {
  const MessageScreen({super.key});

  @override
  State<MessageScreen> createState() => _MessageScreenState();
}

class _MessageScreenState extends State<MessageScreen> {
  int _activeTabIndex = 0; // 0 = Notice, 1 = Direct Messages

  final List<Map<String, dynamic>> _notices = const [
    {
      'title': '🌟 Welcome to VOX LIVE Audio Lounges',
      'body': 'Discover 15-seat real-time voice stages, connect with communities worldwide, and experience crystal clear audio lounges.',
      'time': 'Just now',
      'isNew': true,
      'icon': Icons.mic_rounded,
      'color': Color(0xFF00E5FF),
    },
    {
      'title': '👑 VIP Lounge & Outfit Store Live',
      'body': 'Equip avatar frames, entry vehicles, and sound effects to stand out on 15-seat live stages.',
      'time': '2h ago',
      'isNew': true,
      'icon': Icons.workspace_premium_rounded,
      'color': Color(0xFFF59E0B),
    },
    {
      'title': '⚔️ Weekly PK Battle Champions Announced',
      'body': 'Check the Leaderboard to claim exclusive animated frames and entry vehicle rewards.',
      'time': 'Yesterday',
      'isNew': false,
      'icon': Icons.emoji_events_rounded,
      'color': Color(0xFF8A2BE2),
    },
  ];

  final List<Map<String, dynamic>> _messages = [
    {
      'id': 'dm_01',
      'name': 'Ayesha Malik',
      'avatar': 'https://images.unsplash.com/photo-1517841905240-472988babdf9?w=150',
      'lastMsg': 'Thank you for granting me the White Tiger vehicle! It looks incredible! 🔥',
      'time': '12:45',
      'unread': 2,
      'history': [
        {'isMe': false, 'text': 'Hey Rana Husnain! Hope your broadcast went great!'},
        {'isMe': false, 'text': 'Thank you for granting me the White Tiger vehicle! It looks incredible! 🔥'},
      ],
    },
    {
      'id': 'dm_02',
      'name': 'Zayn Shah',
      'avatar': 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150',
      'lastMsg': 'Are we hosting the live poetry session tonight in your room?',
      'time': '10:15',
      'unread': 1,
      'history': [
        {'isMe': true, 'text': 'Salam Zayn! What time are you free for the audio lounge?'},
        {'isMe': false, 'text': 'Are we hosting the live poetry session tonight in your room?'},
      ],
    },
    {
      'id': 'dm_03',
      'name': 'DJ Shadow PK',
      'avatar': 'https://images.unsplash.com/photo-1570295999919-56ceb5ecca61?w=150',
      'lastMsg': 'My audio stream is all setup! Ready for the battle.',
      'time': 'Yesterday',
      'unread': 0,
      'history': [
        {'isMe': false, 'text': 'My audio stream is all setup! Ready for the battle.'},
      ],
    },
  ];

  void _openDirectChatSheet(BuildContext context, Map<String, dynamic> contact) {
    // Clear unread count
    setState(() {
      contact['unread'] = 0;
    });

    final appState = Provider.of<AppState>(context, listen: false);
    final String currentUserId = appState.currentUser.id;
    final String recipientId = contact['id'] as String;
    final String chatId = DirectChatService.getChatId(currentUserId, recipientId);

    // Mark as read in Firestore
    appState.directChatService.markChatAsRead(chatId, currentUserId);

    final TextEditingController textCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final List<Map<String, dynamic>> fallbackHistory = contact['history'] as List<Map<String, dynamic>>;

          void doSend(String rawText) {
            final text = rawText.trim();
            if (text.isEmpty) return;

            setSheetState(() {
              fallbackHistory.add({'isMe': true, 'text': text});
              contact['lastMsg'] = text;
            });
            setState(() {});
            textCtrl.clear();

            appState.directChatService.sendMessage(
              senderId: currentUserId,
              senderName: appState.currentUser.name,
              senderAvatar: appState.currentUser.avatar,
              recipientId: recipientId,
              recipientName: contact['name'] as String,
              text: text,
            );
          }

          return Container(
            height: MediaQuery.of(context).size.height * 0.75,
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFF140F2D),
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: Color(0xFF8A2BE2), width: 1.5)),
            ),
            child: Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundImage: NetworkImage(contact['avatar'] as String),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              contact['name'] as String,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            Row(
                              children: const [
                                Icon(Icons.circle, color: Color(0xFF10B981), size: 8),
                                SizedBox(width: 4),
                                Text('Online in VOX LIVE', style: TextStyle(color: Color(0xFF10B981), fontSize: 10)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white70),
                        onPressed: () => Navigator.pop(sheetCtx),
                      ),
                    ],
                  ),
                ),
                const Divider(color: Colors.white12, height: 1),

                // Real-time Chat Messages Stream
                Expanded(
                  child: StreamBuilder<List<DirectChatMessage>>(
                    stream: appState.directChatService.streamMessages(chatId),
                    builder: (streamCtx, snapshot) {
                      final firestoreMessages = snapshot.data ?? [];

                      // If Firestore has messages, show them in chronological order
                      if (firestoreMessages.isNotEmpty) {
                        final items = firestoreMessages.reversed.toList();
                        return ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          itemCount: items.length,
                          itemBuilder: (ctx, index) {
                            final msg = items[index];
                            final isMe = msg.senderId == currentUserId;

                            return Align(
                              alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.symmetric(vertical: 4),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
                                decoration: BoxDecoration(
                                  color: isMe ? const Color(0xFF8A2BE2) : const Color(0xFF1E1742),
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(16),
                                    topRight: const Radius.circular(16),
                                    bottomLeft: Radius.circular(isMe ? 16 : 4),
                                    bottomRight: Radius.circular(isMe ? 4 : 16),
                                  ),
                                  border: Border.all(
                                    color: isMe ? const Color(0xFFC084FC) : Colors.white10,
                                  ),
                                ),
                                child: Text(
                                  msg.text,
                                  style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.3),
                                ),
                              ),
                            );
                          },
                        );
                      }

                      // Fallback local history when starting initial conversation
                      return ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        itemCount: fallbackHistory.length,
                        itemBuilder: (ctx, index) {
                          final item = fallbackHistory[index];
                          final isMe = item['isMe'] as bool;

                          return Align(
                            alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
                              decoration: BoxDecoration(
                                color: isMe ? const Color(0xFF8A2BE2) : const Color(0xFF1E1742),
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(16),
                                  topRight: const Radius.circular(16),
                                  bottomLeft: Radius.circular(isMe ? 16 : 4),
                                  bottomRight: Radius.circular(isMe ? 4 : 16),
                                ),
                                border: Border.all(
                                  color: isMe ? const Color(0xFFC084FC) : Colors.white10,
                                ),
                              ),
                              child: Text(
                                item['text'] as String,
                                style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.3),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),

                // Bottom Input Bar
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  color: const Color(0xFF0E0B1A),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 40,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E1742),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: TextField(
                            controller: textCtrl,
                            style: const TextStyle(color: Colors.white, fontSize: 13),
                            decoration: const InputDecoration(
                              hintText: 'Type a message...',
                              hintStyle: TextStyle(color: Colors.white38, fontSize: 12),
                              border: InputBorder.none,
                            ),
                            onSubmitted: doSend,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => doSend(textCtrl.text),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [Color(0xFF8A2BE2), Color(0xFFFF2E93)],
                            ),
                          ),
                          child: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final liveNotifs = appState.notifications;

    return Column(
      children: [
        // Sub-tabs: Notice & Message
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFF140F2D),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _activeTabIndex = 0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: _activeTabIndex == 0 ? VoxTheme.primaryPurple : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Notices (${liveNotifs.isNotEmpty ? liveNotifs.length : _notices.length})',
                            style: TextStyle(
                              color: _activeTabIndex == 0 ? Colors.white : const Color(0xFF94A3B8),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (appState.unreadNotificationsCount > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: const BoxDecoration(
                                color: Color(0xFFFF2E93),
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '${appState.unreadNotificationsCount}',
                                style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _activeTabIndex = 1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: _activeTabIndex == 1 ? VoxTheme.primaryPurple : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        'Direct Messages (${_messages.length})',
                        style: TextStyle(
                          color: _activeTabIndex == 1 ? Colors.white : const Color(0xFF94A3B8),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // List View
        Expanded(
          child: _activeTabIndex == 0
              ? (liveNotifs.isNotEmpty
                  ? ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: liveNotifs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (ctx, index) {
                        final notif = liveNotifs[index];
                        return GestureDetector(
                          onTap: () {
                            if (!notif.isRead) {
                              appState.markNotificationAsRead(notif.id);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: notif.isRead ? const Color(0xFF140F2D) : const Color(0xFF1E1538),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: notif.isRead ? Colors.white10 : const Color(0xFFFF2E93),
                                width: notif.isRead ? 1 : 1.5,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF8A2BE2).withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    notif.type == 'follow'
                                        ? Icons.person_add_rounded
                                        : notif.type == 'gift'
                                            ? Icons.card_giftcard_rounded
                                            : Icons.notifications_rounded,
                                    color: const Color(0xFF00E5FF),
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            notif.title,
                                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                          ),
                                          if (!notif.isRead)
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: const BoxDecoration(
                                                color: Color(0xFFFF2E93),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        notif.body,
                                        style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 11, height: 1.3),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: _notices.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (ctx, index) {
                        final notice = _notices[index];
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF140F2D),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.white10),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: (notice['color'] as Color).withValues(alpha: 0.2),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  notice['icon'] as IconData,
                                  color: notice['color'] as Color,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          notice['title'] as String,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                        Text(
                                          notice['time'] as String,
                                          style: const TextStyle(
                                            color: Color(0xFF64748B),
                                            fontSize: 10,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      notice['body'] as String,
                                      style: const TextStyle(
                                        color: Color(0xFFCBD5E1),
                                        fontSize: 11,
                                        height: 1.3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ))
              : ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: _messages.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (ctx, index) {
                    final msg = _messages[index];
                    return GestureDetector(
                      onTap: () => _openDirectChatSheet(context, msg),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF140F2D),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundImage: NetworkImage(msg['avatar'] as String),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        msg['name'] as String,
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                      ),
                                      Text(
                                        msg['time'] as String,
                                        style: const TextStyle(color: Color(0xFF64748B), fontSize: 10),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    msg['lastMsg'] as String,
                                    style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            if ((msg['unread'] as int) > 0)
                              Container(
                                margin: const EdgeInsets.only(left: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: VoxTheme.roseBadge,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${msg['unread']}',
                                  style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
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
    );
  }
}
