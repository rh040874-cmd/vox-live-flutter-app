import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../data/iso_countries.dart';
import 'registration_validation.dart';

class PendingRegistrationStorageException implements Exception {
  final String message;
  const PendingRegistrationStorageException(this.message);

  @override
  String toString() => message;
}

/// Abstract encrypted key-value storage backend so production uses
/// [FlutterSecureStorage] (Android Keystore/EncryptedSharedPreferences & WebCrypto)
/// while Dart unit tests can exercise full persistence & failure paths without
/// native platform channels.
abstract class SecureKeyValueStorage {
  Future<String?> read({required String key});
  Future<void> write({required String key, required String value});
  Future<void> delete({required String key});
  Future<Map<String, String>> readAll();
}

/// Production secure storage backend using `flutter_secure_storage`.
class FlutterSecureKeyValueStorage implements SecureKeyValueStorage {
  FlutterSecureKeyValueStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              webOptions: WebOptions(
                dbName: 'vox_live_secure_reg',
                publicKey: 'vox_live_reg_v1',
              ),
            );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read({required String key}) => _storage.read(key: key);

  @override
  Future<void> write({required String key, required String value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete({required String key}) => _storage.delete(key: key);

  @override
  Future<Map<String, String>> readAll() => _storage.readAll();
}

/// Isolated in-memory key-value backend for headless Dart unit & restart tests.
class InMemorySecureKeyValueStorage implements SecureKeyValueStorage {
  final Map<String, String> _data = <String, String>{};
  bool failOnRead = false;
  bool failOnWrite = false;
  bool failOnDelete = false;

  Map<String, String> get rawEntriesSnapshot => Map<String, String>.unmodifiable(_data);

  @override
  Future<String?> read({required String key}) async {
    if (failOnRead) {
      throw Exception('Simulated secure storage read failure');
    }
    return _data[key];
  }

  @override
  Future<void> write({required String key, required String value}) async {
    if (failOnWrite) {
      throw Exception('Simulated secure storage write failure');
    }
    _data[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    if (failOnDelete) {
      throw Exception('Simulated secure storage delete failure');
    }
    _data.remove(key);
  }

  @override
  Future<Map<String, String>> readAll() async {
    if (failOnRead) {
      throw Exception('Simulated secure storage readAll failure');
    }
    return Map<String, String>.from(_data);
  }
}

/// Non-secret, validated metadata required to finish interrupted profile provisioning
/// if Firebase Auth succeeds before Firestore WriteBatch completes.
/// Never stores passwords, auth tokens, or privilege fields.
class PendingRegistrationRecord {
  final String registrationId;
  final String? uid;
  final String email;
  final String normalizedEmail;
  final String displayName;
  final int age;
  final String? countryCode;
  final String? countryName;
  final String? countryFlag;
  final int createdAtMs;
  final int updatedAtMs;

  const PendingRegistrationRecord({
    required this.registrationId,
    this.uid,
    required this.email,
    required this.normalizedEmail,
    required this.displayName,
    required this.age,
    this.countryCode,
    this.countryName,
    this.countryFlag,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  PendingRegistrationRecord copyWith({
    String? uid,
    int? updatedAtMs,
  }) {
    return PendingRegistrationRecord(
      registrationId: registrationId,
      uid: uid ?? this.uid,
      email: email,
      normalizedEmail: normalizedEmail,
      displayName: displayName,
      age: age,
      countryCode: countryCode,
      countryName: countryName,
      countryFlag: countryFlag,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  bool isStale({DateTime? now, Duration threshold = const Duration(days: 7)}) {
    final referenceMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    return (referenceMs - createdAtMs) > threshold.inMilliseconds;
  }

  Map<String, dynamic> toJsonMap() {
    return <String, dynamic>{
      'registrationId': registrationId,
      if (uid != null && uid!.isNotEmpty) 'uid': uid,
      'email': email,
      'normalizedEmail': normalizedEmail,
      'displayName': displayName,
      'age': age,
      if (countryCode != null) 'countryCode': countryCode,
      if (countryName != null) 'countryName': countryName,
      if (countryFlag != null) 'countryFlag': countryFlag,
      'createdAtMs': createdAtMs,
      'updatedAtMs': updatedAtMs,
    };
  }

  /// Strictly parses and validates a stored recovery record.
  /// Returns null for corrupt, tampered, or invalid entries (never fabricates defaults).
  static PendingRegistrationRecord? tryFromJsonMap(Map<String, dynamic> map) {
    try {
      // Security: Reject any record tampered with forbidden secret or privilege keys
      const forbiddenKeys = <String>[
        'password',
        'token',
        'idToken',
        'refreshToken',
        'role',
        'isOwner',
        'coins',
        'diamonds',
        'isVip',
        'vipTier',
      ];
      for (final forbidden in forbiddenKeys) {
        if (map.containsKey(forbidden)) {
          return null;
        }
      }

      final regId = (map['registrationId'] as String?)?.trim() ?? '';
      if (regId.isEmpty || regId.length > 128) return null;

      final rawUid = (map['uid'] as String?)?.trim();
      final uid = (rawUid != null && rawUid.isNotEmpty) ? rawUid : null;

      final rawEmail = map['email'] as String?;
      final email = RegistrationValidation.validateAndNormalizeEmail(rawEmail);
      final normalizedEmail = ((map['normalizedEmail'] as String?)?.trim().toLowerCase()) ??
          email.toLowerCase();
      if (normalizedEmail != email.toLowerCase()) {
        return null;
      }

      final displayName =
          RegistrationValidation.validateAndNormalizeDisplayName(map['displayName'] as String?);

      final rawAge = map['age'];
      if (rawAge is! int) return null;
      final age = RegistrationValidation.validateRegistrationAge(rawAge);

      final rawCountryCode = (map['countryCode'] as String?)?.trim();
      String? countryCode;
      String? countryName;
      String? countryFlag;
      if (rawCountryCode != null && rawCountryCode.isNotEmpty) {
        final normalizedCode = IsoCountries.normalizeCode(rawCountryCode);
        final country = (normalizedCode != IsoCountries.worldwideCode)
            ? IsoCountries.findByCode(normalizedCode)
            : null;
        if (country == null) return null;
        countryCode = country.code;
        countryName = RegistrationValidation.normalizeAndClampCountryName(
          (map['countryName'] as String?)?.trim().isNotEmpty == true
              ? map['countryName'] as String
              : country.name,
        );
        countryFlag = RegistrationValidation.normalizeAndClampCountryFlag(
          (map['countryFlag'] as String?)?.trim().isNotEmpty == true
              ? map['countryFlag'] as String
              : country.flagEmoji,
        );
      }

      final createdAtMs = map['createdAtMs'];
      final updatedAtMs = map['updatedAtMs'];
      if (createdAtMs is! int || createdAtMs <= 0) return null;
      if (updatedAtMs is! int || updatedAtMs < createdAtMs) return null;

      return PendingRegistrationRecord(
        registrationId: regId,
        uid: uid,
        email: email,
        normalizedEmail: normalizedEmail,
        displayName: displayName,
        age: age,
        countryCode: countryCode,
        countryName: countryName,
        countryFlag: countryFlag,
        createdAtMs: createdAtMs,
        updatedAtMs: updatedAtMs,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Durable encrypted store for pending registration metadata.
/// Uses per-registration keys (`vox_pending_reg_v1_<registrationId>`) inside
/// `flutter_secure_storage` (Android Keystore / EncryptedSharedPreferences & WebCrypto).
class PendingRegistrationStore {
  static final PendingRegistrationStore _instance =
      PendingRegistrationStore._internal();
  factory PendingRegistrationStore() => _instance;
  PendingRegistrationStore._internal()
      : _storage = FlutterSecureKeyValueStorage(),
        _nowProvider = DateTime.now;

  /// Injectable constructor for deterministic Dart unit & restart tests.
  PendingRegistrationStore.custom({
    required SecureKeyValueStorage storage,
    DateTime Function()? nowProvider,
  })  : _storage = storage,
        _nowProvider = nowProvider ?? DateTime.now;

  static const String _recordKeyPrefix = 'vox_pending_reg_v1_';
  static final Random _secureRandom = Random.secure();

  final SecureKeyValueStorage _storage;
  final DateTime Function() _nowProvider;

  static String generateRegistrationId() {
    final nowMicros = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final bytes = List<int>.generate(12, (_) => _secureRandom.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return 'reg_${nowMicros}_$hex';
  }

  /// Validates and durably persists pending registration metadata BEFORE Firebase Auth creation.
  /// Throws [PendingRegistrationStorageException] if persistence fails.
  Future<PendingRegistrationRecord> saveNewPending({
    required String email,
    required String displayName,
    required int age,
    IsoCountry? country,
  }) async {
    final cleanEmail = RegistrationValidation.validateAndNormalizeEmail(email);
    final normalizedEmail = cleanEmail.toLowerCase();
    final safeName = RegistrationValidation.validateAndNormalizeDisplayName(displayName);
    final resolvedAge = RegistrationValidation.validateRegistrationAge(age);

    final String? safeCountryCode = country?.code;
    final String? safeCountryName = country != null
        ? RegistrationValidation.normalizeAndClampCountryName(country.name)
        : null;
    final String? safeCountryFlag = country != null
        ? RegistrationValidation.normalizeAndClampCountryFlag(country.flagEmoji)
        : null;

    final nowMs = _nowProvider().millisecondsSinceEpoch;
    final regId = generateRegistrationId();

    final record = PendingRegistrationRecord(
      registrationId: regId,
      uid: null,
      email: cleanEmail,
      normalizedEmail: normalizedEmail,
      displayName: safeName,
      age: resolvedAge,
      countryCode: safeCountryCode,
      countryName: safeCountryName,
      countryFlag: safeCountryFlag,
      createdAtMs: nowMs,
      updatedAtMs: nowMs,
    );

    final key = '$_recordKeyPrefix$regId';
    final encoded = jsonEncode(record.toJsonMap());

    try {
      await _storage.write(key: key, value: encoded);
    } catch (_) {
      // Security: Never log sensitive registration fields on failure
      debugPrint('[PendingRegistrationStore] Encrypted write failed for $regId');
      throw const PendingRegistrationStorageException(
        'Unable to securely save registration state before account creation. Please try again.',
      );
    }

    // Best-effort cleanup of older unclaimed (uid == null) records for the exact same email
    // ONLY after the new record is safely persisted.
    await _deletePriorUnclaimedForEmail(
      normalizedEmail: normalizedEmail,
      exceptRegistrationId: regId,
    );

    return record;
  }

  /// Associates a Firebase Auth UID with an existing pending registration record.
  Future<PendingRegistrationRecord> attachUid(
    PendingRegistrationRecord record,
    String uid,
  ) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) {
      throw const PendingRegistrationStorageException('Invalid UID for pending registration.');
    }
    final updated = record.copyWith(
      uid: cleanUid,
      updatedAtMs: _nowProvider().millisecondsSinceEpoch,
    );
    final key = '$_recordKeyPrefix${updated.registrationId}';
    try {
      await _storage.write(key: key, value: jsonEncode(updated.toJsonMap()));
      return updated;
    } catch (_) {
      debugPrint('[PendingRegistrationStore] UID attach write error for ${record.registrationId}');
      throw const PendingRegistrationStorageException(
        'Failed to associate user ID with pending registration record.',
      );
    }
  }

  /// Finds the newest valid pending registration record belonging strictly to [uid]
  /// (or unclaimed uid == null with exact [email] match if interrupted right after Auth creation).
  /// Never returns a record bound to a different UID and never deletes valid delayed records.
  Future<PendingRegistrationRecord?> findMatchingRecord({
    required String uid,
    String? email,
  }) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) return null;
    final cleanNormEmail = email?.trim().toLowerCase() ?? '';

    Map<String, String> allEntries;
    try {
      allEntries = await _storage.readAll();
    } catch (_) {
      debugPrint('[PendingRegistrationStore] Encrypted readAll failed');
      throw const PendingRegistrationStorageException(
        'Unable to read secure registration recovery store.',
      );
    }

    final matches = <PendingRegistrationRecord>[];
    for (final entry in allEntries.entries) {
      if (!entry.key.startsWith(_recordKeyPrefix)) continue;

      PendingRegistrationRecord? parsed;
      try {
        final decoded = jsonDecode(entry.value);
        if (decoded is Map<String, dynamic>) {
          parsed = PendingRegistrationRecord.tryFromJsonMap(decoded);
        } else if (decoded is Map) {
          parsed = PendingRegistrationRecord.tryFromJsonMap(
            Map<String, dynamic>.from(decoded),
          );
        }
      } catch (_) {
        parsed = null;
      }

      if (parsed == null) {
        // Safely remove corrupt/unparseable entry without fabricating profile data
        try {
          await _storage.delete(key: entry.key);
        } catch (_) {}
        continue;
      }

      if (parsed.uid != null && parsed.uid!.isNotEmpty) {
        // UID-bound record: strictly isolate to exact matching UID (and email if known)
        if (parsed.uid != cleanUid) continue;
        if (cleanNormEmail.isNotEmpty && parsed.normalizedEmail != cleanNormEmail) {
          continue;
        }
        matches.add(parsed);
      } else {
        // Pre-UID record interrupted between Auth creation and attachUid:
        // Require non-empty normalized email match.
        if (cleanNormEmail.isNotEmpty && parsed.normalizedEmail == cleanNormEmail) {
          matches.add(parsed);
        }
      }
    }

    if (matches.isEmpty) return null;
    matches.sort((a, b) {
      final byUpdate = b.updatedAtMs.compareTo(a.updatedAtMs);
      return byUpdate != 0 ? byUpdate : b.createdAtMs.compareTo(a.createdAtMs);
    });
    return matches.first;
  }

  /// Removes pending registration records matching [uid] (or unclaimed [email])
  /// ONLY after Firestore provisioning succeeds or an existing profile is confirmed.
  Future<void> clearMatchingRecords({
    required String uid,
    String? email,
  }) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) return;
    final cleanNormEmail = email?.trim().toLowerCase() ?? '';

    Map<String, String> allEntries;
    try {
      allEntries = await _storage.readAll();
    } catch (_) {
      return;
    }

    for (final entry in allEntries.entries) {
      if (!entry.key.startsWith(_recordKeyPrefix)) continue;
      try {
        final decoded = jsonDecode(entry.value);
        if (decoded is! Map) continue;
        final map = Map<String, dynamic>.from(decoded);
        final recordUid = (map['uid'] as String?)?.trim() ?? '';
        final recordEmail = (map['normalizedEmail'] as String?)?.trim().toLowerCase() ?? '';
        final isOwnerUidMatch = recordUid.isNotEmpty && recordUid == cleanUid;
        final isUnclaimedEmailMatch =
            recordUid.isEmpty && cleanNormEmail.isNotEmpty && recordEmail == cleanNormEmail;
        if (isOwnerUidMatch || isUnclaimedEmailMatch) {
          await _storage.delete(key: entry.key);
        }
      } catch (_) {}
    }
  }

  /// Deletes a specific pending registration record by its [registrationId].
  Future<void> deleteByRegistrationId(String registrationId) async {
    final cleanId = registrationId.trim();
    if (cleanId.isEmpty) return;
    try {
      await _storage.delete(key: '$_recordKeyPrefix$cleanId');
    } catch (_) {}
  }

  /// Removes unclaimed (uid == null) stale records older than [maxAge].
  /// Never removes UID-bound recoverable records solely due to age.
  Future<int> pruneExpiredUnclaimedRecords({
    Duration maxAge = const Duration(days: 30),
  }) async {
    final allEntries = await _storage.readAll();
    var removedCount = 0;
    final now = _nowProvider();
    for (final entry in allEntries.entries) {
      if (!entry.key.startsWith(_recordKeyPrefix)) continue;
      try {
        final decoded = jsonDecode(entry.value);
        if (decoded is! Map) {
          await _storage.delete(key: entry.key);
          removedCount++;
          continue;
        }
        final parsed = PendingRegistrationRecord.tryFromJsonMap(
          Map<String, dynamic>.from(decoded),
        );
        if (parsed == null) {
          await _storage.delete(key: entry.key);
          removedCount++;
          continue;
        }
        if (parsed.uid == null && parsed.isStale(now: now, threshold: maxAge)) {
          await _storage.delete(key: entry.key);
          removedCount++;
        }
      } catch (_) {}
    }
    return removedCount;
  }

  Future<void> _deletePriorUnclaimedForEmail({
    required String normalizedEmail,
    required String exceptRegistrationId,
  }) async {
    try {
      final allEntries = await _storage.readAll();
      for (final entry in allEntries.entries) {
        if (!entry.key.startsWith(_recordKeyPrefix)) continue;
        if (entry.key == '$_recordKeyPrefix$exceptRegistrationId') continue;
        try {
          final decoded = jsonDecode(entry.value);
          if (decoded is! Map) continue;
          final map = Map<String, dynamic>.from(decoded);
          final recordUid = (map['uid'] as String?)?.trim() ?? '';
          final recordEmail = (map['normalizedEmail'] as String?)?.trim().toLowerCase() ?? '';
          if (recordUid.isEmpty && recordEmail == normalizedEmail) {
            await _storage.delete(key: entry.key);
          }
        } catch (_) {}
      }
    } catch (_) {}
  }
}
