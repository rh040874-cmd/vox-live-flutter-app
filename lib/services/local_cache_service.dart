import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../models/agency_model.dart';
import '../models/store_item_model.dart';
import '../models/user_model.dart';

/// Phase 6 Module 1: Persistent & in-memory local state caching service backed by
/// [SharedPreferences].
///
/// Caches safe non-secret state for instant offline / unstable-network hydration:
/// 1. User profile & room audio settings
/// 2. User cosmetic inventory (`UserInventoryModel`)
/// 3. Agency KPI summary & host earnings (`AgencyModel` / `HostEarningsModel`)
class LocalCacheService {
  static final LocalCacheService _instance = LocalCacheService._internal();
  factory LocalCacheService() => _instance;
  LocalCacheService._internal();

  /// Testable constructor supporting isolated memory or injected preferences.
  LocalCacheService.custom({SharedPreferences? preferences})
      : _prefsOverride = preferences;

  SharedPreferences? _prefsOverride;
  SharedPreferences? _prefs;
  final Map<String, String> _memoryMirror = <String, String>{};

  static const String _profilePrefix = 'vox_cache_profile_v1_';
  static const String _settingsPrefix = 'vox_cache_settings_v1_';
  static const String _inventoryPrefix = 'vox_cache_inventory_v1_';
  static const String _agencyPrefix = 'vox_cache_agency_v1_';
  static const String _agencyOwnerIndexPrefix = 'vox_cache_agency_owner_v1_';
  static const String _agencyHostsPrefix = 'vox_cache_agency_hosts_v1_';
  static const String _cachedAtSuffix = '_cachedAt';

  Future<SharedPreferences?> _getPrefs() async {
    if (_prefsOverride != null) return _prefsOverride;
    if (_prefs != null) return _prefs;
    try {
      _prefs = await SharedPreferences.getInstance();
      return _prefs;
    } catch (e) {
      // Safe fallback to in-memory mirror in headless / plugin-less unit tests
      debugPrint('[LocalCacheService] SharedPreferences unavailable, using memory mirror: $e');
      return null;
    }
  }

