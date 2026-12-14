import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import '../config/app_config.dart';
import 'voice_service.dart';
import 'webrtc_audio_engine.dart';
import 'webrtc_signaling_service.dart';

/// Active audio transport mechanism selected by [AudioConnectionManager].
enum AudioTransportMode {
  livekitSfu,
  webrtcMesh,
  agoraRtc,
}

/// Resilience & recovery lifecycle state for a live voice room connection.
enum AudioRecoveryState {
  idle,
  healthy,
  reconnecting,
  fallbackWebRtc,
  fallbackAgora,
  permissionRequired,
  failed,
}

/// Immutable status snapshot exposed to live room widgets & diagnostics.
class AudioConnectionSnapshot {
  final AudioTransportMode transportMode;
  final AudioRecoveryState recoveryState;
  final int reconnectAttempt;
  final bool isMicPermissionGranted;
  final bool isMicPermissionPermanentlyDenied;
  final bool isInBackground;
  final String? roomId;
  final int? seatIndex;
  final String? lastError;

  const AudioConnectionSnapshot({
    this.transportMode = AudioTransportMode.livekitSfu,
    this.recoveryState = AudioRecoveryState.idle,
    this.reconnectAttempt = 0,
    this.isMicPermissionGranted = false,
    this.isMicPermissionPermanentlyDenied = false,
    this.isInBackground = false,
    this.roomId,
    this.seatIndex,
    this.lastError,
  });

