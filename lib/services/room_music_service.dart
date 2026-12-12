import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../config/app_config.dart';
import 'dart:async';
import 'room_backend_api.dart';

/// Shared music playlist and playback state for a VOX LIVE room.
///
/// Trusted writes are delegated to Cloudflare Worker endpoints. The Worker
/// must authenticate the caller, check room roles, and write the Firestore
/// playlist/state documents observed by all room listeners.
class RoomMusicService {
  RoomMusicService({
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
    FirebaseAuth? auth,
    RoomBackendApi? roomApi,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _storage = storage ?? FirebaseStorage.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _roomApi = roomApi ?? RoomBackendApi();

  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;
  final FirebaseAuth _auth;
  final RoomBackendApi _roomApi;
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<List<Map<String, dynamic>>>? _tracksSubscription;
  StreamSubscription<Map<String, dynamic>?>? _playbackSubscription;
  List<Map<String, dynamic>> _tracks = <Map<String, dynamic>>[];
  Map<String, dynamic>? _latestPlayback;
  String? _activeRoomId;
  String? _loadedTrackId;
  Future<void> _syncQueue = Future<void>.value();

  AudioPlayer get player => _player;
  String? get activeRoomId => _activeRoomId;

  static const int maxTrackBytes = 25 * 1024 * 1024;
  static const List<String> allowedExtensions = ['mp3', 'm4a', 'aac', 'wav'];

  Stream<List<Map<String, dynamic>>> streamTracks(String roomId) {
    return _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('musicTracks')
        .orderBy('createdAt')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
            .toList())
        .handleError((Object error) {
      debugPrint('[RoomMusicService] playlist stream error: $error');
      return <Map<String, dynamic>>[];
    });
  }

  Stream<Map<String, dynamic>?> streamPlayback(String roomId) {
    return _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('musicPlayer')
        .doc('state')
        .snapshots()
        .map((doc) => doc.exists ? doc.data() : null)
        .handleError((Object error) {
      debugPrint('[RoomMusicService] playback stream error: $error');
      return null;
    });
  }

  /// Keeps every room member's local player aligned with the same shared Firestore state.
  /// Call when entering a room; the playback continues even when the music sheet is closed.
  Future<void> attachRoom(String roomId) async {
    final cleanId = roomId.trim();
    if (cleanId.isEmpty) return;
    if (_activeRoomId == cleanId) return;

    await detachRoom();
    _activeRoomId = cleanId;
    _tracksSubscription = streamTracks(cleanId).listen((tracks) {
      _tracks = tracks;
      _queuePlaybackSync();
    });
    _playbackSubscription = streamPlayback(cleanId).listen((state) {
      _latestPlayback = state;
      _queuePlaybackSync();
    });
  }

  Future<void> detachRoom() async {
    await _tracksSubscription?.cancel();
    await _playbackSubscription?.cancel();
    _tracksSubscription = null;
    _playbackSubscription = null;
    _activeRoomId = null;
    _latestPlayback = null;
    _tracks = <Map<String, dynamic>>[];
    _loadedTrackId = null;
    try {
      await _player.stop();
      // stop() clears the active playback state; just_audio 0.9.46 has no clearAudioSources API.
    } catch (error) {
      debugPrint('[RoomMusicService] player detach notice: $error');
    }
  }

  void _queuePlaybackSync() {
    _syncQueue = _syncQueue
        .then((_) => _applyLatestPlayback())
        .catchError((Object error) {
      debugPrint('[RoomMusicService] playback sync error: $error');
    });
  }

  Future<void> _applyLatestPlayback() async {
    final state = _latestPlayback;
    if (_activeRoomId == null) return;
    final trackId = (state?['trackId'] ?? state?['currentTrackId'] ?? '').toString();
    if (state == null || trackId.isEmpty) {
      if (_player.playing || _loadedTrackId != null) {
        await _player.stop();
      }
      _loadedTrackId = null;
      return;
    }
    Map<String, dynamic>? track;
    for (final candidate in _tracks) {
      if ((candidate['id'] ?? candidate['trackId'] ?? '').toString() == trackId) {
        track = candidate;
        break;
      }
    }
    if (track == null) return;

    // Never persist or expose Firebase download-token URLs to room listeners.
    // Media bytes are streamed through the authenticated Worker endpoint.
    final storagePath = (track['storagePath'] ?? '').toString().trim();
    if (storagePath.isEmpty) return;
    final idToken = await _auth.currentUser?.getIdToken();
    if (idToken == null || idToken.trim().isEmpty) {
      throw StateError('Your session expired. Sign in again to listen to room music.');
    }
    final streamUri = Uri.parse(
      '${VoxAppConfig.normalizedRoomApiBaseUrl}/v1/rooms/music/stream',
    ).replace(
      queryParameters: <String, String>{
        'roomId': _activeRoomId!,
        'trackId': trackId,
      },
    );
    final url = streamUri.toString();

    final isPlaying = state['isPlaying'] == true ||
        (state['status'] ?? '').toString().toLowerCase() == 'playing';
    final basePositionMs = (state['positionMs'] ?? state['currentPositionMs'] ?? 0) is num
        ? ((state['positionMs'] ?? state['currentPositionMs'] ?? 0) as num).toInt()
        : 0;

    var expectedPositionMs = basePositionMs;
    final updatedAt = _parseDateTime(state['updatedAt']);
    if (isPlaying && updatedAt != null) {
      final elapsed = DateTime.now().difference(updatedAt).inMilliseconds;
      if (elapsed > 0 && elapsed < 24 * 60 * 60 * 1000) {
        expectedPositionMs += elapsed;
      }
    }

    if (_loadedTrackId != trackId) {
      await _player.stop();
      await _player.setUrl(
        url,
        headers: <String, String>{
          'Authorization': 'Bearer ${idToken.trim()}',
        },
      );
      _loadedTrackId = trackId;
    }

    final currentPositionMs = _player.position.inMilliseconds;
    if ((currentPositionMs - expectedPositionMs).abs() > 1800) {
      await _player.seek(Duration(milliseconds: expectedPositionMs.clamp(0, 1 << 31).toInt()));
    }

    if (isPlaying) {
      if (!_player.playing) {
        unawaited(_player.play().catchError((Object error) {
          debugPrint('[RoomMusicService] playback start error: $error');
        }));
      }
    } else if (_player.playing) {
      await _player.pause();
    }
  }

  DateTime? _parseDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is num) return DateTime.fromMillisecondsSinceEpoch(value.toInt());
    return null;
  }

  /// Cleanup when AppState is disposed.
  Future<void> dispose() async {
    await detachRoom();
    await _player.dispose();
  }

  /// Picks one audio file, uploads it to the signed-in user's Storage folder,
  /// then asks the Worker to publish the track into the shared room playlist.
  Future<Map<String, dynamic>?> pickAndUploadTrack({
    required String roomId,
    required String ownerUid,
  }) async {
    final cleanUid = ownerUid.trim();
    final cleanRoomId = roomId.trim();
    if (cleanUid.isEmpty || cleanUid == 'guest' || cleanRoomId.isEmpty) {
      throw StateError('Sign in and open a room before uploading music.');
    }
    if (_auth.currentUser?.uid != cleanUid) {
      throw StateError('The signed-in account does not match this upload.');
    }

    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
    );
    if (file == null) return null;

    // Reject oversized files before loading the selected file into memory.
    final reportedSize = file.lengthSync();
    if (reportedSize != null && reportedSize > maxTrackBytes) {
      throw StateError('Please choose an audio file smaller than 25 MB.');
    }
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      throw StateError('The selected audio file could not be read.');
    }
    final fileSize = reportedSize ?? bytes.lengthInBytes;
    if (fileSize <= 0) {
      throw StateError('The selected audio file is empty.');
    }
    if (fileSize > maxTrackBytes) {
      throw StateError('Please choose an audio file smaller than 25 MB.');
    }

    final extension = _safeExtension(file.extension);
    if (!allowedExtensions.contains(extension)) {
      throw StateError('Only MP3, M4A, AAC and WAV files are supported.');
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final storagePath = 'users/$cleanUid/room-music/$cleanRoomId/$timestamp.$extension';
    final storageRef = _storage.ref().child(storagePath);

    await storageRef.putData(
      bytes,
      SettableMetadata(
        contentType: _audioContentType(extension),
        customMetadata: <String, String>{
          'ownerUid': cleanUid,
          'roomId': cleanRoomId,
        },
      ),
    );
    try {
      return await _roomApi.post('/v1/rooms/music/add-track', <String, dynamic>{
        'roomId': cleanRoomId,
        'title': _titleFromFileName(file.name),
        'storagePath': storagePath,
        'fileSize': fileSize,
        'format': extension,
      });
    } catch (error) {
      // Do not leave an orphaned media object when the trusted Worker rejects
      // or cannot publish the track into the shared playlist.
      try {
        await storageRef.delete();
      } catch (cleanupError) {
        debugPrint('[RoomMusicService] failed to remove unpublished upload: $cleanupError');
      }
      rethrow;
    }
  }

  Future<void> controlPlayback({
    required String roomId,
    required String action,
    String? trackId,
    int? positionMs,
  }) async {
    const actions = {'play', 'pause', 'resume', 'next', 'previous', 'seek', 'stop'};
    if (!actions.contains(action)) {
      throw ArgumentError.value(action, 'action', 'Unsupported music control action.');
    }
    await _roomApi.post('/v1/rooms/music/control', <String, dynamic>{
      'roomId': roomId.trim(),
      'action': action,
      if (trackId != null) 'trackId': trackId,
      if (positionMs != null) 'positionMs': positionMs,
    });
  }

  String _safeExtension(String? value) =>
      (value ?? '').trim().toLowerCase().replaceAll('.', '');

  String _audioContentType(String extension) {
    switch (extension) {
      case 'm4a':
        return 'audio/mp4';
      case 'aac':
        return 'audio/aac';
      case 'wav':
        return 'audio/wav';
      default:
        return 'audio/mpeg';
    }
  }

  String _titleFromFileName(String name) {
    final trimmed = name.trim();
    final dot = trimmed.lastIndexOf('.');
    final title = dot > 0 ? trimmed.substring(0, dot) : trimmed;
    return title.isEmpty ? 'Room Music' : title;
  }
}
