import 'dart:async';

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
  int _activeTabIndex = 0; // 0 = Notices, 1 = Direct Messages

  final List<Map<String, dynamic>> _notices = const [
    {
      'title': '🌟 Welcome to VOX LIVE Audio Lounges',
      'body': 'Discover live voice stages, connect with communities worldwide, and enjoy real-time conversations.',
      'time': 'Just now',
      'icon': Icons.mic_rounded,
      'color': Color(0xFF00E5FF),
    },
    {
      'title': '👑 VIP Lounge & Outfit Store',
      'body': 'Equip avatar frames, entry effects, and room accessories to personalize your presence.',
      'time': '2h ago',
      'icon': Icons.workspace_premium_rounded,
      'color': Color(0xFFF59E0B),
    },
    {
      'title': '⚔️ Community Updates',
      'body': 'Visit the room leaderboard to see the latest community activity and rewards.',
      'time': 'Yesterday',
      'icon': Icons.emoji_events_rounded,
      'color': Color(0xFF8A2BE2),
    },
  ];

  String _currentUid(AppState appState) =>
      appState.firebaseUser?.uid ?? appState.currentUser.id;

  DirectMessageContact? _contactFromConversation(
    DirectChatConversation conversation,
    String currentUid,
  ) {
    final otherUid = conversation.participants
        .where((uid) => uid != currentUid)
        .firstWhere((uid) => uid.trim().isNotEmpty, orElse: () => '');
    if (otherUid.isEmpty) return null;

    final rawDetails = conversation.participantDetails?[otherUid];
    final details = rawDetails is Map
        ? Map<String, dynamic>.from(rawDetails)
        : const <String, dynamic>{};

    return DirectMessageContact(
      userId: otherUid,
      name: (details['name'] as String? ?? '').trim().isNotEmpty
          ? (details['name'] as String).trim()
          : 'VOX User',
      avatar: (details['avatar'] as String? ?? '').trim(),
    );
  }

  String _formatTime(DateTime time) {
    final local = time.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final suffix = local.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $suffix';
  }

  Future<void> _openDirectChatSheet(
    BuildContext context,
    DirectMessageContact contact,
  ) async {
    final appState = Provider.of<AppState>(context, listen: false);
    final currentUserId = _currentUid(appState);
    if (currentUserId.isEmpty || currentUserId == 'guest') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in before sending messages.')),
      );
      return;
    }
    if (contact.userId == currentUserId) return;

    final chatId = DirectChatService.getChatId(currentUserId, contact.userId);
    final textController = TextEditingController();

    // Create the parent conversation before opening its child message stream.
    // Firestore rules require the parent to exist and include both participants.
    try {
      await appState.directChatService.ensureConversation(
        senderId: currentUserId,
        senderName: appState.currentUser.name,
        senderAvatar: appState.currentUser.avatar,
        recipientId: contact.userId,
        recipientName: contact.name,
      );
      await appState.directChatService.markChatAsRead(
        chatId,
        currentUserId,
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.toString().replaceFirst('Exception: ', ''),
            ),
            backgroundColor: const Color(0xFFB91C1C),
          ),
        );
      }
      return;
    }
    if (!context.mounted) return;

    final messageStream =
        appState.directChatService.streamMessages(chatId);

    // Keep send state outside StatefulBuilder so it survives sheet rebuilds.
    var isSending = false;
    String? sendError;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          Future<void> sendMessage(String rawText) async {
            final text = rawText.trim();
            if (text.isEmpty || isSending) return;

            setSheetState(() {
              isSending = true;
              sendError = null;
            });

            try {
              final sent = await appState.directChatService.sendMessage(
                senderId: currentUserId,
                senderName: appState.currentUser.name,
                senderAvatar: appState.currentUser.avatar,
                recipientId: contact.userId,
                recipientName: contact.name,
                text: text,
              );
              if (!sent) {
                throw Exception('Message was not accepted. Please try again.');
              }
              if (!sheetContext.mounted) return;
              textController.clear();
            } catch (error) {
              if (!sheetContext.mounted) return;
              setSheetState(() {
                sendError = error.toString().replaceFirst('Exception: ', '');
              });
            } finally {
              if (sheetContext.mounted) {
                setSheetState(() => isSending = false);
              }
            }
          }

          final keyboardInset = MediaQuery.viewInsetsOf(sheetContext).bottom;

          return AnimatedPadding(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: EdgeInsets.only(bottom: keyboardInset),
            child: FractionallySizedBox(
              heightFactor: 0.82,
              alignment: Alignment.bottomCenter,
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF140F2D),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  border: Border(
                    top: BorderSide(
                      color: Color(0xFF8A2BE2),
                      width: 1.5,
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            _buildAvatar(contact.name, contact.avatar, 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    contact.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const Text(
                                    'Direct conversation',
                                    style: TextStyle(
                                      color: Color(0xFF94A3B8),
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Close chat',
                              icon: const Icon(
                                Icons.close_rounded,
                                color: Colors.white70,
                              ),
                              onPressed: () => Navigator.pop(sheetContext),
                            ),
                          ],
                        ),
                      ),
                      const Divider(color: Colors.white12, height: 1),
                      Expanded(
                        child: StreamBuilder<List<DirectChatMessage>>(
                          stream: messageStream,
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Text(
                                    'Messages could not be loaded. Check your connection and try again.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xFFFCA5A5),
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              );
                            }
                            if (!snapshot.hasData) {
                              return const Center(
                                child: CircularProgressIndicator(
                                  color: Color(0xFF8A2BE2),
                                  strokeWidth: 2,
                                ),
                              );
                            }

                            // The service orders newest first. A reversed ListView
                            // keeps the latest message at the bottom and visible on open.
                            final messages = snapshot.data!;
                            if (messages.isEmpty) {
                              return const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(24),
                                  child: Text(
                                    'No messages yet. Send the first message below.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.white54,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              );
                            }

                            return ListView.builder(
                              reverse: true,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              itemCount: messages.length,
                              itemBuilder: (context, index) {
                                final message = messages[index];
                                final isMe =
                                    message.senderId == currentUserId;
                                return Align(
                                  alignment: isMe
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    constraints: BoxConstraints(
                                      maxWidth:
                                          MediaQuery.sizeOf(context).width *
                                              0.76,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isMe
                                          ? const Color(0xFF7136B5)
                                          : const Color(0xFF1E1742),
                                      borderRadius: BorderRadius.only(
                                        topLeft: const Radius.circular(16),
                                        topRight: const Radius.circular(16),
                                        bottomLeft: Radius.circular(
                                          isMe ? 16 : 4,
                                        ),
                                        bottomRight: Radius.circular(
                                          isMe ? 4 : 16,
                                        ),
                                      ),
                                      border: Border.all(
                                        color: isMe
                                            ? const Color(0xFFC084FC)
                                            : Colors.white10,
                                      ),
                                    ),
                                    child: Text(
                                      message.text,
                                      softWrap: true,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                        color: const Color(0xFF0E0B1A),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (sendError != null)
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 4,
                                  right: 4,
                                  bottom: 8,
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    sendError!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFFCA5A5),
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ),
                            Row(
                              children: [
                                Expanded(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minHeight: 42,
                                      maxHeight: 100,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1E1742),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: Colors.white12,
                                        ),
                                      ),
                                      child: TextField(
                                        controller: textController,
                                        minLines: 1,
                                        maxLines: 3,
                                        maxLength: 1000,
                                        textCapitalization:
                                            TextCapitalization.sentences,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                        ),
                                        decoration: const InputDecoration(
                                          counterText: '',
                                          hintText: 'Type a message...',
                                          hintStyle: TextStyle(
                                            color: Colors.white38,
                                            fontSize: 12,
                                          ),
                                          border: InputBorder.none,
                                        ),
                                        onSubmitted: sendMessage,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 42,
                                  height: 42,
                                  child: DecoratedBox(
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        colors: [
                                          Color(0xFF8A2BE2),
                                          Color(0xFFFF2E93),
                                        ],
                                      ),
                                    ),
                                    child: IconButton(
                                      tooltip: 'Send message',
                                      onPressed: isSending
                                          ? null
                                          : () => sendMessage(
                                                textController.text,
                                              ),
                                      icon: isSending
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.send_rounded,
                                              color: Colors.white,
                                              size: 18,
                                            ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(textController.dispose);
  }

  void _openNewMessageSheet(BuildContext context) {
    final appState = Provider.of<AppState>(context, listen: false);
    final currentUserId = _currentUid(appState);
    final contactsFuture =
        appState.directChatService.loadFollowingContacts(currentUserId);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: 0.72,
        alignment: Alignment.bottomCenter,
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xFF140F2D),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: Color(0xFF8A2BE2), width: 1.5),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'New Message',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(color: Colors.white12, height: 1),
                Expanded(
                  child: FutureBuilder<List<DirectMessageContact>>(
                    future: contactsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                              'Your followed users could not be loaded. Please try again.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Color(0xFFFCA5A5),
                                fontSize: 12,
                              ),
                            ),
                          ),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF8A2BE2),
                          ),
                        );
                      }
                      final contacts = snapshot.data!;
                      if (contacts.isEmpty) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'No followed users found yet. Follow someone first, then start a conversation here.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white60,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        );
                      }

                      return ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: contacts.length,
                        separatorBuilder: (_, __) =>
                            const Divider(color: Colors.white10, height: 1),
                        itemBuilder: (context, index) {
                          final contact = contacts[index];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            leading: _buildAvatar(
                              contact.name,
                              contact.avatar,
                              22,
                            ),
                            title: Text(
                              contact.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            subtitle: Text(
                              'VOX ID: \${contact.userId}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white38,
                                fontSize: 10,
                              ),
                            ),
                            trailing: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              color: Color(0xFFC084FC),
                              size: 18,
                            ),
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _openDirectChatSheet(context, contact);
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(String name, String avatarUrl, double radius) {
    final hasAvatar = avatarUrl.trim().isNotEmpty;
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFF3B2462),
      backgroundImage: hasAvatar ? NetworkImage(avatarUrl) : null,
      child: hasAvatar
          ? null
          : Text(
              name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
    );
  }

  Widget _buildNoticeCard(AppState appState, int index) {
    final liveNotices = appState.notifications;
    final notice = liveNotices.isNotEmpty
        ? null
        : _notices[index];
    if (notice == null) {
      final notification = liveNotices[index];
      return GestureDetector(
        onTap: () {
          if (!notification.isRead) {
            appState.markNotificationAsRead(notification.id);
          }
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: notification.isRead
                ? const Color(0xFF140F2D)
                : const Color(0xFF1E1538),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: notification.isRead
                  ? Colors.white10
                  : const Color(0xFFFF2E93),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CircleAvatar(
                radius: 17,
                backgroundColor: Color(0x338A2BE2),
                child: Icon(
                  Icons.notifications_rounded,
                  color: Color(0xFF00E5FF),
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notification.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.body,
                      softWrap: true,
                      style: const TextStyle(
                        color: Color(0xFFCBD5E1),
                        fontSize: 11,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              if (!notification.isRead)
                const Padding(
                  padding: EdgeInsets.only(left: 8, top: 4),
                  child: CircleAvatar(
                    radius: 4,
                    backgroundColor: Color(0xFFFF2E93),
                  ),
                ),
            ],
          ),
        ),
      );
    }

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
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        notice['title'] as String,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      notice['time'] as String,
                      maxLines: 1,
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
                  softWrap: true,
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
  }

  Widget _buildConversationList(AppState appState) {
    final currentUserId = _currentUid(appState);
    return StreamBuilder<List<DirectChatConversation>>(
      stream: appState.directChatService.streamUserConversations(
        currentUserId,
      ),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Direct messages could not be loaded. Please check your connection.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFFFCA5A5),
                  fontSize: 12,
                ),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(
              color: Color(0xFF8A2BE2),
              strokeWidth: 2,
            ),
          );
        }

        final conversations = snapshot.data!;
        if (conversations.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.forum_outlined,
                    color: Color(0xFF8A2BE2),
                    size: 42,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No direct messages yet',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Start a real conversation with someone you follow.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () => _openNewMessageSheet(context),
                    icon: const Icon(Icons.edit_rounded, size: 16),
                    label: const Text('New Message'),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 18),
          itemCount: conversations.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final conversation = conversations[index];
            final contact = _contactFromConversation(
              conversation,
              currentUserId,
            );
            if (contact == null) return const SizedBox.shrink();

            return Material(
              color: const Color(0xFF140F2D),
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _openDirectChatSheet(context, contact),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      _buildAvatar(contact.name, contact.avatar, 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    contact.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _formatTime(
                                    conversation.lastMessageTimestamp,
                                  ),
                                  maxLines: 1,
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 9,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              conversation.lastMessage,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.white38,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final liveNotices = appState.notifications;

    return Column(
      children: [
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
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: _activeTabIndex == 0
                          ? VoxTheme.primaryPurple
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        'Notices (\${liveNotices.isNotEmpty ? liveNotices.length : _notices.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _activeTabIndex == 0
                              ? Colors.white
                              : const Color(0xFF94A3B8),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _activeTabIndex = 1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: _activeTabIndex == 1
                          ? VoxTheme.primaryPurple
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        'Direct Messages',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _activeTabIndex == 1
                              ? Colors.white
                              : const Color(0xFF94A3B8),
                          fontSize: 11,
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
        if (_activeTabIndex == 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _openNewMessageSheet(context),
                icon: const Icon(Icons.edit_rounded, size: 16),
                label: const Text('New Message'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFC084FC),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ),
        Expanded(
          child: _activeTabIndex == 0
              ? ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: liveNotices.isNotEmpty
                      ? liveNotices.length
                      : _notices.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: 10),
                  itemBuilder: (context, index) =>
                      _buildNoticeCard(appState, index),
                )
              : _buildConversationList(appState),
        ),
      ],
    );
  }
}
