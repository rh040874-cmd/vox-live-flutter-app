import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';

/// Picks images from the user's gallery and stores them in Firebase Storage.
///
/// Storage rules must restrict each user's upload path to the authenticated UID.
class MediaUploadService {
  MediaUploadService({
    FirebaseStorage? storage,
    FirebaseAuth? auth,
    ImagePicker? picker,
  })  : _storage = storage ?? FirebaseStorage.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _picker = picker ?? ImagePicker();

  final FirebaseStorage _storage;
  final FirebaseAuth _auth;
  final ImagePicker _picker;

  static const int maxImageBytes = 8 * 1024 * 1024;

  Future<String?> pickAndUploadImage({
    required String uid,
    required String folder,
  }) async {
    final cleanUid = uid.trim();
    final cleanFolder = folder.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');

    if (cleanUid.isEmpty || cleanUid == 'guest') {
      throw StateError('Sign in before uploading an image.');
    }
    if (!const {'profile', 'room-covers'}.contains(cleanFolder)) {
      throw ArgumentError.value(
        folder,
        'folder',
        'Images may only be uploaded to the profile or room-covers folders.',
      );
    }

    final currentUid = _auth.currentUser?.uid;
    if (currentUid == null || currentUid != cleanUid) {
      throw StateError('The signed-in account does not match this upload.');
    }

    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 86,
      maxWidth: 1600,
      maxHeight: 1600,
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) {
      throw StateError('The selected image is empty.');
    }
    if (bytes.length > maxImageBytes) {
      throw StateError('Please select an image smaller than 8 MB.');
    }

    final extension = _extensionFor(picked.name);
    final contentType = _contentTypeFor(extension);
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final objectPath = 'users/$cleanUid/$cleanFolder/$timestamp.$extension';
    final ref = _storage.ref().child(objectPath);

    try {
      await ref.putData(
        bytes,
        SettableMetadata(
          contentType: contentType,
          customMetadata: <String, String>{
            'ownerUid': cleanUid,
            'uploadedAt': timestamp.toString(),
          },
        ),
      );

      return await ref.getDownloadURL();
    } catch (_) {
      // A successful object upload followed by a failed download-URL lookup
      // must not leave an unreachable image behind.
      try {
        await ref.delete();
      } catch (_) {
        // The upload may not have completed; preserve the original failure.
      }
      rethrow;
    }
  }

  /// Deletes only an image previously uploaded by the currently signed-in
  /// user into one of the app-owned image folders.
  ///
  /// Use this for uploads that were selected but never committed to a profile
  /// or room document, so failed saves do not leave orphaned Storage objects.
  Future<void> deleteUploadedImageIfOwned({
    required String uid,
    required String folder,
    required String downloadUrl,
  }) async {
    final cleanUid = uid.trim();
    final cleanFolder = folder.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    if (cleanUid.isEmpty || cleanUid == 'guest') return;
    if (!const {'profile', 'room-covers'}.contains(cleanFolder)) return;
    if (_auth.currentUser?.uid != cleanUid) return;

    final ref = _storage.refFromURL(downloadUrl);
    final ownedPrefix = 'users/$cleanUid/$cleanFolder/';
    if (!ref.fullPath.startsWith(ownedPrefix)) return;
    await ref.delete();
  }

  String _extensionFor(String name) {
    final lowerName = name.toLowerCase();
    if (lowerName.endsWith('.png')) return 'png';
    if (lowerName.endsWith('.webp')) return 'webp';
    if (lowerName.endsWith('.jpg') || lowerName.endsWith('.jpeg')) return 'jpg';
    throw StateError('Please choose a JPG, PNG or WEBP image.');
  }

  String _contentTypeFor(String extension) {
    switch (extension) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }
}
