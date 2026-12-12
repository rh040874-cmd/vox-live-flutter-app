import 'package:flutter_test/flutter_test.dart';
import 'package:vox_live/models/room_model.dart';
import 'package:vox_live/models/user_model.dart';

UserModel _user({
  required String uid,
  bool vip = false,
  String tier = 'none',
  int level = 0,
  DateTime? expiry,
}) {
  return UserModel(
    id: uid,
    numericId: '123456',
    name: uid,
    avatar: '',
    isVip: vip,
    vipTier: tier,
    vipLevel: level,
    vipExpiresAt: expiry,
  );
}

void main() {
  group('Persistent room identity and seat capacity', () {
    test('new room stores its creator separately from the current host', () {
      final room = RoomModel(
        id: 'room-1',
        ownerId: 'creator-uid',
        title: 'My room',
        host: _user(uid: 'current-host'),
        seatCount: 10,
        seats: List.generate(10, (index) => VoiceSeat(seatIndex: index)),
      );

      expect(room.creatorUid, 'creator-uid');
      expect(room.hostId, 'current-host');
      expect(room.roleForUser('creator-uid'), 'host');
      expect(room.roleForUser('current-host'), 'host');
      expect(room.toMap()['ownerId'], 'creator-uid');
      expect(room.toMap()['seatCount'], 10);
      expect(room.canManageRoomMusic('creator-uid'), isTrue);
      expect(room.canManageRoomMusic('current-host'), isFalse);
      expect(room.canManageRoomMusic(''), isFalse);
    });

    test('legacy room without an explicit owner UID grants no music management fallback', () {
      final legacyRoom = RoomModel(
        id: 'legacy-room',
        title: 'Legacy room',
        host: _user(uid: 'current-host'),
        seats: List.generate(15, (index) => VoiceSeat(seatIndex: index)),
      );
      expect(legacyRoom.ownerId, '');
      expect(legacyRoom.canManageRoomMusic('current-host'), isFalse);
    });

    test('RoomModel accepts only persisted supported capacity values', () {
      for (final count in const [10, 15, 20]) {
        final room = RoomModel.fromMap('room-$count', <String, dynamic>{
          'ownerId': 'owner',
          'hostId': 'owner',
          'hostName': 'Owner',
          'title': 'Capacity $count',
          'seatCount': count,
          'status': 'live',
          'lifecycleState': 'active',
        });
        expect(room.seatCount, count);
        expect(room.seats, hasLength(count));
      }
    });

    test('legacy room host is not silently promoted to immutable room owner', () {
      final legacyRoom = RoomModel.fromMap('legacy-room', <String, dynamic>{
        'hostId': 'current-host',
        'hostName': 'Current Host',
        'title': 'Legacy room',
        'status': 'live',
        'lifecycleState': 'active',
      });

      expect(legacyRoom.ownerId, isEmpty);
      expect(legacyRoom.creatorUid, 'current-host');
      expect(legacyRoom.roleForUser('current-host'), 'host');
      expect(legacyRoom.canManageRoomMusic('current-host'), isFalse);
      expect(legacyRoom.toMap().containsKey('ownerId'), isFalse);
    });

    test('legacy room without seatCount keeps its old 15-seat capacity', () {
      final room = RoomModel.fromMap('legacy-room', <String, dynamic>{
        'hostId': 'owner',
        'hostName': 'Owner',
        'title': 'Legacy room',
        'status': 'live',
        'lifecycleState': 'active',
      });
      expect(room.seatCount, 15);
      expect(room.seats, hasLength(15));
      expect(room.creatorUid, 'owner');
    });
  });

  test('room cover thumbnail survives a Firestore model round trip', () {
    const coverUrl =
        'https://firebasestorage.googleapis.com/v0/b/vox-live-48978.firebasestorage.app/o/users%2Fowner-uid%2Froom-covers%2F123.jpg?alt=media&token=test-token';
    final original = RoomModel(
      id: 'room-cover',
      ownerId: 'owner-uid',
      title: 'Cover room',
      host: _user(uid: 'owner-uid'),
      thumbnail: coverUrl,
      seatCount: 10,
      seats: List.generate(10, (index) => VoiceSeat(seatIndex: index)),
    );

    final restored = RoomModel.fromMap(
      'room-cover',
      original.toMap(),
    );

    expect(restored.thumbnail, coverUrl);
    expect(restored.toMap()['thumbnail'], coverUrl);
    expect(restored.creatorUid, 'owner-uid');
  });

  group('VIP Anti-Kick entitlements', () {
    test('active VIP 4 is protected in public rooms but not universally', () {
      final user = _user(
        uid: 'vip4-user',
        vip: true,
        tier: 'vip4',
        level: 4,
        expiry: DateTime.now().add(const Duration(days: 30)),
      );

      expect(user.hasActiveVip, isTrue);
      expect(user.hasPublicRoomAntiKickProtection, isTrue);
      expect(user.hasUniversalAntiKickProtection, isFalse);
    });

    test('active VIP 7 has universal Anti-Kick protection', () {
      final user = _user(
        uid: 'vip7-user',
        vip: true,
        tier: 'vip7',
        level: 7,
        expiry: DateTime.now().add(const Duration(days: 30)),
      );

      expect(user.hasPublicRoomAntiKickProtection, isTrue);
      expect(user.hasUniversalAntiKickProtection, isTrue);
    });

    test('expired VIP tier does not grant Anti-Kick protection', () {
      final user = _user(
        uid: 'expired-vip',
        vip: true,
        tier: 'vip7',
        level: 7,
        expiry: DateTime.now().subtract(const Duration(minutes: 1)),
      );

      expect(user.hasActiveVip, isFalse);
      expect(user.hasPublicRoomAntiKickProtection, isFalse);
      expect(user.hasUniversalAntiKickProtection, isFalse);
    });

    test('room member requires explicit server verification of Anti-Kick state', () {
      final unverified = RoomMemberModel.fromMap('member-uid', <String, dynamic>{
        'uid': 'member-uid',
        'name': 'Unverified member',
        'antiKickProtected': false,
      });
      expect(unverified.antiKickVerified, isFalse);

      final protected = RoomMemberModel.fromMap('protected-uid', <String, dynamic>{
        'uid': 'protected-uid',
        'name': 'Protected member',
        'antiKickVerified': true,
        'antiKickProtected': true,
      });
      expect(protected.antiKickVerified, isTrue);
      expect(protected.antiKickProtected, isTrue);

      final eligible = RoomMemberModel.fromMap('eligible-uid', <String, dynamic>{
        'uid': 'eligible-uid',
        'name': 'Eligible member',
        'antiKickVerified': true,
        'antiKickProtected': false,
      });
      expect(eligible.antiKickVerified, isTrue);
      expect(eligible.antiKickProtected, isFalse);
    });
  });
}
