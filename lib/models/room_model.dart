import '../data/iso_countries.dart';
import 'user_model.dart';

class VoiceSeat {
  final int seatIndex;
  final UserModel? occupant;
  final bool isMuted;
  final bool isSpeaking;
  final bool isLocked;

  VoiceSeat({
    required this.seatIndex,
    this.occupant,
    this.isMuted = false,
    this.isSpeaking = false,
    this.isLocked = false,
  });

  VoiceSeat copyWith({
    int? seatIndex,
    UserModel? occupant,
    bool? isMuted,
    bool? isSpeaking,
    bool? isLocked,
    bool clearOccupant = false,
  }) {
    return VoiceSeat(
      seatIndex: seatIndex ?? this.seatIndex,
      occupant: clearOccupant ? null : (occupant ?? this.occupant),
      isMuted: isMuted ?? this.isMuted,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      isLocked: isLocked ?? this.isLocked,
    );
  }

  /// Serialization for Firestore: /rooms/{roomId}/seats/seat_{index}
  Map<String, dynamic> toMap() {
    return {
      'seatIndex': seatIndex,
      'isLocked': isLocked,
      'isMuted': isMuted,
      'isSpeaking': isSpeaking,
      'occupantId': occupant?.id,
      'occupantName': occupant?.name,
      'occupantAvatar': occupant?.avatar,
      'occupantLevel': occupant?.level,
      'occupantFrame': occupant?.avatarFrame,
      'occupantIsVip': occupant?.isVip,
      'occupantVipTier': occupant?.vipTier,
      'occupantVipLevel': occupant?.vipLevel,
      'occupantVipExpiresAt': occupant?.vipExpiresAt?.toIso8601String(),
    };
  }

  /// Deserialization from Firestore: /rooms/{roomId}/seats/seat_{index}
  factory VoiceSeat.fromMap(int fallbackIndex, Map<String, dynamic> data) {
    final occupantId = data['occupantId'] as String?;
    UserModel? occupantUser;

    if (occupantId != null && occupantId.trim().isNotEmpty) {
      occupantUser = UserModel(
        id: occupantId,
        numericId: (data['occupantNumericId'] ?? '000000').toString(),
        name: data['occupantName'] as String? ?? 'Member',
        avatar: data['occupantAvatar'] as String? ??
            'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=240',
        level: (data['occupantLevel'] as num?)?.toInt() ?? 1,
        isVip: data['occupantIsVip'] == true,
        vipTier: (data['occupantVipTier'] as String?) ?? 'none',
        vipLevel: (data['occupantVipLevel'] as num?)?.toInt() ?? 0,
        vipExpiresAt: DateTime.tryParse((data['occupantVipExpiresAt'] ?? '').toString()),
        avatarFrame: data['occupantFrame'] as String? ?? 'default_frame',
        isOwner: false, // Security: never assume owner from seat doc
        coins: 0,
        diamonds: 0,
      );
    }

    return VoiceSeat(
      seatIndex: (data['seatIndex'] as num?)?.toInt() ?? fallbackIndex,
      occupant: occupantUser,
      isMuted: data['isMuted'] == true,
      isSpeaking: data['isSpeaking'] == true,
      isLocked: data['isLocked'] == true,
    );
  }
}

class RoomModel {
  final String id;
  final String ownerId;
  final String title;
  final UserModel host;
  final String category; // 'Music Jam', 'Late Night Talk', 'Gaming & Anime', etc.
  final String activeTheme; // 'midnight-club', 'golden-stage', 'cyber-neon', etc.
  final int listenersCount;
  final int diamondsCount;
  final int roomLevel;
  final int roomExp;
  final String roomBadge;
  final String roomMode; // 'Public', 'Private', 'VIP Only', 'Locked'
  final String status; // 'live', 'closed'
  final String lifecycleState; // 'creating', 'active', 'live', 'locked', 'closing', 'closed', 'failed'
  final List<String> coHostIds;
  final List<String> moderatorIds;
  final int memberCount;
  final int stageOccupancyCount;
  final int lastEventSeq;
  final bool isMicMutedAll;
  final bool isFastMode;
  final bool effectsEnabled;
  final String countryFlag;
  final String countryCode; // ISO Alpha-2 e.g. 'PK', 'AE', 'SA', 'US' or '' if unset
  final String countryName;
  final String? thumbnail;
  final String frameType; // 'gold', 'silver', 'purple', 'neon'
  final int heatScore; // Dynamic Gifting Heat Score for Auto-Ranking
  final int dailyGiftingVolume; // Cumulative daily gifting volume
  final int hourlyGiftingVolume; // Cumulative hourly gifting volume
  final String tag; // 'HOT', 'PK', 'NEW', 'VIP', 'PINNED'
  final bool isPinned; // Admin-pinned global room
  final int priorityScore; // Admin priority boost score for Discovery sorting
  final int seatCount;
  final List<VoiceSeat> seats;

