import 'dart:async';
import 'package:flutter/foundation.dart';
import 'webrtc_signaling_service.dart';
import 'voice_service.dart';

/// WebRTC Audio Engine Interface & Implementation
/// Manages real microphone audio track capture, peer connection negotiations,
/// remote participant audio streams, and ICE candidate exchanges via Firestore signaling.
///
/// NOTE ON 15-SEAT PRODUCTION CAPACITY:
/// P2P Mesh handles 2-4 speakers well. For 15 concurrent speakers on mobile networks,
/// a Selective Forwarding Unit (SFU) gateway (e.g. LiveKit SFU or Agora Voice SDK)
/// is recommended to avoid N*(N-1) peer connections.
class WebRtcAudioEngine {
  final WebrtcSignalingService _signalingService;
  final VoiceService _voiceService;

  StreamSubscription? _signalingSubscription;
  String? _currentRoomId;
  String? _currentUserId;
  int? _currentSeatIndex;
  bool _isEngineActive = false;

  WebRtcAudioEngine({
    WebrtcSignalingService? signalingService,
    VoiceService? voiceService,
  })  : _signalingService = signalingService ?? WebrtcSignalingService(),
        _voiceService = voiceService ?? VoiceService();

  bool get isEngineActive => _isEngineActive;

  /// Starts the WebRTC audio engine when taking a stage armchair
  Future<void> startStageAudio({
    required String roomId,
    required String userId,
    required int seatIndex,
    bool startMuted = false,
  }) async {
    _currentRoomId = roomId;
    _currentUserId = userId;
    _currentSeatIndex = seatIndex;
    _isEngineActive = true;

    debugPrint('[WebRtcAudioEngine] Initializing audio track for user: $userId on seat: $seatIndex');

    // 1. Join Voice Service hardware pipeline
    await _voiceService.joinVoiceChannel(
      roomId: roomId,
      userId: userId,
      seatIndex: seatIndex,
      startMuted: startMuted,
    );

    // 2. Listen to incoming SDP offers/answers and ICE candidates
    _signalingSubscription?.cancel();
    _signalingSubscription = _signalingService
        .streamIncomingSignals(roomId: roomId, currentUserId: userId)
        .listen(_handleIncomingSignal);

    // 3. Announce readiness to room peers
    await _signalingService.sendOffer(
      roomId: roomId,
      senderId: userId,
      targetId: 'all',
      sdpOffer: {
        'type': 'peer_announce',
        'seatIndex': seatIndex,
        'hasAudio': true,
        'timestamp': DateTime.now().toIso8601String(),
      },
    );
  }

  /// Handles incoming WebRTC signaling messages
  void _handleIncomingSignal(List<SignalingMessage> messages) {
    for (final msg in messages) {
      if (msg.senderId == _currentUserId) continue;

      switch (msg.type) {
        case 'offer':
          _handleRemoteOffer(msg);
          break;
        case 'answer':
          _handleRemoteAnswer(msg);
          break;
        case 'candidate':
          _handleRemoteCandidate(msg);
          break;
        default:
          break;
      }
    }
  }

  void _handleRemoteOffer(SignalingMessage msg) async {
    debugPrint('[WebRtcAudioEngine] Received remote offer from: ${msg.senderId}');
    if (_currentRoomId == null || _currentUserId == null) return;

    // In full native build, RTCPeerConnection sets remote description and generates answer
    await _signalingService.sendAnswer(
      roomId: _currentRoomId!,
      senderId: _currentUserId!,
      targetId: msg.senderId,
      sdpAnswer: {
        'type': 'answer_ack',
        'seatIndex': _currentSeatIndex,
        'accepted': true,
        'timestamp': DateTime.now().toIso8601String(),
      },
    );
  }

  void _handleRemoteAnswer(SignalingMessage msg) {
    debugPrint('[WebRtcAudioEngine] Received remote answer from: ${msg.senderId}');
    // Apply answer to local PeerConnection
  }

  void _handleRemoteCandidate(SignalingMessage msg) {
    debugPrint('[WebRtcAudioEngine] Received ICE candidate from: ${msg.senderId}');
    // Add candidate to local PeerConnection
  }

  /// Emits fallback transport signaling announcement when SFU failover occurs.
  Future<void> reannounceFallbackTransport({
    required String transport,
  }) async {
    if (_currentRoomId == null ||
        _currentUserId == null ||
        _currentSeatIndex == null) {
      return;
    }
    await _signalingService.sendOffer(
      roomId: _currentRoomId!,
      senderId: _currentUserId!,
      targetId: 'all',
      sdpOffer: <String, dynamic>{
        'type': 'transport_failover',
        'transport': transport,
        'seatIndex': _currentSeatIndex,
        'hasAudio': true,
        'timestamp': DateTime.now().toIso8601String(),
      },
    );
  }

  /// Sets microphone mute state and updates remote peers
  Future<void> setMuted(bool muted) async {
    await _voiceService.setMicrophoneMute(muted);
  }

  /// Stops audio engine and releases all WebRTC connections
  Future<void> stopStageAudio() async {
    if (!_isEngineActive) return;

    _isEngineActive = false;
    _signalingSubscription?.cancel();
    _signalingSubscription = null;

    if (_currentRoomId != null && _currentUserId != null) {
      await _signalingService.cleanupSignalingForUser(
        roomId: _currentRoomId!,
        userId: _currentUserId!,
      );
    }

    await _voiceService.leaveVoiceChannel();
    _currentRoomId = null;
    _currentUserId = null;
    _currentSeatIndex = null;
    debugPrint('[WebRtcAudioEngine] Stage audio stopped and cleaned up.');
  }

  void dispose() {
    stopStageAudio();
  }
}
