import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../data/iso_countries.dart';
import '../models/room_model.dart';
import '../models/room_leaderboard_model.dart';
import '../models/user_model.dart';
import 'room_backend_api.dart';

/// Supported Firestore sorting metrics for live home discovery re-ranking.
enum RoomRankingMetric {
  heatScore,
  dailyGiftingVolume,
  hourlyGiftingVolume,
}

extension RoomRankingMetricField on RoomRankingMetric {
  String get firestoreField {
    switch (this) {
      case RoomRankingMetric.dailyGiftingVolume:
        return 'dailyGiftingVolume';
      case RoomRankingMetric.hourlyGiftingVolume:
        return 'hourlyGiftingVolume';
      case RoomRankingMetric.heatScore:
        return 'heatScore';
    }
  }

  String get label {
    switch (this) {
      case RoomRankingMetric.dailyGiftingVolume:
        return 'Daily Gifts';
      case RoomRankingMetric.hourlyGiftingVolume:
        return 'Hourly Gifts';
      case RoomRankingMetric.heatScore:
        return 'Activity Heat';
    }
  }
}

class PaginatedRoomsResult {
  final List<RoomModel> rooms;
  final bool hasMore;
  final String? nextCursor;

  const PaginatedRoomsResult({
    required this.rooms,
    required this.hasMore,
    this.nextCursor,
  });
}