  // Convenient getter for security rule and host verification
  String get hostId => host.id;
  String get creatorUid => ownerId.trim().isNotEmpty ? ownerId : host.id;

  /// Only the immutable room creator may manage the shared room playlist.
  /// The current host may differ after a host transfer and is not automatically the owner.
  bool canManageRoomMusic(String uid) =>
      uid.trim().isNotEmpty && ownerId.trim().isNotEmpty && ownerId.trim() == uid.trim();
  bool get isLive =>
      status == 'live' &&
      lifecycleState != 'closed' &&
      lifecycleState != 'closing' &&
      lifecycleState != 'failed';
  bool get isRoomLocked => lifecycleState == 'locked' || roomMode == 'Locked';

  int get occupiedSeatsCount =>
      seats.isNotEmpty
          ? seats.where((s) => s.occupant != null).length
          : stageOccupancyCount;

  ({String code, String name, String flag, bool isKnown}) get resolvedCountry =>
      IsoCountries.resolveDisplay(
        countryCode,
        legacyName: countryName,
        legacyFlag: countryFlag,
      );

  String get derivedFlag => resolvedCountry.flag;
  String get derivedCountryName => resolvedCountry.name;

  String roleForUser(String uid, {bool? isSeated}) {
    if (uid.isEmpty) return 'audience';
    if (host.id == uid || creatorUid == uid) return 'host';
    if (coHostIds.contains(uid)) return 'co_host';
    if (moderatorIds.contains(uid)) return 'moderator';
    final seated = isSeated ?? seats.any((s) => s.occupant?.id == uid);
    return seated ? 'participant' : 'audience';
  }

  RoomModel({
    required this.id,
    this.ownerId = '',
    required this.title,
    required this.host,
    this.category = 'Music & Chill',
    this.activeTheme = 'midnight-club',
    this.listenersCount = 1,
    this.diamondsCount = 0,
    this.roomLevel = 1,
    this.roomExp = 0,
    this.roomBadge = 'V1',
    this.roomMode = 'Public',
    this.status = 'live',
    this.lifecycleState = 'active',
    this.coHostIds = const [],
    this.moderatorIds = const [],
    this.memberCount = 1,
    this.stageOccupancyCount = 1,
    this.lastEventSeq = 0,
    this.isMicMutedAll = false,
    this.isFastMode = false,
    this.effectsEnabled = true,
    this.countryFlag = '🌐',
    this.countryCode = '',
    this.countryName = '',
    this.thumbnail,
    this.frameType = 'gold',
    this.heatScore = 0,
    this.dailyGiftingVolume = 0,
    this.hourlyGiftingVolume = 0,
    this.tag = 'HOT',
    this.isPinned = false,
    this.priorityScore = 0,
    this.seatCount = 10,
    required this.seats,
  });

