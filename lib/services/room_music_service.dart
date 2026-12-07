import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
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

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
      withData: true,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return null;

    final file = result.files.single;
    if (file.size <= 0) throw StateError('The selected audio file is empty.');
    if (file.size > maxTrackBytes) {
      throw StateError('Please choose an audio file smaller than 25 MB.');
    }
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      throw StateError('The selected audio file could not be read.');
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
    final downloadUrl = await storageRef.getDownloadURL();

    return _roomApi.post('/v1/rooms/music/add-track', <String, dynamic>{
      'roomId': cleanRoomId,
      'title': _titleFromFileName(file.name),
      'downloadUrl': downloadUrl,
      'storagePath': storagePath,
      'fileSize': file.size,
      'format': extension,
    });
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
