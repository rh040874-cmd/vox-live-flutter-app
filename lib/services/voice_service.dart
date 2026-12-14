import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';
import 'room_backend_api.dart';

/// Connection states for the live audio voice channel
enum VoiceConnectionStatus {
  disconnected,
  connecting,
  connected,
  reconnecting,
  failed,
}

/// Dynamic voice state of an armchair participant
class VoiceParticipantState {
  final String userId;
  final int seatIndex;
  final bool isMuted;
  final bool isSpeaking;
  final double volumeLevel; // Real audio energy level: 0.0 to 1.0

  const VoiceParticipantState({
    required this.userId,
    required this.seatIndex,
    this.isMuted = false,
    this.isSpeaking = false,
    this.volumeLevel = 0.0,
  });

  VoiceParticipantState copyWith({
    bool? isMuted,
    bool? isSpeaking,
    double? volumeLevel,
  }) {
    return VoiceParticipantState(
      userId: userId,
      seatIndex: seatIndex,
      isMuted: isMuted ?? this.isMuted,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      volumeLevel: volumeLevel ?? this.volumeLevel,
    );
  }
}

/// WebRTC / RTC Audio Client Configuration
class RtcConfig {
  final String signalingServerUrl;
  final String? agoraAppId;
  final String? token;
  final bool enableNoiseSuppression;
  final bool enableEchoCancellation;

  const RtcConfig({
    this.signalingServerUrl = '',
    this.agoraAppId,
    this.token,
    this.enableNoiseSuppression = true,
    this.enableEchoCancellation = true,
  });
}

/// Production Voice Service Architecture
///
/// Implements live audio pipeline using genuine LiveKit SFU client,
/// microphone hardware permission checks, local AudioTrack publication,
/// remote track subscription, mute/unmute control, seat-wise participant audio state,
/// and reconnection lifecycle handling.
///
/// EXTERNAL REQUIREMENT / BLOCKER NOTICE:
/// Multi-user remote audio transmission across distributed physical devices
/// requires active LiveKit SFU credentials (LIVEKIT_API_KEY, LIVEKIT_API_SECRET, LIVEKIT_URL)
/// configured in the Cloudflare Worker Live Room backend. When external credentials are not supplied,
/// the service fails safely and records an explicit blocked message without fabricating fake audio.
class VoiceService {
  static final VoiceService _instance = VoiceService._internal();
  factory VoiceService() => _instance;
  VoiceService._internal() : _roomApi = RoomBackendApi();

  RoomBackendApi _roomApi;

  void configureBackendApi(RoomBackendApi api) {
    _roomApi = api;
  }

  VoiceConnectionStatus _status = VoiceConnectionStatus.disconnected;
  VoiceConnectionStatus get status => _status;

  final _statusController = StreamController<VoiceConnectionStatus>.broadcast();
  Stream<VoiceConnectionStatus> get statusStream => _statusController.stream;

  final Map<int, VoiceParticipantState> _seatStates = {};
  Map<int, VoiceParticipantState> get seatStates => Map.unmodifiable(_seatStates);

  final _speakersController = StreamController<Map<int, VoiceParticipantState>>.broadcast();
  Stream<Map<int, VoiceParticipantState>> get speakersStream => _speakersController.stream;

  bool _isMicMuted = false;
  bool get isMicMuted => _isMicMuted;

  bool _isAudioOutputMuted = false;
  bool get isAudioOutputMuted => _isAudioOutputMuted;

  bool _isHardwareAudioCaptured = false;
  bool get isHardwareAudioCaptured => _isHardwareAudioCaptured;

  String? _activeRoomId;
  String? _localUserId;
  int? _localSeatIndex;
  RtcConfig _rtcConfig = const RtcConfig();

