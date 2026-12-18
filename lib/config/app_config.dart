import 'package:flutter/foundation.dart';

/// Isolated VOX LIVE Android staging configuration.
/// This branch must never be merged into production master as-is.
class VoxAppConfig {
  const VoxAppConfig._();

  static const String appName = 'VOX LIVE Staging';
  static const String firebaseProjectId = 'vox-live-staging';
  static const String firestoreDatabaseId = '(default)';
  static const String androidApplicationId = 'com.voxlive.app.staging';
  static const String iosBundleId = 'com.voxlive.app';
  static const String storageBucket = 'vox-live-staging.firebasestorage.app';
  static const String authDomain = 'vox-live-staging.firebaseapp.com';
  static const String cloudFunctionsRegion = 'us-central1';

  static const bool useFirebaseEmulators = bool.fromEnvironment(
    'USE_FIREBASE_EMULATORS',
    defaultValue: false,
  );
  static const String emulatorHost = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: '127.0.0.1',
  );
  static const int firestoreEmulatorPort = 8085;
  static const int functionsEmulatorPort = 5001;
  static const int authEmulatorPort = 9099;
  static const int storageEmulatorPort = 9199;

  /// Cloudflare Preview Worker whose /health endpoint has already confirmed
  /// vox-live-staging and livekitConfigured=true.
  static const String roomApiBaseUrl =
      'https://613c2993-vox-live-room-api.husnain-ifra.workers.dev';
  static const Duration roomApiTimeout = Duration(seconds: 15);

  static String get normalizedRoomApiBaseUrl {
    final trimmed = roomApiBaseUrl.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.replaceFirst(RegExp(r'/+$'), '');
  }

  static bool isValidRoomApiBaseUrl(String? rawUrl) {
    final trimmed = rawUrl?.trim() ?? '';
    if (trimmed.isEmpty) return false;
    final normalized = trimmed.replaceFirst(RegExp(r'/+$'), '');
    if (normalized.isEmpty ||
        normalized.contains('<') ||
        normalized.contains('>')) {
      return false;
    }

    final uri = Uri.tryParse(normalized);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty) {
      return false;
    }

    final host = uri.host.toLowerCase();
    const placeholderTokens = <String>[
      'placeholder',
      'your-worker',
      'your_worker',
      'your-subdomain',
      'your_subdomain',
      'replace-me',
      'replace_me',
      'changeme',
      'example.com',
      'example.org',
      'example.net',
    ];
    for (final token in placeholderTokens) {
      if (host.contains(token)) return false;
    }
    return true;
  }

  static bool get isRoomApiConfigured =>
      isValidRoomApiBaseUrl(normalizedRoomApiBaseUrl);

  static const bool liveKitPrimaryEnabled = true;
  static const bool webrtcFallbackEnabled = true;
  static const String agoraAppId = String.fromEnvironment(
    'AGORA_APP_ID',
    defaultValue: '',
  );
  static const int maxAudioReconnectAttempts = 5;
  static const int maxAudioReconnectDelaySeconds = 16;

  static const bool optimisticUiEnabled = true;
  static const int localCacheTtlSeconds = 86400;
  static const int defaultVoiceRoomSeats = 10;
  static const List<int> supportedVoiceRoomSeatCounts = <int>[10, 15, 20];
  static const int maxVoiceRoomSeats = 20;

  static bool get isAgoraFallbackConfigured => agoraAppId.trim().isNotEmpty;

  static bool validateProjectIdentity(String? activeProjectId) {
    final matches = activeProjectId?.trim() == firebaseProjectId;
    if (!matches) {
      debugPrint(
        '[VoxAppConfig] ERROR: Active Firebase project "$activeProjectId" '
        'does not match staging project "$firebaseProjectId".',
      );
    }
    return matches;
  }
}
