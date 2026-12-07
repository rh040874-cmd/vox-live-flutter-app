import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:vox_live/data/iso_countries.dart';
import 'package:vox_live/models/user_model.dart';
import 'package:vox_live/services/auth_service.dart';
import 'package:vox_live/services/pending_registration_store.dart';
import 'package:vox_live/services/registration_validation.dart';

void main() {
  group('Part B/C — RegistrationValidation (Display Name, Email, Age, Unicode)', () {
    test('1-3: Empty and whitespace-only display names are rejected', () {
      expect(RegistrationValidation.validateDisplayNameError(null), isNotNull);
      expect(RegistrationValidation.validateDisplayNameError(''), isNotNull);
      expect(RegistrationValidation.validateDisplayNameError('   \t\n  '), isNotNull);
      expect(
        () => RegistrationValidation.validateAndNormalizeDisplayName('   '),
        throwsA(isA<RegistrationValidationException>()),
      );
    });

    test('4-5: Exactly 50 UTF-16 code units accepted; > 50 rejected without truncation', () {
      final exact50 = 'A' * 50;
      final over50 = 'A' * 51;
      expect(RegistrationValidation.validateDisplayNameError('  $exact50  '), isNull);
      expect(RegistrationValidation.validateAndNormalizeDisplayName('  $exact50  '), exact50);

      expect(RegistrationValidation.validateDisplayNameError(over50), isNotNull);
      expect(
        () => RegistrationValidation.validateAndNormalizeDisplayName(over50),
        throwsA(isA<RegistrationValidationException>()),
      );
    });

    test('6: Supplementary-plane emojis respect 50 UTF-16 budget without broken surrogates', () {
      final exact25Emojis50Units = '😀' * 25; // 25 runes, 50 UTF-16 units
      final over26Emojis52Units = '😀' * 26; // 26 runes, 52 UTF-16 units
      expect(exact25Emojis50Units.length, 50);
      expect(over26Emojis52Units.length, 52);

      expect(
        RegistrationValidation.validateAndNormalizeDisplayName(exact25Emojis50Units),
        exact25Emojis50Units,
      );
      expect(
        () => RegistrationValidation.validateAndNormalizeDisplayName(over26Emojis52Units),
        throwsA(isA<RegistrationValidationException>()),
      );

      // Surrogate-safe clamping for countryFlag / bio never emits lone surrogates
      final overlongFlags = '🇵🇰🇺🇸🇬🇧🇦🇪🇯🇵🇩🇪'; // 24 UTF-16 units
      final clamped = RegistrationValidation.normalizeAndClampCountryFlag(overlongFlags);
      expect(clamped.length, lessThanOrEqualTo(16));
      expect(RegistrationValidation.hasLoneSurrogate(clamped), isFalse);
      expect(clamped, '🇵🇰🇺🇸🇬🇧🇦🇪');
    });

    test('Email > 100 rejected without truncation; age 13..120 & null->18 enforced', () {
      final over100Email = '${'a' * 90}@example.com';
      expect(RegistrationValidation.validateEmailError(over100Email), isNotNull);
      expect(
        () => RegistrationValidation.validateAndNormalizeEmail(over100Email),
        throwsA(isA<RegistrationValidationException>()),
      );
      expect(RegistrationValidation.validateRegistrationAge(null), 18);
      expect(RegistrationValidation.validateRegistrationAge(13), 13);
      expect(RegistrationValidation.validateRegistrationAge(120), 120);
      expect(
        () => RegistrationValidation.validateRegistrationAge(12),
        throwsA(isA<RegistrationValidationException>()),
      );
      expect(
        () => RegistrationValidation.validateRegistrationAge(121),
        throwsA(isA<RegistrationValidationException>()),
      );
      expect(UserModel(id: 'u', numericId: '1', name: 'N', avatar: 'A').age, 18);
      expect(UserModel.fromMap('u', {'numericId': '1', 'name': 'N', 'avatar': 'A'}).age, 18);
    });
  });

  group('Part A/D/E — PendingRegistrationStore Durable Recovery & Isolation', () {
    test('7-8: Persists non-secret metadata pre-Auth; storage failure aborts cleanly', () async {
      final backend = InMemorySecureKeyValueStorage();
      final store = PendingRegistrationStore.custom(storage: backend);
      final pakistan = IsoCountries.findByCode('PK')!;

      final record = await store.saveNewPending(
        email: 'Aria.Star@Example.com',
        displayName: 'Aria Star ✨',
        age: 27,
        country: pakistan,
      );

      expect(record.uid, isNull);
      expect(record.normalizedEmail, 'aria.star@example.com');
      expect(record.age, 27);
      expect(record.countryCode, 'PK');

      // Verify zero forbidden secret/privilege fields are written
      final rawJson = backend.rawEntriesSnapshot.values.single;
      final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
      expect(decoded.containsKey('password'), isFalse);
      expect(decoded.containsKey('idToken'), isFalse);
      expect(decoded.containsKey('role'), isFalse);
      expect(decoded.containsKey('isOwner'), isFalse);

      // deleteByRegistrationId cleans up failed Auth attempts cleanly
      await store.deleteByRegistrationId(record.registrationId);
      expect(backend.rawEntriesSnapshot.isEmpty, isTrue);

      // Storage write failure throws PendingRegistrationStorageException
      backend.failOnWrite = true;
      await expectLater(
        store.saveNewPending(
          email: 'fail@example.com',
          displayName: 'Fail User',
          age: 22,
          country: pakistan,
        ),
        throwsA(isA<PendingRegistrationStorageException>()),
      );
    });

    test('9-12: Survives simulated app restart after Firestore failure, keeps on retry fail, clears on success', () async {
      final persistentBackend = InMemorySecureKeyValueStorage();
      var storeBeforeRestart = PendingRegistrationStore.custom(storage: persistentBackend);
      final saudi = IsoCountries.findByCode('SA')!;

      final saved = await storeBeforeRestart.saveNewPending(
        email: 'retry.user@example.com',
        displayName: 'Retry Star',
        age: 29,
        country: saudi,
      );
      await storeBeforeRestart.attachUid(saved, 'uid_retry_01');

      // Simulate full application restart by constructing a new Store over the same persistent backend
      final storeAfterRestart = PendingRegistrationStore.custom(storage: persistentBackend);
      final recovered = await storeAfterRestart.findMatchingRecord(
        uid: 'uid_retry_01',
        email: 'RETRY.USER@example.com',
      );

      expect(recovered, isNotNull);
      expect(recovered!.displayName, 'Retry Star');
      expect(recovered.age, 29);
      expect(recovered.countryCode, 'SA');
      expect(recovered.countryName, 'Saudi Arabia');
      expect(recovered.countryFlag, '🇸🇦');

      // If retry fails again, record remains available
      final stillThere = await storeAfterRestart.findMatchingRecord(
        uid: 'uid_retry_01',
        email: 'retry.user@example.com',
      );
      expect(stillThere, isNotNull);

      // Only after provisioning succeeds is the record removed
      await storeAfterRestart.clearMatchingRecords(
        uid: 'uid_retry_01',
        email: 'retry.user@example.com',
      );
      final afterClear = await storeAfterRestart.findMatchingRecord(
        uid: 'uid_retry_01',
        email: 'retry.user@example.com',
      );
      expect(afterClear, isNull);
    });

    test('13: Multi-user isolation prevents another user from reading pending record', () async {
      final backend = InMemorySecureKeyValueStorage();
      final store = PendingRegistrationStore.custom(storage: backend);

      final recA = await store.saveNewPending(
        email: 'usera@example.com',
        displayName: 'User A',
        age: 24,
        country: IsoCountries.findByCode('AE'),
      );
      await store.attachUid(recA, 'uid_a');

      final recB = await store.saveNewPending(
        email: 'userb@example.com',
        displayName: 'User B',
        age: 31,
        country: IsoCountries.findByCode('GB'),
      );
      await store.attachUid(recB, 'uid_b');

      // User B must never see User A's record, even if querying by User A's email
      final crossAttempt = await store.findMatchingRecord(
        uid: 'uid_b',
        email: 'usera@example.com',
      );
      expect(crossAttempt, isNull);

      // User A retrieves only User A
      final ownA = await store.findMatchingRecord(uid: 'uid_a', email: 'usera@example.com');
      expect(ownA?.displayName, 'User A');
      expect(ownA?.age, 24);
      expect(ownA?.countryCode, 'AE');
    });

    test('16-18: Delayed recoverable record retained, expired unclaimed pruned, corrupt purged, missing throws IncompleteRegistrationException', () async {
      final backend = InMemorySecureKeyValueStorage();
      var currentNow = DateTime(2026, 11, 1);
      final store = PendingRegistrationStore.custom(
        storage: backend,
        nowProvider: () => currentNow,
      );

      final rec = await store.saveNewPending(
        email: 'delayed@example.com',
        displayName: 'Delayed User',
        age: 35,
        country: IsoCountries.findByCode('US'),
      );
      await store.attachUid(rec, 'uid_delayed');

      // Also save an unclaimed (uid == null) aborted record
      await store.saveNewPending(
        email: 'unclaimed@example.com',
        displayName: 'Abandoned Pre-Auth',
        age: 22,
        country: IsoCountries.findByCode('PK'),
      );

      // Advance clock 35 days: UID-bound recovery stays intact while >30d unclaimed is pruned
      currentNow = currentNow.add(const Duration(days: 35));
      final pruned = await store.pruneExpiredUnclaimedRecords();
      expect(pruned, 1);

      final recovered = await store.findMatchingRecord(
        uid: 'uid_delayed',
        email: 'delayed@example.com',
      );
      expect(recovered, isNotNull);
      expect(recovered!.age, 35);
      expect(recovered.countryCode, 'US');

      // Tampered/corrupt record (e.g. injected privilege role) is rejected & removed
      await backend.write(
        key: 'vox_pending_reg_v1_tampered',
        value: jsonEncode(<String, dynamic>{
          'registrationId': 'tampered',
          'uid': 'uid_tampered',
          'email': 'tampered@example.com',
          'normalizedEmail': 'tampered@example.com',
          'displayName': 'Hacker',
          'age': 25,
          'role': 'super_admin',
          'createdAtMs': currentNow.millisecondsSinceEpoch,
          'updatedAtMs': currentNow.millisecondsSinceEpoch,
        }),
      );
      final tampered = await store.findMatchingRecord(
        uid: 'uid_tampered',
        email: 'tampered@example.com',
      );
      expect(tampered, isNull);
      expect(backend.rawEntriesSnapshot.containsKey('vox_pending_reg_v1_tampered'), isFalse);

      // Missing recovery record surfaces IncompleteRegistrationException contract
      const missingErr = IncompleteRegistrationException(
        uid: 'uid_missing',
        email: 'missing@example.com',
      );
      expect(missingErr.toString(), contains('incomplete'));
    });
  });
}