  String? _liveKitToken;
  String? _sfuUrl;
  String? _externalBlockedMessage;
  bool _canPublish = false;
  String? _roomRole;
  DateTime? _tokenExpiresAt;
  Timer? _tokenRefreshTimer;
  VoidCallback? _onReconnectSync;
  void Function(String reason)? _onMembershipRevoked;

  String? get liveKitToken => _liveKitToken;
  String? get sfuUrl => _sfuUrl;
  String? get externalBlockedMessage => _externalBlockedMessage;
  bool get canPublish => _canPublish;
  String? get roomRole => _roomRole;
  DateTime? get tokenExpiresAt => _tokenExpiresAt;

  Room? _liveKitRoom;
  EventsListener<RoomEvent>? _roomListener;

  Room? get liveKitRoom => _liveKitRoom;

  void setSessionCallbacks({
    VoidCallback? onReconnectSync,
    void Function(String reason)? onMembershipRevoked,
  }) {
    _onReconnectSync = onReconnectSync;
    _onMembershipRevoked = onMembershipRevoked;
  }

  /// Configure WebRTC or third-party RTC engine credentials
  void configureRtc(RtcConfig config) {
    _rtcConfig = config;
    debugPrint('[VoiceService] RTC Engine configured. Signaling: ${_rtcConfig.signalingServerUrl.isNotEmpty ? "Available" : "Missing credentials"}');
  }

  /// Request microphone hardware permissions and connect to the room voice channel
  /// Integrates server-authoritative LiveKit SFU token generation and genuine room connection.
  /// If SFU credentials are not configured, explicitly sets failed status without fake success.
  Future<void> joinVoiceChannel({
    required String roomId,
    required String userId,
    int? seatIndex,
    bool startMuted = false,
  }) async {
    _tokenRefreshTimer?.cancel();
    _tokenRefreshTimer = null;

    _activeRoomId = roomId;
    _localUserId = userId;
    _localSeatIndex = seatIndex;
    _isMicMuted = startMuted;
    _externalBlockedMessage = null;
    _canPublish = false;
    _roomRole = null;
    _tokenExpiresAt = null;

    _updateStatus(VoiceConnectionStatus.connecting);

    try {
      // 1. Microphone Hardware Access is ONLY requested for seated broadcasters
      if (seatIndex != null) {
        _isHardwareAudioCaptured = await _requestMicrophonePermission();
        if (!_isHardwareAudioCaptured) {
          debugPrint('[VoiceService] Microphone access was not granted by platform.');
        }

        // Register seat participant state locally
        _seatStates[seatIndex] = VoiceParticipantState(
          userId: userId,
          seatIndex: seatIndex,
          isMuted: _isMicMuted,
          isSpeaking: false,
          volumeLevel: 0.0,
        );
        _speakersController.add(Map.from(_seatStates));
      } else {
        // Audience members are listeners only: do not request mic hardware
        _isHardwareAudioCaptured = false;
      }

      // 2. Request LiveKit SFU Access Token from Cloudflare Worker Live Room API
      // Seated broadcasters receive publisher grant; audience receives subscriber-only grant
      int? effectiveSeatIndex = seatIndex;
      String? expiresAtIso;
      try {
        final data = await _roomApi.post(
          '/v1/rooms/livekit-token',
          <String, dynamic>{'roomId': roomId},
        );
        _liveKitToken = data['token'] as String?;
        _sfuUrl = data['sfuUrl'] as String?;
        _canPublish = data['canPublish'] == true;
        _roomRole = data['role'] as String?;
        final serverSeat = (data['seatIndex'] as num?)?.toInt();
        if (serverSeat != null) {
          effectiveSeatIndex = serverSeat;
          _localSeatIndex = serverSeat;
        }
        expiresAtIso = data['expiresAtIso'] as String?;
        _tokenExpiresAt = expiresAtIso != null ? DateTime.tryParse(expiresAtIso)?.toUtc() : null;
      } on RoomBackendException catch (be) {
        debugPrint('[VoiceService] LiveKit token generation error: ${be.code} - ${be.message}');
        _externalBlockedMessage = be.userFriendlyMessage;
        _updateStatus(VoiceConnectionStatus.failed);
        if (be.isAccessDenied || be.isRoomTerminated) {
          _onMembershipRevoked?.call(be.userFriendlyMessage);
        }
        return;
      } catch (e) {
        debugPrint('[VoiceService] Error requesting /v1/rooms/livekit-token: $e');
        _externalBlockedMessage = 'Unable to connect to the Live Room audio token service.';
        _updateStatus(VoiceConnectionStatus.failed);
        return;
      }

      // If server granted seat without earlier mic permission request, request mic only if allowed to publish
      if (effectiveSeatIndex != null && _canPublish && !_isHardwareAudioCaptured) {
        _isHardwareAudioCaptured = await _requestMicrophonePermission();
      }

      // 3. Connect to genuine LiveKit Room (both broadcaster and audience)
      if (_sfuUrl != null && _liveKitToken != null) {
        try {
          await _connectToLiveKitRoom(
            sfuUrl: _sfuUrl!,
            token: _liveKitToken!,
            seatIndex: effectiveSeatIndex,
          );
          _scheduleTokenRefresh(expiresAtIso);
        } catch (connErr) {
          debugPrint('[VoiceService] LiveKit connection error: $connErr');
          _externalBlockedMessage = 'LiveKit SFU connection failed: $connErr';
          _updateStatus(VoiceConnectionStatus.failed);
          return;
        }
      } else {
        _externalBlockedMessage = 'Missing SFU URL or token from server.';
        _updateStatus(VoiceConnectionStatus.failed);
        return;
      }
    } catch (e) {
      debugPrint('[VoiceService] Error initializing voice channel: $e');
      _updateStatus(VoiceConnectionStatus.failed);
    }
  }

