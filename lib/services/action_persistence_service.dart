import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Represents the lifecycle state of a pending gift action
enum GiftActionStatus {
  pending,    // Action registered and persisted locally before dispatch
  submitted,  // Request transmitted to Cloud Function
  confirmed,  // Successfully processed and acknowledged by server
  failed,     // Explicitly rejected permanently by server (e.g. insufficient balance)
  recoverable // Network timeout or connection drop, safe for idempotent retry
}

/// A persisted record of an intentional user gift action.
/// Persisted locally on disk via SharedPreferences so that application restarts
/// or network retries preserve the exact unique action ID without duplicates.
class PersistedGiftAction {
  final String actionId;
  final String senderId;
  final String roomId;
  final String recipientId;
  final String giftId;
  final int quantity;
  final bool comboRequested;
  final int comboCount;
  final GiftActionStatus status;
  final DateTime createdAt;
  final int retryCount;
  final String? lastError;
  final String? transactionId;

  PersistedGiftAction({
    required this.actionId,
    required this.senderId,
    required this.roomId,
    required this.recipientId,
    required this.giftId,
    required this.quantity,
    this.comboRequested = false,
    this.comboCount = 1,
    this.status = GiftActionStatus.pending,
    DateTime? createdAt,
    this.retryCount = 0,
    this.lastError,
    this.transactionId,
  }) : createdAt = createdAt ?? DateTime.now();

  PersistedGiftAction copyWith({
    GiftActionStatus? status,
    int? retryCount,
    bool? comboRequested,
    int? comboCount,
    String? lastError,
    String? transactionId,
  }) {
    return PersistedGiftAction(
      actionId: actionId,
      senderId: senderId,
      roomId: roomId,
      recipientId: recipientId,
      giftId: giftId,
      quantity: quantity,
      comboRequested: comboRequested ?? this.comboRequested,
      comboCount: comboCount ?? this.comboCount,
      status: status ?? this.status,
      createdAt: createdAt,
      retryCount: retryCount ?? this.retryCount,
      lastError: lastError ?? this.lastError,
      transactionId: transactionId ?? this.transactionId,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'actionId': actionId,
        'senderId': senderId,
        'roomId': roomId,
        'recipientId': recipientId,
        'giftId': giftId,
        'quantity': quantity,
        'comboRequested': comboRequested,
        'comboCount': comboCount,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'retryCount': retryCount,
        if (lastError != null) 'lastError': lastError,
        if (transactionId != null) 'transactionId': transactionId,
      };

  factory PersistedGiftAction.fromMap(Map<String, dynamic> map) {
    return PersistedGiftAction(
      actionId: map['actionId'] as String? ?? '',
      senderId: map['senderId'] as String? ?? '',
      roomId: map['roomId'] as String? ?? '',
      recipientId: map['recipientId'] as String? ?? '',
      giftId: map['giftId'] as String? ?? '',
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
      comboRequested: map['comboRequested'] == true,
      comboCount: (map['comboCount'] as num?)?.toInt() ?? 1,
      status: GiftActionStatus.values.firstWhere(
        (s) => s.name == map['status'],
        orElse: () => GiftActionStatus.pending,
      ),
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
      retryCount: (map['retryCount'] as num?)?.toInt() ?? 0,
      lastError: map['lastError'] as String?,
      transactionId: map['transactionId'] as String?,
    );
  }
}

/// Durable local persistence outbox for in-flight gift actions.
/// Backed by SharedPreferences (`vox_gift_outbox_v1`) with an in-flight dispatch lock
/// so concurrent taps or app restarts reuse the exact idempotency key safely.
class ActionPersistenceService {
  static final ActionPersistenceService _instance =
      ActionPersistenceService._internal();
  factory ActionPersistenceService() => _instance;
  ActionPersistenceService._internal();

  /// Testable constructor supporting isolated preferences injection.
  ActionPersistenceService.custom({SharedPreferences? preferences})
      : _prefsOverride = preferences;

  static const String storageKey = 'vox_gift_outbox_v1';

  SharedPreferences? _prefsOverride;
  SharedPreferences? _prefs;
  bool _initialized = false;

  final Map<String, PersistedGiftAction> _store = <String, PersistedGiftAction>{};
  final Set<String> _inFlightLocks = <String>{};

  Future<SharedPreferences?> _getPrefs() async {
    if (_prefsOverride != null) return _prefsOverride;
    if (_prefs != null) return _prefs;
    try {
      _prefs = await SharedPreferences.getInstance();
      return _prefs;
    } catch (e) {
      debugPrint(
          '[ActionPersistenceService] SharedPreferences unavailable, using memory mirror: $e');
      return null;
    }
  }

