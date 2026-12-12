import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../data/iso_countries.dart';
import '../models/user_model.dart';
import 'pending_registration_store.dart';
import 'registration_validation.dart';
import 'room_backend_api.dart';

/// Raised when a Firebase Auth user has no Firestore profile AND no durable
/// pending registration recovery record exists. Prevents silent fabrication
/// of age, country, or display name, routing the user to complete setup.
class IncompleteRegistrationException implements Exception {
  final String uid;
  final String? email;
  final String? suggestedDisplayName;
  final String message;

  const IncompleteRegistrationException({
    required this.uid,
    this.email,
    this.suggestedDisplayName,
    this.message =
        'Your account profile setup is incomplete. Please confirm your display name, age, and optional country to continue.',
  });

  @override
  String toString() => message;
}

/// Raised when the Worker explicitly denies an authenticated session.
class SessionDeniedException implements Exception {
  final String message;

  const SessionDeniedException(this.message);

  @override
  String toString() => message;
}

class _SessionValidationCacheEntry {
  final DateTime validatedAt;
  final Map<String, dynamic> payload;

  const _SessionValidationCacheEntry(this.validatedAt, this.payload);
}

/// Authentication and user profile management service.
/// Enforces separation between private account profiles (users/{uid})
/// and public broadcast identities (publicProfiles/{uid}), plus durable
/// encrypted pending-registration recovery across app restarts.
class AuthService {
  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    PendingRegistrationStore? pendingStore,
    RoomBackendApi? roomApi,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _pendingStore = pendingStore ?? PendingRegistrationStore(),
        _roomApi = roomApi ?? RoomBackendApi(auth: auth);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final PendingRegistrationStore _pendingStore;
  final RoomBackendApi _roomApi;

  final Map<String, Future<void>> _inFlightProvisioning = <String, Future<void>>{};
  final List<_PendingRegistrationTicket> _pendingRegistrations =
      <_PendingRegistrationTicket>[];
  final Map<String, _PendingRegistrationProfile> _pendingRegistrationProfiles =
      <String, _PendingRegistrationProfile>{};
  final Map<String, Object> _failedRegistrationErrors = <String, Object>{};
  final Map<String, Future<Map<String, dynamic>>> _sessionValidationInFlight =
      <String, Future<Map<String, dynamic>>>{};
  final Map<String, _SessionValidationCacheEntry> _sessionValidationCache =
      <String, _SessionValidationCacheEntry>{};

  static Future<void>? _googleSignInInitialization;

  Future<void>? _pendingRegistrationFutureFor(String uid) {
    final matching = _pendingRegistrations
        .where((t) => !t.completer.isCompleted && (t.uid == null || t.uid == uid))
        .toList(growable: false);
    if (matching.isEmpty) return null;
    return Future.wait(matching.map((t) => t.completer.future));
  }

  Future<void> _waitForPendingRegistrations(String uid) async {
    while (true) {
      final pendingFuture = _pendingRegistrationFutureFor(uid);
      if (pendingFuture == null) break;
      await pendingFuture;
    }
  }

  Future<void> _runSingleFlightProvisioning(
    String uid,
    Future<void> Function() task,
  ) {
    final existing = _inFlightProvisioning[uid];
    if (existing != null) {
      return existing;
    }

    late final Future<void> future;
    future = task().whenComplete(() {
      if (identical(_inFlightProvisioning[uid], future)) {
        _inFlightProvisioning.remove(uid);
      }
    });
    _inFlightProvisioning[uid] = future;
    return future;
  }

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  /// Validates the signed-in user's account state, ban status, and live role with the Worker API.
  /// Concurrent sign-in and auth-state listeners share one request. A short success cache
  /// prevents the auth-state listener from immediately repeating the same validation.
  Future<Map<String, dynamic>> validateSessionWithServer({
    bool failOnTransientError = false,
  }) {
    final user = _auth.currentUser;
    if (user == null) {
      return Future<Map<String, dynamic>>.error(
        Exception('User session is not authenticated.'),
      );
    }

    final uid = user.uid;
    final cached = _sessionValidationCache[uid];
    if (cached != null &&
        DateTime.now().difference(cached.validatedAt) <
            const Duration(seconds: 5)) {
      return Future<Map<String, dynamic>>.value(
        Map<String, dynamic>.from(cached.payload),
      );
    }
    _sessionValidationCache.remove(uid);

    final inFlight = _sessionValidationInFlight[uid];
    if (inFlight != null) {
      return inFlight.then(Map<String, dynamic>.from);
    }

    late final Future<Map<String, dynamic>> future;
    future = _performSessionValidation(
      uid,
      failOnTransientError: failOnTransientError,
    ).then((payload) {
      if (_auth.currentUser?.uid == uid &&
          payload['allowed'] != false &&
          payload['transientFallback'] != true) {
        _sessionValidationCache[uid] = _SessionValidationCacheEntry(
          DateTime.now(),
          Map<String, dynamic>.from(payload),
        );
      }
      return payload;
    }).whenComplete(() {
      if (identical(_sessionValidationInFlight[uid], future)) {
        _sessionValidationInFlight.remove(uid);
      }
    });

    _sessionValidationInFlight[uid] = future;
    return future.then(Map<String, dynamic>.from);
  }