  void _scheduleTokenRefresh(String? expiresAtIso) {
    _tokenRefreshTimer?.cancel();
    _tokenRefreshTimer = null;
    if (_activeRoomId == null) return;

    final expiresAt = expiresAtIso != null
        ? DateTime.tryParse(expiresAtIso)?.toUtc()
        : _tokenExpiresAt;
    Duration delay = const Duration(minutes: 10);
    if (expiresAt != null) {
      final remaining = expiresAt.difference(DateTime.now().toUtc());
      final refreshMs = (remaining.inMilliseconds * 0.75).round();
      final clampedMs = refreshMs < 20000 ? 20000 : refreshMs;
      delay = Duration(milliseconds: clampedMs);
    }

    _tokenRefreshTimer = Timer(delay, () {
      unawaited(_refreshTokenSilently());
    });
  }

  Future<void> _refreshTokenSilently() async {
    final roomId = _activeRoomId;
    if (roomId == null || roomId.isEmpty) return;

    try {
      final data = await _roomApi.post(
        '/v1/rooms/livekit-token',
        <String, dynamic>{'roomId': roomId},
      );
      if (_activeRoomId != roomId) return;

      final newToken = data['token'] as String?;
      final newSfuUrl = data['sfuUrl'] as String? ?? _sfuUrl;
      final newCanPublish = data['canPublish'] == true;
      final newRole = data['role'] as String?;
      final serverSeat = (data['seatIndex'] as num?)?.toInt();
      final expiresAtIso = data['expiresAtIso'] as String?;
      final prevCanPublish = _canPublish;

      _canPublish = newCanPublish;
      _roomRole = newRole;
      _tokenExpiresAt = expiresAtIso != null ? DateTime.tryParse(expiresAtIso)?.toUtc() : null;

      if (!newCanPublish || serverSeat == null) {
        await revokePublishGrantImmediately(keepConnection: true);
      }

      if (newToken != null &&
          newSfuUrl != null &&
          (newToken != _liveKitToken || newCanPublish != prevCanPublish)) {
        _liveKitToken = newToken;
        _sfuUrl = newSfuUrl;
        _localSeatIndex = serverSeat;
        await _connectToLiveKitRoom(
          sfuUrl: newSfuUrl,
          token: newToken,
          seatIndex: serverSeat,
        );
      }
      _scheduleTokenRefresh(expiresAtIso);
    } on RoomBackendException catch (be) {
      debugPrint('[VoiceService] Token refresh denied: ${be.code} - ${be.message}');
      if (be.isAccessDenied || be.isRoomTerminated) {
        await revokePublishGrantImmediately();
        _onMembershipRevoked?.call(be.userFriendlyMessage);
      } else {
        _tokenRefreshTimer = Timer(const Duration(seconds: 30), () {
          unawaited(_refreshTokenSilently());
        });
      }
    } catch (e) {
      debugPrint('[VoiceService] Token refresh failed: $e');
      _tokenRefreshTimer = Timer(const Duration(seconds: 30), () {
        unawaited(_refreshTokenSilently());
      });
    }
  }

