import 'package:flutter_test/flutter_test.dart';
import 'package:vox_live/services/family_service.dart';

void main() {
  group('FamilySnapshot', () {
    test('parses a family, member summaries and a pending invitation', () {
      final snapshot = FamilySnapshot.fromMap(<String, dynamic>{
        'success': true,
        'family': <String, dynamic>{
          'familyId': 'family-123',
          'familyName': 'VOX Stars',
          'ownerUserId': 'owner-uid',
          'memberCount': 2,
        },
        'members': <Map<String, dynamic>>[
          <String, dynamic>{
            'userId': 'owner-uid',
            'name': 'Owner',
            'avatar': 'https://example.test/owner.png',
            'role': 'owner',
          },
          <String, dynamic>{
            'userId': 'member-uid',
            'name': 'Member',
            'avatar': '',
            'role': 'member',
          },
        ],
        'pendingInvite': <String, dynamic>{
          'inviteId': 'invite-123',
          'familyId': 'family-123',
          'familyName': 'VOX Stars',
          'inviterUserId': 'owner-uid',
          'status': 'pending',
        },
      });

      expect(snapshot.hasFamily, isTrue);
      expect(snapshot.familyId, 'family-123');
      expect(snapshot.familyName, 'VOX Stars');
      expect(snapshot.ownerUserId, 'owner-uid');
      expect(snapshot.members, hasLength(2));
      expect(snapshot.members.first.role, 'owner');
      expect(snapshot.members.last.name, 'Member');
      expect(snapshot.hasPendingInvite, isTrue);
      expect(snapshot.pendingInvite?['inviteId'], 'invite-123');
    });

    test('handles an account with no family and no pending invitation', () {
      final snapshot = FamilySnapshot.fromMap(<String, dynamic>{
        'success': true,
        'family': null,
        'members': <dynamic>[],
        'pendingInvite': null,
      });

      expect(snapshot.hasFamily, isFalse);
      expect(snapshot.hasPendingInvite, isFalse);
      expect(snapshot.members, isEmpty);
      expect(snapshot.familyId, isEmpty);
    });

    test('ignores malformed member entries instead of crashing the screen', () {
      final snapshot = FamilySnapshot.fromMap(<String, dynamic>{
        'family': <String, dynamic>{'familyId': 'family-456'},
        'members': <dynamic>[
          <String, dynamic>{'userId': 'member-1', 'name': 'First'},
          'invalid-member',
          null,
        ],
      });

      expect(snapshot.members, hasLength(1));
      expect(snapshot.members.single.userId, 'member-1');
      expect(snapshot.members.single.role, 'member');
    });
  });
}
