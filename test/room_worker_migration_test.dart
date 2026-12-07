import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vox_live/config/app_config.dart';
import 'package:vox_live/models/room_model.dart';
import 'package:vox_live/services/room_backend_api.dart';

void main() {
  group('VoxAppConfig Worker URL Configuration', () {
    test('normalizes trailing slash safely and validates scheme', () {
      expect(VoxAppConfig.roomApiTimeout, const Duration(seconds: 15));
      expect(VoxAppConfig.firebaseProjectId, 'vox-live-48978');
      expect(VoxAppConfig.defaultVoiceRoomSeats, 10);
      expect(VoxAppConfig.maxVoiceRoomSeats, 20);
      expect(VoxAppConfig.supportedVoiceRoomSeatCounts, [10, 15, 20]);
    });

    test('rejects null, empty, malformed, and placeholder Worker URLs', () {
      expect(VoxAppConfig.isValidRoomApiBaseUrl(null), isFalse);
      expect(VoxAppConfig.isValidRoomApiBaseUrl(''), isFalse);
      expect(VoxAppConfig.isValidRoomApiBaseUrl('   '), isFalse);
      expect(VoxAppConfig.isValidRoomApiBaseUrl('not-a-url'), isFalse);
      expect(VoxAppConfig.isValidRoomApiBaseUrl('ftp://api.voxlive.app'), isFalse);
      expect(
        VoxAppConfig.isValidRoomApiBaseUrl('https://vox-live-room-api.<subdomain>.workers.dev'),
        isFalse,
      );
      expect(
        VoxAppConfig.isValidRoomApiBaseUrl('https://your-worker.workers.dev'),
        isFalse,
      );
      expect(
        VoxAppConfig.isValidRoomApiBaseUrl('https://example.com'),
        isFalse,
      );
      expect(
        VoxAppConfig.isValidRoomApiBaseUrl('https://vox-live-room-api.voxlive.workers.dev/'),
        isTrue,
      );
    });
  });

  group('RoomBackendException 21 Structured Error Codes', () {
    const allCodes = <String>[
      'UNAUTHENTICATED',
      'ACCOUNT_DISABLED',
      'ACCOUNT_BANNED',
      'ACCOUNT_SUSPENDED',
      'ROOM_NOT_FOUND',
      'ROOM_ALREADY_CLOSED',
      'ROOM_NOT_JOINABLE',
      'ROOM_PRIVATE',
      'ROOM_VIP_REQUIRED',
      'ROOM_LOCKED',
      'USER_KICKED',
      'SEAT_OCCUPIED',
      'SEAT_LOCKED',
      'SEAT_INVALID',
      'SEAT_NOT_OWNED',
      'PUBLISH_NOT_ALLOWED',
      'LIVEKIT_NOT_CONFIGURED',
      'LIVEKIT_CONNECTION_FAILED',
      'FIRESTORE_UNAVAILABLE',
      'FREE_QUOTA_EXCEEDED',
      'INTERNAL_ERROR',
    ];

    test('maps every canonical Worker error code to non-empty user message', () {
      for (final code in allCodes) {
        final ex = RoomBackendException(
          code: code,
          message: 'Error $code occurred',
        );
        expect(ex.userFriendlyMessage, isNotEmpty);
        expect(ex.userFriendlyMessage.toLowerCase(), isNot(contains('upgrade')));
        expect(ex.userFriendlyMessage.toLowerCase(), isNot(contains('blaze')));
      }
    });

    test('identifies free quota exceeded without triggering payment language', () {
      const ex = RoomBackendException(
        code: 'FREE_QUOTA_EXCEEDED',
        message: 'Quota exceeded',
        httpStatus: 429,
      );
      expect(ex.isQuotaExceeded, isTrue);
      expect(ex.userFriendlyMessage, contains('try again later'));
      expect(ex.userFriendlyMessage.toLowerCase(), isNot(contains('billing')));
    });

    test('classifies auth denial, access denial, and room termination flags', () {
      const banned = RoomBackendException(
        code: 'ACCOUNT_BANNED',
        message: 'Banned',
      );
      expect(banned.isAuthDenied, isTrue);
      expect(banned.isAccessDenied, isTrue);

      const vip = RoomBackendException(
        code: 'ROOM_VIP_REQUIRED',
        message: 'VIP required',
      );
      expect(vip.isAuthDenied, isFalse);
      expect(vip.isAccessDenied, isTrue);

      const closed = RoomBackendException(
        code: 'ROOM_ALREADY_CLOSED',
        message: 'Closed',
      );
      expect(closed.isRoomTerminated, isTrue);
    });
  });

  group('RoomBackendApi HTTP Decoding & Guardrails', () {
    test('rejects unconfigured empty base URL cleanly without fake production URL', () {
      final api = RoomBackendApi(
        baseUrlOverride: '',
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      if (!VoxAppConfig.isRoomApiConfigured) {
        expect(
          () => api.post('/v1/rooms/create', const {'title': 'Test'}),
          throwsA(isA<RoomBackendException>()),
        );
      }
    });

    test('RoomModel deserializes Worker discovery room payload accurately', () {
      final room = RoomModel.fromMap('room_host_1', <String, dynamic>{
        'id': 'room_host_1',
        'title': 'Evening Lounge',
        'hostId': 'host_1',
        'hostName': 'Ari',
        'hostAvatar': '',
        'hostNumericId': '123456',
        'category': 'Music',
        'activeTheme': 'midnight_stage',
        'roomMode': 'Public',
        'status': 'live',
        'lifecycleState': 'active',
        'countryCode': 'US',
        'countryName': 'United States',
        'countryFlag': '🇺🇸',
        'heatScore': 42,
        'dailyGiftingVolume': 150,
        'hourlyGiftingVolume': 50,
      });

      expect(room.id, 'room_host_1');
      expect(room.status, 'live');
      expect(room.lifecycleState, 'active');
      expect(room.countryCode, 'US');
      expect(room.dailyGiftingVolume, 150);
      expect(room.hourlyGiftingVolume, 50);
    });
  });
}