  /// Establishes the real LiveKit Room connection and binds event listeners
  Future<void> _connectToLiveKitRoom({
    required String sfuUrl,
    required String token,
    int? seatIndex,
  }) async {
    // Clean up previous room if any
    if (_liveKitRoom != null) {
      await _liveKitRoom!.disconnect();
      await _liveKitRoom!.dispose();
      _liveKitRoom = null;
    }
    _roomListener?.dispose();
    _roomListener = null;

    _liveKitRoom = Room(
      roomOptions: const RoomOptions(
        defaultAudioPublishOptions: AudioPublishOptions(
          dtx: true,
        ),
      ),
    );

    _roomListener = _liveKitRoom!.createListener();

    _roomListener!
      ..on<RoomConnectedEvent>((event) {
        debugPrint('[VoiceService] LiveKit Room Connected: ${event.room.name}');
        _updateStatus(VoiceConnectionStatus.connected);
      })
      ..on<RoomReconnectingEvent>((event) {
        debugPrint('[VoiceService] LiveKit Room Reconnecting...');
        _updateStatus(VoiceConnectionStatus.reconnecting);
      })
      ..on<RoomReconnectedEvent>((event) {
        debugPrint(
          '[VoiceService] LiveKit Room Reconnected: ${_liveKitRoom?.name ?? _activeRoomId ?? 'unknown'}',
        );
        _updateStatus(VoiceConnectionStatus.connected);
        _onReconnectSync?.call();
        unawaited(_refreshTokenSilently());
      })
      ..on<RoomDisconnectedEvent>((event) {
        debugPrint('[VoiceService] LiveKit Room Disconnected: ${event.reason}');
        _updateStatus(VoiceConnectionStatus.disconnected);
      })
      ..on<ActiveSpeakersChangedEvent>((event) {
        // Real audio metering from LiveKit SFU active speakers
        for (final speaker in event.speakers) {
          _handleLiveKitSpeaker(speaker);
        }
      })
      ..on<TrackSubscribedEvent>((event) async {
        debugPrint('[VoiceService] Remote track subscribed: ${event.track.sid} from ${event.participant.identity}');
        // If user has muted audio output (speaker), immediately silence the incoming remote track
        if (_isAudioOutputMuted) {
          try {
            await event.track.disable();
          } catch (e) {
            debugPrint('[VoiceService] Error silencing remote track: $e');
          }
        }
      })
      ..on<ParticipantDisconnectedEvent>((event) {
        debugPrint('[VoiceService] Participant disconnected: ${event.participant.identity}');
        _handleParticipantDisconnected(event.participant.identity);
      });

    // Connect to the remote LiveKit SFU server
    await _liveKitRoom!.connect(sfuUrl, token);

    // Publish local mic track strictly if seated, permitted by server canPublish, hardware captured, and unmuted
    final shouldPublish =
        seatIndex != null && _canPublish && _isHardwareAudioCaptured && !_isMicMuted;
    if (shouldPublish) {
      await _liveKitRoom!.localParticipant?.setMicrophoneEnabled(true);
      debugPrint('[VoiceService] Published local microphone track to LiveKit SFU.');
    } else {
      try {
        await _liveKitRoom!.localParticipant?.setMicrophoneEnabled(false);
      } catch (_) {}
    }
  }

