import 'dart:async';
import 'dart:math';
import 'dart:ui' show Color;
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../models/room_model.dart';
import '../models/gift_model.dart';
import '../models/banner_model.dart';
import '../models/outfit_model.dart';
import '../models/notification_model.dart';
import '../models/room_leaderboard_model.dart';
import '../models/couple_model.dart';
import '../models/store_item_model.dart';
import '../models/agency_model.dart';
import '../models/admin_model.dart';
import '../config/app_config.dart';
import '../data/iso_countries.dart';
import '../services/auth_service.dart';
import '../services/room_backend_api.dart';
import '../services/room_service.dart';
import '../services/voice_service.dart';
import '../services/chat_service.dart';
import '../services/social_service.dart';
import '../services/gift_service.dart';
import '../services/moderation_service.dart';
import '../services/notification_service.dart';
import '../services/inventory_service.dart';
import '../services/direct_chat_service.dart';
import '../services/webrtc_signaling_service.dart';
import '../services/webrtc_audio_engine.dart';
import '../services/action_persistence_service.dart';
import '../services/banner_service.dart';
import '../services/wallet_service.dart';
import '../services/couple_service.dart';
import '../services/store_service.dart';
import '../services/agency_service.dart';
import '../services/admin_service.dart';
import '../services/local_cache_service.dart';
import '../services/audio_connection_manager.dart';
import '../services/vip_service.dart';
import '../services/room_music_service.dart';