  RoomModel copyWith({
    String? id,
    String? ownerId,
    String? title,
    UserModel? host,
    String? category,
    String? activeTheme,
    int? listenersCount,
    int? diamondsCount,
    int? roomLevel,
    int? roomExp,
    String? roomBadge,
    String? roomMode,
    String? status,
    String? lifecycleState,
    List<String>? coHostIds,
    List<String>? moderatorIds,
    int? memberCount,
    int? stageOccupancyCount,
    int? lastEventSeq,
    bool? isMicMutedAll,
    bool? isFastMode,
    bool? effectsEnabled,
    String? countryFlag,
    String? countryCode,
    String? countryName,
    String? thumbnail,
    String? frameType,
    int? heatScore,
    int? dailyGiftingVolume,
    int? hourlyGiftingVolume,
    String? tag,
    bool? isPinned,
    int? priorityScore,
    int? seatCount,
    List<VoiceSeat>? seats,
  }) {
    return RoomModel(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      title: title ?? this.title,
      host: host ?? this.host,
      category: category ?? this.category,
      activeTheme: activeTheme ?? this.activeTheme,
      listenersCount: listenersCount ?? this.listenersCount,
      diamondsCount: diamondsCount ?? this.diamondsCount,
      roomLevel: roomLevel ?? this.roomLevel,
      roomExp: roomExp ?? this.roomExp,
      roomBadge: roomBadge ?? this.roomBadge,
      roomMode: roomMode ?? this.roomMode,
      status: status ?? this.status,
      lifecycleState: lifecycleState ?? this.lifecycleState,
      coHostIds: coHostIds ?? this.coHostIds,
      moderatorIds: moderatorIds ?? this.moderatorIds,
      memberCount: memberCount ?? this.memberCount,
      stageOccupancyCount: stageOccupancyCount ?? this.stageOccupancyCount,
      lastEventSeq: lastEventSeq ?? this.lastEventSeq,
      isMicMutedAll: isMicMutedAll ?? this.isMicMutedAll,
      isFastMode: isFastMode ?? this.isFastMode,
      effectsEnabled: effectsEnabled ?? this.effectsEnabled,
      countryFlag: countryFlag ?? this.countryFlag,
      countryCode: countryCode ?? this.countryCode,
      countryName: countryName ?? this.countryName,
      thumbnail: thumbnail ?? this.thumbnail,
      frameType: frameType ?? this.frameType,
      heatScore: heatScore ?? this.heatScore,
      dailyGiftingVolume: dailyGiftingVolume ?? this.dailyGiftingVolume,
      hourlyGiftingVolume: hourlyGiftingVolume ?? this.hourlyGiftingVolume,
      tag: tag ?? this.tag,
      isPinned: isPinned ?? this.isPinned,
      priorityScore: priorityScore ?? this.priorityScore,
      seatCount: seatCount ?? this.seatCount,
      seats: seats ?? this.seats,
    );
  }