  void _handleLiveKitSpeaker(Participant speaker) {
    final targetUid = speaker.identity;
    for (final entry in _seatStates.entries) {
      if (entry.value.userId == targetUid) {
        _seatStates[entry.key] = entry.value.copyWith(
          volumeLevel: (speaker.audioLevel).clamp(0.0, 1.0),
          isSpeaking: speaker.isSpeaking && !entry.value.isMuted,
        );
      }
    }
    _speakersController.add(Map.from(_seatStates));
  }

  void _handleParticipantDisconnected(String identity) {
    for (final entry in _seatStates.entries) {
      if (entry.value.userId == identity) {
        _seatStates.remove(entry.key);
        break;
      }
    }
    _speakersController.add(Map.from(_seatStates));
  }

  /// Requests hardware microphone permission using permission_handler
  Future<bool> _requestMicrophonePermission() async {
    try {
      if (kIsWeb) {
        return true;
      }
      final status = await Permission.microphone.request();
      return status.isGranted;
    } catch (e) {
      debugPrint('[VoiceService] Error requesting mic permission: $e');
      return false;
    }
  }

  /// Immediately stops local microphone publishing and clears local stage grant
  /// when a user is demoted, muted by host, kicked, or leaves a seat.
  Future<void> revokePublishGrantImmediately({bool keepConnection = true}) async {
    _canPublish = false;
    _isMicMuted = true;
    try {
      await _liveKitRoom?.localParticipant?.setMicrophoneEnabled(false);
    } catch (e) {
      debugPrint('[VoiceService] Error disabling mic on revoke: $e');
    }
    if (!keepConnection) {
      updateLocalSeat(null);
    } else if (_localSeatIndex != null && _seatStates.containsKey(_localSeatIndex)) {
      final current = _seatStates[_localSeatIndex!]!;
      _seatStates[_localSeatIndex!] = current.copyWith(
        isMuted: true,
        isSpeaking: false,
        volumeLevel: 0.0,
      );
      _speakersController.add(Map.from(_seatStates));
    }
  }

  /// Synchronizes client publish state and LiveKit token grant with Firestore seat/room state.
  Future<void> syncPermissionState({
    required bool canPublish,
    String? role,
    int? seatIndex,
  }) async {
    final prevCanPublish = _canPublish;
    final prevSeat = _localSeatIndex;
    _canPublish = canPublish;
    if (role != null) {
      _roomRole = role;
    }
    if (seatIndex != _localSeatIndex) {
      updateLocalSeat(seatIndex);
    }

    if (!canPublish || seatIndex == null) {
      await revokePublishGrantImmediately(keepConnection: seatIndex != null);
      if (prevCanPublish && _activeRoomId != null) {
        unawaited(_refreshTokenSilently());
      }
      return;
    }

    if ((!prevCanPublish || prevSeat == null) && _activeRoomId != null) {
      _isHardwareAudioCaptured = await _requestMicrophonePermission();
      unawaited(_refreshTokenSilently());
    }

    if (_liveKitRoom?.localParticipant != null) {
      try {
        await _liveKitRoom!.localParticipant!
            .setMicrophoneEnabled(_canPublish && _isHardwareAudioCaptured && !_isMicMuted);
      } catch (e) {
        debugPrint('[VoiceService] Error syncing mic state: $e');
      }
    }
  }