  Future<Map<String, dynamic>> _performSessionValidation(
    String uid, {
    required bool failOnTransientError,
  }) async {
    try {
      final payload = await _roomApi.post(
        '/v1/auth/validate-session',
        const <String, dynamic>{},
      );
      if (payload['allowed'] == false) {
        await _auth.signOut();
        _sessionValidationCache.remove(uid);
        throw SessionDeniedException(
          (payload['message'] as String?) ??
              'Account is banned or suspended and cannot access VOX LIVE.',
        );
      }
      return payload;
    } on SessionDeniedException {
      rethrow;
    } on RoomBackendException catch (e) {
      if (e.isAuthDenied) {
        await _auth.signOut();
        _sessionValidationCache.remove(uid);
        throw SessionDeniedException(e.userFriendlyMessage);
      }
      if (failOnTransientError) rethrow;
      debugPrint('[VOX LIVE Auth] Non-fatal server session check notice (${e.code})');
      return <String, dynamic>{'allowed': true, 'transientFallback': true};
    } catch (e) {
      if (failOnTransientError) rethrow;
      debugPrint('[VOX LIVE Auth] Non-fatal session verification notice');
      return <String, dynamic>{'allowed': true, 'transientFallback': true};
    }
  }

  /// Validates room admission against the Worker Live Room backend (`/v1/rooms/join`)
  /// so banned/suspended users cannot enter or remain inside live voice rooms.
  Future<Map<String, dynamic>> validateRoomJoinWithServer(
    String roomId, {
    String? pin,
  }) async {
    final cleanPin = pin?.trim();
    return _roomApi.post(
      '/v1/rooms/join',
      <String, dynamic>{
        'roomId': roomId.trim(),
        if (cleanPin != null && cleanPin.isNotEmpty) 'pin': cleanPin,
      },
    );
  }

  /// Sign in with email and password.
  /// Automatically recovers any interrupted registration profile using durable
  /// encrypted metadata, backfills missing public profiles, and enforces
  /// server-authoritative ban/suspension evaluation via `validateAccountSession`.
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      debugPrint('[VOX LIVE Auth] Initiating signInWithEmailAndPassword');
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      debugPrint('[VOX LIVE Auth] FirebaseAuth signIn successful');

      final user = credential.user;
      if (user != null) {
        _failedRegistrationErrors.remove(user.uid);

        // Authoritative server check: evaluates timed/permanent bans & auto-expires elapsed suspensions
        await validateSessionWithServer();

        // Recover from incomplete registration or backfill missing public profiles
        try {
          await _ensureProfilesExist(user);
          debugPrint('[VOX LIVE Auth] Profiles verified in Firestore');
        } on IncompleteRegistrationException {
          // Handled cleanly by streamUserProfile -> AppState profile completion flow
          debugPrint('[VOX LIVE Auth] Account requires explicit profile completion');
        } catch (profileErr) {
          debugPrint('[VOX LIVE Auth] Non-fatal profile check notice: $profileErr');
        }
      }