  /// Serialization for Firestore: /rooms/{roomId}
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      if (ownerId.trim().isNotEmpty) 'ownerId': ownerId.trim(),
      'title': title,
      'hostId': host.id,
      'hostName': host.name,
      'hostAvatar': host.avatar,
      'hostNumericId': host.numericId,
      'category': category,
      'activeTheme': activeTheme,
      'roomMode': roomMode,
      'status': status,
      'lifecycleState': lifecycleState,
      'coHostUids': coHostIds,
      'moderatorUids': moderatorIds,
      'memberCount': memberCount,
      'stageOccupancyCount': stageOccupancyCount,
      'lastEventSeq': lastEventSeq,
      'roomLevel': roomLevel,
      'roomBadge': roomBadge,
      'isMicMutedAll': isMicMutedAll,
      'isFastMode': isFastMode,
      'effectsEnabled': effectsEnabled,
      'countryFlag': countryFlag,
      'countryCode': countryCode,
      'countryName': countryName,
      if (thumbnail != null) 'thumbnail': thumbnail,
      'frameType': frameType,
      'tag': tag,
      'isPinned': isPinned,
      'priorityScore': priorityScore,
      'seatCount': seatCount,
      'listenersCount': listenersCount,
      'diamondsCount': diamondsCount,
      'heatScore': heatScore,
      'dailyGiftingVolume': dailyGiftingVolume,
      'hourlyGiftingVolume': hourlyGiftingVolume,
    };
  }

  /// Deserialization from Firestore: /rooms/{roomId}
  factory RoomModel.fromMap(String docId, Map<String, dynamic> data, {List<VoiceSeat>? seats}) {
    final hostUser = UserModel(
      id: (data['hostId'] as String?) ?? 'unknown_host',
      numericId: (data['hostNumericId'] ?? '000000').toString(),
      name: (data['hostName'] as String?) ?? 'Host Broadcaster',
      avatar: (data['hostAvatar'] as String?) ??
          'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=240',
      level: (data['roomLevel'] as num?)?.toInt() ?? 1,
      isOwner: false,
      coins: 0,
      diamonds: 0,
    );

    final rawCode = (data['countryCode'] as String?)?.trim() ?? '';
    final rawName = (data['countryName'] as String?)?.trim() ?? '';
    final rawFlag = (data['countryFlag'] as String?)?.trim() ?? '';
    final resolved = IsoCountries.resolveDisplay(
      rawCode,
      legacyName: rawName,
      legacyFlag: rawFlag,
    );

    final rawCoHosts = data['coHostUids'] ?? data['coHostIds'];
    final List<String> parsedCoHosts = rawCoHosts is List
        ? rawCoHosts.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const [];

    final rawMods = data['moderatorUids'] ?? data['moderatorIds'];
    final List<String> parsedMods = rawMods is List
        ? rawMods.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const [];

    final rawSeatCount = (data['seatCount'] as num?)?.toInt() ?? (seats?.length ?? 15);
    // Legacy rooms created before seatCount was persisted used 15 seats.
    // Preserve their existing capacity; only newly created rooms default to 10.
    final parsedSeatCount = const [10, 15, 20].contains(rawSeatCount)
        ? rawSeatCount
        : 15;

    return RoomModel(
      id: docId,
      // Never infer immutable ownership from a mutable hostId on legacy rooms.
      ownerId: (data['ownerId'] ?? data['createdByUid'] ?? '').toString(),
      title: (data['title'] as String?) ?? 'Live Audio Lounge',
      host: hostUser,
      category: (data['category'] as String?) ?? 'Music Jam',
      activeTheme: (data['activeTheme'] as String?) ?? 'midnight-club',
      listenersCount: (data['listenersCount'] as num?)?.toInt() ?? 1,
      diamondsCount: (data['diamondsCount'] as num?)?.toInt() ?? 0,
      roomLevel: (data['roomLevel'] as num?)?.toInt() ?? 1,
      roomExp: (data['roomExp'] as num?)?.toInt() ?? 0,
      roomBadge: (data['roomBadge'] as String?) ?? 'V1',
      roomMode: (data['roomMode'] as String?) ?? 'Public',
      status: (data['status'] as String?) ?? 'live',
      lifecycleState: (data['lifecycleState'] as String?) ??
          ((data['status'] as String?) == 'closed' ? 'closed' : 'active'),
      coHostIds: parsedCoHosts,
      moderatorIds: parsedMods,
      memberCount: (data['memberCount'] as num?)?.toInt() ??
          (data['listenersCount'] as num?)?.toInt() ??
          1,
      stageOccupancyCount: (data['stageOccupancyCount'] as num?)?.toInt() ?? 1,
      lastEventSeq: (data['lastEventSeq'] as num?)?.toInt() ?? 0,
      isMicMutedAll: data['isMicMutedAll'] == true,
      isFastMode: data['isFastMode'] == true,
      effectsEnabled: data['effectsEnabled'] != false,
      countryFlag: resolved.flag,
      countryCode: resolved.isKnown ? resolved.code : rawCode,
      countryName: resolved.isKnown ? resolved.name : rawName,
      thumbnail: (data['thumbnail'] as String?)?.trim().isNotEmpty == true
          ? (data['thumbnail'] as String).trim()
          : null,
      frameType: (data['frameType'] as String?) ?? 'gold',
      heatScore: (data['heatScore'] as num?)?.toInt() ?? 0,
      dailyGiftingVolume: (data['dailyGiftingVolume'] as num?)?.toInt() ?? 0,
      hourlyGiftingVolume: (data['hourlyGiftingVolume'] as num?)?.toInt() ?? 0,
      tag: (data['tag'] as String?) ?? 'HOT',
      isPinned: data['isPinned'] == true || data['tag'] == 'PINNED',
      priorityScore: (data['priorityScore'] as num?)?.toInt() ?? 0,
      seatCount: parsedSeatCount,
      seats: seats ?? List.generate(parsedSeatCount, (i) => VoiceSeat(seatIndex: i)),
    );
  }
}

