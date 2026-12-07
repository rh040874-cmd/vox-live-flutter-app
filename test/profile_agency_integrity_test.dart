import 'package:flutter_test/flutter_test.dart';
import 'package:vox_live/models/agency_model.dart';
import 'package:vox_live/models/user_model.dart';

void main() {
  group('Verified agency profile state', () {
    UserModel buildUser({
      bool isAgencyMember = false,
      String? agencyName,
    }) {
      return UserModel(
        id: 'user-1',
        numericId: '000001',
        name: 'VOX Member',
        avatar: '',
        isAgencyMember: isAgencyMember,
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

    test('requires a non-empty agency name for active membership', () {
      expect(
        buildUser(isAgencyMember: true, agencyName: null).hasVerifiedAgency,
        isFalse,
      );
      expect(
        buildUser(isAgencyMember: true, agencyName: '   ').hasVerifiedAgency,
        isFalse,
      );
    });

    test('accepts only an active member with a real agency name', () {
      expect(
        buildUser(
          isAgencyMember: true,
          agencyName: '  Verified Talent  ',
        ).hasVerifiedAgency,
        isTrue,
      );
    });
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
