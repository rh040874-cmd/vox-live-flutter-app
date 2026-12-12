import 'dart:async';

import 'package:material_ui/material_ui.dart';
import '../../../models/room_model.dart';
import '../../../services/room_music_service.dart';

/// Shared room playlist UI. Playback itself is managed by AppState's
/// RoomMusicService, so listeners continue hearing the synchronized track
/// after they close this sheet.
class RoomMusicSheet extends StatefulWidget {
  final RoomModel room;
  final String currentUserId;
  final bool canManageMusic;
  final RoomMusicService musicService;

  const RoomMusicSheet({
    super.key,
    required this.room,
    required this.currentUserId,
    required this.canManageMusic,
    required this.musicService,
  });

  @override
  State<RoomMusicSheet> createState() => _RoomMusicSheetState();
}

class _RoomMusicSheetState extends State<RoomMusicSheet> {
  StreamSubscription<List<Map<String, dynamic>>>? _tracksSub;
  StreamSubscription<Map<String, dynamic>?>? _playbackSub;
  List<Map<String, dynamic>> _tracks = <Map<String, dynamic>>[];
  Map<String, dynamic>? _playback;
  bool _isUploading = false;
  bool _isSendingCommand = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tracksSub = widget.musicService.streamTracks(widget.room.id).listen(
      (tracks) {
        if (mounted) setState(() => _tracks = tracks);
      },
      onError: (Object error) {
        if (mounted) setState(() => _error = error.toString());
      },
    );
    _playbackSub = widget.musicService.streamPlayback(widget.room.id).listen(
      (state) {
        if (mounted) setState(() => _playback = state);
      },
      onError: (Object error) {
        if (mounted) setState(() => _error = error.toString());
      },
    );
  }

  @override
  void dispose() {
    _tracksSub?.cancel();
    _playbackSub?.cancel();
    super.dispose();
  }

  String get _currentTrackId =>
      (_playback?['trackId'] ?? _playback?['currentTrackId'] ?? '').toString();

  bool get _isPlaying =>
      _playback?['isPlaying'] == true ||
      (_playback?['status'] ?? '').toString().toLowerCase() == 'playing';

  Future<void> _uploadTrack() async {
    setState(() {
      _isUploading = true;
      _error = null;
    });
    try {
      await widget.musicService.pickAndUploadTrack(
        roomId: widget.room.id,
        ownerUid: widget.currentUserId,
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _control(
    String action, {
    String? trackId,
    int? positionMs,
  }) async {
    if (_isSendingCommand) return;
    setState(() {
      _isSendingCommand = true;
      _error = null;
    });
    try {
      await widget.musicService.controlPlayback(
        roomId: widget.room.id,
        action: action,
        trackId: trackId,
        positionMs: positionMs,
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isSendingCommand = false);
    }
  }

  Map<String, dynamic>? get _currentTrack {
    for (final track in _tracks) {
      if ((track['id'] ?? track['trackId'] ?? '').toString() == _currentTrackId) {
        return track;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final currentTrack = _currentTrack;

    return SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        padding: EdgeInsets.only(
          left: 18,
          right: 18,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 18,
        ),
        decoration: const BoxDecoration(
          color: Color(0xFF140F2D),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(top: BorderSide(color: Color(0xFFE879F9), width: 1.4)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.library_music_rounded, color: Color(0xFFE879F9), size: 23),
                const SizedBox(width: 9),
                const Expanded(
                  child: Text(
                    'Room Music',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
                  ),
                ),
                if (widget.canManageMusic)
                  OutlinedButton.icon(
                    onPressed: _isUploading ? null : _uploadTrack,
                    icon: _isUploading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.upload_rounded, size: 16),
                    label: Text(_isUploading ? 'Uploading' : 'Upload'),
                  ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'The room playlist and playback are synchronized for everyone in this room.',
                style: TextStyle(color: Colors.white54, fontSize: 10),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  colors: [Color(0xFF39205D), Color(0xFF1E1742)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: const Color(0xFFE879F9).withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE879F9).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.album_rounded, color: Color(0xFFE879F9), size: 30),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (currentTrack?['title'] ?? 'Nothing playing').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          currentTrack == null
                              ? 'Upload music to start the room playlist'
                              : (_isPlaying ? 'Now playing for this room' : 'Playback paused'),
                          style: const TextStyle(color: Colors.white60, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  if (_isSendingCommand)
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else if (currentTrack != null)
                    IconButton(
                      onPressed: () => _control(_isPlaying ? 'pause' : 'resume'),
                      icon: Icon(
                        _isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                        color: const Color(0xFFE879F9),
                        size: 34,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  'PLAYLIST  ·  ${_tracks.length} TRACKS',
                  style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 10, letterSpacing: 0.8),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Previous',
                  onPressed: _tracks.isEmpty || !widget.canManageMusic
                      ? null
                      : () => _control('previous'),
                  icon: const Icon(Icons.skip_previous_rounded, color: Colors.white70),
                ),
                IconButton(
                  tooltip: 'Next',
                  onPressed: _tracks.isEmpty || !widget.canManageMusic
                      ? null
                      : () => _control('next'),
                  icon: const Icon(Icons.skip_next_rounded, color: Colors.white70),
                ),
              ],
            ),
            const Divider(color: Colors.white12, height: 1),
            Flexible(
              child: _tracks.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.music_off_rounded, color: Colors.white24, size: 38),
                          const SizedBox(height: 8),
                          const Text('Playlist is empty', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text(
                            widget.canManageMusic
                                ? 'Upload MP3, M4A, AAC or WAV music (up to 25 MB).'
                                : 'The room owner has not uploaded music yet.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white54, fontSize: 10),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: _tracks.length,
                      separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 1),
                      itemBuilder: (context, index) {
                        final track = _tracks[index];
                        final id = (track['id'] ?? track['trackId'] ?? '').toString();
                        final isCurrent = id == _currentTrackId;
                        final title = (track['title'] ?? 'Room Track').toString();
                        final format = (track['format'] ?? '').toString().toUpperCase();
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: isCurrent
                                ? const Color(0xFFE879F9).withValues(alpha: 0.2)
                                : const Color(0xFF1E1742),
                            child: Icon(
                              isCurrent && _isPlaying
                                  ? Icons.equalizer_rounded
                                  : Icons.music_note_rounded,
                              color: isCurrent ? const Color(0xFFE879F9) : Colors.white60,
                              size: 19,
                            ),
                          ),
                          title: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isCurrent ? const Color(0xFFE879F9) : Colors.white,
                              fontSize: 12,
                              fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                            ),
                          ),
                          subtitle: Text(format.isEmpty ? 'Room audio' : format, style: const TextStyle(color: Colors.white38, fontSize: 9)),
                          trailing: widget.canManageMusic
                              ? IconButton(
                                  onPressed: () => _control(
                                    'play',
                                    trackId: id,
                                    positionMs: 0,
                                  ),
                                  icon: Icon(
                                    isCurrent && _isPlaying ? Icons.volume_up_rounded : Icons.play_arrow_rounded,
                                    color: isCurrent ? const Color(0xFFE879F9) : Colors.white70,
                                  ),
                                )
                              : (isCurrent
                                  ? const Icon(Icons.volume_up_rounded, color: Color(0xFFE879F9))
                                  : null),
                          onTap: widget.canManageMusic
                              ? () => _control('play', trackId: id, positionMs: 0)
                              : null,
                        );
                      },
                    ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF7F1D1D).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.5)),
                ),
                child: Text(_error!, style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 10)),
              ),
            ],
            if (!widget.canManageMusic)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Only the original room owner or current host can upload and control the playlist.',
                  style: TextStyle(color: Colors.white38, fontSize: 9),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