  Future<void> _writeJson(String key, Map<String, dynamic> payload) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final wrapped = <String, dynamic>{
      ...payload,
      _cachedAtSuffix: nowMs,
    };
    final encoded = jsonEncode(_sanitizeForJson(wrapped));
    _memoryMirror[key] = encoded;
    try {
      final prefs = await _getPrefs();
      await prefs?.setString(key, encoded);
    } catch (e) {
      debugPrint('[LocalCacheService] Write error for $key: $e');
    }
  }

  Future<Map<String, dynamic>?> _readJson(
    String key, {
    int? maxAgeSeconds = VoxAppConfig.localCacheTtlSeconds,
  }) async {
    String? raw = _memoryMirror[key];
    if (raw == null) {
      try {
        final prefs = await _getPrefs();
        raw = prefs?.getString(key);
        if (raw != null) {
          _memoryMirror[key] = raw;
        }
      } catch (e) {
        debugPrint('[LocalCacheService] Read error for $key: $e');
      }
    }
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      if (maxAgeSeconds != null && maxAgeSeconds > 0) {
        final cachedAtMs = (decoded[_cachedAtSuffix] as num?)?.toInt();
        if (cachedAtMs != null) {
          final ageSeconds =
              (DateTime.now().millisecondsSinceEpoch - cachedAtMs) ~/ 1000;
          if (ageSeconds > maxAgeSeconds) {
            return null;
          }
        }
      }
      return decoded;
    } catch (e) {
      debugPrint('[LocalCacheService] JSON decode error for $key: $e');
      return null;
    }
  }

  static dynamic _sanitizeForJson(dynamic value) {
    if (value is Timestamp) {
      return value.toDate().toIso8601String();
    }
    if (value is DateTime) {
      return value.toIso8601String();
    }
    if (value is Map) {
      final result = <String, dynamic>{};
      value.forEach((k, v) {
        result[k.toString()] = _sanitizeForJson(v);
      });
      return result;
    }
    if (value is List) {
      return value.map(_sanitizeForJson).toList();
    }
    return value;
  }

  // ---------------------------------------------------------------------------
  // 1. User Profile & Audio / UI Settings Cache
  // ---------------------------------------------------------------------------

  Future<void> cacheUserProfile(UserModel user) async {
    final cleanId = user.id.trim();
    if (cleanId.isEmpty || cleanId == 'guest') return;
    final safeMap = user.toMap()
      ..remove('email'); // Avoid persisting unnecessary PII locally
    await _writeJson('$_profilePrefix$cleanId', safeMap);
  }

  Future<UserModel?> getCachedUserProfile(String userId) async {
    final cleanId = userId.trim();
    if (cleanId.isEmpty || cleanId == 'guest') return null;
    final data = await _readJson('$_profilePrefix$cleanId');
    if (data == null) return null;
    return UserModel.fromMap(cleanId, data);
  }

  Future<void> cacheUserSettings(
    String userId,
    Map<String, dynamic> settings,
  ) async {
    final cleanId = userId.trim();
    if (cleanId.isEmpty) return;
    final existing = await getCachedUserSettings(cleanId);
    final merged = <String, dynamic>{
      ...existing,
      ...settings,
    };
    await _writeJson('$_settingsPrefix$cleanId', merged);
  }

  Future<Map<String, dynamic>> getCachedUserSettings(String userId) async {
    final cleanId = userId.trim();
    if (cleanId.isEmpty) return const <String, dynamic>{};
    final data = await _readJson('$_settingsPrefix$cleanId', maxAgeSeconds: null);
    if (data == null) return const <String, dynamic>{};
    return Map<String, dynamic>.from(data)..remove(_cachedAtSuffix);
  }

  // ---------------------------------------------------------------------------
  // 2. Cosmetic Store & User Inventory Cache
  // ---------------------------------------------------------------------------

  Future<void> cacheUserInventory(UserInventoryModel inventory) async {
    final cleanId = inventory.userId.trim();
    if (cleanId.isEmpty) return;
    final serializedExpiry = <String, String>{};
    inventory.expiryMap.forEach((itemId, dt) {
      serializedExpiry[itemId] = dt.toIso8601String();
    });
    await _writeJson('$_inventoryPrefix$cleanId', <String, dynamic>{
      'userId': cleanId,
      'ownedItems': inventory.ownedItems,
      'activeFrameId': inventory.activeFrameId,
      'activeBubbleId': inventory.activeBubbleId,
      'activeEntryEffectId': inventory.activeEntryEffectId,
      'expiryMap': serializedExpiry,
    });
  }

  Future<UserInventoryModel?> getCachedUserInventory(String userId) async {
    final cleanId = userId.trim();
    if (cleanId.isEmpty) return null;
    final data = await _readJson('$_inventoryPrefix$cleanId');
    if (data == null) return null;
    return UserInventoryModel.fromMap(data, docId: cleanId);
  }

  // ---------------------------------------------------------------------------
  // 3. Agency KPI Summary & Registered Host Earnings Cache
  // ---------------------------------------------------------------------------

  Future<void> cacheAgencySummary(
    AgencyModel agency, {
    List<HostEarningsModel>? hosts,
  }) async {
    final cleanAgencyId = agency.agencyId.trim();
    if (cleanAgencyId.isEmpty) return;

    final map = <String, dynamic>{
      'agencyId': agency.agencyId,
      'agencyName': agency.agencyName,
      'ownerUserId': agency.ownerUserId,
      'commissionRate': agency.normalizedCommissionRate,
      'totalHosts': agency.totalHosts,
      'accumulatedRevenue': agency.accumulatedRevenue,
      'totalDiamondsVolume': agency.totalDiamondsVolume,
      'status': agency.status,
      'createdAt': agency.createdAt.toIso8601String(),
      'updatedAt': agency.updatedAt.toIso8601String(),
    };

    await _writeJson('$_agencyPrefix$cleanAgencyId', map);
    if (agency.ownerUserId.trim().isNotEmpty) {
      await _writeJson(
        '$_agencyOwnerIndexPrefix${agency.ownerUserId.trim()}',
        map,
      );
    }
    if (hosts != null) {
      await cacheAgencyHosts(cleanAgencyId, hosts);
    }
  }

  Future<AgencyModel?> getCachedAgencySummary(String agencyId) async {
    final cleanId = agencyId.trim();
    if (cleanId.isEmpty) return null;
    final data = await _readJson('$_agencyPrefix$cleanId');
    if (data == null) return null;
    return AgencyModel.fromMap(data, docId: cleanId);
  }

  Future<AgencyModel?> getCachedAgencyByOwner(String ownerUserId) async {
    final cleanUid = ownerUserId.trim();
    if (cleanUid.isEmpty) return null;
    final data = await _readJson('$_agencyOwnerIndexPrefix$cleanUid');
    if (data == null) return null;
    return AgencyModel.fromMap(data);
  }

  Future<void> cacheAgencyHosts(
    String agencyId,
    List<HostEarningsModel> hosts,
  ) async {
    final cleanId = agencyId.trim();
    if (cleanId.isEmpty) return;
    final encodedList = hosts
        .map((h) => <String, dynamic>{
              'hostUserId': h.hostUserId,
              'agencyId': h.agencyId,
              'totalDiamondsEarned': h.totalDiamondsEarned,
              'monthlyTarget': h.monthlyTarget,
              'commissionCut': h.commissionCut,
              'hostName': h.hostName,
              'hostAvatar': h.hostAvatar,
              'updatedAt': h.updatedAt.toIso8601String(),
            })
        .toList();
    await _writeJson('$_agencyHostsPrefix$cleanId', <String, dynamic>{
      'hosts': encodedList,
    });
  }

  Future<List<HostEarningsModel>> getCachedAgencyHosts(String agencyId) async {
    final cleanId = agencyId.trim();
    if (cleanId.isEmpty) return const <HostEarningsModel>[];
    final data = await _readJson('$_agencyHostsPrefix$cleanId');
    if (data == null || data['hosts'] is! List) {
      return const <HostEarningsModel>[];
    }
    final list = <HostEarningsModel>[];
    for (final entry in data['hosts'] as List) {
      if (entry is Map<String, dynamic>) {
        list.add(HostEarningsModel.fromMap(entry));
      } else if (entry is Map) {
        list.add(HostEarningsModel.fromMap(Map<String, dynamic>.from(entry)));
      }
    }
    return list;
  }

  // ---------------------------------------------------------------------------
  // Maintenance & Cache Invalidation
  // ---------------------------------------------------------------------------

  Future<DateTime?> getCacheTimestamp(String cacheKey) async {
    final data = await _readJson(cacheKey, maxAgeSeconds: null);
    final ms = (data?[_cachedAtSuffix] as num?)?.toInt();
    if (ms == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> clearUserCache(String userId) async {
    final cleanId = userId.trim();
    if (cleanId.isEmpty) return;
    final keys = [
      '$_profilePrefix$cleanId',
      '$_settingsPrefix$cleanId',
      '$_inventoryPrefix$cleanId',
      '$_agencyOwnerIndexPrefix$cleanId',
    ];
    for (final k in keys) {
      _memoryMirror.remove(k);
    }
    try {
      final prefs = await _getPrefs();
      if (prefs != null) {
        for (final k in keys) {
          await prefs.remove(k);
        }
      }
    } catch (e) {
      debugPrint('[LocalCacheService] clearUserCache error: $e');
    }
  }

  Future<void> clearAll() async {
    _memoryMirror.clear();
    try {
      final prefs = await _getPrefs();
      if (prefs != null) {
        for (final key in prefs.getKeys()) {
          if (key.startsWith('vox_cache_')) {
            await prefs.remove(key);
          }
        }
      }
    } catch (e) {
      debugPrint('[LocalCacheService] clearAll error: $e');
    }
  }
}
