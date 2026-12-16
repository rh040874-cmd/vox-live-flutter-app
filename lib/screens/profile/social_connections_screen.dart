import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/user_model.dart';
import '../../providers/app_state.dart';
import '../../services/social_service.dart';
import '../../widgets/avatar_frame_widget.dart';
import 'user_profile_detail_screen.dart';

class SocialStatButton extends StatefulWidget {
  final SocialService socialService;
  final String userId;
  final String label;
  final SocialConnectionType type;
  final int initialCount;

  const SocialStatButton({
    super.key,
    required this.socialService,
    required this.userId,
    required this.label,
    required this.type,
    required this.initialCount,
  });

  @override
  State<SocialStatButton> createState() => _SocialStatButtonState();
}

class _SocialStatButtonState extends State<SocialStatButton> {
  late Stream<Set<String>> _countStream;

  Stream<Set<String>> _createCountStream() => switch (widget.type) {
        SocialConnectionType.friends => widget.socialService.streamFriendUserIds(widget.userId),
        SocialConnectionType.followers => widget.socialService.streamFollowerUserIds(widget.userId),
        SocialConnectionType.following => widget.socialService.streamFollowingUserIds(widget.userId),
      };

  @override
  void initState() {
    super.initState();
    _countStream = _createCountStream();
  }

  @override
  void didUpdateWidget(covariant SocialStatButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.type != widget.type ||
        oldWidget.socialService != widget.socialService) {
      _countStream = _createCountStream();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: StreamBuilder<Set<String>>(
        stream: _countStream,
        builder: (context, snapshot) {
          final count = snapshot.data?.length ?? widget.initialCount;
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SocialConnectionsScreen(
                    userId: widget.userId,
                    type: widget.type,
                  ),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  Text(
                    '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    widget.label,
                    style: const TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class SocialConnectionsScreen extends StatelessWidget {
  final String userId;
  final SocialConnectionType type;

  const SocialConnectionsScreen({
    super.key,
    required this.userId,
    required this.type,
  });

  String get _title => switch (type) {
        SocialConnectionType.friends => 'Friends',
        SocialConnectionType.followers => 'Followers',
        SocialConnectionType.following => 'Following',
      };

  @override
  Widget build(BuildContext context) {
    final appState = context.read<AppState>();

    return Scaffold(
      backgroundColor: const Color(0xFF0F0C20),
      appBar: AppBar(
        backgroundColor: const Color(0xFF140F2D),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(_title, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF17102F), Color(0xFF0F0C20)],
          ),
        ),
        child: StreamBuilder<List<UserModel>>(
          stream: appState.socialService.streamConnections(
            userId: userId,
            type: type,
          ),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const _ConnectionMessage(
                icon: Icons.cloud_off_rounded,
                message: 'Could not load this list. Please try again.',
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: Color(0xFF8A2BE2)),
              );
            }

            final users = snapshot.data ?? const <UserModel>[];
            if (users.isEmpty) {
              return _ConnectionMessage(
                icon: type == SocialConnectionType.friends
                    ? Icons.people_outline_rounded
                    : Icons.person_search_rounded,
                message: type == SocialConnectionType.friends
                    ? 'Friends appear here when you and another user follow each other.'
                    : 'No ${_title.toLowerCase()} yet.',
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
              itemCount: users.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) => _ConnectionUserTile(
                user: users[index],
                onOpen: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => UserProfileDetailScreen(
                        user: users[index],
                        isCurrentUser: users[index].id == appState.currentUser.id,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ConnectionUserTile extends StatelessWidget {
  final UserModel user;
  final VoidCallback onOpen;

  const _ConnectionUserTile({required this.user, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final isSelf = user.id == appState.currentUser.id;
    final isFollowing = appState.isFollowing(user.id);

    return Material(
      color: const Color(0xFF19132F),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              AvatarFrameWidget(
                avatarUrl: user.avatar,
                frameId: user.avatarFrame,
                size: 44,
                showBadge: user.isOwner,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'ID: #${user.numericId} · Lv. ${user.level}',
                      style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10),
                    ),
                  ],
                ),
              ),
              if (!isSelf)
                SizedBox(
                  height: 34,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: isFollowing
                          ? const Color(0xFF292044)
                          : const Color(0xFF7B2BE2),
                      side: BorderSide(
                        color: isFollowing ? Colors.white12 : const Color(0xFF9B4DFF),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: () async {
                      try {
                        await appState.toggleFollowUser(user.id, user.name);
                      } catch (error) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(error.toString().replaceFirst('Exception: ', '')),
                            backgroundColor: const Color(0xFFB91C1C),
                          ),
                        );
                      }
                    },
                    child: Text(
                      isFollowing ? 'Following' : 'Follow',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: Colors.white38),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConnectionMessage extends StatelessWidget {
  final IconData icon;
  final String message;

  const _ConnectionMessage({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: const Color(0xFF8A2BE2), size: 42),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