      return credential;
    } on FirebaseAuthException catch (e) {
      debugPrint('[VOX LIVE Auth] FirebaseAuthException during sign-in: [code: ${e.code}, activeProjectId: ${_auth.app.options.projectId}]');
      throw _handleAuthException(e);
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Sign in failed: ${e.toString()}');
    }
  }


  /// Signs in with Google through the current Google Sign-In SDK and Firebase Auth.
  /// New Google accounts are intentionally routed through the existing explicit
  /// profile-completion flow; age and country are never fabricated.
  Future<UserCredential> signInWithGoogle() async {
    try {
      _googleSignInInitialization ??= GoogleSignIn.instance.initialize();
      await _googleSignInInitialization;

      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        throw UnsupportedError(
          'Google Sign-In is not supported by this platform integration.',
        );
      }

      final googleUser = await GoogleSignIn.instance.authenticate();
      final googleAuth = googleUser.authentication;
      final idToken = googleAuth.idToken;
      if (idToken == null || idToken.trim().isEmpty) {
        throw Exception(
          'Google did not return an ID token. Check the Firebase Google provider and Android OAuth configuration.',
        );
      }

      final oauthCredential = GoogleAuthProvider.credential(
        idToken: idToken,
      );
      final userCredential = await _auth.signInWithCredential(oauthCredential);
      final user = userCredential.user;

      if (user != null) {
        _failedRegistrationErrors.remove(user.uid);

        await validateSessionWithServer();

        try {
          await _ensureProfilesExist(user);
          debugPrint('[VOX LIVE Auth] Google account profiles verified in Firestore');
        } on IncompleteRegistrationException {
          debugPrint('[VOX LIVE Auth] Google account requires explicit profile completion');
        } catch (profileError) {
          debugPrint('[VOX LIVE Auth] Non-fatal Google profile check notice: $profileError');
        }
      }

      return userCredential;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw Exception('Google sign-in was cancelled.');
      }
      throw Exception('Google sign-in failed: ${e.description ?? e.code}');
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Google sign-in failed: ${e.toString()}');
    }
  }

  /// Register a new account with email, password, and display name.
  /// 1. Validates all inputs strictly (rejecting invalid display name/email/age without truncation).
  /// 2. Persists encrypted pending registration metadata BEFORE Firebase Auth account creation.
  /// 3. Announces UID-null pending ticket before Auth creation to block race provisioning.
  /// 4. Creates Auth user, binds UID to persistent record, updates Auth displayName.
  /// 5. Atomically commits private users/{uid} and publicProfiles/{uid} via WriteBatch.
  /// 6. Deletes durable pending record ONLY after Firestore provisioning succeeds.
  ///
  /// CRITICAL SECURITY RULES:
  /// - Newly registered users ALWAYS default to normal user role (isOwner = false, role = 'user').
  /// - Balances default to coins = 0, diamonds = 0, level = 1, userExp = 0.
  /// - Public profile contains strictly approved fields only (no email, coins, diamonds, isOwner, role, VIP, or badges).
  Future<UserCredential> registerWithEmailAndPassword({
    required String email,
    required String password,
    required String displayName,
    int? age,
    String? countryCode,
  }) async {
    // 1. Strictly validate all inputs BEFORE secure persistence or Firebase Auth creation
    final cleanEmail = RegistrationValidation.validateAndNormalizeEmail(email);
    final safeName = RegistrationValidation.validateAndNormalizeDisplayName(displayName);
    final resolvedAge = RegistrationValidation.validateRegistrationAge(age);

    final normalizedCountry = IsoCountries.normalizeCode(countryCode);
    final IsoCountry? validCountry = (normalizedCountry.isNotEmpty &&
            normalizedCountry != IsoCountries.worldwideCode)
        ? IsoCountries.findByCode(normalizedCountry)
        : null;
    final String? safeCountryName = validCountry != null
        ? RegistrationValidation.normalizeAndClampCountryName(validCountry.name)
        : null;
    final String? safeCountryFlag = validCountry != null
        ? RegistrationValidation.normalizeAndClampCountryFlag(validCountry.flagEmoji)
        : null;

    // 2. Persist non-secret pending registration metadata securely BEFORE Auth creation.
    // If durable write fails, abort cleanly before creating an Auth account.
    PendingRegistrationRecord persistedRecord = await _pendingStore.saveNewPending(
      email: cleanEmail,
      displayName: safeName,
      age: resolvedAge,
      country: validCountry,
    );

    // 3. Announce pending registration BEFORE calling createUserWithEmailAndPassword
    // so authStateChanges -> streamUserProfile cannot start competing provisioning.
    final ticket = _PendingRegistrationTicket();
    _pendingRegistrations.add(ticket);

    UserCredential? credential;
    try {
      try {
        debugPrint('[VOX LIVE Auth] Step 1/2: Creating Firebase Auth user (Target Project: ${_auth.app.options.projectId})...');
        credential = await _auth.createUserWithEmailAndPassword(
          email: cleanEmail,
          password: password,
        );
        debugPrint('[VOX LIVE Auth] Step 1/2 SUCCESS: FirebaseAuth user created');
      } on FirebaseAuthException catch (e) {
        // Auth failed cleanly: remove the pre-created pending record for this attempt
        try {
          await _pendingStore.deleteByRegistrationId(persistedRecord.registrationId);
        } catch (_) {}
        debugPrint('[VOX LIVE Auth] Step 1/2 FAILED: FirebaseAuthException [code: ${e.code}]');
        throw _handleAuthException(e);
      } catch (e) {
        try {
          await _pendingStore.deleteByRegistrationId(persistedRecord.registrationId);
        } catch (_) {}
        if (e is Exception) rethrow;
        throw Exception('Registration failed: ${e.toString()}');
      }

      final user = credential.user;
      if (user == null) {
        throw Exception('Registration failed: Firebase Auth did not return a user record.');
      }

      final uid = user.uid;
      ticket.uid = uid;
      ticket.authCreated = true;
      _failedRegistrationErrors.remove(uid);

      // 4. Bind returned UID to durable pending registration record
      try {
        persistedRecord = await _pendingStore.attachUid(persistedRecord, uid);
      } catch (_) {
        // Non-fatal: pre-Auth durable record still matches by normalizedEmail
      }

      final profileSpec = _PendingRegistrationProfile(
        safeName: safeName,
        email: cleanEmail,
        age: resolvedAge,
        country: validCountry,
        countryName: safeCountryName,
        countryFlag: safeCountryFlag,
      );
      _pendingRegistrationProfiles[uid] = profileSpec;

      try {
        await user.updateDisplayName(safeName);
      } catch (_) {
        // Non-fatal if display name update on Auth user fails
      }

      try {
        debugPrint('[VOX LIVE Auth] Step 2/2: Provisioning Firestore documents...');
        await _runSingleFlightProvisioning(uid, () async {
          final existingUserDoc = await _firestore.collection('users').doc(uid).get();
          if (existingUserDoc.exists && existingUserDoc.data() != null) {
            // Existing user: never overwrite established private profile; ensure public backfill only
            await _checkAndBackfillPublicProfile(uid, existingUserDoc.data()!);
            return;
          }

          await _commitInitialProfilesBatch(uid: uid, spec: profileSpec);
        });

        // 5. Provisioning verified succeeded: remove in-memory and durable pending records
        _pendingRegistrationProfiles.remove(uid);
        _failedRegistrationErrors.remove(uid);
        try {
          await _pendingStore.clearMatchingRecords(uid: uid, email: cleanEmail);
        } catch (_) {}
        ticket.provisioningSucceeded = true;
        debugPrint('[VOX LIVE Auth] Step 2/2 SUCCESS: Firestore documents written');
      } catch (e) {
        ticket.provisioningSucceeded = false;
        ticket.provisioningError = e;
        _failedRegistrationErrors[uid] = e;
        debugPrint('[VOX LIVE Auth] Step 2/2 FAILED: Firestore profile write failed (durable recovery retained)');
        // Partial state handling: Auth user exists without Firestore profile.
        // Durable PendingRegistrationRecord stays encrypted on disk so sign-in after
        // restart preserves displayName, age, and country. Sign out locally so AppState
        // does not enter the main shell without a Firestore profile.
        try {
          await _auth.signOut();
        } catch (_) {}
        throw Exception(
          'Account created in Authentication, but profile provisioning failed in Firestore: ${e.toString()}. '
          'Please sign in with your email and password to automatically complete profile setup.',
        );
      }

      return credential;
    } finally {
      if (!ticket.completer.isCompleted) {
        ticket.completer.complete();
      }
      _pendingRegistrations.remove(ticket);
    }
  }

  /// Completes profile creation when an authenticated user lacks both users/{uid}
  /// and any durable recovery metadata (prevents fabricating age or country).
  Future<UserModel> completeMissingRegistrationProfile({
    required String displayName,
    required int age,
    String? countryCode,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('User session is not authenticated.');
    }

    final safeName = RegistrationValidation.validateAndNormalizeDisplayName(displayName);
    final resolvedAge = RegistrationValidation.validateRegistrationAge(age);
    final rawEmail = user.email?.trim() ?? '';
    final String? cleanEmail = (rawEmail.isNotEmpty &&
            rawEmail.length <= RegistrationValidation.maxEmailLength)
        ? rawEmail
        : null;

    final normalizedCountry = IsoCountries.normalizeCode(countryCode);
    final IsoCountry? validCountry = (normalizedCountry.isNotEmpty &&
            normalizedCountry != IsoCountries.worldwideCode)
        ? IsoCountries.findByCode(normalizedCountry)
        : null;
    final String? safeCountryName = validCountry != null
        ? RegistrationValidation.normalizeAndClampCountryName(validCountry.name)
        : null;
    final String? safeCountryFlag = validCountry != null
        ? RegistrationValidation.normalizeAndClampCountryFlag(validCountry.flagEmoji)
        : null;

    final uid = user.uid;
    final spec = _PendingRegistrationProfile(
      safeName: safeName,
      email: cleanEmail,
      age: resolvedAge,
      country: validCountry,
      countryName: safeCountryName,
      countryFlag: safeCountryFlag,
    );

    await _runSingleFlightProvisioning(uid, () async {
      final existingUserDoc = await _firestore.collection('users').doc(uid).get();
      if (existingUserDoc.exists && existingUserDoc.data() != null) {
        await _checkAndBackfillPublicProfile(uid, existingUserDoc.data()!);
        return;
      }
      await _commitInitialProfilesBatch(uid: uid, spec: spec);
    });

    try {
      await user.updateDisplayName(safeName);
    } catch (_) {}

    _failedRegistrationErrors.remove(uid);
    _pendingRegistrationProfiles.remove(uid);
    try {
      await _pendingStore.clearMatchingRecords(uid: uid, email: cleanEmail);
    } catch (_) {}

    final createdDoc = await _firestore.collection('users').doc(uid).get();
    if (!createdDoc.exists || createdDoc.data() == null) {
      throw Exception('Profile creation verification failed.');
    }
    return UserModel.fromMap(createdDoc.id, createdDoc.data()!);
  }

  Future<void> _commitInitialProfilesBatch({
    required String uid,
    required _PendingRegistrationProfile spec,
  }) async {
    final numericId = (100000 + Random().nextInt(899999)).toString();
    const defaultAvatar =
        'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=240';
    const defaultBio = 'Voice lounge & live audio enthusiast 🎙️✨';
    const defaultGender = 'male';

    // 1. Private User Document Map (/users/{uid})
    final userModel = UserModel(
      id: uid,
      numericId: numericId,
      name: spec.safeName,
      email: spec.email,
      avatar: defaultAvatar,
      bio: defaultBio,
      gender: defaultGender,
      age: spec.age,
      countryCode: spec.country?.code,
      countryName: spec.countryName,
      coins: 0,
      diamonds: 0,
      level: 1,
      userExp: 0,
      nextLevelExp: 1000,
      charmLevel: 1,
      activeDays: 1,
      isVip: false,
      vipTier: 'none',
      avatarFrame: 'default_frame',
      isOwner: false, // Strict: Normal user role only
      isAgencyMember: false,
    );

    // Keep the initial private profile payload aligned with
    // firebase/firestore.rules -> isValidUserCreate(). UserModel.toMap()
    // also contains runtime fields (for example vipLevel, activeBubbleId,
    // ban metadata and equipped items) that are intentionally not writable
    // during account creation. Sending those extra keys makes Firestore reject
    // the entire atomic batch, leaving an Auth-only account with no users/{uid}.
    const allowedPrivateProfileFields = <String>{
      'id',
      'numericId',
      'name',
      'email',
      'avatar',
      'coverImage',
      'bio',
      'coins',
      'diamonds',
      'level',
      'userExp',
      'nextLevelExp',
      'charmLevel',
      'activeDays',
      'gender',
      'age',
      'isVip',
      'vipTier',
      'avatarFrame',
      'location',
      'countryCode',
      'countryName',
      'countryFlag',
      'friendsCount',
      'followingCount',
      'followersCount',
      'isOwner',
      'isAgencyMember',
      'agencyName',
      'supportRank',
      'topSupporterName',
      'topSupporterAvatar',
      'topSupporterCoins',
      'guardianName',
      'guardianAvatar',
      'guardianDaysRemaining',
      'cpPartnerName',
      'cpPartnerAvatar',
      'cpLevel',
      'cpDays',
      'giftWall',
      'specialBadges',
    };

    final serializedUserData = userModel.toMap();
    final privateData = <String, dynamic>{
      for (final entry in serializedUserData.entries)
        if (allowedPrivateProfileFields.contains(entry.key))
          entry.key: entry.value,
    };

    if (spec.country != null) {
      privateData['countryCode'] = spec.country!.code;
      privateData['countryName'] = spec.countryName;
      privateData['countryFlag'] = spec.countryFlag;
    }
    privateData['createdAt'] = FieldValue.serverTimestamp();
    privateData['updatedAt'] = FieldValue.serverTimestamp();
    privateData['role'] = 'user';
    privateData['status'] = 'active';
    privateData['isBanned'] = false;
    privateData['isSuspended'] = false;

    // 2. Sanitized Public Profile Map (/publicProfiles/{uid})
    // Strictly approved fields ONLY:
    // id, numericId, name, avatar, level, avatarFrame, bio, gender, optional country*, createdAt, updatedAt
    final publicData = <String, dynamic>{
      'id': uid,
      'numericId': numericId,
      'name': spec.safeName,
      'avatar': defaultAvatar,
      'level': 1,
      'avatarFrame': 'default_frame',
      'bio': defaultBio,
      'gender': defaultGender,
      if (spec.country != null) ...{
        'countryCode': spec.country!.code,
        'countryName': spec.countryName,
        'countryFlag': spec.countryFlag,
      },
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    final batch = _firestore.batch();
    batch.set(_firestore.collection('users').doc(uid), privateData);
    batch.set(_firestore.collection('publicProfiles').doc(uid), publicData);
    await batch.commit();
  }

  /// Real-time stream of the authenticated user's private profile from Firestore
  Stream<UserModel?> streamUserProfile(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().asyncMap((docSnapshot) async {
      if (!docSnapshot.exists || docSnapshot.data() == null) {
        await _waitForPendingRegistrations(uid);

        final existingAfterWait = await _firestore.collection('users').doc(uid).get();
        if (existingAfterWait.exists && existingAfterWait.data() != null) {
          try {
            await _pendingStore.clearMatchingRecords(
              uid: uid,
              email: existingAfterWait.data()!['email'] as String?,
            );
          } catch (_) {}
          try {
            await _checkAndBackfillPublicProfile(uid, existingAfterWait.data()!);
          } catch (e) {
            debugPrint('Fatal: Failed to verify/backfill public profile: $e');
            throw Exception(
              'Private profile loaded, but public profile backfill failed: ${e.toString()}',
            );
          }
          return UserModel.fromMap(existingAfterWait.id, existingAfterWait.data()!);
        }

        final registrationFailure = _failedRegistrationErrors[uid];
        if (registrationFailure != null) {
          throw IncompleteRegistrationException(
            uid: uid,
            email: _auth.currentUser?.email,
            suggestedDisplayName: _auth.currentUser?.displayName,
            message:
                'Registration incomplete: Auth account exists but profile provisioning failed ($registrationFailure). '
                'Please sign in with your email and password to retry setup.',
          );
        }

        final fallbackUser = _auth.currentUser;
        if (fallbackUser != null && fallbackUser.uid == uid) {
          try {
            await _ensureProfilesExist(fallbackUser);
            final refreshed = await _firestore.collection('users').doc(uid).get();
            if (refreshed.exists && refreshed.data() != null) {
              return UserModel.fromMap(refreshed.id, refreshed.data()!);
            }
          } on IncompleteRegistrationException {
            rethrow;
          } catch (e) {
            debugPrint('Fatal: Failed to provision user profiles in Firestore: $e');
            throw Exception(
              'User profile does not exist in Firestore and automatic provisioning failed: ${e.toString()}',
            );
          }
        }
        return null;
      }

      // Existing user confirmed: clean up any orphaned recovery record safely
      try {
        await _pendingStore.clearMatchingRecords(
          uid: uid,
          email: docSnapshot.data()!['email'] as String?,
        );
      } catch (_) {}

      // Profile exists: Ensure public profile is present before reporting readiness.
      // If backfilling fails, the error must be propagated to the caller rather than silently swallowed.
      try {
        await _checkAndBackfillPublicProfile(uid, docSnapshot.data()!);
      } catch (e) {
        debugPrint('Fatal: Failed to verify/backfill public profile: $e');
        throw Exception(
          'Private profile loaded, but public profile backfill failed: ${e.toString()}',
        );
      }

      return UserModel.fromMap(docSnapshot.id, docSnapshot.data()!);
    });
  }

  /// Ensures both private and public profiles exist.
  /// Waits for any active registration and deduplicates per-UID provisioning calls.
  Future<void> _ensureProfilesExist(User user) async {
    final uid = user.uid;
    await _waitForPendingRegistrations(uid);

    return _runSingleFlightProvisioning(uid, () => _runEnsureProfilesExist(user));
  }

  Future<void> _runEnsureProfilesExist(User user) async {
    final uid = user.uid;
    try {
      final userDoc = await _firestore.collection('users').doc(uid).get();

      if (!userDoc.exists || userDoc.data() == null) {
        // 1. Check in-memory pending profile (same-process retry)
        _PendingRegistrationProfile? recoverySpec = _pendingRegistrationProfiles[uid];

        // 2. Check durable encrypted pending registration store (cross-restart recovery)
        PendingRegistrationRecord? durableRecord;
        if (recoverySpec == null) {
          durableRecord = await _pendingStore.findMatchingRecord(
            uid: uid,
            email: user.email,
          );
          if (durableRecord != null) {
            final IsoCountry? country = (durableRecord.countryCode != null &&
                    durableRecord.countryCode!.isNotEmpty)
                ? IsoCountries.findByCode(durableRecord.countryCode)
                : null;
            recoverySpec = _PendingRegistrationProfile(
              safeName: durableRecord.displayName,
              email: durableRecord.email,
              age: durableRecord.age,
              country: country,
              countryName: country != null
                  ? (durableRecord.countryName ??
                      RegistrationValidation.normalizeAndClampCountryName(country.name))
                  : null,
              countryFlag: country != null
                  ? (durableRecord.countryFlag ??
                      RegistrationValidation.normalizeAndClampCountryFlag(country.flagEmoji))
                  : null,
            );
          }
        }

        if (recoverySpec != null) {
          await _commitInitialProfilesBatch(uid: uid, spec: recoverySpec);
          _pendingRegistrationProfiles.remove(uid);
          _failedRegistrationErrors.remove(uid);
          try {
            await _pendingStore.clearMatchingRecords(
              uid: uid,
              email: recoverySpec.email ?? user.email,
            );
          } catch (_) {}
          return;
        }

        // No valid recovery metadata exists and private profile is missing:
        // NEVER silently invent age, country, or generic profile defaults.
        throw IncompleteRegistrationException(
          uid: uid,
          email: user.email,
          suggestedDisplayName: user.displayName,
        );
      }

      // Case 2: Private profile exists — clean up any orphaned pending record & backfill public profile
      try {
        await _pendingStore.clearMatchingRecords(
          uid: uid,
          email: (userDoc.data()!['email'] as String?) ?? user.email,
        );
      } catch (_) {}
      await _checkAndBackfillPublicProfile(uid, userDoc.data()!);
    } catch (e) {
      debugPrint('Error in _ensureProfilesExist: $e');
      rethrow;
    }
  }

  /// Verifies existence of publicProfiles/{uid} and backfills it from private data if missing.
  /// Strictly extracts only approved fields and applies safe defaults (level = 1, avatarFrame = 'default_frame').
  /// Never copies email, coins, diamonds, role, isOwner, or VIP fields.
  /// Uses FieldValue.serverTimestamp() for createdAt to comply with publicProfiles create security rules.
  Future<void> _checkAndBackfillPublicProfile(String uid, Map<String, dynamic> privateData) async {
    try {
      final publicDoc = await _firestore.collection('publicProfiles').doc(uid).get();

      if (!publicDoc.exists || publicDoc.data() == null) {
        final rawName = (privateData['name'] as String?)?.trim() ?? '';
        final safeName = RegistrationValidation.clampTextUnicodeSafe(
          rawName.isNotEmpty ? rawName : 'VOX Member',
          RegistrationValidation.maxDisplayNameLength,
        );

        final rawAvatar = (privateData['avatar'] as String?)?.trim() ?? '';
        final safeAvatar = RegistrationValidation.clampTextUnicodeSafe(
          rawAvatar.isNotEmpty
              ? rawAvatar
              : 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=240',
          500,
        );

        final numericId = RegistrationValidation.clampTextUnicodeSafe(
          (privateData['numericId'] ?? '000000').toString(),
          32,
        );
        final safeBio = RegistrationValidation.clampTextUnicodeSafe(
          (privateData['bio'] as String?) ?? 'Voice lounge member 🎙️✨',
          300,
        );
        final rawGender = (privateData['gender'] as String?)?.trim() ?? '';
        final safeGender = RegistrationValidation.clampTextUnicodeSafe(
          rawGender.isNotEmpty ? rawGender : 'male',
          20,
        );
        final rawCode = (privateData['countryCode'] as String?)?.trim() ?? '';
        final validCountry = (rawCode.isNotEmpty && rawCode.toUpperCase() != IsoCountries.worldwideCode)
            ? IsoCountries.findByCode(rawCode)
            : null;

        final publicData = {
          'id': uid,
          'numericId': numericId,
          'name': safeName,
          'avatar': safeAvatar,
          'level': 1, // Safe default per requirement
          'avatarFrame': 'default_frame', // Safe default per requirement
          'bio': safeBio,
          'gender': safeGender,
          if (validCountry != null) ...{
            'countryCode': validCountry.code,
            'countryName': RegistrationValidation.normalizeAndClampCountryName(validCountry.name),
            'countryFlag': RegistrationValidation.normalizeAndClampCountryFlag(validCountry.flagEmoji),
          },
          'createdAt': FieldValue.serverTimestamp(), // Fixed: Uses serverTimestamp to satisfy createdAt == request.time rule
          'updatedAt': FieldValue.serverTimestamp(),
        };

        await _firestore.collection('publicProfiles').doc(uid).set(publicData);
      }
    } catch (e) {
      debugPrint('Error backfilling public profile: $e');
      rethrow;
    }
  }

  /// Explicit public profile verification hook for external callers
  Future<void> ensurePublicProfile(String uid) async {
    final userDoc = await _firestore.collection('users').doc(uid).get();
    if (!userDoc.exists || userDoc.data() == null) {
      throw Exception('Private user profile (/users/$uid) does not exist.');
    }
    await _checkAndBackfillPublicProfile(uid, userDoc.data()!);
  }

  /// Updates the signed-in user's ISO-3166-1 alpha-2 country via the Worker API.
  Future<Map<String, dynamic>> updateUserCountry(String countryCode) async {
    final normalized = IsoCountries.normalizeCode(countryCode);
    if (normalized.isEmpty || normalized == IsoCountries.worldwideCode) {
      throw Exception('Please select a specific ISO-3166 country (not Worldwide).');
    }
    final country = IsoCountries.findByCode(normalized);
    if (country == null) {
      throw Exception('Unsupported ISO country code "$normalized".');
    }

    final resp = await _roomApi.post(
      '/v1/users/update-country',
      <String, dynamic>{
        'countryCode': country.code,
      },
    );
    return resp.isNotEmpty
        ? Map<String, dynamic>.from(resp)
        : <String, dynamic>{
            'success': true,
            'countryCode': country.code,
            'countryName': country.name,
            'countryFlag': country.flagEmoji,
          };
  }

  /// Update personal profile info (name, bio, avatar, gender, coverImage, age, countryCode).
  /// Synchronously updates both users/{uid} and publicProfiles/{uid} for modified cosmetic fields.
  Future<void> updateProfile({
    required String uid,
    String? name,
    String? avatar,
    String? coverImage,
    String? bio,
    String? gender,
    int? age,
    String? countryCode,
  }) async {
    final Map<String, dynamic> privateUpdates = {};
    final Map<String, dynamic> publicUpdates = {};

    if (name != null) {
      final validatedName = RegistrationValidation.validateAndNormalizeDisplayName(name);
      privateUpdates['name'] = validatedName;
      publicUpdates['name'] = validatedName;
    }
    if (avatar != null && avatar.trim().isNotEmpty) {
      privateUpdates['avatar'] = avatar.trim();
      publicUpdates['avatar'] = avatar.trim();
    }
    if (bio != null) {
      privateUpdates['bio'] = bio.trim();
      publicUpdates['bio'] = bio.trim();
    }
    if (gender != null) {
      privateUpdates['gender'] = gender;
      publicUpdates['gender'] = gender;
    }
    if (coverImage != null && coverImage.trim().isNotEmpty) {
      privateUpdates['coverImage'] = coverImage.trim();
    }
    if (age != null) {
      privateUpdates['age'] = RegistrationValidation.validateRegistrationAge(age);
    }
    if (countryCode != null && countryCode.trim().isNotEmpty) {
      final normalized = IsoCountries.normalizeCode(countryCode);
      final country = normalized != IsoCountries.worldwideCode
          ? IsoCountries.findByCode(normalized)
          : null;
      if (country == null) {
        throw Exception('Please select a valid ISO-3166-1 country.');
      }
      privateUpdates['countryCode'] = country.code;
      privateUpdates['countryName'] = country.name;
      privateUpdates['countryFlag'] = country.flagEmoji;
      publicUpdates['countryCode'] = country.code;
      publicUpdates['countryName'] = country.name;
      publicUpdates['countryFlag'] = country.flagEmoji;
    }

    if (privateUpdates.isEmpty) return;

    final now = FieldValue.serverTimestamp();
    privateUpdates['updatedAt'] = now;
    publicUpdates['updatedAt'] = now;

    try {
      final batch = _firestore.batch();
      batch.update(_firestore.collection('users').doc(uid), privateUpdates);

      // Only update public profile if public cosmetic fields were modified
      if (publicUpdates.length > 1) {
        batch.update(_firestore.collection('publicProfiles').doc(uid), publicUpdates);
      }

      await batch.commit();
    } catch (e) {
      // If public profile was missing on older accounts during update, backfill first
      await ensurePublicProfile(uid);
      final batch = _firestore.batch();
      batch.update(_firestore.collection('users').doc(uid), privateUpdates);
      if (publicUpdates.length > 1) {
        batch.update(_firestore.collection('publicProfiles').doc(uid), publicUpdates);
      }
      await batch.commit();
    }
  }

  /// Sign out
  Future<void> signOut() async {
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      _sessionValidationCache.remove(uid);
    }
    await _auth.signOut();
  }

  /// Password reset
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  Exception _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return Exception('No account found for that email address.');
      case 'wrong-password':
      case 'invalid-credential':
        return Exception('Incorrect email or password. Please verify your credentials.');
      case 'email-already-in-use':
        return Exception('This email address is already registered. Please sign in instead.');
      case 'invalid-email':
        return Exception('The email address entered is not valid.');
      case 'weak-password':
        return Exception('Password is too weak. Please use at least 6 characters.');
      case 'user-disabled':
        return Exception('This account has been disabled. Please contact support.');
      case 'network-request-failed':
        return Exception('Network connection error. Please check your internet connection.');
      case 'too-many-requests':
        return Exception('Too many attempts. Please try again in a few moments.');
      case 'operation-not-allowed':
        return Exception('Email/Password sign-in is not enabled in Firebase Console.');
      default:
        return Exception(e.message ?? 'Authentication error (${e.code}).');
    }
  }
}

class _PendingRegistrationTicket {
  final Completer<void> completer = Completer<void>();
  String? uid;
  bool authCreated = false;
  bool provisioningSucceeded = false;
  Object? provisioningError;
}

class _PendingRegistrationProfile {
  final String safeName;
  final String? email;
  final int age;
  final IsoCountry? country;
  final String? countryName;
  final String? countryFlag;

  const _PendingRegistrationProfile({
    required this.safeName,
    required this.email,
    required this.age,
    required this.country,
    required this.countryName,
    required this.countryFlag,
  });
}
