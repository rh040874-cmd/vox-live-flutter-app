import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/banner_model.dart';

/// Service responsible for fetching, ordering, and caching Discover promotional banners
/// from Cloud Firestore `/banners/{bannerId}`.
class BannerService {
  BannerService({FirebaseFirestore? firestore}) : _db = firestore;

  final FirebaseFirestore? _db;

  FirebaseFirestore get _firestore => _db ?? FirebaseFirestore.instance;

  static const Duration cacheTtl = Duration(minutes: 2);
  List<EventBannerModel> _cachedBanners = [];
  DateTime? _lastFetchedAt;

  List<EventBannerModel> get cachedBanners => List.unmodifiable(_cachedBanners);

  /// Real-time stream of active Discover banners ordered server-side by `displayOrder`.
  /// Satisfies Firestore Security Rules Query Enforcer (`isActive == true`).
  Stream<List<EventBannerModel>> streamActiveBanners() {
    return _firestore
        .collection('banners')
        .where('isActive', isEqualTo: true)
        .orderBy('displayOrder', descending: false)
        .snapshots()
        .map((snapshot) {
      final now = DateTime.now().toUtc();
      final active = snapshot.docs
          .map((doc) => EventBannerModel.fromMap(doc.id, doc.data()))
          .where((banner) => banner.isCurrentlyActive(now))
          .toList()
        ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

      _cachedBanners = active;
      _lastFetchedAt = DateTime.now();
      return active;
    });
  }

  /// Fetches active Discover banners with in-memory TTL + Firestore offline persistence cache.
  Future<List<EventBannerModel>> fetchActiveBanners({bool forceRefresh = false}) async {
    final nowLocal = DateTime.now();
    if (!forceRefresh &&
        _cachedBanners.isNotEmpty &&
        _lastFetchedAt != null &&
        nowLocal.difference(_lastFetchedAt!) < cacheTtl) {
      return _cachedBanners
          .where((banner) => banner.isCurrentlyActive())
          .toList(growable: false);
    }

    final query = _firestore
        .collection('banners')
        .where('isActive', isEqualTo: true)
        .orderBy('displayOrder', descending: false);

    try {
      final snapshot = await query.get(const GetOptions(source: Source.serverAndCache));
      final nowUtc = DateTime.now().toUtc();
      final active = snapshot.docs
          .map((doc) => EventBannerModel.fromMap(doc.id, doc.data()))
          .where((banner) => banner.isCurrentlyActive(nowUtc))
          .toList()
        ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

      _cachedBanners = active;
      _lastFetchedAt = DateTime.now();
      return active;
    } catch (err) {
      debugPrint('[BannerService] Server fetch failed, attempting Firestore cache fallback: $err');
      try {
        final cacheSnap = await query.get(const GetOptions(source: Source.cache));
        final nowUtc = DateTime.now().toUtc();
        final cached = cacheSnap.docs
            .map((doc) => EventBannerModel.fromMap(doc.id, doc.data()))
            .where((banner) => banner.isCurrentlyActive(nowUtc))
            .toList()
          ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
        if (cached.isNotEmpty) {
          _cachedBanners = cached;
          return cached;
        }
      } catch (_) {
        // Ignore cache miss and return memory cache
      }
      return _cachedBanners.where((b) => b.isCurrentlyActive()).toList(growable: false);
    }
  }

  void clearCache() {
    _cachedBanners = [];
    _lastFetchedAt = null;
  }
}