/// Service responsible for Cloud Firestore room metadata streams, 15-armchair synchronization,
/// Worker-enforced lifecycle/host-transfer/role/moderation API calls, country-filtered
/// paginated discovery, and room contributor leaderboards.
class RoomService {
  RoomService({
    FirebaseFirestore? firestore,
    RoomBackendApi? roomApi,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _roomApi = roomApi ?? RoomBackendApi();

  final FirebaseFirestore _firestore;
  final RoomBackendApi _roomApi;

  /// Streams top contributors of a room from `/rooms/{roomId}/leaderboard`
  /// ordered by `totalGiftsSent` descending, limited to top [limit] (default 10) users.
  Stream<List<RoomContributorModel>> streamRoomLeaderboard(
    String roomId, {
    int limit = 10,
  }) {
    if (roomId.trim().isEmpty) {
      return Stream<List<RoomContributorModel>>.value(const []);
    }
    return _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('leaderboard')
        .orderBy('totalGiftsSent', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.asMap().entries.map((entry) {
        return RoomContributorModel.fromDocument(
          entry.value,
          rank: entry.key + 1,
        );
      }).toList();
    }).handleError((Object error) {
      debugPrint('[VOX LIVE RoomService] Leaderboard stream error for $roomId: $error');
      return <RoomContributorModel>[];
    });
  }

  /// Stream active live rooms for home discovery ordered dynamically by
  /// cumulative daily/hourly gifting volume or activity heat score.
  /// Supports optional ISO-3166-1 alpha-2 country filtering and falls back cleanly
  /// when Spark composite indexes are not yet deployed/built (`failed-precondition`).
  Stream<List<RoomModel>> streamRooms({
    RoomRankingMetric metric = RoomRankingMetric.heatScore,
    String countryCode = IsoCountries.worldwideCode,
    int limit = 50,
  }) {
    final orderField = metric.firestoreField;
    final normalizedCountry = IsoCountries.normalizeCode(countryCode);
    final filterByCountry = normalizedCountry.isNotEmpty &&
        normalizedCountry != IsoCountries.worldwideCode &&
        IsoCountries.isValidCode(normalizedCountry);

    debugPrint(
      '[VOX LIVE RoomService] Querying /rooms where status == "live"'
      '${filterByCountry ? ' AND countryCode == "$normalizedCountry"' : ''} '
      'orderBy $orderField desc (ProjectId: "${_firestore.app.options.projectId}", Auth UID: "${FirebaseAuth.instance.currentUser?.uid ?? "unauthenticated"}")',
    );

    final controller = StreamController<List<RoomModel>>();
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? activeSub;

    List<RoomModel> parseAndRankSnapshot(
      QuerySnapshot<Map<String, dynamic>> snapshot, {
      required bool applyClientCountryFilter,
    }) {
      final List<RoomModel> rooms = [];
      for (final doc in snapshot.docs) {
        final data = doc.data();
        try {
          final room = RoomModel.fromMap(doc.id, data);
          if (!room.isLive) continue;
          if (applyClientCountryFilter &&
              filterByCountry &&
              IsoCountries.normalizeCode(room.countryCode) != normalizedCountry) {
            continue;
          }
          rooms.add(room);
        } catch (_) {
          // Skip malformed room documents safely
        }
      }
      rooms.sort((a, b) {
        final int cmp;
        switch (metric) {
          case RoomRankingMetric.dailyGiftingVolume:
            cmp = b.dailyGiftingVolume.compareTo(a.dailyGiftingVolume);
            break;
          case RoomRankingMetric.hourlyGiftingVolume:
            cmp = b.hourlyGiftingVolume.compareTo(a.hourlyGiftingVolume);
            break;
          case RoomRankingMetric.heatScore:
            cmp = b.heatScore.compareTo(a.heatScore);
            break;
        }
        if (cmp != 0) return cmp;
        return b.heatScore.compareTo(a.heatScore);
      });
      return rooms.length > limit ? rooms.sublist(0, limit) : rooms;
    }

    void subscribeIndexFreeFallback() {
      activeSub?.cancel();
      debugPrint(
        '[VOX LIVE RoomService] Composite index not ready; falling back to single-field live rooms query.',
      );
      activeSub = _firestore
          .collection('rooms')
          .where('status', isEqualTo: 'live')
          .limit(limit > 100 ? limit : 100)
          .snapshots()
          .listen(
        (snapshot) {
          if (!controller.isClosed) {
            controller.add(
              parseAndRankSnapshot(snapshot, applyClientCountryFilter: true),
            );
          }
        },
        onError: (Object err, StackTrace st) {
          if (!controller.isClosed) {
            controller.addError(err, st);
          }
        },
      );
    }

    controller.onListen = () {
      Query<Map<String, dynamic>> query = _firestore
          .collection('rooms')
          .where('status', isEqualTo: 'live');
      if (filterByCountry) {
        query = query.where('countryCode', isEqualTo: normalizedCountry);
      }

      activeSub = query
          .orderBy(orderField, descending: true)
          .limit(limit)
          .snapshots()
          .listen(
        (snapshot) {
          if (!controller.isClosed) {
            controller.add(
              parseAndRankSnapshot(snapshot, applyClientCountryFilter: false),
            );
          }
        },
        onError: (Object err, StackTrace st) {
          final isMissingIndex = (err is FirebaseException &&
                  err.code == 'failed-precondition') ||
              err.toString().toLowerCase().contains('failed-precondition') ||
              err.toString().toLowerCase().contains('requires an index');
          if (isMissingIndex) {
            subscribeIndexFreeFallback();
            return;
          }
          if (!controller.isClosed) {
            controller.addError(err, st);
          }
        },
      );
    };

    controller.onCancel = () async {
      await activeSub?.cancel();
      activeSub = null;
    };

    return controller.stream;
  }

  /// Explicit alias for live re-ranked discovery feed queries.
  Stream<List<RoomModel>> streamActiveRoomsRanked({
    RoomRankingMetric metric = RoomRankingMetric.dailyGiftingVolume,
    String countryCode = IsoCountries.worldwideCode,
    int limit = 50,
  }) {
    return streamRooms(metric: metric, countryCode: countryCode, limit: limit);
  }

  /// Server-side cursor-paginated country discovery query via Cloudflare Worker.
  Future<PaginatedRoomsResult> loadDiscoverRoomsPage({
    String countryCode = IsoCountries.worldwideCode,
    RoomRankingMetric metric = RoomRankingMetric.heatScore,
    int limit = 20,
    String? cursor,
  }) async {
    try {
      final normalized = IsoCountries.normalizeCode(countryCode);
      final queryParams = <String, String>{
        'countryCode': normalized.isEmpty ? IsoCountries.worldwideCode : normalized,
        'sortBy': metric.firestoreField,
        'limit': '$limit',
        if (cursor != null && cursor.trim().isNotEmpty) 'cursor': cursor.trim(),
      };

      final payload = await _roomApi.get('/v1/rooms/discover', queryParams: queryParams);
      final rawRooms = payload['rooms'] is List ? payload['rooms'] as List : const [];
      final List<RoomModel> parsedRooms = [];
      for (final item in rawRooms) {
        if (item is Map) {
          final map = Map<String, dynamic>.from(item);
          final docId = (map['id'] ?? '').toString();
          if (docId.isNotEmpty) {
            parsedRooms.add(RoomModel.fromMap(docId, map));
          }
        }
      }

      return PaginatedRoomsResult(
        rooms: parsedRooms,
        hasMore: payload['hasMore'] == true,
        nextCursor: payload['nextCursor'] as String?,
      );
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Real-time stream for single room metadata document
  Stream<RoomModel?> streamRoom(String roomId) {
    return _firestore.collection('rooms').doc(roomId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      try {
        return RoomModel.fromMap(doc.id, doc.data()!);
      } catch (_) {
        return null;
      }
    });
  }

  /// Real-time stream for the configured room seat documents (10, 15 or 20).
  Stream<List<VoiceSeat>> streamRoomSeats(String roomId, {int seatCount = 15}) {
    final count = const [10, 15, 20].contains(seatCount) ? seatCount : 15;
    return _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('seats')
        .orderBy('seatIndex')
        .snapshots()
        .map((snapshot) {
      final Map<int, VoiceSeat> seatMap = {};

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final rawIndex = (data['seatIndex'] as num?)?.toInt();
        if (rawIndex != null && rawIndex >= 0 && rawIndex < count) {
          try {
            seatMap[rawIndex] = VoiceSeat.fromMap(rawIndex, data);
          } catch (_) {
            seatMap[rawIndex] = VoiceSeat(seatIndex: rawIndex);
          }
        }
      }

      // Fill missing seat documents up to the configured room capacity.
      return List.generate(count, (i) {
        return seatMap[i] ?? VoiceSeat(seatIndex: i);
      });
    });
  }

  /// Real-time stream of active room members for Host Transfer, Roles & Audience inspection.
  Stream<List<RoomMemberModel>> streamRoomMembers(String roomId) {
    if (roomId.trim().isEmpty) {
      return Stream<List<RoomMemberModel>>.value(const []);
    }
    return _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('members')
        .where('status', isEqualTo: 'active')
        .snapshots()
        .map((snap) {
      return snap.docs
          .map((d) => RoomMemberModel.fromMap(d.id, d.data()))
          .toList();
    }).handleError((Object error) {
      debugPrint('[VOX LIVE RoomService] Members stream error: $error');
      return <RoomMemberModel>[];
    });
  }

  /// Real-time stream of pending seat requests in the room.
  Stream<List<SeatRequestModel>> streamSeatRequests(String roomId) {
    if (roomId.trim().isEmpty) {
      return Stream<List<SeatRequestModel>>.value(const []);
    }
    return _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('seatRequests')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snap) {
      return snap.docs
          .map((d) => SeatRequestModel.fromMap(d.id, d.data()))
          .toList();
    }).handleError((Object error) {
      debugPrint('[VOX LIVE RoomService] Seat requests stream error: $error');
      return <SeatRequestModel>[];
    });
  }

  /// Real-time ordered stream of room lifecycle/moderation events.
  Stream<List<RoomEventModel>> streamRoomEvents(String roomId, {int limit = 25}) {
    if (roomId.trim().isEmpty) {
      return Stream<List<RoomEventModel>>.value(const []);
    }
    return _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('events')
        .orderBy('seq', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) {
      return snap.docs
          .map((d) => RoomEventModel.fromMap(d.id, d.data()))
          .toList();
    }).handleError((Object error) {
      debugPrint('[VOX LIVE RoomService] Room events stream error: $error');
      return <RoomEventModel>[];
    });
  }

  /// Atomically creates a new 15-seat room via the Worker `POST /v1/rooms/create` endpoint
  /// (which also provisions the LiveKit SFU room and rolls back on failure).
  Future<RoomModel> createRoomWith15SeatsBatch({
    required String title,
    required String category,
    required String theme,
    required UserModel host,
    String roomMode = 'Public',
    String? countryCode,
    int seatCount = 10,
    String? thumbnailUrl,
  }) async {
    try {
      final cleanCountry = IsoCountries.normalizeCode(countryCode ?? host.countryCode);
      final validCountry = (cleanCountry.isNotEmpty &&
              cleanCountry != IsoCountries.worldwideCode &&
              IsoCountries.isValidCode(cleanCountry))
          ? cleanCountry
          : null;

      final opId = 'create_${host.id}_${DateTime.now().millisecondsSinceEpoch}';
      final payload = await _roomApi.post('/v1/rooms/create', <String, dynamic>{
        'title': title.trim().isEmpty ? "${host.name}'s VIP Lounge" : title.trim(),
        'category': category,
        'theme': theme,
        'roomMode': roomMode,
        'seatCount': const [10, 15, 20].contains(seatCount) ? seatCount : 10,
        if (thumbnailUrl != null && thumbnailUrl.trim().isNotEmpty) 'thumbnail': thumbnailUrl.trim(),
        if (validCountry != null) 'countryCode': validCountry,
        'operationId': opId,
      });

      final roomId = (payload['roomId'] ?? '').toString().trim();
      if (roomId.isEmpty) {
        throw Exception('Server did not return a valid roomId.');
      }

      final roomDoc = await _firestore.collection('rooms').doc(roomId).get();
      final seatsSnap = await _firestore
          .collection('rooms')
          .doc(roomId)
          .collection('seats')
          .orderBy('seatIndex')
          .get();

      final Map<int, VoiceSeat> seatMap = {};
      for (final doc in seatsSnap.docs) {
        final sData = doc.data();
        final idx = (sData['seatIndex'] as num?)?.toInt();
        if (idx != null && idx >= 0 && idx < seatCount) {
          seatMap[idx] = VoiceSeat.fromMap(idx, sData);
        }
      }
      final safeSeatCount = const [10, 15, 20].contains(seatCount) ? seatCount : 10;
      final seats = List.generate(safeSeatCount, (i) => seatMap[i] ?? VoiceSeat(seatIndex: i));

      if (roomDoc.exists && roomDoc.data() != null) {
        return RoomModel.fromMap(roomDoc.id, roomDoc.data()!, seats: seats);
      }

      final resolvedMeta = validCountry != null ? IsoCountries.findByCode(validCountry) : null;
      return RoomModel(
        id: roomId,
        title: title.trim().isEmpty ? "${host.name}'s VIP Lounge" : title.trim(),
        host: host,
        category: category,
        activeTheme: theme,
        roomMode: roomMode,
        countryCode: resolvedMeta?.code ?? '',
        countryName: resolvedMeta?.name ?? '',
        countryFlag: resolvedMeta?.flagEmoji ?? '🌐',
        thumbnail: thumbnailUrl,
        seatCount: safeSeatCount,
        seats: seats,
      );
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Claims an armchair atomically via Worker `POST /v1/rooms/claim-seat`.
  Future<void> claimSeat({
    required String roomId,
    required int targetSeatIndex,
    required UserModel user,
  }) async {
    if (targetSeatIndex < 0 || targetSeatIndex >= 20) {
      throw Exception('Invalid seat index #$targetSeatIndex. Must be between 0 and 14.');
    }

    try {
      await _roomApi.post('/v1/rooms/claim-seat', <String, dynamic>{
        'roomId': roomId.trim(),
        'seatIndex': targetSeatIndex,
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Vacates an armchair for the calling user via Worker `POST /v1/rooms/release-seat`.
  Future<void> releaseSeat({
    required String roomId,
    required int seatIndex,
    required String userId,
  }) async {
    if (seatIndex < 0 || seatIndex >= 20) {
      throw Exception('Invalid seat index #$seatIndex. Must be between 0 and 14.');
    }

    try {
      await _roomApi.post('/v1/rooms/release-seat', <String, dynamic>{
        'roomId': roomId.trim(),
        'seatIndex': seatIndex,
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Cleanly exits a room session on the Worker (`POST /v1/rooms/leave`).
  Future<void> leaveRoomSession(String roomId) async {
    if (roomId.trim().isEmpty) return;
    try {
      await _roomApi.post('/v1/rooms/leave', <String, dynamic>{
        'roomId': roomId.trim(),
      });
    } catch (e) {
      debugPrint('[VOX LIVE RoomService] leaveRoomSession notice: ${_handleError(e)}');
    }
  }

  /// Audience requests to join a stage seat (1..14) via `POST /v1/rooms/request-seat`.
  Future<void> requestRoomSeat({
    required String roomId,
    int? preferredSeatIndex,
  }) async {
    try {
      await _roomApi.post('/v1/rooms/request-seat', <String, dynamic>{
        'roomId': roomId.trim(),
        if (preferredSeatIndex != null) 'preferredSeatIndex': preferredSeatIndex,
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Host / Co-Host / Admin approves or rejects a stage seat request via `POST /v1/rooms/review-seat-request`.
  Future<Map<String, dynamic>> reviewSeatRequest({
    required String roomId,
    required String requesterUid,
    required String decision,
    int? seatIndex,
  }) async {
    try {
      return await _roomApi.post('/v1/rooms/review-seat-request', <String, dynamic>{
        'roomId': roomId.trim(),
        'requesterUid': requesterUid.trim(),
        'decision': decision,
        if (seatIndex != null) 'seatIndex': seatIndex,
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Host / Co-Host Operation: Locks or unlocks a guest armchair via `POST /v1/rooms/moderate`.
  Future<void> toggleSeatLock({
    required String roomId,
    required int seatIndex,
    required bool currentLockState,
    required String callerHostId,
  }) async {
    if (seatIndex < 1 || seatIndex >= 15) {
      throw Exception('Invalid guest seat index #$seatIndex. Must be between 1 and 14.');
    }

    try {
      await _roomApi.post('/v1/rooms/moderate', <String, dynamic>{
        'roomId': roomId.trim(),
        'action': currentLockState ? 'unlock_seat' : 'lock_seat',
        'seatIndex': seatIndex,
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Host / Co-Host / Moderator Operation: Mutes or unmutes a guest armchair via `POST /v1/rooms/moderate`.
  Future<void> muteSeat({
    required String roomId,
    required int seatIndex,
    required bool mute,
    required String callerHostId,
  }) async {
    if (seatIndex < 0 || seatIndex >= 15) {
      throw Exception('Invalid seat index #$seatIndex. Must be between 0 and 14.');
    }

    try {
      await _roomApi.post('/v1/rooms/moderate', <String, dynamic>{
        'roomId': roomId.trim(),
        'action': mute ? 'mute_seat' : 'unmute_seat',
        'seatIndex': seatIndex,
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Kicks an occupant from an armchair via Worker `POST /v1/rooms/moderate` (`kick_seat`).
  Future<void> kickOccupant({
    required String roomId,
    required int seatIndex,
    required String occupantId,
    required String callerHostId,
  }) async {
    if (seatIndex < 1 || seatIndex >= 15) {
      throw Exception('Invalid guest seat index #$seatIndex. Must be between 1 and 14.');
    }

    try {
      await _roomApi.post('/v1/rooms/moderate', <String, dynamic>{
        'roomId': roomId.trim(),
        'action': 'kick_seat',
        'seatIndex': seatIndex,
        'targetUserId': occupantId.trim(),
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Locks a room only after the owner supplies a valid four-digit PIN.
  /// The Cloudflare Worker must store a salted hash, never the raw PIN.
  Future<void> lockRoomWithPin({
    required String roomId,
    required String pin,
  }) async {
    if (!RegExp(r'^\\d{4} (`lock_room`, `unlock_room`, `mute_all`, `kick_room`, `update_settings`).
  Future<void> moderateRoom({
    required String roomId,
    required String action,
    int? seatIndex,
    String? targetUserId,
    bool? muted,
    Map<String, dynamic>? settings,
  }) async {
    try {
      await _roomApi.post('/v1/rooms/moderate', <String, dynamic>{
        'roomId': roomId.trim(),
        'action': action,
        if (seatIndex != null) 'seatIndex': seatIndex,
        if (targetUserId != null) 'targetUserId': targetUserId.trim(),
        if (muted != null) 'muted': muted,
        if (settings != null) 'settings': settings,
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Atomically and idempotently transfers Host ownership (Seat 0) via `POST /v1/rooms/transfer-host`.
  Future<Map<String, dynamic>> transferRoomHost({
    required String roomId,
    required String newHostUid,
    required String operationId,
    String? reason,
  }) async {
    try {
      return await _roomApi.post('/v1/rooms/transfer-host', <String, dynamic>{
        'roomId': roomId.trim(),
        'newHostUid': newHostUid.trim(),
        'operationId': operationId.trim(),
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Promotes or demotes a room participant ('co_host', 'moderator', 'participant', 'audience').
  Future<Map<String, dynamic>> manageRoomRole({
    required String roomId,
    required String targetUserId,
    required String role,
  }) async {
    try {
      return await _roomApi.post('/v1/rooms/manage-role', <String, dynamic>{
        'roomId': roomId.trim(),
        'targetUserId': targetUserId.trim(),
        'role': role.trim(),
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Host / Admin Operation: Atomically closes the room and tears down LiveKit SFU room.
  Future<void> closeRoom({
    required String roomId,
    required String callerHostId,
  }) async {
    try {
      final opId = 'close_${roomId.trim()}_${DateTime.now().millisecondsSinceEpoch}';
      await _roomApi.post('/v1/rooms/close', <String, dynamic>{
        'roomId': roomId.trim(),
        'operationId': opId,
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  String _handleError(Object error) {
    if (error is RoomBackendException) {
      return error.userFriendlyMessage;
    }
    final str = error.toString();
    if (str.contains('permission-denied') || str.contains('PERMISSION_DENIED')) {
      return 'Action not permitted by room security rules.';
    }
    if (str.contains('Exception: ')) {
      return str.replaceAll('Exception: ', '');
    }
    return str;
  }
}
).hasMatch(pin)) {
      throw ArgumentError('Room PIN must contain exactly four digits.');
    }
    try {
      await _roomApi.post('/v1/rooms/lock-with-pin', <String, dynamic>{
        'roomId': roomId.trim(),
        'pin': pin,
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Verifies a PIN before a non-owner can enter a locked room.
  Future<bool> verifyRoomPin({
    required String roomId,
    required String pin,
  }) async {
    if (!RegExp(r'^\\d{4} (`lock_room`, `unlock_room`, `mute_all`, `kick_room`, `update_settings`).
  Future<void> moderateRoom({
    required String roomId,
    required String action,
    int? seatIndex,
    String? targetUserId,
    bool? muted,
    Map<String, dynamic>? settings,
  }) async {
    try {
      await _roomApi.post('/v1/rooms/moderate', <String, dynamic>{
        'roomId': roomId.trim(),
        'action': action,
        if (seatIndex != null) 'seatIndex': seatIndex,
        if (targetUserId != null) 'targetUserId': targetUserId.trim(),
        if (muted != null) 'muted': muted,
        if (settings != null) 'settings': settings,
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Atomically and idempotently transfers Host ownership (Seat 0) via `POST /v1/rooms/transfer-host`.
  Future<Map<String, dynamic>> transferRoomHost({
    required String roomId,
    required String newHostUid,
    required String operationId,
    String? reason,
  }) async {
    try {
      return await _roomApi.post('/v1/rooms/transfer-host', <String, dynamic>{
        'roomId': roomId.trim(),
        'newHostUid': newHostUid.trim(),
        'operationId': operationId.trim(),
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Promotes or demotes a room participant ('co_host', 'moderator', 'participant', 'audience').
  Future<Map<String, dynamic>> manageRoomRole({
    required String roomId,
    required String targetUserId,
    required String role,
  }) async {
    try {
      return await _roomApi.post('/v1/rooms/manage-role', <String, dynamic>{
        'roomId': roomId.trim(),
        'targetUserId': targetUserId.trim(),
        'role': role.trim(),
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Host / Admin Operation: Atomically closes the room and tears down LiveKit SFU room.
  Future<void> closeRoom({
    required String roomId,
    required String callerHostId,
  }) async {
    try {
      final opId = 'close_${roomId.trim()}_${DateTime.now().millisecondsSinceEpoch}';
      await _roomApi.post('/v1/rooms/close', <String, dynamic>{
        'roomId': roomId.trim(),
        'operationId': opId,
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  String _handleError(Object error) {
    if (error is RoomBackendException) {
      return error.userFriendlyMessage;
    }
    final str = error.toString();
    if (str.contains('permission-denied') || str.contains('PERMISSION_DENIED')) {
      return 'Action not permitted by room security rules.';
    }
    if (str.contains('Exception: ')) {
      return str.replaceAll('Exception: ', '');
    }
    return str;
  }
}
).hasMatch(pin)) return false;
    try {
      final response = await _roomApi.post('/v1/rooms/verify-pin', <String, dynamic>{
        'roomId': roomId.trim(),
        'pin': pin,
      });
      return response['verified'] == true;
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Generic server moderation/settings wrapper (`lock_room`, `unlock_room`, `mute_all`, `kick_room`, `update_settings`).
  Future<void> moderateRoom({
    required String roomId,
    required String action,
    int? seatIndex,
    String? targetUserId,
    bool? muted,
    Map<String, dynamic>? settings,
  }) async {
    try {
      await _roomApi.post('/v1/rooms/moderate', <String, dynamic>{
        'roomId': roomId.trim(),
        'action': action,
        if (seatIndex != null) 'seatIndex': seatIndex,
        if (targetUserId != null) 'targetUserId': targetUserId.trim(),
        if (muted != null) 'muted': muted,
        if (settings != null) 'settings': settings,
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Atomically and idempotently transfers Host ownership (Seat 0) via `POST /v1/rooms/transfer-host`.
  Future<Map<String, dynamic>> transferRoomHost({
    required String roomId,
    required String newHostUid,
    required String operationId,
    String? reason,
  }) async {
    try {
      return await _roomApi.post('/v1/rooms/transfer-host', <String, dynamic>{
        'roomId': roomId.trim(),
        'newHostUid': newHostUid.trim(),
        'operationId': operationId.trim(),
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Promotes or demotes a room participant ('co_host', 'moderator', 'participant', 'audience').
  Future<Map<String, dynamic>> manageRoomRole({
    required String roomId,
    required String targetUserId,
    required String role,
  }) async {
    try {
      return await _roomApi.post('/v1/rooms/manage-role', <String, dynamic>{
        'roomId': roomId.trim(),
        'targetUserId': targetUserId.trim(),
        'role': role.trim(),
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  /// Host / Admin Operation: Atomically closes the room and tears down LiveKit SFU room.
  Future<void> closeRoom({
    required String roomId,
    required String callerHostId,
  }) async {
    try {
      final opId = 'close_${roomId.trim()}_${DateTime.now().millisecondsSinceEpoch}';
      await _roomApi.post('/v1/rooms/close', <String, dynamic>{
        'roomId': roomId.trim(),
        'operationId': opId,
      });
    } catch (e) {
      throw Exception(_handleError(e));
    }
  }

  String _handleError(Object error) {
    if (error is RoomBackendException) {
      return error.userFriendlyMessage;
    }
    final str = error.toString();
    if (str.contains('permission-denied') || str.contains('PERMISSION_DENIED')) {
      return 'Action not permitted by room security rules.';
    }
    if (str.contains('Exception: ')) {
      return str.replaceAll('Exception: ', '');
    }
    return str;
  }
}