  AudioConnectionSnapshot copyWith({
    AudioTransportMode? transportMode,
    AudioRecoveryState? recoveryState,
    int? reconnectAttempt,
    bool? isMicPermissionGranted,
    bool? isMicPermissionPermanentlyDenied,
    bool? isInBackground,
    String? roomId,
    int? seatIndex,
    bool clearSeat = false,
    String? lastError,
    bool clearError = false,
  }) {
    return AudioConnectionSnapshot(
      transportMode: transportMode ?? this.transportMode,
      recoveryState: recoveryState ?? this.recoveryState,
      reconnectAttempt: reconnectAttempt ?? this.reconnectAttempt,
      isMicPermissionGranted:
          isMicPermissionGranted ?? this.isMicPermissionGranted,
      isMicPermissionPermanentlyDenied: isMicPermissionPermanentlyDenied ??
          this.isMicPermissionPermanentlyDenied,
      isInBackground: isInBackground ?? this.isInBackground,
      roomId: roomId ?? this.roomId,
      seatIndex: clearSeat ? null : (seatIndex ?? this.seatIndex),
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

/// Phase 6 Module 2: Resilient Audio Connection Manager.
///
/// Responsibilities:
/// 1. Auto-reconnect dropped seat participants with bounded exponential backoff.
/// 2. Dynamically detect and request microphone permission changes (including
///    when returning from OS Settings).
/// 3. Manage background/foreground app lifecycle audio transitions via
///    [WidgetsBindingObserver] without abruptly tearing down active voice seats.
/// 4. Coordinate primary LiveKit SFU -> WebRTC P2P Mesh / Agora RTC fallback
///    signaling when primary SFU transport encounters outages or missing secrets.
class AudioConnectionManager with WidgetsBindingObserver {
  final VoiceService _voiceService;
  final WebRtcAudioEngine _webRtcAudioEngine;
  final WebrtcSignalingService _signalingService;

  StreamSubscription<VoiceConnectionStatus>? _voiceStatusSub;
  final StreamController<AudioConnectionSnapshot> _snapshotController =
      StreamController<AudioConnectionSnapshot>.broadcast();
  final StreamController<PermissionStatus> _micPermissionController =
      StreamController<PermissionStatus>.broadcast();

  AudioConnectionSnapshot _snapshot = const AudioConnectionSnapshot();
  RtcConfig _rtcConfig = RtcConfig(agoraAppId: VoxAppConfig.agoraAppId);

  Timer? _reconnectTimer;
  bool _observerAttached = false;
  bool _isSessionDesired = false;
  bool _isDisposed = false;
  bool _isMicMuted = false;
  bool _muteWhenBackgrounded = false;
  bool _wasAutoMutedByBackground = false;
  String? _activeUserId;
  VoidCallback? onReconnectSync;

  static const int maxReconnectAttempts = VoxAppConfig.maxAudioReconnectAttempts;
  static const int fallbackTriggerThreshold = 2;

  AudioConnectionManager({
    VoiceService? voiceService,
    WebRtcAudioEngine? webRtcAudioEngine,
    WebrtcSignalingService? signalingService,
    bool attachObserver = true,
  })  : _voiceService = voiceService ?? VoiceService(),
        _webRtcAudioEngine = webRtcAudioEngine ?? WebRtcAudioEngine(),
        _signalingService = signalingService ?? WebrtcSignalingService() {
    _voiceStatusSub = _voiceService.statusStream.listen(_onVoiceStatusChanged);
    if (attachObserver) {
      attachLifecycleObserver();
    }
  }

  AudioConnectionSnapshot get snapshot => _snapshot;
  AudioTransportMode get transportMode => _snapshot.transportMode;
  AudioRecoveryState get recoveryState => _snapshot.recoveryState;
  int get reconnectAttemptCount => _snapshot.reconnectAttempt;
  bool get isMicPermissionGranted => _snapshot.isMicPermissionGranted;
  bool get isInBackground => _snapshot.isInBackground;

  Stream<AudioConnectionSnapshot> get snapshotStream => _snapshotController.stream;
  Stream<PermissionStatus> get micPermissionStream =>
      _micPermissionController.stream;

  void attachLifecycleObserver() {
    if (_observerAttached || _isDisposed) return;
    try {
      WidgetsBinding.instance.addObserver(this);
      _observerAttached = true;
    } catch (e) {
      // Safe in pure unit-test environments without WidgetsBinding initialized
      debugPrint('[AudioConnectionManager] Observer attachment skipped: $e');
    }
  }

  void detachLifecycleObserver() {
    if (!_observerAttached) return;
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    _observerAttached = false;
  }

  /// Configure RTC endpoints and fallback Agora credentials.
  void configureRtc(RtcConfig config) {
    _rtcConfig = config;
    _voiceService.configureRtc(config);
  }

  void setBackgroundMutePolicy(bool muteWhenBackgrounded) {
    _muteWhenBackgrounded = muteWhenBackgrounded;
  }

  /// Computes bounded exponential backoff (`1s, 2s, 4s, 8s, 16s`).
  static Duration computeReconnectDelay(int attempt) {
    final safeAttempt = attempt < 0 ? 0 : attempt;
    final seconds = math.min(
      VoxAppConfig.maxAudioReconnectDelaySeconds,
      1 << safeAttempt.clamp(0, 10),
    );
    return Duration(seconds: seconds);
  }

  /// Starts resilient monitoring for a room session (listener or seated speaker).
  Future<void> bindSession({
    required String roomId,
    required String userId,
    int? seatIndex,
    bool startMuted = false,
  }) async {
    _reconnectTimer?.cancel();
    _isSessionDesired = true;
    _activeUserId = userId.trim();
    _isMicMuted = startMuted;

    _emit(
      _snapshot.copyWith(
        roomId: roomId.trim(),
        seatIndex: seatIndex,
        clearSeat: seatIndex == null,
        reconnectAttempt: 0,
        transportMode: AudioTransportMode.livekitSfu,
        recoveryState: AudioRecoveryState.healthy,
        clearError: true,
      ),
    );

    if (seatIndex != null) {
      await checkAndRequestMicrophonePermission();
    }
  }

  /// Updates the active armchair seat index (called on `claimSeat`, `releaseSeat`, `kickOccupant`).
  Future<void> updateSeat(int? seatIndex, {bool isMuted = false}) async {
    _isMicMuted = isMuted;
    _voiceService.updateLocalSeat(seatIndex);
    if (seatIndex == null) {
      await _voiceService.revokePublishGrantImmediately(keepConnection: true);
    }
    _emit(
      _snapshot.copyWith(
        seatIndex: seatIndex,
        clearSeat: seatIndex == null,
      ),
    );
    if (seatIndex != null && _isSessionDesired) {
      await checkAndRequestMicrophonePermission();
    }
  }

  /// Checks current microphone OS permission and requests it if seated.
  Future<bool> checkAndRequestMicrophonePermission({bool requestIfDenied = true}) async {
    try {
      if (kIsWeb) {
        _emit(
          _snapshot.copyWith(
            isMicPermissionGranted: true,
            isMicPermissionPermanentlyDenied: false,
          ),
        );
        return true;
      }

      var status = await Permission.microphone.status;
      if (!status.isGranted && requestIfDenied && !status.isPermanentlyDenied) {
        status = await Permission.microphone.request();
      }
      if (!_micPermissionController.isClosed) {
        _micPermissionController.add(status);
      }

      final granted = status.isGranted;
      final permanentlyDenied = status.isPermanentlyDenied;
      _emit(
        _snapshot.copyWith(
          isMicPermissionGranted: granted,
          isMicPermissionPermanentlyDenied: permanentlyDenied,
          recoveryState: (!granted && _snapshot.seatIndex != null)
              ? AudioRecoveryState.permissionRequired
              : _snapshot.recoveryState,
          lastError: granted
              ? null
              : (permanentlyDenied
                  ? 'Microphone permission permanently denied. Enable in system settings.'
                  : 'Microphone permission is required for stage speaking.'),
          clearError: granted,
        ),
      );

      // Auto-restore audio track if permission was just re-granted while seated
      if (granted && _isSessionDesired && _snapshot.seatIndex != null) {
        await _voiceService.setMicrophoneMute(_isMicMuted);
      }
      return granted;
    } catch (e) {
      debugPrint('[AudioConnectionManager] Microphone permission check error: $e');
      return false;
    }
  }

  void _onVoiceStatusChanged(VoiceConnectionStatus status) {
    if (!_isSessionDesired || _isDisposed) return;

    switch (status) {
      case VoiceConnectionStatus.connected:
        _reconnectTimer?.cancel();
        _emit(
          _snapshot.copyWith(
            recoveryState: _snapshot.transportMode == AudioTransportMode.webrtcMesh
                ? AudioRecoveryState.fallbackWebRtc
                : (_snapshot.transportMode == AudioTransportMode.agoraRtc
                    ? AudioRecoveryState.fallbackAgora
                    : AudioRecoveryState.healthy),
            reconnectAttempt: 0,
            clearError: true,
          ),
        );
        onReconnectSync?.call();
        break;
      case VoiceConnectionStatus.reconnecting:
      case VoiceConnectionStatus.connecting:
        _emit(_snapshot.copyWith(recoveryState: AudioRecoveryState.reconnecting));
        break;
      case VoiceConnectionStatus.disconnected:
      case VoiceConnectionStatus.failed:
        _handleUnexpectedDrop(
          reason: _voiceService.externalBlockedMessage ??
              'Audio stream disconnected unexpectedly.',
        );
        break;
    }
  }

  void _handleUnexpectedDrop({required String reason}) {
    if (!_isSessionDesired || _isDisposed) return;
    if (_reconnectTimer?.isActive ?? false) return;

    final nextAttempt = _snapshot.reconnectAttempt + 1;
    if (nextAttempt > maxReconnectAttempts) {
      _emit(
        _snapshot.copyWith(
          recoveryState: AudioRecoveryState.failed,
          lastError: 'Audio reconnect exhausted after $maxReconnectAttempts attempts: $reason',
        ),
      );
      return;
    }

    final delay = computeReconnectDelay(nextAttempt - 1);
    _emit(
      _snapshot.copyWith(
        recoveryState: AudioRecoveryState.reconnecting,
        reconnectAttempt: nextAttempt,
        lastError: reason,
      ),
    );

    debugPrint(
      '[AudioConnectionManager] Scheduling reconnect attempt $nextAttempt/$maxReconnectAttempts '
      'in ${delay.inSeconds}s (seat=${_snapshot.seatIndex}).',
    );

    _reconnectTimer = Timer(delay, () {
      attemptRecovery(attemptNumber: nextAttempt);
    });
  }

  /// Executes staged recovery: LiveKit SFU retry -> WebRTC Mesh -> Agora RTC fallback.
  Future<void> attemptRecovery({int? attemptNumber}) async {
    if (!_isSessionDesired || _isDisposed) return;
    final roomId = _snapshot.roomId;
    final userId = _activeUserId;
    if (roomId == null || roomId.isEmpty || userId == null || userId.isEmpty) {
      return;
    }

    final attempt = attemptNumber ?? (_snapshot.reconnectAttempt + 1);

    // 1. Primary LiveKit SFU reconnection before fallback threshold
    if (attempt < fallbackTriggerThreshold) {
      await _voiceService.joinVoiceChannel(
        roomId: roomId,
        userId: userId,
        seatIndex: _snapshot.seatIndex,
        startMuted: _isMicMuted,
      );
      if (_snapshot.seatIndex != null &&
          _voiceService.status == VoiceConnectionStatus.connected) {
        await _webRtcAudioEngine.setMuted(_isMicMuted);
      }
      return;
    }

    // 2. Fallback Stage A: WebRTC P2P Mesh / Signaling coordination
    if (VoxAppConfig.webrtcFallbackEnabled && _snapshot.seatIndex != null) {
      final webrtcReady = await _activateWebRtcFallback(
        roomId: roomId,
        userId: userId,
        seatIndex: _snapshot.seatIndex!,
      );
      if (webrtcReady) {
        return;
      }
    }

    // 3. Fallback Stage B: Agora RTC voice failover (when AGORA_APP_ID configured)
    final agoraId = _rtcConfig.agoraAppId?.trim() ?? '';
    if (agoraId.isNotEmpty) {
      await _activateAgoraFallback(
        roomId: roomId,
        userId: userId,
        agoraAppId: agoraId,
      );
      return;
    }

    // No external fallback credentials configured: retry primary or fail safely
    await _voiceService.joinVoiceChannel(
      roomId: roomId,
      userId: userId,
      seatIndex: _snapshot.seatIndex,
      startMuted: _isMicMuted,
    );
  }

  Future<bool> _activateWebRtcFallback({
    required String roomId,
    required String userId,
    required int seatIndex,
  }) async {
    try {
      debugPrint(
        '[AudioConnectionManager] Activating WebRTC Mesh fallback for room $roomId seat #$seatIndex',
      );
      _emit(
        _snapshot.copyWith(
          transportMode: AudioTransportMode.webrtcMesh,
          recoveryState: AudioRecoveryState.fallbackWebRtc,
          clearError: true,
        ),
      );
      await _signalingService.sendOffer(
        roomId: roomId,
        senderId: userId,
        targetId: 'all',
        sdpOffer: <String, dynamic>{
          'type': 'webrtc_fallback_announce',
          'transport': 'webrtc_mesh',
          'seatIndex': seatIndex,
          'reconnectAttempt': _snapshot.reconnectAttempt,
          'timestamp': DateTime.now().toIso8601String(),
        },
      );
      return true;
    } catch (e) {
      debugPrint('[AudioConnectionManager] WebRTC fallback failed: $e');
      return false;
    }
  }

  Future<void> _activateAgoraFallback({
    required String roomId,
    required String userId,
    required String agoraAppId,
  }) async {
    debugPrint(
      '[AudioConnectionManager] Switching to Agora RTC fallback channel=$roomId appIdPrefix=${agoraAppId.substring(0, math.min(6, agoraAppId.length))}',
    );
    _emit(
      _snapshot.copyWith(
        transportMode: AudioTransportMode.agoraRtc,
        recoveryState: AudioRecoveryState.fallbackAgora,
        clearError: true,
      ),
    );
    try {
      await _signalingService.sendOffer(
        roomId: roomId,
        senderId: userId,
        targetId: 'all',
        sdpOffer: <String, dynamic>{
          'type': 'agora_fallback_join',
          'transport': 'agora_rtc',
          'channelId': roomId,
          'seatIndex': _snapshot.seatIndex,
          'timestamp': DateTime.now().toIso8601String(),
        },
      );
    } catch (e) {
      debugPrint('[AudioConnectionManager] Agora fallback signaling notice: $e');
    }
  }

  /// Handles foreground/background audio continuity & OS permission refreshes.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isDisposed) return;

    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _emit(_snapshot.copyWith(isInBackground: true));
      if (_isSessionDesired && _muteWhenBackgrounded && !_isMicMuted) {
        _wasAutoMutedByBackground = true;
        _voiceService.setMicrophoneMute(true);
      }
      debugPrint('[AudioConnectionManager] App backgrounded — keeping audio session alive.');
    } else if (state == AppLifecycleState.resumed) {
      _emit(_snapshot.copyWith(isInBackground: false));
      if (_isSessionDesired) {
        // Re-check OS mic permissions in case user updated settings while away
        if (_snapshot.seatIndex != null) {
          checkAndRequestMicrophonePermission(requestIfDenied: false);
        }
        if (_wasAutoMutedByBackground) {
          _wasAutoMutedByBackground = false;
          _voiceService.setMicrophoneMute(_isMicMuted);
        }
        // Automatically recover if OS suspended the socket while backgrounded
        if (_voiceService.status == VoiceConnectionStatus.disconnected ||
            _voiceService.status == VoiceConnectionStatus.failed) {
          attemptRecovery();
        }
      }
      debugPrint('[AudioConnectionManager] App resumed — verified mic & audio connection.');
    }
  }

  void endSession() {
    _isSessionDesired = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _activeUserId = null;
    _wasAutoMutedByBackground = false;
    _emit(
      const AudioConnectionSnapshot(
        transportMode: AudioTransportMode.livekitSfu,
        recoveryState: AudioRecoveryState.idle,
      ),
    );
  }

  void _emit(AudioConnectionSnapshot next) {
    _snapshot = next;
    if (!_snapshotController.isClosed) {
      _snapshotController.add(next);
    }
  }

  void dispose() {
    _isDisposed = true;
    endSession();
    detachLifecycleObserver();
    _voiceStatusSub?.cancel();
    _snapshotController.close();
    _micPermissionController.close();
  }
}