  /// Update local armchair index when moving or taking a seat
  void updateLocalSeat(int? newSeatIndex) {
    if (_localSeatIndex != null) {
      _seatStates.remove(_localSeatIndex);
    }
    _localSeatIndex = newSeatIndex;
    if (newSeatIndex != null && _localUserId != null) {
      _seatStates[newSeatIndex] = VoiceParticipantState(
        userId: _localUserId!,
        seatIndex: newSeatIndex,
        isMuted: _isMicMuted,
        isSpeaking: false,
        volumeLevel: 0.0,
      );
    }
    _speakersController.add(Map.from(_seatStates));
  }

  /// Toggle or set local microphone mute state
  Future<void> setMicrophoneMute(bool muted) async {
    _isMicMuted = muted;
    final allowEnable = !muted && _canPublish && _localSeatIndex != null;
    if (_liveKitRoom?.localParticipant != null) {
      try {
        await _liveKitRoom!.localParticipant!.setMicrophoneEnabled(allowEnable);
      } catch (e) {
        debugPrint('[VoiceService] Error toggling LiveKit mic: $e');
      }
    }

    if (_localSeatIndex != null && _seatStates.containsKey(_localSeatIndex)) {
      final current = _seatStates[_localSeatIndex!]!;
      _seatStates[_localSeatIndex!] = current.copyWith(
        isMuted: muted || !_canPublish,
        isSpeaking: (muted || !_canPublish) ? false : current.isSpeaking,
        volumeLevel: (muted || !_canPublish) ? 0.0 : current.volumeLevel,
      );
      _speakersController.add(Map.from(_seatStates));
    }
  }

  /// Toggle or set audio output (listening) mute state
  Future<void> setAudioOutputMute(bool muted) async {
    _isAudioOutputMuted = muted;
    if (_liveKitRoom != null) {
      for (final participant in _liveKitRoom!.remoteParticipants.values) {
        for (final publication in participant.audioTrackPublications) {
          try {
            if (muted) {
              await publication.track?.disable();
              await publication.unsubscribe();
            } else {
              await publication.subscribe();
              await publication.track?.enable();
            }
          } catch (e) {
            debugPrint('[VoiceService] Error updating remote audio mute state: $e');
          }
        }
      }
    }
  }

  /// Updates audio energy level for a specific participant (from real RTC AudioVolumeIndication)
  void updateParticipantVolume({
    required int seatIndex,
    required double volumeLevel,
    required bool isSpeaking,
  }) {
    if (_seatStates.containsKey(seatIndex)) {
      final current = _seatStates[seatIndex]!;
      _seatStates[seatIndex] = current.copyWith(
        volumeLevel: volumeLevel.clamp(0.0, 1.0),
        isSpeaking: isSpeaking && !current.isMuted,
      );
      _speakersController.add(Map.from(_seatStates));
    }
  }

  /// Disconnect and release all voice and audio resources cleanly
  Future<void> leaveVoiceChannel() async {
    _tokenRefreshTimer?.cancel();
    _tokenRefreshTimer = null;

    if (_liveKitRoom != null) {
      try {
        await _liveKitRoom!.disconnect();
        await _liveKitRoom!.dispose();
      } catch (e) {
        debugPrint('[VoiceService] Error releasing LiveKit room: $e');
      }
      _liveKitRoom = null;
    }
    _roomListener?.dispose();
    _roomListener = null;

    _seatStates.clear();
    _activeRoomId = null;
    _localUserId = null;
    _localSeatIndex = null;
    _liveKitToken = null;
    _canPublish = false;
    _roomRole = null;
    _tokenExpiresAt = null;
    _isHardwareAudioCaptured = false;
    _updateStatus(VoiceConnectionStatus.disconnected);
    _speakersController.add({});
  }

  void _updateStatus(VoiceConnectionStatus newStatus) {
    _status = newStatus;
    if (!_statusController.isClosed) {
      _statusController.add(newStatus);
    }
  }

  void dispose() {
    leaveVoiceChannel();
    _statusController.close();
    _speakersController.close();
  }
}
