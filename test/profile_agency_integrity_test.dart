import 'package:flutter_test/flutter_test.dart';
import 'package:vox_live/models/agency_model.dart';
import 'package:vox_live/models/user_model.dart';

void main() {
  group('Verified agency profile state', () {
    UserModel buildUser({
      bool isAgencyMember = false,
      String? agencyId,
      String? agencyName,
    }) {
      return UserModel(
        id: 'user-1',
        numericId: '000001',
        name: 'VOX Member',
        avatar: '',
        isAgencyMember: isAgencyMember,
        agencyId: agencyId,
        agencyName: agencyName,
      );
    }

    test('does not show an old agency name when membership is inactive', () {
      expect(
        buildUser(
          isAgencyMember: false,
          agencyName: 'Former Agency',
        ).hasVerifiedAgency,
        isFalse,
      );
    });

    test('requires a verified agency ID and name for active membership', () {
      expect(
        buildUser(isAgencyMember: true, agencyName: null).hasVerifiedAgency,
        isFalse,
      );
      expect(
        buildUser(isAgencyMember: true, agencyName: '   ').hasVerifiedAgency,
        isFalse,
      );
      expect(
        buildUser(isAgencyMember: true, agencyName: 'Valid Name').hasVerifiedAgency,
        isFalse,
      );
    });

    test('accepts only an active member with a real agency name', () {
      expect(
        buildUser(
          isAgencyMember: true,
          agencyId: 'verified-agency-id',
          agencyName: '  Verified Talent  ',
        ).hasVerifiedAgency,
        isTrue,
      );
    });
  });


  test('uploaded profile picture URL round-trips through Firestore profile data', () {
    const profilePhotoUrl =
        'https://firebasestorage.googleapis.com/v0/b/vox-live-48978.firebasestorage.app/o/users%2Fuser-1%2Fprofile%2F123.jpg?alt=media&token=test-token';

    final user = UserModel.fromMap('user-1', <String, dynamic>{
      'id': 'user-1',
      'numericId': '000001',
      'name': 'VOX Member',
      'avatar': profilePhotoUrl,
    });

    expect(user.avatar, profilePhotoUrl);
    expect(user.toMap()['avatar'], profilePhotoUrl);
  });

  test('agency ID and membership flags round-trip from Firestore profile data', () {
    final user = UserModel.fromMap('user-1', <String, dynamic>{
      'id': 'user-1',
      'numericId': '000001',
      'name': 'VOX Member',
      'avatar': '',
      'isAgencyMember': true,
      'agencyId': 'agency-123',
      'agencyName': 'Verified Talent',
    });
    expect(user.agencyId, 'agency-123');
    expect(user.hasVerifiedAgency, isTrue);
    expect(user.toMap()['agencyId'], 'agency-123');
  });

  test('missing agency names remain empty instead of becoming a fake brand', () {
    final agency = AgencyModel.fromMap(<String, dynamic>{
      'agencyId': 'agency-1',
      'ownerUserId': 'owner-1',
      'commissionRate': 0.20,
      'createdAt': DateTime.utc(2026, 12, 1),
    });

    expect(agency.agencyName, isEmpty);
  });
}