  /// Hydrates persisted outbox actions from disk on startup.
  Future<void> ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await _getPrefs();
      final raw = prefs?.getString(storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            if (entry.value is Map<String, dynamic>) {
              final item =
                  PersistedGiftAction.fromMap(entry.value as Map<String, dynamic>);
              if (item.actionId.isNotEmpty) {
                _store[item.actionId] = item;
              }
            }
          }
        }
      }
      _cleanOldCompletedActions();
    } catch (e) {
      debugPrint('[ActionPersistenceService] Hydration failed: $e');
    }
  }

  Future<void> _flushToDisk() async {
    try {
      final prefs = await _getPrefs();
      if (prefs == null) return;
      final serialized = jsonEncode(
        _store.map((key, val) => MapEntry(key, val.toMap())),
      );
      await prefs.setString(storageKey, serialized);
    } catch (e) {
      debugPrint('[ActionPersistenceService] Flush error: $e');
    }
  }

  /// Acquires an exclusive in-flight dispatch lock for an action ID.
  bool tryAcquireDispatchLock(String actionId) {
    if (_inFlightLocks.contains(actionId)) return false;
    _inFlightLocks.add(actionId);
    return true;
  }

  /// Releases the in-flight dispatch lock for an action ID.
  void releaseDispatchLock(String actionId) {
    _inFlightLocks.remove(actionId);
  }

  bool isDispatchLocked(String actionId) => _inFlightLocks.contains(actionId);

  /// Save action to disk before sending network request.
  Future<void> saveAction(PersistedGiftAction action) async {
    await ensureInitialized();
    _store[action.actionId] = action;
    _cleanOldCompletedActions();
    await _flushToDisk();
  }

  /// Update action state (`submitted`, `confirmed`, `failed`, `recoverable`).
  Future<void> updateStatus(
    String actionId,
    GiftActionStatus status, {
    String? lastError,
    String? transactionId,
  }) async {
    await ensureInitialized();
    final existing = _store[actionId];
    if (existing != null) {
      _store[actionId] = existing.copyWith(
        status: status,
        retryCount: status == GiftActionStatus.recoverable
            ? existing.retryCount + 1
            : existing.retryCount,
        lastError: lastError,
        transactionId: transactionId,
      );
      await _flushToDisk();
    }
  }

  /// Mark an action as permanently failed so it is never auto-retried.
  Future<void> markFailed(String actionId, {String? reason}) async {
    await updateStatus(
      actionId,
      GiftActionStatus.failed,
      lastError: reason ?? 'Gift transaction permanently rejected by server.',
    );
  }

  /// Retrieve action by action ID.
  PersistedGiftAction? getAction(String actionId) {
    return _store[actionId];
  }

  /// Retrieve any pending, submitted, or recoverable action for this user/target tuple.
  PersistedGiftAction? findPendingAction({
    required String senderId,
    required String roomId,
    required String recipientId,
    required String giftId,
    required int quantity,
  }) {
    for (final action in _store.values) {
      if (action.senderId == senderId &&
          action.roomId == roomId &&
          action.recipientId == recipientId &&
          action.giftId == giftId &&
          action.quantity == quantity &&
          (action.status == GiftActionStatus.pending ||
              action.status == GiftActionStatus.submitted ||
              action.status == GiftActionStatus.recoverable)) {
        return action;
      }
    }
    return null;
  }

  /// Returns all recoverable/submitted actions eligible for reconnection reconciliation.
  List<PersistedGiftAction> getRecoverableActions({String? senderId}) {
    final items = _store.values.where((a) {
      if (senderId != null && a.senderId != senderId) return false;
      return a.status == GiftActionStatus.recoverable ||
          a.status == GiftActionStatus.submitted ||
          a.status == GiftActionStatus.pending;
    }).toList();
    items.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return items;
  }

  /// Mark action as confirmed and completed.
  Future<void> markConfirmed(String actionId, {String? transactionId}) async {
    await ensureInitialized();
    final existing = _store[actionId];
    if (existing != null) {
      _store[actionId] = existing.copyWith(
        status: GiftActionStatus.confirmed,
        transactionId: transactionId,
        lastError: null,
      );
      _cleanOldCompletedActions();
      await _flushToDisk();
    }
  }

  /// Remove action from outbox.
  Future<void> removeAction(String actionId) async {
    await ensureInitialized();
    _store.remove(actionId);
    _inFlightLocks.remove(actionId);
    await _flushToDisk();
  }

  /// Clear aged completed/failed records (older than 24 hours).
  void _cleanOldCompletedActions() {
    final cutoff = DateTime.now().subtract(const Duration(hours: 24));
    _store.removeWhere((_, action) =>
        (action.status == GiftActionStatus.confirmed ||
            action.status == GiftActionStatus.failed) &&
        action.createdAt.isBefore(cutoff));
  }

  /// Reset for test simulations.
  Future<void> clearAll() async {
    _store.clear();
    _inFlightLocks.clear();
    await _flushToDisk();
  }
}