class AppState extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final RoomService _roomService = RoomService();
  final VoiceService _voiceService = VoiceService();
  final ChatService _chatService = ChatService();
  final SocialService _socialService = SocialService();
  final GiftService _giftService = GiftService();
  final ModerationService _moderationService = ModerationService();
  final NotificationService _notificationService = NotificationService();
  final InventoryService _inventoryService = InventoryService();
  final DirectChatService _directChatService = DirectChatService();
  final WebrtcSignalingService _webrtcSignalingService = WebrtcSignalingService();
  final BannerService _bannerService = BannerService();
  final WalletService _walletService = WalletService();
  final CoupleService _coupleService = CoupleService();
  final StoreService _storeService = StoreService();
  final AgencyService _agencyService = AgencyService();
  final AdminService _adminService = AdminService();
  final LocalCacheService _localCacheService = LocalCacheService();
  final VipService _vipService = VipService();
  final RoomMusicService _roomMusicService = RoomMusicService();

  RoomMusicService get roomMusicService => _roomMusicService;
  late final WebRtcAudioEngine _webRtcAudioEngine = WebRtcAudioEngine(
    signalingService: _webrtcSignalingService,
    voiceService: _voiceService,
  );
  late final AudioConnectionManager _audioConnectionManager = AudioConnectionManager(
    voiceService: _voiceService,
    webRtcAudioEngine: _webRtcAudioEngine,
    signalingService: _webrtcSignalingService,
  );

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<UserModel?>? _profileSubscription;
  StreamSubscription<List<RoomModel>>? _roomsSubscription;
  StreamSubscription<RoomModel?>? _activeRoomSubscription;
  StreamSubscription<List<VoiceSeat>>? _activeSeatsSubscription;
  StreamSubscription<List<RoomMemberModel>>? _roomMembersSubscription;
  StreamSubscription<List<SeatRequestModel>>? _seatRequestsSubscription;
  StreamSubscription<List<RoomEventModel>>? _roomEventsSubscription;
  StreamSubscription<List<ChatMessage>>? _chatSubscription;
  StreamSubscription<GiftEvent?>? _giftEventSubscription;
  StreamSubscription<Set<String>>? _followingSubscription;
  StreamSubscription<Set<String>>? _blockedSubscription;
  StreamSubscription<List<NotificationModel>>? _notificationsSubscription;
  StreamSubscription<Map<int, VoiceParticipantState>>? _voiceSpeakersSubscription;
  StreamSubscription<Set<String>>? _ownedOutfitsSubscription;
  StreamSubscription<Map<String, String>>? _equippedOutfitsSubscription;
  StreamSubscription<List<EventBannerModel>>? _bannersSubscription;
  StreamSubscription<List<GiftModel>>? _giftCatalogSubscription;

  User? _firebaseUser;
  bool _isLoadingAuth = true;
  bool _needsProfileCompletion = false;
  String? _incompleteProfileSuggestedName;
  String? _authErrorMessage;

  // Social & Moderation State
  Set<String> _followingIds = {};
  Set<String> _blockedIds = {};
  List<NotificationModel> _notifications = [];
  Map<int, VoiceParticipantState> _voiceStates = {};
  final ActionPersistenceService _actionPersistence = ActionPersistenceService();
  bool _isSendingGift = false;
  String? _lastGiftError;
  final Map<String, String> _pendingGiftActions = {};
  List<GiftModel> _giftCatalog = <GiftModel>[];
  bool _isLoadingGifts = true;
  String? _giftsError;
  final List<GiftEvent> _giftDisplayQueue = <GiftEvent>[];
  final Set<String> _seenGiftEventIds = <String>{};
  final List<String> _seenGiftEventOrder = <String>[];
  int _optimisticCoinDelta = 0;
  int _optimisticDiamondDelta = 0;
  final Map<String, ({int coins, int diamonds})> _pendingOptimisticOps = {};
  int _optimisticSeq = 0;
  Map<String, dynamic> _cachedRoomAudioSettings = const <String, dynamic>{};
  VipClubStatePayload? _vipClubStatus;
  bool _isLoadingVipStatus = false;
  bool _isPurchasingVip = false;
  String? _vipErrorMessage;
  Future<void>? _vipStatusLoadInFlight;
  int _vipStatusLoadSeq = 0;
  bool _isDisposed = false;

  bool get isSendingGift => _isSendingGift;
  String? get lastGiftError => _lastGiftError;
  List<GiftModel> get giftCatalog => List.unmodifiable(_giftCatalog);
  bool get isLoadingGifts => _isLoadingGifts;
  String? get giftsError => _giftsError;
  int get queuedGiftCount => _giftDisplayQueue.length;
  List<PersistedGiftAction> get recoverableGiftActions =>
      _actionPersistence.getRecoverableActions(senderId: _currentUser.id);
  int get optimisticCoinDelta => _optimisticCoinDelta;
  int get optimisticDiamondDelta => _optimisticDiamondDelta;
  bool get hasPendingOptimisticOps => _pendingOptimisticOps.isNotEmpty;
  int get effectiveCoins =>
      (_currentUser.coins + _optimisticCoinDelta).clamp(0, 1 << 60);
  int get effectiveDiamonds =>
      (_currentUser.diamonds + _optimisticDiamondDelta).clamp(0, 1 << 60);
  Map<String, dynamic> get cachedRoomAudioSettings =>
      Map.unmodifiable(_cachedRoomAudioSettings);
  VipClubStatePayload? get vipClubStatus => _vipClubStatus;
  bool get isLoadingVipStatus => _isLoadingVipStatus;
  bool get isPurchasingVip => _isPurchasingVip;
  String? get vipErrorMessage => _vipErrorMessage;

  void _notifyListenersSafely() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  void clearVipError() {
    if (_vipErrorMessage != null) {
      _vipErrorMessage = null;
      _notifyListenersSafely();
    }
  }

  Future<void> loadVipStatus() {
    if (_isDisposed ||
        _firebaseUser == null ||
        !VoxAppConfig.isRoomApiConfigured) {
      return Future<void>.value();
    }
    final inFlight = _vipStatusLoadInFlight;
    if (inFlight != null) {
      return inFlight;
    }
    final int requestSeq = ++_vipStatusLoadSeq;
    final Future<void> future = _performLoadVipStatus(requestSeq);
    _vipStatusLoadInFlight = future;
    return future;
  }

  Future<void> _performLoadVipStatus(int requestSeq) async {
    final String? requestUid = _firebaseUser?.uid;
    if (_isDisposed ||
        requestUid == null ||
        !VoxAppConfig.isRoomApiConfigured) {
      if (_vipStatusLoadSeq == requestSeq) {
        _vipStatusLoadInFlight = null;
      }
      return;
    }
    _isLoadingVipStatus = true;
    _notifyListenersSafely();
    try {
      final status = await _vipService.fetchVipStatus();
      if (_isDisposed ||
          _vipStatusLoadSeq != requestSeq ||
          _firebaseUser?.uid != requestUid) {
        return;
      }
      _vipClubStatus = status;
      _vipErrorMessage = null;
      _currentUser = _currentUser.copyWith(
        isVip: status.membership.active,
        vipTier: status.membership.vipTier,
        vipLevel: status.membership.tierLevel,
        vipExpiresAt: status.membership.vipExpiresAt,
        clearVipExpiresAt: status.membership.vipExpiresAt == null,
        vipUpdatedAt: status.membership.vipUpdatedAt,
        clearVipUpdatedAt: status.membership.vipUpdatedAt == null,
        vipSource: status.membership.vipSource,
        clearVipSource: status.membership.vipSource == null,
        vipQualifyingRechargeCoins: status.membership.qualifyingRechargeCoins,
      );
    } on RoomBackendException catch (e) {
      if (_isDisposed ||
          _vipStatusLoadSeq != requestSeq ||
          _firebaseUser?.uid != requestUid) {
        return;
      }
      _vipErrorMessage = e.userFriendlyMessage;
      debugPrint('[AppState] VIP status load error: ${e.code} - ${e.message}');
    } catch (e) {
      if (_isDisposed ||
          _vipStatusLoadSeq != requestSeq ||
          _firebaseUser?.uid != requestUid) {
        return;
      }
      _vipErrorMessage = 'Unable to load VIP membership status: $e';
      debugPrint('[AppState] VIP status load error: $e');
    } finally {
      if (_vipStatusLoadSeq == requestSeq) {
        _vipStatusLoadInFlight = null;
        _isLoadingVipStatus = false;
      }
      _notifyListenersSafely();
    }
  }

  Future<VipPurchaseReceipt?> purchaseVipWithCoins(
    int tierLevel, {
    String? idempotencyKey,
  }) async {
    if (_isDisposed || _isPurchasingVip) return null;
    if (_firebaseUser == null) {
      _vipErrorMessage = 'Please sign in to purchase VIP membership.';
      _notifyListenersSafely();
      return null;
    }

    final String requestUid = _firebaseUser!.uid;
    _isPurchasingVip = true;
    _vipErrorMessage = null;
    _notifyListenersSafely();

    try {
      final receipt = await _vipService.purchaseVipWithCoins(
        tierLevel: tierLevel,
        idempotencyKey: idempotencyKey,
      );
      if (_isDisposed || _firebaseUser?.uid != requestUid) {
        return null;
      }
      _currentUser = _currentUser.copyWith(
        coins: receipt.newCoins,
        isVip: true,
        vipTier: receipt.vipTier,
        vipLevel: receipt.tierLevel,
        vipExpiresAt: receipt.vipExpiresAt,
        vipUpdatedAt: DateTime.now(),
        vipSource: receipt.vipSource,
      );
      _isPurchasingVip = false;
      _notifyListenersSafely();
      unawaited(loadVipStatus());
      return receipt;
    } on RoomBackendException catch (e) {
      if (_isDisposed) return null;
      _vipErrorMessage = e.userFriendlyMessage;
      _isPurchasingVip = false;
      _notifyListenersSafely();
      return null;
    } catch (e) {
      if (_isDisposed) return null;
      _vipErrorMessage = 'VIP purchase failed: $e';
      _isPurchasingVip = false;
      _notifyListenersSafely();
      return null;
    }
  }

  void clearGiftError() {
    if (_lastGiftError != null) {
      _lastGiftError = null;
      notifyListeners();
    }
  }

  Set<String> get followingIds => _followingIds;
  bool isFollowing(String uid) => _followingIds.contains(uid);
  Set<String> get blockedIds => _blockedIds;
  bool isBlocked(String uid) => _blockedIds.contains(uid);
  List<NotificationModel> get notifications => _notifications;
  int get unreadNotificationsCount => _notifications.where((n) => !n.isRead).length;
  Map<int, VoiceParticipantState> get voiceStates => _voiceStates;
  VoiceService get voiceService => _voiceService;
  GiftService get giftService => _giftService;
  SocialService get socialService => _socialService;
  ModerationService get moderationService => _moderationService;
  NotificationService get notificationService => _notificationService;
  InventoryService get inventoryService => _inventoryService;
  DirectChatService get directChatService => _directChatService;
  WebrtcSignalingService get webrtcSignalingService => _webrtcSignalingService;
  WebRtcAudioEngine get webRtcAudioEngine => _webRtcAudioEngine;
  AudioConnectionManager get audioConnectionManager => _audioConnectionManager;
  LocalCacheService get localCacheService => _localCacheService;
  WalletService get walletService => _walletService;
  CoupleService get coupleService => _coupleService;
  StoreService get storeService => _storeService;
  AgencyService get agencyService => _agencyService;
  AdminService get adminService => _adminService;

  /// Begins an optimistic wallet balance update prior to Firestore confirmation.
  String beginOptimisticWalletOp({int coinDelta = 0, int diamondDelta = 0}) {
    final opId = 'opt_${DateTime.now().microsecondsSinceEpoch}_${++_optimisticSeq}';
    _pendingOptimisticOps[opId] = (coins: coinDelta, diamonds: diamondDelta);
    _optimisticCoinDelta += coinDelta;
    _optimisticDiamondDelta += diamondDelta;
    notifyListeners();
    return opId;
  }

  /// Commits a confirmed optimistic wallet operation once transaction succeeds.
  void commitOptimisticWalletOp(
    String opId, {
    bool syncCurrentUserBalances = false,
  }) {
    final op = _pendingOptimisticOps.remove(opId);
    if (op == null) return;
    _optimisticCoinDelta -= op.coins;
    _optimisticDiamondDelta -= op.diamonds;
    if (syncCurrentUserBalances) {
      _currentUser = _currentUser.copyWith(
        coins: (_currentUser.coins + op.coins).clamp(0, 1 << 60),
        diamonds: (_currentUser.diamonds + op.diamonds).clamp(0, 1 << 60),
      );
    }
    notifyListeners();
  }

  /// Rolls back an optimistic wallet update when a Firestore transaction fails or rejects.
  void rollbackOptimisticWalletOp(String opId) {
    final op = _pendingOptimisticOps.remove(opId);
    if (op == null) return;
    _optimisticCoinDelta -= op.coins;
    _optimisticDiamondDelta -= op.diamonds;
    notifyListeners();
  }

  Future<void> updateLocalRoomAudioSettings(Map<String, dynamic> patch) async {
    final uid = _currentUser.id;
    if (uid.isEmpty || uid == 'guest') return;
    await _localCacheService.cacheUserSettings(uid, patch);
    _cachedRoomAudioSettings = await _localCacheService.getCachedUserSettings(uid);
    notifyListeners();
  }

  Stream<List<RoomContributorModel>> roomLeaderboardStream(String roomId, {int limit = 10}) =>
      _roomService.streamRoomLeaderboard(roomId, limit: limit);

  Stream<CoupleModel?> activeCoupleStreamForUser(String userId) =>
      _coupleService.streamActiveCoupleForUser(userId);

  Stream<UserInventoryModel> userInventoryStream(String userId) =>
      _storeService.streamUserInventory(userId);

  Stream<AgencyModel?> agencyByOwnerStream(String ownerUserId) =>
      _agencyService.streamAgencyByOwner(ownerUserId);

  Stream<GlobalAppSettingsModel> get globalAppSettingsStream =>
      _adminService.streamGlobalAppSettings();

  // Current authenticated user (falls back to initial guest when signed out)
  UserModel _currentUser = UserModel.initialGuest();

  UserModel get currentUser => _currentUser;
  User? get firebaseUser => _firebaseUser;
  bool get isLoadingAuth => _isLoadingAuth;
  bool get isAuthenticated => _firebaseUser != null;
  bool get needsProfileCompletion => _needsProfileCompletion;
  String? get incompleteProfileSuggestedName => _incompleteProfileSuggestedName;
  String? get authErrorMessage => _authErrorMessage;

  // Candidate users for Owner Granting
  final List<UserModel> _allUsers = [
    UserModel(
      id: 'usr_02',
      numericId: '992811',
      name: 'Ayesha Malik',
      avatar: 'https://images.unsplash.com/photo-1517841905240-472988babdf9?w=240',
      level: 28,
      coins: 45000,
      diamonds: 6200,
      isOwner: false,
    ),
    UserModel(
      id: 'usr_03',
      numericId: '448102',
      name: 'Zayn Shah',
      avatar: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=240',
      level: 35,
      coins: 88000,
      diamonds: 18500,
      isOwner: false,
    ),
    UserModel(
      id: 'usr_04',
      numericId: '331902',
      name: 'DJ Shadow PK',
      avatar: 'https://images.unsplash.com/photo-1570295999919-56ceb5ecca61?w=240',
      level: 42,
      coins: 120000,
      diamonds: 34000,
      isOwner: false,
    ),
    UserModel(
      id: 'usr_05',
      numericId: '772911',
      name: 'Zoya Queen',
      avatar: 'https://images.unsplash.com/photo-1524504388940-b1c1722653e1?w=240',
      level: 24,
      coins: 29000,
      diamonds: 4100,
      isOwner: false,
    ),
  ];

  List<UserModel> get allUsers => _allUsers;

  // Active Voice Rooms List (Firestore-backed)
  List<RoomModel> _rooms = [];
  List<RoomModel> get rooms => _rooms;

  /// The user's persistent room, identified by creator rather than current host.
  RoomModel? get myRoom {
    final uid = _currentUser.id;
    if (uid.isEmpty || uid == 'guest') return null;
    if (_activeRoom != null && _activeRoom!.creatorUid == uid) return _activeRoom;
    for (final room in _rooms) {
      if (room.creatorUid == uid) return room;
    }
    return null;
  }

  bool _isLoadingRooms = true;
  bool get isLoadingRooms => _isLoadingRooms;

  String? _roomsError;
  String? get roomsError => _roomsError;

  RoomRankingMetric _roomRankingMetric = RoomRankingMetric.heatScore;
  RoomRankingMetric get roomRankingMetric => _roomRankingMetric;

  String _selectedCountryFilter = IsoCountries.worldwideCode;
  String get selectedCountryFilter => _selectedCountryFilter;

  List<RoomModel> _discoveredPagedRooms = [];
  bool _hasMoreDiscoverRooms = false;
  bool _isLoadingMoreRooms = false;
  String? _discoverNextCursor;

  List<RoomModel> get discoveredPagedRooms => List.unmodifiable(_discoveredPagedRooms);
  bool get hasMoreDiscoverRooms => _hasMoreDiscoverRooms;
  bool get isLoadingMoreRooms => _isLoadingMoreRooms;

  List<RoomMemberModel> _roomMembers = [];
  List<SeatRequestModel> _seatRequests = [];
  List<RoomEventModel> _roomEvents = [];
  String? _roomExitNotice;

  List<RoomMemberModel> get roomMembers => List.unmodifiable(_roomMembers);
  List<SeatRequestModel> get seatRequests => List.unmodifiable(_seatRequests);
  List<RoomEventModel> get roomEvents => List.unmodifiable(_roomEvents);
  String? get roomExitNotice => _roomExitNotice;

  void clearRoomExitNotice() {
    if (_roomExitNotice != null) {
      _roomExitNotice = null;
      notifyListeners();
    }
  }

  void setRoomRankingMetric(RoomRankingMetric metric) {
    if (_roomRankingMetric == metric) return;
    _roomRankingMetric = metric;
    _discoverNextCursor = null;
    _initRoomsStream();
    unawaited(loadDiscoverRoomsPage());
  }

  void setCountryFilter(String code) {
    final normalized = IsoCountries.normalizeCode(code);
    final nextCode = (normalized.isNotEmpty &&
            (normalized == IsoCountries.worldwideCode || IsoCountries.isValidCode(normalized)))
        ? normalized
        : IsoCountries.worldwideCode;
    if (_selectedCountryFilter == nextCode) return;
    _selectedCountryFilter = nextCode;
    _discoverNextCursor = null;
    _discoveredPagedRooms = [];
    _hasMoreDiscoverRooms = false;
    _initRoomsStream();
    unawaited(loadDiscoverRoomsPage());
  }

  Future<void> loadDiscoverRoomsPage({bool loadMore = false}) async {
    if (!VoxAppConfig.isRoomApiConfigured) {
      if (!loadMore) {
        _discoveredPagedRooms = [];
        _hasMoreDiscoverRooms = false;
        _discoverNextCursor = null;
      }
      return;
    }
    if (_isLoadingMoreRooms) return;
    if (loadMore && (!_hasMoreDiscoverRooms || _discoverNextCursor == null)) return;

    _isLoadingMoreRooms = true;
    notifyListeners();
    try {
      final res = await _roomService.loadDiscoverRoomsPage(
        countryCode: _selectedCountryFilter,
        metric: _roomRankingMetric,
        limit: 20,
        cursor: loadMore ? _discoverNextCursor : null,
      );
      final livePaged = res.rooms.where((r) => r.isLive).toList();
      if (loadMore) {
        final existingIds = _discoveredPagedRooms.map((r) => r.id).toSet();
        for (final room in livePaged) {
          if (!existingIds.contains(room.id)) {
            _discoveredPagedRooms.add(room);
          }
        }
      } else {
        _discoveredPagedRooms = List<RoomModel>.from(livePaged);
      }
      _hasMoreDiscoverRooms = res.hasMore;
      _discoverNextCursor = res.nextCursor;
    } catch (e) {
      debugPrint('[VOX LIVE AppState] Discover pagination notice: $e');
    } finally {
      _isLoadingMoreRooms = false;
      notifyListeners();
    }
  }

  // Currently Joined Voice Room
  RoomModel? _activeRoom;
  RoomModel? get activeRoom => _activeRoom;

  String get activeRoomRole =>
      _activeRoom?.roleForUser(_currentUser.id) ?? 'audience';

  // Minimized Floating Stage Dock state
  bool _isStageMinimized = false;
  bool get isStageMinimized => _isStageMinimized;

  void setStageMinimized(bool value) {
    _isStageMinimized = value;
    notifyListeners();
  }

  // Microphone Muted state in room
  bool _isMicMuted = false;
  bool get isMicMuted => _isMicMuted;

  // Audio SFX Muted
  bool _isSfxMuted = false;
  bool get isSfxMuted => _isSfxMuted;

  // Active Room Live Chat Messages
  List<ChatMessage> _chatMessages = [];
  List<ChatMessage> get chatMessages => _chatMessages;

  // Active Animated Gift Banner Overlay in Room
  GiftEvent? _activeGiftBanner;
  GiftEvent? get activeGiftBanner => _activeGiftBanner;
  Timer? _giftBannerDismissTimer;

  // Event Banners for Mobile Carousel
  List<EventBannerModel> _banners = [];
  List<EventBannerModel> get banners => _banners;

  // Outfit Store & Inventory State
  final List<String> _ownedOutfitIds = [
    'million_champion',
    'white_tiger',
    'cyber_sports_car',
    'noble_crown',
  ];
  List<String> get ownedOutfitIds => _ownedOutfitIds;

  final Map<String, String> _equippedOutfits = {
    'frame': 'million_champion',
    'vehicle': 'white_tiger',
    'effect': 'golden_dragon_banner',
  };
  Map<String, String> get equippedOutfits => _equippedOutfits;

  // Grant Records History (Granted by Rana Husnain / Admin)
  final List<OutfitGrantRecord> _grantHistory = [
    const OutfitGrantRecord(
      id: 'grant_init_1',
      adminId: 'user_owner',
      targetUserId: 'usr_02',
      targetUserName: 'Ayesha Malik',
      itemId: 'white_tiger',
      itemName: 'White Tiger',
      category: 'vehicle',
      durationLabel: '30 Days',
      grantedAt: 'Oct 20, 14:30',
      grantedBy: 'Rana Husnain (Platform Owner)',
    ),
    const OutfitGrantRecord(
      id: 'grant_init_2',
      adminId: 'user_owner',
      targetUserId: 'usr_03',
      targetUserName: 'Zayn Shah',
      itemId: 'million_champion',
      itemName: 'Million Champion Frame',
      category: 'frame',
      durationLabel: 'Permanent',
      grantedAt: 'Oct 19, 21:15',
      grantedBy: 'Rana Husnain (Platform Owner)',
    ),
  ];
  List<OutfitGrantRecord> get grantHistory => _grantHistory;

  Timer? _roomAutoRefreshTimer;

  AppState() {
    unawaited(_actionPersistence.ensureInitialized().then((_) => notifyListeners()));
    _initAuth();
    _initDefaultBanners();
    _startRoomAutoReRankTimer();
  }

  void _initAuth() {
    _authSubscription?.cancel();
    _authSubscription = _authService.authStateChanges.listen((user) {
      _firebaseUser = user;
      if (user != null) {
        _hydrateCachedProfileAndSettings(user.uid);
        _verifySessionOnStartup(user.uid);
        _profileSubscription?.cancel();
        _profileSubscription = _authService.streamUserProfile(user.uid).listen((profile) {
          if (profile != null) {
            if (profile.isCurrentlyBanned) {
              unawaited(_handleForcedBanSignOut(
                uid: user.uid,
                reason: profile.banReason,
                duration: profile.banDuration,
                expiresAt: profile.banExpiresAt,
              ));
              return;
            }
            _currentUser = profile;
            _needsProfileCompletion = false;
            _incompleteProfileSuggestedName = null;
            _isLoadingAuth = false;
            _localCacheService.cacheUserProfile(profile);
            notifyListeners();
          }
        }, onError: (err) {
          debugPrint('Error loading user profile stream: $err');
          if (err is IncompleteRegistrationException) {
            _needsProfileCompletion = true;
            _incompleteProfileSuggestedName = err.suggestedDisplayName;
          }
          _isLoadingAuth = false;
          notifyListeners();
        });
        _initRoomsStream();
        if (VoxAppConfig.isRoomApiConfigured) {
          unawaited(loadDiscoverRoomsPage());
        }
        _initBannersStream();
        _initGiftCatalogStream();
        _initUserSocialAndNotifications(user.uid);
        unawaited(loadVipStatus());
      } else {
        _profileSubscription?.cancel();
        _profileSubscription = null;
        _roomsSubscription?.cancel();
        _roomsSubscription = null;
        _bannersSubscription?.cancel();
        _bannersSubscription = null;
        _giftCatalogSubscription?.cancel();
        _giftCatalogSubscription = null;
        _activeRoomSubscription?.cancel();
        _activeRoomSubscription = null;
        _activeSeatsSubscription?.cancel();
        _activeSeatsSubscription = null;
        _roomMembersSubscription?.cancel();
        _roomMembersSubscription = null;
        _seatRequestsSubscription?.cancel();
        _seatRequestsSubscription = null;
        _roomEventsSubscription?.cancel();
        _roomEventsSubscription = null;
        _followingSubscription?.cancel();
        _followingSubscription = null;
        _blockedSubscription?.cancel();
        _blockedSubscription = null;
        _notificationsSubscription?.cancel();
        _notificationsSubscription = null;
        _ownedOutfitsSubscription?.cancel();
        _ownedOutfitsSubscription = null;
        _equippedOutfitsSubscription?.cancel();
        _equippedOutfitsSubscription = null;
        _followingIds.clear();
        _blockedIds.clear();
        _notifications.clear();
        _roomMembers = [];
        _seatRequests = [];
        _roomEvents = [];
        _giftCatalog = <GiftModel>[];
        _isLoadingGifts = false;
        _giftsError = null;
        _rooms = [];
        _discoveredPagedRooms = [];
        _hasMoreDiscoverRooms = false;
        _discoverNextCursor = null;
        _activeRoom = null;
        _currentUser = UserModel.initialGuest();
        _vipStatusLoadSeq++;
        _vipStatusLoadInFlight = null;
        _vipClubStatus = null;
        _vipErrorMessage = null;
        _isLoadingVipStatus = false;
        _isPurchasingVip = false;
        _needsProfileCompletion = false;
        _incompleteProfileSuggestedName = null;
        _isLoadingAuth = false;
        notifyListeners();
      }
    }, onError: (err) {
      debugPrint('Error in auth state changes: $err');
      _isLoadingAuth = false;
      notifyListeners();
    });
  }

  Future<void> _verifySessionOnStartup(String uid) async {
    try {
      await _authService.validateSessionWithServer();
    } catch (e) {
      await _handleForcedBanSignOut(
        uid: uid,
        customMessage: e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  Future<void> _handleForcedBanSignOut({
    required String uid,
    String? reason,
    String? duration,
    DateTime? expiresAt,
    String? customMessage,
  }) async {
    final buffer = StringBuffer(
      customMessage ??
          'Your account has been ${duration == 'permanent' ? 'permanently banned' : 'temporarily suspended'}',
    );
    if (customMessage == null) {
      if (duration != null && duration != 'permanent') {
        buffer.write(' ($duration)');
      }
      if (expiresAt != null) {
        buffer.write(' until ${expiresAt.toUtc().toIso8601String()}');
      }
      if (reason != null && reason.trim().isNotEmpty) {
        buffer.write('. Reason: ${reason.trim()}');
      }
    }

    _authErrorMessage = buffer.toString();
    await leaveRoomAndVacateSeat();
    await _localCacheService.clearUserCache(uid);
    try {
      await _authService.signOut();
    } catch (_) {}
    _currentUser = UserModel.initialGuest();
    _isLoadingAuth = false;
    notifyListeners();
  }

  Future<void> _hydrateCachedProfileAndSettings(String uid) async {
    try {
      final cachedProfile = await _localCacheService.getCachedUserProfile(uid);
      if (cachedProfile != null && _currentUser.id == 'guest') {
        if (cachedProfile.isCurrentlyBanned) {
          await _localCacheService.clearUserCache(uid);
        } else {
          _currentUser = cachedProfile;
          _isLoadingAuth = false;
          notifyListeners();
        }
      }
      final settings = await _localCacheService.getCachedUserSettings(uid);
      if (settings.isNotEmpty) {
        _cachedRoomAudioSettings = settings;
        if (settings['isMicMuted'] is bool) {
          _isMicMuted = settings['isMicMuted'] as bool;
        }
        if (settings['isSfxMuted'] is bool) {
          _isSfxMuted = settings['isSfxMuted'] as bool;
        }
        notifyListeners();
      }
    } catch (e) {
      debugPrint('[AppState] Cache hydration notice: $e');
    }
  }

  void _initUserSocialAndNotifications(String uid) {
    _followingSubscription?.cancel();
    _followingSubscription = _socialService.streamFollowingUserIds(uid).listen((ids) {
      _followingIds = ids;
      notifyListeners();
    });

    _blockedSubscription?.cancel();
    _blockedSubscription = _moderationService.streamBlockedUserIds(uid).listen((ids) {
      _blockedIds = ids;
      notifyListeners();
    });

    _notificationsSubscription?.cancel();
    _notificationsSubscription = _notificationService.streamNotifications(uid).listen((notifs) {
      _notifications = notifs;
      notifyListeners();
    });

    _ownedOutfitsSubscription?.cancel();
    _ownedOutfitsSubscription = _inventoryService.streamOwnedItemIds(uid).listen((ownedIds) {
      if (ownedIds.isNotEmpty) {
        _ownedOutfitIds.addAll(ownedIds);
        notifyListeners();
      }
    });

    _equippedOutfitsSubscription?.cancel();
    _equippedOutfitsSubscription = _inventoryService.streamEquippedItems(uid).listen((equippedMap) {
      if (equippedMap.isNotEmpty) {
        _equippedOutfits.addAll(equippedMap);
        if (equippedMap.containsKey('frame')) {
          _currentUser = _currentUser.copyWith(avatarFrame: equippedMap['frame']);
        }
        notifyListeners();
      }
    });
  }

  void _initRoomsStream() {
    _roomsSubscription?.cancel();
    _isLoadingRooms = true;
    _roomsError = null;
    notifyListeners();

    debugPrint('[VOX LIVE AppState] Initiating rooms stream subscription (${_roomRankingMetric.firestoreField}, country=$_selectedCountryFilter). Current User UID: ${_authService.currentUser?.uid ?? "unauthenticated"}');

    _roomsSubscription = _roomService
        .streamRooms(
      metric: _roomRankingMetric,
      countryCode: _selectedCountryFilter,
    )
        .listen((firestoreRooms) {
      _rooms = firestoreRooms.where((r) => r.isLive).toList();
      sortRoomsByGifting();
      _isLoadingRooms = false;
      _roomsError = null;
      notifyListeners();
    }, onError: (err) {
      debugPrint('[VOX LIVE AppState] Room stream error: $err (Auth UID: ${_authService.currentUser?.uid ?? "unauthenticated"})');
      _isLoadingRooms = false;
      _roomsError = err.toString().replaceAll('Exception: ', '');
      notifyListeners();
    });
  }

  void refreshRooms() {
    debugPrint('[VOX LIVE AppState] Retrying rooms stream connection...');
    _initRoomsStream();
    if (VoxAppConfig.isRoomApiConfigured) {
      unawaited(loadDiscoverRoomsPage());
    }
  }

  void _initBannersStream() {
    _bannersSubscription?.cancel();
    _bannerService.fetchActiveBanners().then((cachedOrLive) {
      if (cachedOrLive.isNotEmpty) {
        _banners = cachedOrLive;
        notifyListeners();
      }
    }).catchError((err) {
      debugPrint('[VOX LIVE AppState] Initial banner cache read failed: $err');
    });

    _bannersSubscription = _bannerService.streamActiveBanners().listen((liveBanners) {
      if (liveBanners.isNotEmpty) {
        _banners = liveBanners;
      } else {
        _initDefaultBanners();
      }
      notifyListeners();
    }, onError: (err) {
      debugPrint('[VOX LIVE AppState] Discover banners stream error: $err');
    });
  }

  Future<void> refreshBanners() async {
    try {
      final fetched = await _bannerService.fetchActiveBanners(forceRefresh: true);
      if (fetched.isNotEmpty) {
        _banners = fetched;
        notifyListeners();
      }
    } catch (err) {
      debugPrint('[VOX LIVE AppState] Refresh banners error: $err');
    }
  }

  void _initGiftCatalogStream() {
    _giftCatalogSubscription?.cancel();
    _isLoadingGifts = true;
    _giftsError = null;
    notifyListeners();

    _giftCatalogSubscription = _giftService.streamActiveGifts().listen((liveGifts) {
      _giftCatalog = liveGifts;
      _isLoadingGifts = false;
      _giftsError = null;
      notifyListeners();
    }, onError: (err) {
      debugPrint('[VOX LIVE AppState] Gift catalog stream error: $err');
      _isLoadingGifts = false;
      _giftsError = err.toString().replaceAll('Exception: ', '');
      notifyListeners();
    });
  }

  void refreshGiftCatalog() {
    _initGiftCatalogStream();
  }

  void _enqueueGiftBanner(GiftEvent event) {
    final dedupId = event.transactionId ?? event.idempotencyKey ?? event.id;
    if (dedupId.isNotEmpty) {
      if (_seenGiftEventIds.contains(dedupId)) {
        return;
      }
      _seenGiftEventIds.add(dedupId);
      _seenGiftEventOrder.add(dedupId);
      if (_seenGiftEventOrder.length > 200) {
        final oldest = _seenGiftEventOrder.removeAt(0);
        _seenGiftEventIds.remove(oldest);
      }
    }

    if (_activeGiftBanner == null) {
      _showNextGiftBanner(event);
    } else {
      _giftDisplayQueue.add(event);
      notifyListeners();
    }
  }

  void _showNextGiftBanner(GiftEvent event) {
    _activeGiftBanner = event;
    _giftBannerDismissTimer?.cancel();
    notifyListeners();
    _giftBannerDismissTimer = Timer(const Duration(seconds: 4), () {
      if (_giftDisplayQueue.isNotEmpty) {
        final nextEvent = _giftDisplayQueue.removeAt(0);
        _showNextGiftBanner(nextEvent);
      } else {
        _activeGiftBanner = null;
        notifyListeners();
      }
    });
  }

  Future<bool> signIn(String email, String password) async {
    try {
      _authErrorMessage = null;
      notifyListeners();
      await _authService.signInWithEmailAndPassword(email: email, password: password);
      return true;
    } catch (e) {
      _authErrorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> signUp(
    String email,
    String password,
    String displayName, {
    int? age,
    String? countryCode,
    int seatCount = 10,
    String? thumbnailUrl,
  }) async {
    try {
      _authErrorMessage = null;
      notifyListeners();
      await _authService.registerWithEmailAndPassword(
        email: email,
        password: password,
        displayName: displayName,
        age: age,
        countryCode: countryCode,
      );
      return true;
    } catch (e) {
      _authErrorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<bool> completeIncompleteProfile({
    required String displayName,
    required int age,
    String? countryCode,
  }) async {
    try {
      _authErrorMessage = null;
      notifyListeners();
      final created = await _authService.completeMissingRegistrationProfile(
        displayName: displayName,
        age: age,
        countryCode: countryCode,
      );
      _currentUser = created;
      _needsProfileCompletion = false;
      _incompleteProfileSuggestedName = null;
      _localCacheService.cacheUserProfile(created);
      notifyListeners();
      return true;
    } catch (e) {
      _authErrorMessage = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<void> signOut() async {
    try {
      leaveRoom();
      await _authService.signOut();
    } catch (e) {
      debugPrint('Error signing out: $e');
    }
  }

  void clearAuthError() {
    _authErrorMessage = null;
    notifyListeners();
  }

  void _startRoomAutoReRankTimer() {
    _roomAutoRefreshTimer?.cancel();
    // Auto re-evaluate active rooms every 3.5 minutes (210s) based on gifting activity
    _roomAutoRefreshTimer = Timer.periodic(const Duration(seconds: 210), (timer) {
      if (_rooms.isNotEmpty) {
        sortRoomsByGifting();
      }
    });
  }

  void sortRoomsByGifting() {
    _rooms.sort((a, b) {
      int cmp;
      switch (_roomRankingMetric) {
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
    notifyListeners();
  }

  void _initDefaultBanners() {
    _banners = [
      EventBannerModel(
        id: 'banner_1',
        title: 'GLOBAL AUDIO LOUNGE 🎙️',
        subtitle: '15-Seat Crystal Audio Stages & Live Voice Communities',
        imageUrl: 'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=800',
        badgeTag: 'FEATURED',
      ),
      EventBannerModel(
        id: 'banner_2',
        title: 'ROYAL VIP PRIVILEGES 👑',
        subtitle: 'Exclusive Crowns, Custom Avatar Frames & Entrance Vehicles',
        imageUrl: 'https://images.unsplash.com/photo-1579783902614-a3fb3927b675?w=800',
        badgeTag: 'VIP LOUNGE',
      ),
    ];
  }

  void _syncAudioPermissionsFromRoom() {
    final room = _activeRoom;
    if (room == null) return;
    final uid = _currentUser.id;
    final seatIdx = room.seats.indexWhere((s) => s.occupant?.id == uid);
    final int? effectiveSeat = seatIdx != -1 ? seatIdx : null;
    final bool seatMuted = effectiveSeat != null ? room.seats[effectiveSeat].isMuted : true;
    final String role = room.roleForUser(uid, isSeated: effectiveSeat != null);
    final bool isPrivileged = role == 'host' || role == 'co_host';
    final bool canPublish =
        effectiveSeat != null && !seatMuted && (!room.isMicMutedAll || isPrivileged);

    if (_audioConnectionManager.snapshot.seatIndex != effectiveSeat) {
      unawaited(
        _audioConnectionManager.updateSeat(
          effectiveSeat,
          isMuted: !canPublish || _isMicMuted,
        ),
      );
      if (effectiveSeat == null) {
        unawaited(_webRtcAudioEngine.stopStageAudio());
      }
    }
    unawaited(
      _voiceService.syncPermissionState(
        canPublish: canPublish,
        role: role,
        seatIndex: effectiveSeat,
      ),
    );
  }

  // --- Voice Room Navigation & Control ---
  void enterRoom(RoomModel room) {
    if (_currentUser.isCurrentlyBanned) {
      unawaited(_handleForcedBanSignOut(
        uid: _currentUser.id,
        reason: _currentUser.banReason,
        duration: _currentUser.banDuration,
        expiresAt: _currentUser.banExpiresAt,
      ));
      return;
    }

    _roomExitNotice = null;
    _roomMembers = [];
    _seatRequests = [];
    _roomEvents = [];
    _activeRoom = room;
    unawaited(_roomMusicService.attachRoom(room.id));
    _isStageMinimized = false;
    _chatMessages = [
      ChatMessage(
        id: 'msg_sys_0',
        senderName: 'VOX SYSTEM',
        text: 'Welcome to ${room.title}! Keep audio stream friendly.',
        isSystem: true,
      ),
      ChatMessage(
        id: 'msg_sys_1',
        senderName: 'VIP Notice',
        text: '👑 ${_currentUser.name} entered on ${_equippedOutfits['vehicle'] ?? 'Cyber Sports Car'}!',
        isSystem: true,
      ),
    ];
    notifyListeners();

    if (_firebaseUser != null && VoxAppConfig.isRoomApiConfigured) {
      _authService.validateRoomJoinWithServer(room.id).catchError((Object err) async {
        if (err is RoomBackendException) {
          if (err.isAuthDenied) {
            await _handleForcedBanSignOut(
              uid: _firebaseUser?.uid ?? _currentUser.id,
              customMessage: err.userFriendlyMessage,
            );
          } else if (err.isAccessDenied ||
              err.isRoomTerminated ||
              err.isQuotaExceeded) {
            _roomExitNotice = err.userFriendlyMessage;
            leaveRoom();
          }
          return <String, dynamic>{};
        }
        final rawMsg = err.toString().replaceAll('Exception: ', '');
        final lower = rawMsg.toLowerCase();
        if (lower.contains('account') &&
                (lower.contains('banned') ||
                    lower.contains('suspended') ||
                    lower.contains('disabled')) ||
            lower.contains('session expired') ||
            lower.contains('not authenticated') ||
            lower.contains('permission-denied')) {
          await _handleForcedBanSignOut(
            uid: _firebaseUser?.uid ?? _currentUser.id,
            customMessage: rawMsg,
          );
        } else {
          _roomExitNotice = rawMsg;
          leaveRoom();
        }
        return <String, dynamic>{};
      });
    }

    _voiceService.setSessionCallbacks(
      onReconnectSync: _syncAudioPermissionsFromRoom,
      onMembershipRevoked: (reason) {
        _roomExitNotice = reason;
        leaveRoom();
      },
    );
    _audioConnectionManager.onReconnectSync = _syncAudioPermissionsFromRoom;

    // 1. Live stream of room document
    _activeRoomSubscription?.cancel();
    _activeRoomSubscription = _roomService.streamRoom(room.id).listen((updatedRoom) {
      if (updatedRoom == null ||
          updatedRoom.status == 'closed' ||
          updatedRoom.lifecycleState == 'closed' ||
          updatedRoom.lifecycleState == 'closing') {
        _roomExitNotice = 'This live room has ended.';
        leaveRoom();
        return;
      }
      final currentSeats = _activeRoom?.seats;
      _activeRoom = updatedRoom.copyWith(
        seats: (currentSeats != null && currentSeats.isNotEmpty)
            ? currentSeats
            : updatedRoom.seats,
      );
      _syncAudioPermissionsFromRoom();
      notifyListeners();
    }, onError: (err) {
      debugPrint('Error streaming active room: $err');
    });

    // 2. Live stream of the saved room seat capacity
    _activeSeatsSubscription?.cancel();
    _activeSeatsSubscription = _roomService.streamRoomSeats(room.id, seatCount: room.seatCount).listen((seatsList) {
      if (_activeRoom != null) {
        _activeRoom = _activeRoom!.copyWith(seats: seatsList);
        _syncAudioPermissionsFromRoom();
        notifyListeners();
      }
    }, onError: (err) {
      debugPrint('Error streaming room seats: $err');
    });

    // 2b. Live stream of room members, seat requests, and ordered room events
    _roomMembersSubscription?.cancel();
    _roomMembersSubscription = _roomService.streamRoomMembers(room.id).listen((members) {
      _roomMembers = members;
      final selfKicked = members.any(
        (m) => m.uid == _currentUser.id && m.status == 'kicked',
      );
      if (selfKicked) {
        _roomExitNotice = 'You were removed from the room.';
        leaveRoom();
        return;
      }
      notifyListeners();
    });

    _seatRequestsSubscription?.cancel();
    _seatRequestsSubscription = _roomService.streamSeatRequests(room.id).listen((requests) {
      _seatRequests = requests;
      notifyListeners();
    });

    _roomEventsSubscription?.cancel();
    _roomEventsSubscription = _roomService.streamRoomEvents(room.id).listen((events) {
      _roomEvents = events;
      notifyListeners();
    });

    // 3. Connect to Voice Channel + Bind Resilient AudioConnectionManager
    _voiceService.joinVoiceChannel(
      roomId: room.id,
      userId: _currentUser.id,
      startMuted: _isMicMuted,
    );
    _audioConnectionManager.bindSession(
      roomId: room.id,
      userId: _currentUser.id,
      startMuted: _isMicMuted,
    );
    _voiceSpeakersSubscription?.cancel();
    _voiceSpeakersSubscription = _voiceService.speakersStream.listen((states) {
      _voiceStates = states;
      notifyListeners();
    });

    // 4. Live Chat Stream
    _chatSubscription?.cancel();
    _chatSubscription = _chatService.streamRoomMessages(room.id).listen((liveMsgs) {
      _chatMessages = liveMsgs;
      notifyListeners();
    });

    // 5. Live Room Gift Events Stream
    _giftEventSubscription?.cancel();
    _giftEventSubscription =
        _giftService.streamActiveRoomGift(room.id, catalog: _giftCatalog).listen((event) {
      if (event != null) {
        _enqueueGiftBanner(event);
      }
    });
  }

  /// Leaves the current room without archiving/closing it.
  /// When the owner leaves, hand host authority to an active member where possible.
  Future<void> leaveRoomAsHost() async {
    final room = _activeRoom;
    if (room == null) return;

    if (room.hostId == _currentUser.id) {
      final eligibleSuccessors = _roomMembers.where((member) =>
        member.status == 'active' &&
        member.uid != _currentUser.id &&
        member.role != 'host'
      ).toList();
      final successor = eligibleSuccessors.isNotEmpty
          ? eligibleSuccessors.first
          : null;

      if (successor != null) {
        try {
          await transferRoomHost(
            newHostUid: successor.uid,
            reason: 'Current host left the room; host role handed over automatically.',
          );
        } catch (error) {
          // The room is still left through the normal membership endpoint.
          // The server must keep the room live even if no successor is available.
          debugPrint('[AppState] Automatic host handover failed: $error');
        }
      }
    }

    // Do not call closeRoom(): the persistent room and remaining members stay live.
    leaveRoom();
  }

  void leaveRoom() {
    final closingRoomId = _activeRoom?.id;
    unawaited(_roomMusicService.detachRoom());
    _activeRoomSubscription?.cancel();
    _activeRoomSubscription = null;
    _activeSeatsSubscription?.cancel();
    _activeSeatsSubscription = null;
    _roomMembersSubscription?.cancel();
    _roomMembersSubscription = null;
    _seatRequestsSubscription?.cancel();
    _seatRequestsSubscription = null;
    _roomEventsSubscription?.cancel();
    _roomEventsSubscription = null;
    _voiceSpeakersSubscription?.cancel();
    _voiceSpeakersSubscription = null;
    _audioConnectionManager.onReconnectSync = null;
    _audioConnectionManager.endSession();
    _webRtcAudioEngine.stopStageAudio();
    _voiceService.setSessionCallbacks();
    _voiceService.leaveVoiceChannel();
    if (closingRoomId != null && closingRoomId.isNotEmpty) {
      unawaited(_roomService.leaveRoomSession(closingRoomId));
    }
    _chatSubscription?.cancel();
    _chatSubscription = null;
    _giftEventSubscription?.cancel();
    _giftEventSubscription = null;
    _giftBannerDismissTimer?.cancel();
    _giftDisplayQueue.clear();
    _roomMembers = [];
    _seatRequests = [];
    _roomEvents = [];
    _activeRoom = null;
    _isStageMinimized = false;
    _chatMessages.clear();
    _activeGiftBanner = null;
    notifyListeners();
  }

  Future<void> leaveRoomAndVacateSeat() async {
    if (_activeRoom != null) {
      final roomId = _activeRoom!.id;
      final mySeatIndex = _activeRoom!.seats.indexWhere((s) => s.occupant?.id == _currentUser.id);
      if (mySeatIndex != -1) {
        try {
          await _roomService.releaseSeat(
            roomId: roomId,
            seatIndex: mySeatIndex,
            userId: _currentUser.id,
          );
        } catch (e) {
          debugPrint('Error releasing seat on leave: $e');
        }
      }
    }
    leaveRoom();
  }

  Future<void> claimSeat(int seatIndex) async {
    if (_activeRoom == null) return;
    if (_currentUser.isCurrentlyBanned) {
      await _handleForcedBanSignOut(
        uid: _currentUser.id,
        reason: _currentUser.banReason,
        duration: _currentUser.banDuration,
        expiresAt: _currentUser.banExpiresAt,
      );
      throw Exception('Account is banned or suspended.');
    }
    try {
      await _roomService.claimSeat(
        roomId: _activeRoom!.id,
        targetSeatIndex: seatIndex,
        user: _currentUser,
      );
      await _audioConnectionManager.updateSeat(seatIndex, isMuted: _isMicMuted);
      await _voiceService.syncPermissionState(
        canPublish: !_activeRoom!.isMicMutedAll ||
            _activeRoom!.roleForUser(_currentUser.id, isSeated: true) == 'host' ||
            _activeRoom!.roleForUser(_currentUser.id, isSeated: true) == 'co_host',
        role: _activeRoom!.roleForUser(_currentUser.id, isSeated: true),
        seatIndex: seatIndex,
      );
      // Start real WebRTC audio capture & signaling for this armchair
      await _webRtcAudioEngine.startStageAudio(
        roomId: _activeRoom!.id,
        userId: _currentUser.id,
        seatIndex: seatIndex,
        startMuted: _isMicMuted,
      );
    } catch (e) {
      debugPrint('Error claiming armchair #$seatIndex: $e');
      rethrow;
    }
  }

  Future<void> releaseSeat(int seatIndex) async {
    if (_activeRoom == null) return;
    try {
      await _roomService.releaseSeat(
        roomId: _activeRoom!.id,
        seatIndex: seatIndex,
        userId: _currentUser.id,
      );
      await _audioConnectionManager.updateSeat(null);
      await _voiceService.syncPermissionState(
        canPublish: false,
        role: _activeRoom!.roleForUser(_currentUser.id, isSeated: false),
        seatIndex: null,
      );
      // Stop real WebRTC audio capture & release armchair peer session
      await _webRtcAudioEngine.stopStageAudio();
    } catch (e) {
      debugPrint('Error releasing armchair #$seatIndex: $e');
      rethrow;
    }
  }

  Future<void> requestStageSeat({int? preferredSeatIndex}) async {
    if (_activeRoom == null) return;
    await _roomService.requestRoomSeat(
      roomId: _activeRoom!.id,
      preferredSeatIndex: preferredSeatIndex,
    );
  }

  Future<void> requestMic() async {
    final room = _activeRoom;
    if (room == null) return;
    final alreadySeated = room.seats.any((s) => s.occupant?.id == _currentUser.id);
    if (alreadySeated) return;

    if (!room.isRoomLocked) {
      for (final seat in room.seats) {
        if (seat.seatIndex >= 1 && !seat.isLocked && seat.occupant == null) {
          await claimSeat(seat.seatIndex);
          return;
        }
      }
    }
    await requestStageSeat();
  }

  Future<void> reviewSeatRequest({
    required String requesterUid,
    required String decision,
    int? seatIndex,
  }) async {
    if (_activeRoom == null) return;
    await _roomService.reviewSeatRequest(
      roomId: _activeRoom!.id,
      requesterUid: requesterUid,
      decision: decision,
      seatIndex: seatIndex,
    );
  }

  Future<void> toggleSeatLock(int seatIndex) async {
    if (_activeRoom == null) return;
    try {
      final currentLock = (seatIndex >= 0 && seatIndex < _activeRoom!.seats.length)
          ? _activeRoom!.seats[seatIndex].isLocked
          : false;
      await _roomService.toggleSeatLock(
        roomId: _activeRoom!.id,
        seatIndex: seatIndex,
        currentLockState: currentLock,
        callerHostId: _currentUser.id,
      );
    } catch (e) {
      debugPrint('Error toggling seat lock for armchair #$seatIndex: $e');
      rethrow;
    }
  }

  Future<void> muteSeat(int seatIndex, bool mute) async {
    if (_activeRoom == null) return;
    try {
      await _roomService.muteSeat(
        roomId: _activeRoom!.id,
        seatIndex: seatIndex,
        mute: mute,
        callerHostId: _currentUser.id,
      );
    } catch (e) {
      debugPrint('Error muting armchair #$seatIndex: $e');
      rethrow;
    }
  }

  Future<void> kickOccupant(int seatIndex, String targetOccupantId) async {
    if (_activeRoom == null) return;
    final protectedSeat = _activeRoom!.seats.firstWhere(
      (seat) => seat.seatIndex == seatIndex,
      orElse: () => VoiceSeat(seatIndex: seatIndex),
    );
    final targetUser = protectedSeat.occupant;
    if (targetUser != null && (targetUser.hasUniversalAntiKickProtection ||
        (_activeRoom!.roomMode == 'Public' && targetUser.hasPublicRoomAntiKickProtection))) {
      throw Exception('This member is protected by Anti-Kick.');
    }
    try {
      await _roomService.kickOccupant(
        roomId: _activeRoom!.id,
        seatIndex: seatIndex,
        occupantId: targetOccupantId,
        callerHostId: _currentUser.id,
      );
      if (targetOccupantId == _currentUser.id) {
        await _audioConnectionManager.updateSeat(null);
        await _voiceService.revokePublishGrantImmediately(keepConnection: true);
        await _webRtcAudioEngine.stopStageAudio();
      }
    } catch (e) {
      debugPrint('Error kicking occupant from armchair #$seatIndex: $e');
      rethrow;
    }
  }

  Future<void> kickParticipantFromRoom(String targetUid) async {
    if (_activeRoom == null) return;
    final protectedMembers = _roomMembers.where((member) => member.uid == targetUid).toList();
    if (protectedMembers.isNotEmpty && protectedMembers.first.antiKickProtected) {
      throw Exception('This member is protected by Anti-Kick.');
    }
    await _roomService.moderateRoom(
      roomId: _activeRoom!.id,
      action: 'kick_room',
      targetUserId: targetUid,
    );
  }

  Future<Map<String, dynamic>> transferRoomHost({
    required String newHostUid,
    String? reason,
  }) async {
    if (_activeRoom == null) {
      throw Exception('No active room.');
    }
    final opId =
        'xfer_${_activeRoom!.id}_${_currentUser.id}_${DateTime.now().millisecondsSinceEpoch}';
    return _roomService.transferRoomHost(
      roomId: _activeRoom!.id,
      newHostUid: newHostUid,
      operationId: opId,
      reason: reason,
    );
  }

  Future<Map<String, dynamic>> manageRoomRole({
    required String targetUserId,
    required String role,
  }) async {
    if (_activeRoom == null) {
      throw Exception('No active room.');
    }
    return _roomService.manageRoomRole(
      roomId: _activeRoom!.id,
      targetUserId: targetUserId,
      role: role,
    );
  }

  Future<void> toggleRoomLock({String? pin}) async {
    if (_activeRoom == null) return;
    final room = _activeRoom!;
    if (room.isRoomLocked) {
      await _roomService.moderateRoom(
        roomId: room.id,
        action: 'unlock_room',
      );
      return;
    }

    final cleanPin = pin?.trim() ?? '';
    if (!RegExp(r'^[0-9]{4}$').hasMatch(cleanPin)) {
      throw ArgumentError('Enter a four-digit PIN before locking the room.');
    }
    await _roomService.lockRoomWithPin(
      roomId: room.id,
      pin: cleanPin,
    );
  }

  Future<bool> verifyRoomPin({
    required String roomId,
    required String pin,
  }) {
    return _roomService.verifyRoomPin(
      roomId: roomId,
      pin: pin,
    );
  }

  Future<void> closeRoom() async {
    if (_activeRoom == null) return;
    try {
      final roomId = _activeRoom!.id;
      await _roomService.closeRoom(
        roomId: roomId,
        callerHostId: _currentUser.id,
      );
      leaveRoom();
    } catch (e) {
      debugPrint('Error closing room: $e');
      rethrow;
    }
  }

  // Backward-compatible wrappers
  void takeSeat(int seatIndex) {
    claimSeat(seatIndex).catchError((err) {
      debugPrint('takeSeat fallback error: $err');
    });
  }

  void leaveSeat(int seatIndex) {
    releaseSeat(seatIndex).catchError((err) {
      debugPrint('leaveSeat fallback error: $err');
    });
  }

  void changeRoomTheme(String themeKey) {
    if (_activeRoom == null) return;
    final roomId = _activeRoom!.id;
    _activeRoom = _activeRoom!.copyWith(activeTheme: themeKey);
    final rIndex = _rooms.indexWhere((r) => r.id == roomId);
    if (rIndex != -1) {
      _rooms[rIndex] = _activeRoom!;
    }
    notifyListeners();
    unawaited(
      _roomService.moderateRoom(
        roomId: roomId,
        action: 'update_settings',
        settings: {'activeTheme': themeKey},
      ).catchError((err) {
        debugPrint('[AppState] Theme persist error: $err');
      }),
    );
  }

  // --- Room Tools & Settings Handlers ---
  void setRoomMode(String mode) {
    if (_activeRoom == null) return;
    final roomId = _activeRoom!.id;
    _activeRoom = _activeRoom!.copyWith(
      roomMode: mode,
      lifecycleState: mode == 'Locked' ? 'locked' : 'active',
    );
    _chatMessages.add(
      ChatMessage(
        id: 'msg_mode_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'ROOM SYSTEM',
        text: '🛡️ Room Access Mode set to "$mode".',
        isSystem: true,
      ),
    );
    notifyListeners();
    unawaited(
      _roomService.moderateRoom(
        roomId: roomId,
        action: mode == 'Locked' ? 'lock_room' : 'update_settings',
        settings: mode == 'Locked' ? null : {'roomMode': mode},
      ).catchError((err) {
        debugPrint('[AppState] Room mode persist error: $err');
      }),
    );
  }

  void toggleMuteAllGuests() {
    if (_activeRoom == null) return;
    final roomId = _activeRoom!.id;
    final newMute = !_activeRoom!.isMicMutedAll;
    final updatedSeats = _activeRoom!.seats.map((seat) {
      if (seat.seatIndex == 0) return seat; // Keep host seat unmuted
      return seat.copyWith(isMuted: newMute, isSpeaking: false);
    }).toList();

    _activeRoom = _activeRoom!.copyWith(isMicMutedAll: newMute, seats: updatedSeats);
    _chatMessages.add(
      ChatMessage(
        id: 'msg_muteall_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'ROOM HOST',
        text: newMute ? '🔇 Host muted all guest microphones on stage.' : '🎤 Host unmuted guest microphones.',
        isSystem: true,
      ),
    );
    _syncAudioPermissionsFromRoom();
    notifyListeners();
    unawaited(
      _roomService.moderateRoom(
        roomId: roomId,
        action: 'mute_all',
        muted: newMute,
      ).catchError((err) {
        debugPrint('[AppState] Mute all persist error: $err');
      }),
    );
  }

  void toggleFastMode() {
    if (_activeRoom == null) return;
    final roomId = _activeRoom!.id;
    final fast = !_activeRoom!.isFastMode;
    _activeRoom = _activeRoom!.copyWith(isFastMode: fast);
    _chatMessages.add(
      ChatMessage(
        id: 'msg_fast_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'AUDIO ENGINE',
        text: fast ? '⚡ Fast Ultra-Low Latency Mode (80ms) Activated.' : '🎵 High Fidelity Studio Quality (48kHz) Activated.',
        isSystem: true,
      ),
    );
    notifyListeners();
    unawaited(
      _roomService.moderateRoom(
        roomId: roomId,
        action: 'update_settings',
        settings: {'isFastMode': fast},
      ).catchError((err) {
        debugPrint('[AppState] Fast mode persist error: $err');
      }),
    );
  }

  void toggleEffects() {
    if (_activeRoom == null) return;
    final roomId = _activeRoom!.id;
    final eff = !_activeRoom!.effectsEnabled;
    _activeRoom = _activeRoom!.copyWith(effectsEnabled: eff);
    _chatMessages.add(
      ChatMessage(
        id: 'msg_eff_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'EFFECTS',
        text: eff ? '✨ Entrance vehicles & animated 3D effects enabled.' : '🚫 Entrance vehicle animations disabled for performance.',
        isSystem: true,
      ),
    );
    notifyListeners();
    unawaited(
      _roomService.moderateRoom(
        roomId: roomId,
        action: 'update_settings',
        settings: {'effectsEnabled': eff},
      ).catchError((err) {
        debugPrint('[AppState] Effects persist error: $err');
      }),
    );
  }

  void clearChat() {
    _chatMessages = [
      ChatMessage(
        id: 'msg_clr_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'VOX SYSTEM',
        text: '🧹 Active room chat stream was cleared by host.',
        isSystem: true,
      ),
    ];
    notifyListeners();
  }

  void triggerSoundEffect(String sfxName, String emoji) {
    _chatMessages.add(
      ChatMessage(
        id: 'msg_sfx_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'LIVE STAGE SFX',
        text: '$emoji Sound Effect: "$sfxName" played in audio room!',
        isSystem: true,
      ),
    );
    notifyListeners();
  }

  bool claimRoomReward() {
    if (_activeRoom == null) return false;
    addDiamonds(2500);
    _chatMessages.add(
      ChatMessage(
        id: 'msg_rew_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'REWARD CHEST',
        text: '🎁 Host ${_currentUser.name} claimed 2,500 bonus beans for Level ${_activeRoom!.roomBadge} room activity!',
        isSystem: true,
      ),
    );
    notifyListeners();
    return true;
  }

  void updateRoomSettings({required String title, required String mode, required String theme, int? seatCount, String? thumbnailUrl}) {
    if (_activeRoom == null) return;
    if (seatCount != null && !const [10, 15, 20].contains(seatCount)) {
      throw ArgumentError.value(seatCount, 'seatCount', 'Choose 10, 15, or 20 seats.');
    }
    if (seatCount != null && seatCount < _activeRoom!.seatCount) {
      final occupiedBeyondNewLimit = _activeRoom!.seats
          .skip(seatCount)
          .any((seat) => seat.occupant != null);
      if (occupiedBeyondNewLimit) {
        throw Exception('Move members from seats above $seatCount before reducing room capacity.');
      }
    }
    final roomId = _activeRoom!.id;
    final nextTitle = title.trim().isEmpty ? _activeRoom!.title : title.trim();
    _activeRoom = _activeRoom!.copyWith(
      title: nextTitle,
      roomMode: mode,
      activeTheme: theme,
      thumbnail: thumbnailUrl ?? _activeRoom!.thumbnail,
      seatCount: seatCount ?? _activeRoom!.seatCount,
      seats: seatCount != null
          ? List.generate(seatCount, (i) => i < _activeRoom!.seats.length ? _activeRoom!.seats[i] : VoiceSeat(seatIndex: i))
          : _activeRoom!.seats,
      lifecycleState: mode == 'Locked' ? 'locked' : 'active',
    );
    _chatMessages.add(
      ChatMessage(
        id: 'msg_set_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'ROOM CONFIG',
        text: '⚙️ Settings updated: "$nextTitle" · Mode: $mode.',
        isSystem: true,
      ),
    );
    final rIndex = _rooms.indexWhere((r) => r.id == roomId);
    if (rIndex != -1) {
      _rooms[rIndex] = _activeRoom!;
    }
    notifyListeners();
    if (seatCount != null) {
      _activeSeatsSubscription?.cancel();
      _activeSeatsSubscription = _roomService
          .streamRoomSeats(roomId, seatCount: seatCount)
          .listen((seatsList) {
        if (_activeRoom != null && _activeRoom!.id == roomId) {
          _activeRoom = _activeRoom!.copyWith(seats: seatsList);
          notifyListeners();
        }
      }, onError: (err) {
        debugPrint('[AppState] Updated seat stream error: $err');
      });
    }
    unawaited(
      _roomService.moderateRoom(
        roomId: roomId,
        action: 'update_settings',
        settings: {
          'title': nextTitle,
          'roomMode': mode,
          'activeTheme': theme,
          if (seatCount != null) 'seatCount': seatCount,
          if (thumbnailUrl != null && thumbnailUrl.trim().isNotEmpty) 'thumbnail': thumbnailUrl.trim(),
        },
      ).catchError((err) {
        debugPrint('[AppState] Update room settings persist error: $err');
      }),
    );
  }

  Future<RoomModel> createRoom({
    required String title,
    required String category,
    required String theme,
    String roomMode = 'Public',
    String? countryCode,
    int seatCount = 10,
    String? thumbnailUrl,
  }) async {
    if (_currentUser.isCurrentlyBanned) {
      await _handleForcedBanSignOut(
        uid: _currentUser.id,
        reason: _currentUser.banReason,
        duration: _currentUser.banDuration,
        expiresAt: _currentUser.banExpiresAt,
      );
      throw Exception('Banned or suspended accounts cannot host rooms.');
    }
    final newRoom = await _roomService.createRoomWith15SeatsBatch(
      title: title,
      category: category,
      theme: theme,
      host: _currentUser,
      roomMode: roomMode,
      countryCode: countryCode ?? _currentUser.countryCode,
      seatCount: seatCount,
      thumbnailUrl: thumbnailUrl,
    );
    final existingIndex = _rooms.indexWhere((room) => room.id == newRoom.id);
    if (existingIndex >= 0) {
      _rooms[existingIndex] = newRoom;
    } else {
      _rooms.insert(0, newRoom);
    }
    enterRoom(newRoom);
    notifyListeners();
    return newRoom;
  }

  void toggleMic() {
    _isMicMuted = !_isMicMuted;
    _voiceService.setMicrophoneMute(_isMicMuted);
    notifyListeners();
  }

  void toggleSfx() {
    _isSfxMuted = !_isSfxMuted;
    notifyListeners();
  }

  void sendChatMessage(String text) {
    if (text.trim().isEmpty) return;
    final clean = text.trim();
    _chatMessages.add(
      ChatMessage(
        id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
        senderId: _currentUser.id,
        senderName: _currentUser.name,
        text: clean,
        userLevel: _currentUser.level,
      ),
    );
    notifyListeners();

    if (_activeRoom != null) {
      _chatService.sendMessage(
        roomId: _activeRoom!.id,
        sender: _currentUser,
        text: clean,
      ).catchError((err) {
        debugPrint('[AppState] Error sending Firestore chat message: $err');
      });
    }
  }

  // --- Social & Follow Operations ---
  Future<void> toggleFollowUser(String targetUserId, String targetUserName) async {
    try {
      if (isFollowing(targetUserId)) {
        await _socialService.unfollowUser(
          currentUserId: _currentUser.id,
          targetUserId: targetUserId,
        );
      } else {
        await _socialService.followUser(
          currentUserId: _currentUser.id,
          targetUserId: targetUserId,
        );
        await _notificationService.sendNotification(
          recipientUserId: targetUserId,
          title: 'New Follower! 👤',
          body: '${_currentUser.name} started following you.',
          type: 'follow',
          senderId: _currentUser.id,
          senderName: _currentUser.name,
          senderAvatar: _currentUser.avatar,
        );
      }
    } catch (e) {
      debugPrint('[AppState] Error toggling follow: $e');
      rethrow;
    }
  }

  // --- Moderation & Reporting Operations ---
  Future<void> submitReport({
    required String targetType,
    required String targetId,
    required String targetName,
    required String reason,
    String details = '',
  }) async {
    await _moderationService.submitReport(
      reporterId: _currentUser.id,
      targetType: targetType,
      targetId: targetId,
      targetName: targetName,
      reason: reason,
      details: details,
    );
  }

  Future<void> blockUser(String targetUserId, String targetUserName) async {
    await _moderationService.blockUser(
      currentUserId: _currentUser.id,
      targetUserId: targetUserId,
      targetUserName: targetUserName,
    );
  }

  Future<void> unblockUser(String targetUserId) async {
    await _moderationService.unblockUser(
      currentUserId: _currentUser.id,
      targetUserId: targetUserId,
    );
  }

  // --- Notifications Operations ---
  Future<void> markNotificationAsRead(String notificationId) async {
    await _notificationService.markAsRead(_currentUser.id, notificationId);
  }

  Future<void> markAllNotificationsAsRead() async {
    await _notificationService.markAllAsRead(_currentUser.id);
  }

  // --- Coin Recharge ---
  Future<void> rechargeCoinsAsync(int coinsAmount, double usdCost) async {
    final res = await _giftService.rechargeCoins(
      userId: _currentUser.id,
      coinsAmount: coinsAmount,
      usdCost: usdCost,
    );
    if (res['success'] == true && res['blocked'] != true) {
      final credited = (res['coinsCredited'] as num?)?.toInt() ?? coinsAmount;
      addCoins(credited);
      unawaited(loadVipStatus());
    } else {
      debugPrint('[AppState] Recharge verification rejected or unverified. Local wallet preserved.');
    }
  }

  // --- Balances ---
  void addCoins(int amount) {
    _currentUser = _currentUser.copyWith(coins: _currentUser.coins + amount);
    notifyListeners();
  }

  bool deductCoins(int amount) {
    if (_currentUser.coins < amount) return false;
    _currentUser = _currentUser.copyWith(
      coins: _currentUser.coins - amount,
      diamonds: _currentUser.diamonds + (amount * 0.7).toInt(),
    );
    notifyListeners();
    return true;
  }

  void addDiamonds(int amount) {
    _currentUser = _currentUser.copyWith(diamonds: _currentUser.diamonds + amount);
    notifyListeners();
  }

  bool deductDiamonds(int amount) {
    if (_currentUser.diamonds < amount) return false;
    _currentUser = _currentUser.copyWith(diamonds: _currentUser.diamonds - amount);
    notifyListeners();
    return true;
  }

  // --- Gifting & Level Progression (Optimistic UI + Durable Outbox + Atomic Rollback) ---
  Future<bool> retryRecoverableGiftAction(PersistedGiftAction action) async {
    GiftModel? targetGift;
    for (final g in _giftCatalog) {
      if (g.id == action.giftId) {
        targetGift = g;
        break;
      }
    }
    targetGift ??= defaultGifts.cast<GiftModel?>().firstWhere(
          (g) => g!.id == action.giftId,
          orElse: () => null,
        );
    if (targetGift == null) {
      await _actionPersistence.markFailed(
        action.actionId,
        reason: 'Gift ${action.giftId} is no longer available.',
      );
      notifyListeners();
      return false;
    }

    String recipientName = _activeRoom?.host.name ?? 'Host';
    if (_activeRoom != null) {
      for (final seat in _activeRoom!.seats) {
        if (seat.occupant?.id == action.recipientId) {
          recipientName = seat.occupant!.name;
          break;
        }
      }
    }

    return sendGift(
      targetGift,
      recipientName,
      targetRecipientId: action.recipientId,
      quantity: action.quantity,
      customActionId: action.actionId,
      comboRequested: action.comboRequested && targetGift.premiumComboEffect,
      comboCount: action.comboCount,
    );
  }

  Future<bool> sendGift(
    GiftModel gift,
    String receiverName, {
    String? targetRecipientId,
    int quantity = 1,
    String? customActionId,
    bool comboRequested = false,
    int comboCount = 1,
  }) async {
    if (_isSendingGift) return false;
    final int safeQuantity = quantity < 1 ? 1 : quantity;
    final int safeComboCount = comboCount < 1 ? safeQuantity : comboCount;
    final bool validatedComboRequested = comboRequested && gift.premiumComboEffect;
    final int totalCoinsPrice = gift.coinsPrice * safeQuantity;

    _lastGiftError = null;
    if (gift.isArchived || !gift.isActive) {
      _lastGiftError = '${gift.name} is currently unavailable.';
      notifyListeners();
      return false;
    }
    if (effectiveCoins < totalCoinsPrice) {
      _lastGiftError = 'Insufficient Coins! Top up via Wallet.';
      notifyListeners();
      return false;
    }

    final targetId = targetRecipientId ?? (_activeRoom != null ? _activeRoom!.host.id : '');
    final roomId = _activeRoom?.id ?? '';

    // Durable Client Action Persistence (disk-backed outbox via SharedPreferences):
    // Persist unique action ID before network transmission and reuse verbatim on retries.
    final actionPersistence = ActionPersistenceService();
    await actionPersistence.ensureInitialized();
    final actionKey = '${_currentUser.id}_${roomId}_${targetId}_${gift.id}_$safeQuantity';

    final existingAction = actionPersistence.findPendingAction(
      senderId: _currentUser.id,
      roomId: roomId,
      recipientId: targetId,
      giftId: gift.id,
      quantity: safeQuantity,
    );

    final stableKey = (customActionId != null && customActionId.trim().isNotEmpty)
        ? customActionId.trim()
        : (existingAction?.actionId ??
            _pendingGiftActions[actionKey] ??
            GiftService.generateClientUuid());

    if (!actionPersistence.tryAcquireDispatchLock(stableKey)) {
      return false;
    }

    _isSendingGift = true;
    _pendingGiftActions[actionKey] = stableKey;
    // Apply instant optimistic balance deduction prior to server/Firestore confirmation
    final optimisticOpId = beginOptimisticWalletOp(coinDelta: -totalCoinsPrice);

    await actionPersistence.saveAction(PersistedGiftAction(
      actionId: stableKey,
      senderId: _currentUser.id,
      roomId: roomId,
      recipientId: targetId,
      giftId: gift.id,
      quantity: safeQuantity,
      comboRequested: validatedComboRequested,
      comboCount: safeComboCount,
      status: GiftActionStatus.pending,
      retryCount: existingAction?.retryCount ?? 0,
    ));

    try {
      await actionPersistence.updateStatus(stableKey, GiftActionStatus.submitted);

      final receipt = await _giftService.sendGiftTransaction(
        roomId: roomId,
        sender: _currentUser,
        recipientId: targetId,
        recipientName: receiverName,
        gift: gift,
        quantity: safeQuantity,
        idempotencyKey: stableKey,
        comboRequested: validatedComboRequested,
        comboCount: safeComboCount,
      );

      // Successfully processed: mark confirmed, commit optimistic delta, and clear pending key
      await actionPersistence.markConfirmed(
        stableKey,
        transactionId: receipt.transactionId,
      );
      _pendingGiftActions.remove(actionKey);
      commitOptimisticWalletOp(optimisticOpId, syncCurrentUserBalances: false);

      final luckyResult = receipt.luckyResult;
      final confirmedCoins = receipt.newCoins > 0 || totalCoinsPrice > 0
          ? receipt.newCoins
          : (_currentUser.coins + (luckyResult?.coinsWon ?? 0) - totalCoinsPrice);

      // 1. User XP Progression: 1 Coin = 1 XP (anchored on authoritative server cost)
      final int gainedExp = receipt.totalCost > 0 ? receipt.totalCost : totalCoinsPrice;
      int newUserExp = _currentUser.userExp + gainedExp;
      int newUserLevel = _currentUser.level;
      int nextThreshold = _currentUser.nextLevelExp;

      if (newUserExp >= nextThreshold) {
        newUserLevel += 1;
        nextThreshold = (nextThreshold * 1.5).toInt();
        _chatMessages.add(
          ChatMessage(
            id: 'msg_lvl_${DateTime.now().millisecondsSinceEpoch}',
            senderName: 'VOX LEVEL UP',
            text: '🎉 Bravo! ${_currentUser.name} upgraded to Wealth Level $newUserLevel!',
            isSystem: true,
          ),
        );
      }

      _currentUser = _currentUser.copyWith(
        coins: confirmedCoins,
        userExp: newUserExp,
        nextLevelExp: nextThreshold,
        level: newUserLevel,
      );

      // 2. Room Level & Diamond Pool Progression
      if (_activeRoom != null) {
        final int newRoomExp = _activeRoom!.roomExp + gainedExp;
        final int newDiamonds = _activeRoom!.diamondsCount + (gainedExp * 0.7).toInt();

        int calcRoomLevel = 1;
        if (newRoomExp >= 2500000) {
          calcRoomLevel = 10;
        } else if (newRoomExp >= 1200000) {
          calcRoomLevel = 9;
        } else if (newRoomExp >= 600000) {
          calcRoomLevel = 8;
        } else if (newRoomExp >= 300000) {
          calcRoomLevel = 7;
        } else if (newRoomExp >= 150000) {
          calcRoomLevel = 6;
        } else if (newRoomExp >= 75000) {
          calcRoomLevel = 5;
        } else if (newRoomExp >= 35000) {
          calcRoomLevel = 4;
        } else if (newRoomExp >= 15000) {
          calcRoomLevel = 3;
        } else if (newRoomExp >= 5000) {
          calcRoomLevel = 2;
        }

        final String badge = 'V$calcRoomLevel';

        if (calcRoomLevel > _activeRoom!.roomLevel) {
          _chatMessages.add(
            ChatMessage(
              id: 'msg_rm_lvl_${DateTime.now().millisecondsSinceEpoch}',
              senderName: 'STAGE LEVEL UP',
              text: '👑 Room reached Level $calcRoomLevel [$badge]! All ${_activeRoom?.seatCount ?? 10} seats enhanced with VIP perks!',
              isSystem: true,
            ),
          );
        }

        final int newHeat = _activeRoom!.heatScore + (gainedExp * 2);

        _activeRoom = _activeRoom!.copyWith(
          diamondsCount: newDiamonds,
          roomExp: newRoomExp,
          roomLevel: calcRoomLevel,
          roomBadge: badge,
          heatScore: newHeat,
          dailyGiftingVolume: _activeRoom!.dailyGiftingVolume + gainedExp,
          hourlyGiftingVolume: _activeRoom!.hourlyGiftingVolume + gainedExp,
        );

        final rIndex = _rooms.indexWhere((r) => r.id == _activeRoom!.id);
        if (rIndex != -1) {
          _rooms[rIndex] = _activeRoom!;
        }
        sortRoomsByGifting();
      }

      // Worker /v1/gifts/send updates active couple intimacyPoints & badgeLevel atomically.

      // Emit celebratory overlay banner and chat entry ONLY after server confirmation
      final event = GiftEvent(
        id: receipt.transactionId,
        gift: gift,
        giftName: receipt.giftName,
        iconUrl: gift.iconUrl,
        animationUrl: gift.animationUrl,
        sender: _currentUser,
        recipientName: receiverName,
        comboCount: safeComboCount,
        premiumComboEffectApplied: receipt.premiumComboApplied,
        isLucky: gift.isLucky,
        luckyMultiplier: luckyResult?.multiplier ?? 0,
        luckyCoinsWon: luckyResult?.coinsWon ?? 0,
        transactionId: receipt.transactionId,
        idempotencyKey: receipt.idempotencyKey,
        timestamp: DateTime.now(),
      );

      _enqueueGiftBanner(event);
      _chatMessages.add(
        ChatMessage(
          id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
          senderName: _currentUser.name,
          text: luckyResult != null
              ? 'sent x$safeQuantity ${gift.name} ${gift.icon} and HIT ${luckyResult.multiplier}x LUCKY JACKPOT (+${luckyResult.coinsWon} Coins)!'
              : 'sent x$safeQuantity ${gift.name} ${gift.icon} to $receiverName (+$gainedExp XP)',
          isGift: true,
          giftName: gift.name,
          userLevel: _currentUser.level,
        ),
      );

      _isSendingGift = false;
      notifyListeners();
      return true;
    } catch (err) {
      final failure = GiftService.classifyFailure(err);
      debugPrint('[AppState] Gift transaction failed (${failure.code}, permanent=${failure.isPermanent}): ${failure.message}');
      rollbackOptimisticWalletOp(optimisticOpId);
      _lastGiftError = failure.message;

      if (failure.isPermanent) {
        await actionPersistence.markFailed(stableKey, reason: failure.message);
        _pendingGiftActions.remove(actionKey);
      } else {
        await actionPersistence.updateStatus(
          stableKey,
          GiftActionStatus.recoverable,
          lastError: failure.message,
        );
      }

      _isSendingGift = false;
      notifyListeners();
      return false;
    } finally {
      actionPersistence.releaseDispatchLock(stableKey);
    }
  }

  // --- Outfit Store Equipment & Purchasing ---
  Future<bool> toggleEquipOutfit(OutfitItem item) async {
    final prevUser = _currentUser;
    final prevEquippedValue = _equippedOutfits[item.category];
    final isEquipped = prevEquippedValue == item.id;

    if (isEquipped) {
      _equippedOutfits.remove(item.category);
    } else {
      _equippedOutfits[item.category] = item.id;
    }

    switch (item.category) {
      case 'frame':
        _currentUser = _currentUser.copyWith(
          avatarFrame: isEquipped ? 'default_frame' : item.id,
        );
        break;
      case 'vehicle':
        _currentUser = _currentUser.copyWith(
          equippedVehicle: isEquipped ? 'none' : item.id,
        );
        break;
      case 'effect':
        _currentUser = _currentUser.copyWith(
          entranceEffect: isEquipped ? 'none' : item.id,
        );
        break;
      case 'background':
        _currentUser = _currentUser.copyWith(
          equippedBackground: isEquipped ? 'none' : item.id,
        );
        break;
      case 'bubble':
        _currentUser = _currentUser.copyWith(
          activeBubbleId: isEquipped ? 'default_bubble' : item.id,
        );
        break;
    }
    notifyListeners();

    try {
      if (isEquipped) {
        await _inventoryService.unequipItem(
          userId: _currentUser.id,
          category: item.category,
        );
      } else {
        await _inventoryService.equipItem(
          userId: _currentUser.id,
          category: item.category,
          itemId: item.id,
        );
      }
      return true;
    } catch (err) {
      debugPrint('[AppState] Failed toggling outfit equip (rolling back): $err');
      if (prevEquippedValue != null) {
        _equippedOutfits[item.category] = prevEquippedValue;
      } else {
        _equippedOutfits.remove(item.category);
      }
      _currentUser = prevUser;
      notifyListeners();
      return false;
    }
  }

  Future<bool> purchaseOutfit(
    OutfitItem item,
    OutfitDurationOption duration, {
    String? idempotencyKey,
  }) async {
    if (item.isRestricted) {
      debugPrint('[AppState] Restricted outfit ${item.id} cannot be purchased by users.');
      return false;
    }
    if (_currentUser.diamonds < duration.priceDiamonds) return false;

    final prevUser = _currentUser;
    final wasAlreadyOwned = _ownedOutfitIds.contains(item.id);
    final prevEquippedValue = _equippedOutfits[item.category];

    deductDiamonds(duration.priceDiamonds);
    if (!wasAlreadyOwned) {
      _ownedOutfitIds.add(item.id);
    }
    _equippedOutfits[item.category] = item.id;
    switch (item.category) {
      case 'frame':
        _currentUser = _currentUser.copyWith(avatarFrame: item.id);
        break;
      case 'vehicle':
        _currentUser = _currentUser.copyWith(equippedVehicle: item.id);
        break;
      case 'effect':
        _currentUser = _currentUser.copyWith(entranceEffect: item.id);
        break;
      case 'background':
        _currentUser = _currentUser.copyWith(equippedBackground: item.id);
        break;
      case 'bubble':
        _currentUser = _currentUser.copyWith(activeBubbleId: item.id);
        break;
    }
    notifyListeners();

    try {
      final success = await _inventoryService.purchaseItem(
        userId: prevUser.id,
        item: item,
        duration: duration,
        idempotencyKey: idempotencyKey,
      );
      if (!success) {
        if (!wasAlreadyOwned) {
          _ownedOutfitIds.remove(item.id);
        }
        if (prevEquippedValue != null) {
          _equippedOutfits[item.category] = prevEquippedValue;
        } else {
          _equippedOutfits.remove(item.category);
        }
        _currentUser = prevUser;
        notifyListeners();
        return false;
      }

      // Sync equipped slot server-side after confirmed purchase
      await _inventoryService.equipItem(
        userId: prevUser.id,
        category: item.category,
        itemId: item.id,
      );
      return true;
    } catch (err) {
      debugPrint('[AppState] Error persisting outfit purchase (rolling back): $err');
      if (!wasAlreadyOwned) {
        _ownedOutfitIds.remove(item.id);
      }
      if (prevEquippedValue != null) {
        _equippedOutfits[item.category] = prevEquippedValue;
      } else {
        _equippedOutfits.remove(item.category);
      }
      _currentUser = prevUser;
      notifyListeners();
      return false;
    }
  }

  // --- Admin / Owner Free Grant System ---
  void grantOutfitToUser({
    required UserModel targetUser,
    required OutfitItem item,
    required String durationLabel,
  }) {
    final record = OutfitGrantRecord(
      id: 'grant_${DateTime.now().millisecondsSinceEpoch}',
      adminId: _currentUser.id,
      targetUserId: targetUser.id,
      targetUserName: targetUser.name,
      itemId: item.id,
      itemName: item.name,
      category: item.category,
      durationLabel: durationLabel,
      grantedAt: '${DateTime.now().month}/${DateTime.now().day} ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
      grantedBy: 'Rana Husnain (Platform Owner)',
    );

    _grantHistory.insert(0, record);

    if (targetUser.id == _currentUser.id) {
      if (!_ownedOutfitIds.contains(item.id)) {
        _ownedOutfitIds.add(item.id);
      }
      _equippedOutfits[item.category] = item.id;
      if (item.category == 'frame') {
        _currentUser = _currentUser.copyWith(avatarFrame: item.id);
      }
    }

    notifyListeners();

    // Persist to Cloud Firestore audit log and target user inventory
    unawaited(
      _inventoryService
          .grantItemByAdmin(
            adminUser: _currentUser,
            targetUser: targetUser,
            item: item,
            durationLabel: durationLabel,
          )
          .then<void>((_) {
        debugPrint('[AppState] Admin grant successfully logged in Firestore.');
      }).catchError((Object err) {
        debugPrint('[AppState] Error persisting admin grant: $err');
      }),
    );
  }

  void revokeGrant(String grantId) {
    _grantHistory.removeWhere((g) => g.id == grantId);
    notifyListeners();
  }

  // --- Profile Settings & Edit Options ---
  Future<void> updateCountryProfile(IsoCountry country) async {
    await _authService.updateUserCountry(country.code);
    _currentUser = _currentUser.copyWith(
      countryCode: country.code,
      countryName: country.name,
    );
    _localCacheService.cacheUserProfile(_currentUser);
    notifyListeners();
  }

  void updateProfile({
    String? name,
    String? avatar,
    String? coverImage,
    String? bio,
    String? gender,
    int? age,
    String? countryCode,
  }) {
    final normalizedCode = countryCode != null ? IsoCountries.normalizeCode(countryCode) : null;
    final resolvedCountry =
        (normalizedCode != null && normalizedCode.isNotEmpty && normalizedCode != IsoCountries.worldwideCode)
            ? IsoCountries.findByCode(normalizedCode)
            : null;

    _currentUser = _currentUser.copyWith(
      name: name ?? _currentUser.name,
      avatar: avatar ?? _currentUser.avatar,
      coverImage: coverImage ?? _currentUser.coverImage,
      bio: bio ?? _currentUser.bio,
      gender: gender ?? _currentUser.gender,
      age: age ?? _currentUser.age,
      countryCode: resolvedCountry?.code ?? _currentUser.countryCode,
      countryName: resolvedCountry?.name ?? _currentUser.countryName,
    );
    notifyListeners();

    // Persist safe fields to Firestore if user is logged in
    if (_firebaseUser != null) {
      _authService.updateProfile(
        uid: _firebaseUser!.uid,
        name: name,
        avatar: avatar,
        coverImage: coverImage,
        bio: bio,
        gender: gender,
        age: age,
        countryCode: resolvedCountry?.code,
      ).catchError((err) {
        debugPrint('Failed to sync profile update to Firestore: $err');
      });
    }
  }

  // --- Special Owner-Granted Badge System ---
  static const List<SpecialBadge> availableSpecialBadges = [
    SpecialBadge(
      id: 'owner_crown',
      name: 'Sovereign Crown',
      icon: '👑',
      description: 'Supreme Platform Creator & Owner Badge',
      color: Color(0xFFF59E0B),
      grantedBy: 'Rana Husnain (Platform Owner)',
      grantedAt: 'Official',
    ),
    SpecialBadge(
      id: 'thunder_guardian',
      name: 'Thunder Guardian',
      icon: '⚡',
      description: 'Elite Voice Server Protector Badge',
      color: Color(0xFF00E5FF),
      grantedBy: 'Rana Husnain (Platform Owner)',
      grantedAt: 'Official',
    ),
    SpecialBadge(
      id: 'royal_vip',
      name: 'Royal VIP 2026',
      icon: '💎',
      description: 'Top 1% Elite Philanthropist Badge',
      color: Color(0xFF8A2BE2),
      grantedBy: 'Rana Husnain (Platform Owner)',
      grantedAt: 'Official',
    ),
    SpecialBadge(
      id: 'legend_host',
      name: 'Hall of Fame Legend',
      icon: '🌟',
      description: 'Supreme Voice Stage Broadcaster Badge',
      color: Color(0xFFFF2E93),
      grantedBy: 'Rana Husnain (Platform Owner)',
      grantedAt: 'Official',
    ),
    SpecialBadge(
      id: 'golden_paladin',
      name: 'Golden Paladin',
      icon: '🛡️',
      description: 'Official Community Honor Shield Badge',
      color: Color(0xFF10B981),
      grantedBy: 'Rana Husnain (Platform Owner)',
      grantedAt: 'Official',
    ),
  ];

  void grantSpecialBadge({
    required UserModel targetUser,
    required SpecialBadge badge,
  }) {
    final grantedBadge = SpecialBadge(
      id: badge.id,
      name: badge.name,
      icon: badge.icon,
      description: badge.description,
      color: badge.color,
      grantedBy: '${_currentUser.name} (Platform Owner)',
      grantedAt: '${DateTime.now().month}/${DateTime.now().day}/${DateTime.now().year}',
    );

    if (targetUser.id == _currentUser.id) {
      final updatedBadges = List<SpecialBadge>.from(_currentUser.specialBadges);
      if (!updatedBadges.any((b) => b.id == badge.id)) {
        updatedBadges.add(grantedBadge);
        _currentUser = _currentUser.copyWith(specialBadges: updatedBadges);
      }
    } else {
      final userIndex = _allUsers.indexWhere((u) => u.id == targetUser.id);
      if (userIndex != -1) {
        final updatedBadges = List<SpecialBadge>.from(_allUsers[userIndex].specialBadges);
        if (!updatedBadges.any((b) => b.id == badge.id)) {
          updatedBadges.add(grantedBadge);
          _allUsers[userIndex] = _allUsers[userIndex].copyWith(specialBadges: updatedBadges);
        }
      }
    }
    notifyListeners();
  }

  void revokeSpecialBadge({
    required UserModel targetUser,
    required String badgeId,
  }) {
    if (targetUser.id == _currentUser.id) {
      final updatedBadges = List<SpecialBadge>.from(_currentUser.specialBadges)
        ..removeWhere((b) => b.id == badgeId);
      _currentUser = _currentUser.copyWith(specialBadges: updatedBadges);
    } else {
      final userIndex = _allUsers.indexWhere((u) => u.id == targetUser.id);
      if (userIndex != -1) {
        final updatedBadges = List<SpecialBadge>.from(_allUsers[userIndex].specialBadges)
          ..removeWhere((b) => b.id == badgeId);
        _allUsers[userIndex] = _allUsers[userIndex].copyWith(specialBadges: updatedBadges);
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _vipStatusLoadInFlight = null;
    _authSubscription?.cancel();
    _profileSubscription?.cancel();
    _roomsSubscription?.cancel();
    _bannersSubscription?.cancel();
    _giftCatalogSubscription?.cancel();
    _activeRoomSubscription?.cancel();
    _activeSeatsSubscription?.cancel();
    _roomMembersSubscription?.cancel();
    _seatRequestsSubscription?.cancel();
    _roomEventsSubscription?.cancel();
    _voiceSpeakersSubscription?.cancel();
    _chatSubscription?.cancel();
    _giftEventSubscription?.cancel();
    _roomAutoRefreshTimer?.cancel();
    _giftBannerDismissTimer?.cancel();
    _audioConnectionManager.dispose();
    _webRtcAudioEngine.dispose();
    unawaited(_roomMusicService.dispose());
    super.dispose();
  }
}
).hasMatch(cleanPin)) {
      throw ArgumentError('Enter a four-digit PIN before locking the room.');
    }
    await _roomService.lockRoomWithPin(
      roomId: room.id,
      pin: cleanPin,
    );
  }

  Future<bool> verifyRoomPin({
    required String roomId,
    required String pin,
  }) {
    return _roomService.verifyRoomPin(
      roomId: roomId,
      pin: pin,
    );
  }

  Future<void> closeRoom() async {
    if (_activeRoom == null) return;
    try {
      final roomId = _activeRoom!.id;
      await _roomService.closeRoom(
        roomId: roomId,
        callerHostId: _currentUser.id,
      );
      leaveRoom();
    } catch (e) {
      debugPrint('Error closing room: $e');
      rethrow;
    }
  }

  // Backward-compatible wrappers
  void takeSeat(int seatIndex) {
    claimSeat(seatIndex).catchError((err) {
      debugPrint('takeSeat fallback error: $err');
    });
  }

  void leaveSeat(int seatIndex) {
    releaseSeat(seatIndex).catchError((err) {
      debugPrint('leaveSeat fallback error: $err');
    });
  }

  void changeRoomTheme(String themeKey) {
    if (_activeRoom == null) return;
    final roomId = _activeRoom!.id;
    _activeRoom = _activeRoom!.copyWith(activeTheme: themeKey);
    final rIndex = _rooms.indexWhere((r) => r.id == roomId);
    if (rIndex != -1) {
      _rooms[rIndex] = _activeRoom!;
    }
    notifyListeners();
    unawaited(
      _roomService.moderateRoom(
        roomId: roomId,
        action: 'update_settings',
        settings: {'activeTheme': themeKey},
      ).catchError((err) {
        debugPrint('[AppState] Theme persist error: $err');
      }),
    );
  }

  // --- Room Tools & Settings Handlers ---
  void setRoomMode(String mode) {
    if (_activeRoom == null) return;
    final roomId = _activeRoom!.id;
    _activeRoom = _activeRoom!.copyWith(
      roomMode: mode,
      lifecycleState: mode == 'Locked' ? 'locked' : 'active',
    );
    _chatMessages.add(
      ChatMessage(
        id: 'msg_mode_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'ROOM SYSTEM',
        text: '🛡️ Room Access Mode set to "$mode".',
        isSystem: true,
      ),
    );
    notifyListeners();
    unawaited(
      _roomService.moderateRoom(
        roomId: roomId,
        action: mode == 'Locked' ? 'lock_room' : 'update_settings',
        settings: mode == 'Locked' ? null : {'roomMode': mode},
      ).catchError((err) {
        debugPrint('[AppState] Room mode persist error: $err');
      }),
    );
  }

  void toggleMuteAllGuests() {
    if (_activeRoom == null) return;
    final roomId = _activeRoom!.id;
    final newMute = !_activeRoom!.isMicMutedAll;
    final updatedSeats = _activeRoom!.seats.map((seat) {
      if (seat.seatIndex == 0) return seat; // Keep host seat unmuted
      return seat.copyWith(isMuted: newMute, isSpeaking: false);
    }).toList();

    _activeRoom = _activeRoom!.copyWith(isMicMutedAll: newMute, seats: updatedSeats);
    _chatMessages.add(
      ChatMessage(
        id: 'msg_muteall_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'ROOM HOST',
        text: newMute ? '🔇 Host muted all guest microphones on stage.' : '🎤 Host unmuted guest microphones.',
        isSystem: true,
      ),
    );
    _syncAudioPermissionsFromRoom();
    notifyListeners();
    unawaited(
      _roomService.moderateRoom(
        roomId: roomId,
        action: 'mute_all',
        muted: newMute,
      ).catchError((err) {
        debugPrint('[AppState] Mute all persist error: $err');
      }),
    );
  }

  void toggleFastMode() {
    if (_activeRoom == null) return;
    final roomId = _activeRoom!.id;
    final fast = !_activeRoom!.isFastMode;
    _activeRoom = _activeRoom!.copyWith(isFastMode: fast);
    _chatMessages.add(
      ChatMessage(
        id: 'msg_fast_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'AUDIO ENGINE',
        text: fast ? '⚡ Fast Ultra-Low Latency Mode (80ms) Activated.' : '🎵 High Fidelity Studio Quality (48kHz) Activated.',
        isSystem: true,
      ),
    );
    notifyListeners();
    unawaited(
      _roomService.moderateRoom(
        roomId: roomId,
        action: 'update_settings',
        settings: {'isFastMode': fast},
      ).catchError((err) {
        debugPrint('[AppState] Fast mode persist error: $err');
      }),
    );
  }

  void toggleEffects() {
    if (_activeRoom == null) return;
    final roomId = _activeRoom!.id;
    final eff = !_activeRoom!.effectsEnabled;
    _activeRoom = _activeRoom!.copyWith(effectsEnabled: eff);
    _chatMessages.add(
      ChatMessage(
        id: 'msg_eff_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'EFFECTS',
        text: eff ? '✨ Entrance vehicles & animated 3D effects enabled.' : '🚫 Entrance vehicle animations disabled for performance.',
        isSystem: true,
      ),
    );
    notifyListeners();
    unawaited(
      _roomService.moderateRoom(
        roomId: roomId,
        action: 'update_settings',
        settings: {'effectsEnabled': eff},
      ).catchError((err) {
        debugPrint('[AppState] Effects persist error: $err');
      }),
    );
  }

  void clearChat() {
    _chatMessages = [
      ChatMessage(
        id: 'msg_clr_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'VOX SYSTEM',
        text: '🧹 Active room chat stream was cleared by host.',
        isSystem: true,
      ),
    ];
    notifyListeners();
  }

  void triggerSoundEffect(String sfxName, String emoji) {
    _chatMessages.add(
      ChatMessage(
        id: 'msg_sfx_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'LIVE STAGE SFX',
        text: '$emoji Sound Effect: "$sfxName" played in audio room!',
        isSystem: true,
      ),
    );
    notifyListeners();
  }

  bool claimRoomReward() {
    if (_activeRoom == null) return false;
    addDiamonds(2500);
    _chatMessages.add(
      ChatMessage(
        id: 'msg_rew_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'REWARD CHEST',
        text: '🎁 Host ${_currentUser.name} claimed 2,500 bonus beans for Level ${_activeRoom!.roomBadge} room activity!',
        isSystem: true,
      ),
    );
    notifyListeners();
    return true;
  }

  void updateRoomSettings({required String title, required String mode, required String theme, int? seatCount, String? thumbnailUrl}) {
    if (_activeRoom == null) return;
    if (seatCount != null && !const [10, 15, 20].contains(seatCount)) {
      throw ArgumentError.value(seatCount, 'seatCount', 'Choose 10, 15, or 20 seats.');
    }
    if (seatCount != null && seatCount < _activeRoom!.seatCount) {
      final occupiedBeyondNewLimit = _activeRoom!.seats
          .skip(seatCount)
          .any((seat) => seat.occupant != null);
      if (occupiedBeyondNewLimit) {
        throw Exception('Move members from seats above $seatCount before reducing room capacity.');
      }
    }
    final roomId = _activeRoom!.id;
    final nextTitle = title.trim().isEmpty ? _activeRoom!.title : title.trim();
    _activeRoom = _activeRoom!.copyWith(
      title: nextTitle,
      roomMode: mode,
      activeTheme: theme,
      thumbnail: thumbnailUrl ?? _activeRoom!.thumbnail,
      seatCount: seatCount ?? _activeRoom!.seatCount,
      seats: seatCount != null
          ? List.generate(seatCount, (i) => i < _activeRoom!.seats.length ? _activeRoom!.seats[i] : VoiceSeat(seatIndex: i))
          : _activeRoom!.seats,
      lifecycleState: mode == 'Locked' ? 'locked' : 'active',
    );
    _chatMessages.add(
      ChatMessage(
        id: 'msg_set_${DateTime.now().millisecondsSinceEpoch}',
        senderName: 'ROOM CONFIG',
        text: '⚙️ Settings updated: "$nextTitle" · Mode: $mode.',
        isSystem: true,
      ),
    );
    final rIndex = _rooms.indexWhere((r) => r.id == roomId);
    if (rIndex != -1) {
      _rooms[rIndex] = _activeRoom!;
    }
    notifyListeners();
    if (seatCount != null) {
      _activeSeatsSubscription?.cancel();
      _activeSeatsSubscription = _roomService
          .streamRoomSeats(roomId, seatCount: seatCount)
          .listen((seatsList) {
        if (_activeRoom != null && _activeRoom!.id == roomId) {
          _activeRoom = _activeRoom!.copyWith(seats: seatsList);
          notifyListeners();
        }
      }, onError: (err) {
        debugPrint('[AppState] Updated seat stream error: $err');
      });
    }
    unawaited(
      _roomService.moderateRoom(
        roomId: roomId,
        action: 'update_settings',
        settings: {
          'title': nextTitle,
          'roomMode': mode,
          'activeTheme': theme,
          if (seatCount != null) 'seatCount': seatCount,
          if (thumbnailUrl != null && thumbnailUrl.trim().isNotEmpty) 'thumbnail': thumbnailUrl.trim(),
        },
      ).catchError((err) {
        debugPrint('[AppState] Update room settings persist error: $err');
      }),
    );
  }

  Future<RoomModel> createRoom({
    required String title,
    required String category,
    required String theme,
    String roomMode = 'Public',
    String? countryCode,
    int seatCount = 10,
    String? thumbnailUrl,
  }) async {
    if (_currentUser.isCurrentlyBanned) {
      await _handleForcedBanSignOut(
        uid: _currentUser.id,
        reason: _currentUser.banReason,
        duration: _currentUser.banDuration,
        expiresAt: _currentUser.banExpiresAt,
      );
      throw Exception('Banned or suspended accounts cannot host rooms.');
    }
    final newRoom = await _roomService.createRoomWith15SeatsBatch(
      title: title,
      category: category,
      theme: theme,
      host: _currentUser,
      roomMode: roomMode,
      countryCode: countryCode ?? _currentUser.countryCode,
      seatCount: seatCount,
      thumbnailUrl: thumbnailUrl,
    );
    enterRoom(newRoom);
    return newRoom;
  }

  void toggleMic() {
    _isMicMuted = !_isMicMuted;
    _voiceService.setMicrophoneMute(_isMicMuted);
    notifyListeners();
  }

  void toggleSfx() {
    _isSfxMuted = !_isSfxMuted;
    notifyListeners();
  }

  void sendChatMessage(String text) {
    if (text.trim().isEmpty) return;
    final clean = text.trim();
    _chatMessages.add(
      ChatMessage(
        id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
        senderId: _currentUser.id,
        senderName: _currentUser.name,
        text: clean,
        userLevel: _currentUser.level,
      ),
    );
    notifyListeners();

    if (_activeRoom != null) {
      _chatService.sendMessage(
        roomId: _activeRoom!.id,
        sender: _currentUser,
        text: clean,
      ).catchError((err) {
        debugPrint('[AppState] Error sending Firestore chat message: $err');
      });
    }
  }

  // --- Social & Follow Operations ---
  Future<void> toggleFollowUser(String targetUserId, String targetUserName) async {
    try {
      if (isFollowing(targetUserId)) {
        await _socialService.unfollowUser(
          currentUserId: _currentUser.id,
          targetUserId: targetUserId,
        );
      } else {
        await _socialService.followUser(
          currentUserId: _currentUser.id,
          targetUserId: targetUserId,
        );
        await _notificationService.sendNotification(
          recipientUserId: targetUserId,
          title: 'New Follower! 👤',
          body: '${_currentUser.name} started following you.',
          type: 'follow',
          senderId: _currentUser.id,
          senderName: _currentUser.name,
          senderAvatar: _currentUser.avatar,
        );
      }
    } catch (e) {
      debugPrint('[AppState] Error toggling follow: $e');
      rethrow;
    }
  }

  // --- Moderation & Reporting Operations ---
  Future<void> submitReport({
    required String targetType,
    required String targetId,
    required String targetName,
    required String reason,
    String details = '',
  }) async {
    await _moderationService.submitReport(
      reporterId: _currentUser.id,
      targetType: targetType,
      targetId: targetId,
      targetName: targetName,
      reason: reason,
      details: details,
    );
  }

  Future<void> blockUser(String targetUserId, String targetUserName) async {
    await _moderationService.blockUser(
      currentUserId: _currentUser.id,
      targetUserId: targetUserId,
      targetUserName: targetUserName,
    );
  }

  Future<void> unblockUser(String targetUserId) async {
    await _moderationService.unblockUser(
      currentUserId: _currentUser.id,
      targetUserId: targetUserId,
    );
  }

  // --- Notifications Operations ---
  Future<void> markNotificationAsRead(String notificationId) async {
    await _notificationService.markAsRead(_currentUser.id, notificationId);
  }

  Future<void> markAllNotificationsAsRead() async {
    await _notificationService.markAllAsRead(_currentUser.id);
  }

  // --- Coin Recharge ---
  Future<void> rechargeCoinsAsync(int coinsAmount, double usdCost) async {
    final res = await _giftService.rechargeCoins(
      userId: _currentUser.id,
      coinsAmount: coinsAmount,
      usdCost: usdCost,
    );
    if (res['success'] == true && res['blocked'] != true) {
      final credited = (res['coinsCredited'] as num?)?.toInt() ?? coinsAmount;
      addCoins(credited);
      unawaited(loadVipStatus());
    } else {
      debugPrint('[AppState] Recharge verification rejected or unverified. Local wallet preserved.');
    }
  }

  // --- Balances ---
  void addCoins(int amount) {
    _currentUser = _currentUser.copyWith(coins: _currentUser.coins + amount);
    notifyListeners();
  }

  bool deductCoins(int amount) {
    if (_currentUser.coins < amount) return false;
    _currentUser = _currentUser.copyWith(
      coins: _currentUser.coins - amount,
      diamonds: _currentUser.diamonds + (amount * 0.7).toInt(),
    );
    notifyListeners();
    return true;
  }

  void addDiamonds(int amount) {
    _currentUser = _currentUser.copyWith(diamonds: _currentUser.diamonds + amount);
    notifyListeners();
  }

  bool deductDiamonds(int amount) {
    if (_currentUser.diamonds < amount) return false;
    _currentUser = _currentUser.copyWith(diamonds: _currentUser.diamonds - amount);
    notifyListeners();
    return true;
  }

  // --- Gifting & Level Progression (Optimistic UI + Durable Outbox + Atomic Rollback) ---
  Future<bool> retryRecoverableGiftAction(PersistedGiftAction action) async {
    GiftModel? targetGift;
    for (final g in _giftCatalog) {
      if (g.id == action.giftId) {
        targetGift = g;
        break;
      }
    }
    targetGift ??= defaultGifts.cast<GiftModel?>().firstWhere(
          (g) => g!.id == action.giftId,
          orElse: () => null,
        );
    if (targetGift == null) {
      await _actionPersistence.markFailed(
        action.actionId,
        reason: 'Gift ${action.giftId} is no longer available.',
      );
      notifyListeners();
      return false;
    }

    String recipientName = _activeRoom?.host.name ?? 'Host';
    if (_activeRoom != null) {
      for (final seat in _activeRoom!.seats) {
        if (seat.occupant?.id == action.recipientId) {
          recipientName = seat.occupant!.name;
          break;
        }
      }
    }

    return sendGift(
      targetGift,
      recipientName,
      targetRecipientId: action.recipientId,
      quantity: action.quantity,
      customActionId: action.actionId,
      comboRequested: action.comboRequested && targetGift.premiumComboEffect,
      comboCount: action.comboCount,
    );
  }

  Future<bool> sendGift(
    GiftModel gift,
    String receiverName, {
    String? targetRecipientId,
    int quantity = 1,
    String? customActionId,
    bool comboRequested = false,
    int comboCount = 1,
  }) async {
    if (_isSendingGift) return false;
    final int safeQuantity = quantity < 1 ? 1 : quantity;
    final int safeComboCount = comboCount < 1 ? safeQuantity : comboCount;
    final bool validatedComboRequested = comboRequested && gift.premiumComboEffect;
    final int totalCoinsPrice = gift.coinsPrice * safeQuantity;

    _lastGiftError = null;
    if (gift.isArchived || !gift.isActive) {
      _lastGiftError = '${gift.name} is currently unavailable.';
      notifyListeners();
      return false;
    }
    if (effectiveCoins < totalCoinsPrice) {
      _lastGiftError = 'Insufficient Coins! Top up via Wallet.';
      notifyListeners();
      return false;
    }

    final targetId = targetRecipientId ?? (_activeRoom != null ? _activeRoom!.host.id : '');
    final roomId = _activeRoom?.id ?? '';

    // Durable Client Action Persistence (disk-backed outbox via SharedPreferences):
    // Persist unique action ID before network transmission and reuse verbatim on retries.
    final actionPersistence = ActionPersistenceService();
    await actionPersistence.ensureInitialized();
    final actionKey = '${_currentUser.id}_${roomId}_${targetId}_${gift.id}_$safeQuantity';

    final existingAction = actionPersistence.findPendingAction(
      senderId: _currentUser.id,
      roomId: roomId,
      recipientId: targetId,
      giftId: gift.id,
      quantity: safeQuantity,
    );

    final stableKey = (customActionId != null && customActionId.trim().isNotEmpty)
        ? customActionId.trim()
        : (existingAction?.actionId ??
            _pendingGiftActions[actionKey] ??
            GiftService.generateClientUuid());

    if (!actionPersistence.tryAcquireDispatchLock(stableKey)) {
      return false;
    }

    _isSendingGift = true;
    _pendingGiftActions[actionKey] = stableKey;
    // Apply instant optimistic balance deduction prior to server/Firestore confirmation
    final optimisticOpId = beginOptimisticWalletOp(coinDelta: -totalCoinsPrice);

    await actionPersistence.saveAction(PersistedGiftAction(
      actionId: stableKey,
      senderId: _currentUser.id,
      roomId: roomId,
      recipientId: targetId,
      giftId: gift.id,
      quantity: safeQuantity,
      comboRequested: validatedComboRequested,
      comboCount: safeComboCount,
      status: GiftActionStatus.pending,
      retryCount: existingAction?.retryCount ?? 0,
    ));

    try {
      await actionPersistence.updateStatus(stableKey, GiftActionStatus.submitted);

      final receipt = await _giftService.sendGiftTransaction(
        roomId: roomId,
        sender: _currentUser,
        recipientId: targetId,
        recipientName: receiverName,
        gift: gift,
        quantity: safeQuantity,
        idempotencyKey: stableKey,
        comboRequested: validatedComboRequested,
        comboCount: safeComboCount,
      );

      // Successfully processed: mark confirmed, commit optimistic delta, and clear pending key
      await actionPersistence.markConfirmed(
        stableKey,
        transactionId: receipt.transactionId,
      );
      _pendingGiftActions.remove(actionKey);
      commitOptimisticWalletOp(optimisticOpId, syncCurrentUserBalances: false);

      final luckyResult = receipt.luckyResult;
      final confirmedCoins = receipt.newCoins > 0 || totalCoinsPrice > 0
          ? receipt.newCoins
          : (_currentUser.coins + (luckyResult?.coinsWon ?? 0) - totalCoinsPrice);

      // 1. User XP Progression: 1 Coin = 1 XP (anchored on authoritative server cost)
      final int gainedExp = receipt.totalCost > 0 ? receipt.totalCost : totalCoinsPrice;
      int newUserExp = _currentUser.userExp + gainedExp;
      int newUserLevel = _currentUser.level;
      int nextThreshold = _currentUser.nextLevelExp;

      if (newUserExp >= nextThreshold) {
        newUserLevel += 1;
        nextThreshold = (nextThreshold * 1.5).toInt();
        _chatMessages.add(
          ChatMessage(
            id: 'msg_lvl_${DateTime.now().millisecondsSinceEpoch}',
            senderName: 'VOX LEVEL UP',
            text: '🎉 Bravo! ${_currentUser.name} upgraded to Wealth Level $newUserLevel!',
            isSystem: true,
          ),
        );
      }

      _currentUser = _currentUser.copyWith(
        coins: confirmedCoins,
        userExp: newUserExp,
        nextLevelExp: nextThreshold,
        level: newUserLevel,
      );

      // 2. Room Level & Diamond Pool Progression
      if (_activeRoom != null) {
        final int newRoomExp = _activeRoom!.roomExp + gainedExp;
        final int newDiamonds = _activeRoom!.diamondsCount + (gainedExp * 0.7).toInt();

        int calcRoomLevel = 1;
        if (newRoomExp >= 2500000) {
          calcRoomLevel = 10;
        } else if (newRoomExp >= 1200000) {
          calcRoomLevel = 9;
        } else if (newRoomExp >= 600000) {
          calcRoomLevel = 8;
        } else if (newRoomExp >= 300000) {
          calcRoomLevel = 7;
        } else if (newRoomExp >= 150000) {
          calcRoomLevel = 6;
        } else if (newRoomExp >= 75000) {
          calcRoomLevel = 5;
        } else if (newRoomExp >= 35000) {
          calcRoomLevel = 4;
        } else if (newRoomExp >= 15000) {
          calcRoomLevel = 3;
        } else if (newRoomExp >= 5000) {
          calcRoomLevel = 2;
        }

        final String badge = 'V$calcRoomLevel';

        if (calcRoomLevel > _activeRoom!.roomLevel) {
          _chatMessages.add(
            ChatMessage(
              id: 'msg_rm_lvl_${DateTime.now().millisecondsSinceEpoch}',
              senderName: 'STAGE LEVEL UP',
              text: '👑 Room reached Level $calcRoomLevel [$badge]! All ${_activeRoom?.seatCount ?? 10} seats enhanced with VIP perks!',
              isSystem: true,
            ),
          );
        }

        final int newHeat = _activeRoom!.heatScore + (gainedExp * 2);

        _activeRoom = _activeRoom!.copyWith(
          diamondsCount: newDiamonds,
          roomExp: newRoomExp,
          roomLevel: calcRoomLevel,
          roomBadge: badge,
          heatScore: newHeat,
          dailyGiftingVolume: _activeRoom!.dailyGiftingVolume + gainedExp,
          hourlyGiftingVolume: _activeRoom!.hourlyGiftingVolume + gainedExp,
        );

        final rIndex = _rooms.indexWhere((r) => r.id == _activeRoom!.id);
        if (rIndex != -1) {
          _rooms[rIndex] = _activeRoom!;
        }
        sortRoomsByGifting();
      }

      // Worker /v1/gifts/send updates active couple intimacyPoints & badgeLevel atomically.

      // Emit celebratory overlay banner and chat entry ONLY after server confirmation
      final event = GiftEvent(
        id: receipt.transactionId,
        gift: gift,
        giftName: receipt.giftName,
        iconUrl: gift.iconUrl,
        animationUrl: gift.animationUrl,
        sender: _currentUser,
        recipientName: receiverName,
        comboCount: safeComboCount,
        premiumComboEffectApplied: receipt.premiumComboApplied,
        isLucky: gift.isLucky,
        luckyMultiplier: luckyResult?.multiplier ?? 0,
        luckyCoinsWon: luckyResult?.coinsWon ?? 0,
        transactionId: receipt.transactionId,
        idempotencyKey: receipt.idempotencyKey,
        timestamp: DateTime.now(),
      );

      _enqueueGiftBanner(event);
      _chatMessages.add(
        ChatMessage(
          id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
          senderName: _currentUser.name,
          text: luckyResult != null
              ? 'sent x$safeQuantity ${gift.name} ${gift.icon} and HIT ${luckyResult.multiplier}x LUCKY JACKPOT (+${luckyResult.coinsWon} Coins)!'
              : 'sent x$safeQuantity ${gift.name} ${gift.icon} to $receiverName (+$gainedExp XP)',
          isGift: true,
          giftName: gift.name,
          userLevel: _currentUser.level,
        ),
      );

      _isSendingGift = false;
      notifyListeners();
      return true;
    } catch (err) {
      final failure = GiftService.classifyFailure(err);
      debugPrint('[AppState] Gift transaction failed (${failure.code}, permanent=${failure.isPermanent}): ${failure.message}');
      rollbackOptimisticWalletOp(optimisticOpId);
      _lastGiftError = failure.message;

      if (failure.isPermanent) {
        await actionPersistence.markFailed(stableKey, reason: failure.message);
        _pendingGiftActions.remove(actionKey);
      } else {
        await actionPersistence.updateStatus(
          stableKey,
          GiftActionStatus.recoverable,
          lastError: failure.message,
        );
      }

      _isSendingGift = false;
      notifyListeners();
      return false;
    } finally {
      actionPersistence.releaseDispatchLock(stableKey);
    }
  }

  // --- Outfit Store Equipment & Purchasing ---
  Future<bool> toggleEquipOutfit(OutfitItem item) async {
    final prevUser = _currentUser;
    final prevEquippedValue = _equippedOutfits[item.category];
    final isEquipped = prevEquippedValue == item.id;

    if (isEquipped) {
      _equippedOutfits.remove(item.category);
    } else {
      _equippedOutfits[item.category] = item.id;
    }

    switch (item.category) {
      case 'frame':
        _currentUser = _currentUser.copyWith(
          avatarFrame: isEquipped ? 'default_frame' : item.id,
        );
        break;
      case 'vehicle':
        _currentUser = _currentUser.copyWith(
          equippedVehicle: isEquipped ? 'none' : item.id,
        );
        break;
      case 'effect':
        _currentUser = _currentUser.copyWith(
          entranceEffect: isEquipped ? 'none' : item.id,
        );
        break;
      case 'background':
        _currentUser = _currentUser.copyWith(
          equippedBackground: isEquipped ? 'none' : item.id,
        );
        break;
      case 'bubble':
        _currentUser = _currentUser.copyWith(
          activeBubbleId: isEquipped ? 'default_bubble' : item.id,
        );
        break;
    }
    notifyListeners();

    try {
      if (isEquipped) {
        await _inventoryService.unequipItem(
          userId: _currentUser.id,
          category: item.category,
        );
      } else {
        await _inventoryService.equipItem(
          userId: _currentUser.id,
          category: item.category,
          itemId: item.id,
        );
      }
      return true;
    } catch (err) {
      debugPrint('[AppState] Failed toggling outfit equip (rolling back): $err');
      if (prevEquippedValue != null) {
        _equippedOutfits[item.category] = prevEquippedValue;
      } else {
        _equippedOutfits.remove(item.category);
      }
      _currentUser = prevUser;
      notifyListeners();
      return false;
    }
  }

  Future<bool> purchaseOutfit(
    OutfitItem item,
    OutfitDurationOption duration, {
    String? idempotencyKey,
  }) async {
    if (item.isRestricted) {
      debugPrint('[AppState] Restricted outfit ${item.id} cannot be purchased by users.');
      return false;
    }
    if (_currentUser.diamonds < duration.priceDiamonds) return false;

    final prevUser = _currentUser;
    final wasAlreadyOwned = _ownedOutfitIds.contains(item.id);
    final prevEquippedValue = _equippedOutfits[item.category];

    deductDiamonds(duration.priceDiamonds);
    if (!wasAlreadyOwned) {
      _ownedOutfitIds.add(item.id);
    }
    _equippedOutfits[item.category] = item.id;
    switch (item.category) {
      case 'frame':
        _currentUser = _currentUser.copyWith(avatarFrame: item.id);
        break;
      case 'vehicle':
        _currentUser = _currentUser.copyWith(equippedVehicle: item.id);
        break;
      case 'effect':
        _currentUser = _currentUser.copyWith(entranceEffect: item.id);
        break;
      case 'background':
        _currentUser = _currentUser.copyWith(equippedBackground: item.id);
        break;
      case 'bubble':
        _currentUser = _currentUser.copyWith(activeBubbleId: item.id);
        break;
    }
    notifyListeners();

    try {
      final success = await _inventoryService.purchaseItem(
        userId: prevUser.id,
        item: item,
        duration: duration,
        idempotencyKey: idempotencyKey,
      );
      if (!success) {
        if (!wasAlreadyOwned) {
          _ownedOutfitIds.remove(item.id);
        }
        if (prevEquippedValue != null) {
          _equippedOutfits[item.category] = prevEquippedValue;
        } else {
          _equippedOutfits.remove(item.category);
        }
        _currentUser = prevUser;
        notifyListeners();
        return false;
      }

      // Sync equipped slot server-side after confirmed purchase
      await _inventoryService.equipItem(
        userId: prevUser.id,
        category: item.category,
        itemId: item.id,
      );
      return true;
    } catch (err) {
      debugPrint('[AppState] Error persisting outfit purchase (rolling back): $err');
      if (!wasAlreadyOwned) {
        _ownedOutfitIds.remove(item.id);
      }
      if (prevEquippedValue != null) {
        _equippedOutfits[item.category] = prevEquippedValue;
      } else {
        _equippedOutfits.remove(item.category);
      }
      _currentUser = prevUser;
      notifyListeners();
      return false;
    }
  }

  // --- Admin / Owner Free Grant System ---
  void grantOutfitToUser({
    required UserModel targetUser,
    required OutfitItem item,
    required String durationLabel,
  }) {
    final record = OutfitGrantRecord(
      id: 'grant_${DateTime.now().millisecondsSinceEpoch}',
      adminId: _currentUser.id,
      targetUserId: targetUser.id,
      targetUserName: targetUser.name,
      itemId: item.id,
      itemName: item.name,
      category: item.category,
      durationLabel: durationLabel,
      grantedAt: '${DateTime.now().month}/${DateTime.now().day} ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
      grantedBy: 'Rana Husnain (Platform Owner)',
    );

    _grantHistory.insert(0, record);

    if (targetUser.id == _currentUser.id) {
      if (!_ownedOutfitIds.contains(item.id)) {
        _ownedOutfitIds.add(item.id);
      }
      _equippedOutfits[item.category] = item.id;
      if (item.category == 'frame') {
        _currentUser = _currentUser.copyWith(avatarFrame: item.id);
      }
    }

    notifyListeners();

    // Persist to Cloud Firestore audit log and target user inventory
    unawaited(
      _inventoryService
          .grantItemByAdmin(
            adminUser: _currentUser,
            targetUser: targetUser,
            item: item,
            durationLabel: durationLabel,
          )
          .then<void>((_) {
        debugPrint('[AppState] Admin grant successfully logged in Firestore.');
      }).catchError((Object err) {
        debugPrint('[AppState] Error persisting admin grant: $err');
      }),
    );
  }

  void revokeGrant(String grantId) {
    _grantHistory.removeWhere((g) => g.id == grantId);
    notifyListeners();
  }

  // --- Profile Settings & Edit Options ---
  Future<void> updateCountryProfile(IsoCountry country) async {
    await _authService.updateUserCountry(country.code);
    _currentUser = _currentUser.copyWith(
      countryCode: country.code,
      countryName: country.name,
    );
    _localCacheService.cacheUserProfile(_currentUser);
    notifyListeners();
  }

  void updateProfile({
    String? name,
    String? avatar,
    String? coverImage,
    String? bio,
    String? gender,
    int? age,
    String? countryCode,
  }) {
    final normalizedCode = countryCode != null ? IsoCountries.normalizeCode(countryCode) : null;
    final resolvedCountry =
        (normalizedCode != null && normalizedCode.isNotEmpty && normalizedCode != IsoCountries.worldwideCode)
            ? IsoCountries.findByCode(normalizedCode)
            : null;

    _currentUser = _currentUser.copyWith(
      name: name ?? _currentUser.name,
      avatar: avatar ?? _currentUser.avatar,
      coverImage: coverImage ?? _currentUser.coverImage,
      bio: bio ?? _currentUser.bio,
      gender: gender ?? _currentUser.gender,
      age: age ?? _currentUser.age,
      countryCode: resolvedCountry?.code ?? _currentUser.countryCode,
      countryName: resolvedCountry?.name ?? _currentUser.countryName,
    );
    notifyListeners();

    // Persist safe fields to Firestore if user is logged in
    if (_firebaseUser != null) {
      _authService.updateProfile(
        uid: _firebaseUser!.uid,
        name: name,
        avatar: avatar,
        coverImage: coverImage,
        bio: bio,
        gender: gender,
        age: age,
        countryCode: resolvedCountry?.code,
      ).catchError((err) {
        debugPrint('Failed to sync profile update to Firestore: $err');
      });
    }
  }

  // --- Special Owner-Granted Badge System ---
  static const List<SpecialBadge> availableSpecialBadges = [
    SpecialBadge(
      id: 'owner_crown',
      name: 'Sovereign Crown',
      icon: '👑',
      description: 'Supreme Platform Creator & Owner Badge',
      color: Color(0xFFF59E0B),
      grantedBy: 'Rana Husnain (Platform Owner)',
      grantedAt: 'Official',
    ),
    SpecialBadge(
      id: 'thunder_guardian',
      name: 'Thunder Guardian',
      icon: '⚡',
      description: 'Elite Voice Server Protector Badge',
      color: Color(0xFF00E5FF),
      grantedBy: 'Rana Husnain (Platform Owner)',
      grantedAt: 'Official',
    ),
    SpecialBadge(
      id: 'royal_vip',
      name: 'Royal VIP 2026',
      icon: '💎',
      description: 'Top 1% Elite Philanthropist Badge',
      color: Color(0xFF8A2BE2),
      grantedBy: 'Rana Husnain (Platform Owner)',
      grantedAt: 'Official',
    ),
    SpecialBadge(
      id: 'legend_host',
      name: 'Hall of Fame Legend',
      icon: '🌟',
      description: 'Supreme Voice Stage Broadcaster Badge',
      color: Color(0xFFFF2E93),
      grantedBy: 'Rana Husnain (Platform Owner)',
      grantedAt: 'Official',
    ),
    SpecialBadge(
      id: 'golden_paladin',
      name: 'Golden Paladin',
      icon: '🛡️',
      description: 'Official Community Honor Shield Badge',
      color: Color(0xFF10B981),
      grantedBy: 'Rana Husnain (Platform Owner)',
      grantedAt: 'Official',
    ),
  ];

  void grantSpecialBadge({
    required UserModel targetUser,
    required SpecialBadge badge,
  }) {
    final grantedBadge = SpecialBadge(
      id: badge.id,
      name: badge.name,
      icon: badge.icon,
      description: badge.description,
      color: badge.color,
      grantedBy: '${_currentUser.name} (Platform Owner)',
      grantedAt: '${DateTime.now().month}/${DateTime.now().day}/${DateTime.now().year}',
    );

    if (targetUser.id == _currentUser.id) {
      final updatedBadges = List<SpecialBadge>.from(_currentUser.specialBadges);
      if (!updatedBadges.any((b) => b.id == badge.id)) {
        updatedBadges.add(grantedBadge);
        _currentUser = _currentUser.copyWith(specialBadges: updatedBadges);
      }
    } else {
      final userIndex = _allUsers.indexWhere((u) => u.id == targetUser.id);
      if (userIndex != -1) {
        final updatedBadges = List<SpecialBadge>.from(_allUsers[userIndex].specialBadges);
        if (!updatedBadges.any((b) => b.id == badge.id)) {
          updatedBadges.add(grantedBadge);
          _allUsers[userIndex] = _allUsers[userIndex].copyWith(specialBadges: updatedBadges);
        }
      }
    }
    notifyListeners();
  }

  void revokeSpecialBadge({
    required UserModel targetUser,
    required String badgeId,
  }) {
    if (targetUser.id == _currentUser.id) {
      final updatedBadges = List<SpecialBadge>.from(_currentUser.specialBadges)
        ..removeWhere((b) => b.id == badgeId);
      _currentUser = _currentUser.copyWith(specialBadges: updatedBadges);
    } else {
      final userIndex = _allUsers.indexWhere((u) => u.id == targetUser.id);
      if (userIndex != -1) {
        final updatedBadges = List<SpecialBadge>.from(_allUsers[userIndex].specialBadges)
          ..removeWhere((b) => b.id == badgeId);
        _allUsers[userIndex] = _allUsers[userIndex].copyWith(specialBadges: updatedBadges);
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _vipStatusLoadInFlight = null;
    _authSubscription?.cancel();
    _profileSubscription?.cancel();
    _roomsSubscription?.cancel();
    _bannersSubscription?.cancel();
    _giftCatalogSubscription?.cancel();
    _activeRoomSubscription?.cancel();
    _activeSeatsSubscription?.cancel();
    _roomMembersSubscription?.cancel();
    _seatRequestsSubscription?.cancel();
    _roomEventsSubscription?.cancel();
    _voiceSpeakersSubscription?.cancel();
    _chatSubscription?.cancel();
    _giftEventSubscription?.cancel();
    _roomAutoRefreshTimer?.cancel();
    _giftBannerDismissTimer?.cancel();
    _audioConnectionManager.dispose();
    _webRtcAudioEngine.dispose();
    super.dispose();
  }
}