class RoomMemberModel {
  final String uid;
  final String name;
  final String avatar;
  final int level;
  final String role; // 'host', 'co_host', 'moderator', 'participant', 'audience'
  final String status; // 'active', 'left', 'kicked'
  final int? seatIndex;
  final bool antiKickProtected;
  final bool antiKickVerified;

  const RoomMemberModel({
    required this.uid,
    required this.name,
    required this.avatar,
    this.level = 1,
    this.role = 'audience',
    this.status = 'active',
    this.seatIndex,
    this.antiKickProtected = false,
    this.antiKickVerified = false,
  });

  factory RoomMemberModel.fromMap(String docId, Map<String, dynamic> data) {
    return RoomMemberModel(
      uid: (data['uid'] as String?) ?? docId,
      name: (data['name'] as String?) ?? 'Member',
      avatar: (data['avatar'] as String?) ?? '',
      level: (data['level'] as num?)?.toInt() ?? 1,
      role: (data['role'] as String?) ?? 'audience',
      status: (data['status'] as String?) ?? 'active',
      seatIndex: (data['seatIndex'] as num?)?.toInt(),
      antiKickProtected: data['antiKickProtected'] == true,
      antiKickVerified: data['antiKickVerified'] == true,
    );
  }
}

class SeatRequestModel {
  final String requestId;
  final String uid;
  final String name;
  final String avatar;
  final int level;
  final int? preferredSeatIndex;
  final String status; // 'pending', 'approved', 'rejected'

  const SeatRequestModel({
    required this.requestId,
    required this.uid,
    required this.name,
    required this.avatar,
    this.level = 1,
    this.preferredSeatIndex,
    this.status = 'pending',
  });

  factory SeatRequestModel.fromMap(String docId, Map<String, dynamic> data) {
    return SeatRequestModel(
      requestId: (data['requestId'] as String?) ?? docId,
      uid: (data['uid'] as String?) ?? docId,
      name: (data['name'] as String?) ?? 'Listener',
      avatar: (data['avatar'] as String?) ?? '',
      level: (data['level'] as num?)?.toInt() ?? 1,
      preferredSeatIndex: (data['preferredSeatIndex'] as num?)?.toInt(),
      status: (data['status'] as String?) ?? 'pending',
    );
  }
}

class RoomEventModel {
  final String eventId;
  final int seq;
  final String type;
  final String actorUid;
  final String? targetUid;
  final Map<String, dynamic> payload;

  const RoomEventModel({
    required this.eventId,
    required this.seq,
    required this.type,
    required this.actorUid,
    this.targetUid,
    this.payload = const {},
  });

  factory RoomEventModel.fromMap(String docId, Map<String, dynamic> data) {
    return RoomEventModel(
      eventId: (data['eventId'] as String?) ?? docId,
      seq: (data['seq'] as num?)?.toInt() ?? 0,
      type: (data['type'] as String?) ?? '',
      actorUid: (data['actorUid'] as String?) ?? '',
      targetUid: data['targetUid'] as String?,
      payload: data['payload'] is Map
          ? Map<String, dynamic>.from(data['payload'] as Map)
          : const {},
    );
  }
}

class ChatMessage {
  final String id;
  final String? senderId;
  final String senderName;
  final String? senderAvatar;
  final String? senderBubbleId;
  final String text;
  final bool isGiftAlert;
  final bool isGift;
  final bool isSystem;
  final String? giftName;
  final String? giftIcon;
  final int? giftMultiplier;
  final int? userLevel;
  final DateTime timestamp;

  ChatMessage({
    required this.id,
    this.senderId,
    required this.senderName,
    this.senderAvatar,
    this.senderBubbleId,
    required this.text,
    this.isGiftAlert = false,
    this.isGift = false,
    this.isSystem = false,
    this.giftName,
    this.giftIcon,
    this.giftMultiplier,
    this.userLevel,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}
