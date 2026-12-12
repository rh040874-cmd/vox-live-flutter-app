import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The 4 standard bottom navigation tabs for VOX LIVE
enum VoxNavTab {
  discover, // Index 0: VIP Activities, Banners & Explore
  room,     // Index 1: Voice Lounges & Live Stage (Home)
  message,  // Index 2: Notice & Messages
  mine,     // Index 3: Profile & Outfit Store Center
}

/// Custom Navigation Controller for VOX LIVE
/// Maintains exact tab state, back history, badge notifications,
/// and live room stage overlays with high-fidelity responsiveness.
class VoxNavigationController extends ChangeNotifier {
  VoxNavTab _currentTab = VoxNavTab.room; // Default to Room (Home) or Discover
  final List<VoxNavTab> _history = [VoxNavTab.room];

  // Notification badges
  int _unreadMessagesCount = 3;
  int _mineBadgeCount = 3;

  // Active audio room status (triggers the green live pulse on Room tab)
  bool _isLiveRoomActive = false;
  String? _activeRoomId;

  // Modal overlays state
  bool _isOutfitStoreVisible = false;
  bool _isRechargeSheetVisible = false;
  bool _isHostDashboardVisible = false;

  // Getters
  VoxNavTab get currentTab => _currentTab;
  int get currentIndex => _currentTab.index;
  int get unreadMessagesCount => _unreadMessagesCount;
  int get mineBadgeCount => _mineBadgeCount;
  bool get isLiveRoomActive => _isLiveRoomActive;
  String? get activeRoomId => _activeRoomId;

  bool get isOutfitStoreVisible => _isOutfitStoreVisible;
  bool get isRechargeSheetVisible => _isRechargeSheetVisible;
  bool get isHostDashboardVisible => _isHostDashboardVisible;

  VoxNavigationController({VoxNavTab initialTab = VoxNavTab.room}) {
    _currentTab = initialTab;
  }

  /// Switch tab by enum
  void setTab(VoxNavTab tab) {
    if (_currentTab == tab) return;

    _currentTab = tab;
    _history.add(tab);
    if (_history.length > 20) {
      _history.removeAt(0);
    }
    notifyListeners();
  }

  /// Switch tab by integer index (0..3)
  void setIndex(int index) {
    if (index < 0 || index >= VoxNavTab.values.length) return;
    setTab(VoxNavTab.values[index]);
  }

  /// Pop navigation history (useful for Android back button / back gestures)
  bool popTab() {
    if (_history.length > 1) {
      _history.removeLast();
      _currentTab = _history.last;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Update unread message count
  void setUnreadMessagesCount(int count) {
    _unreadMessagesCount = count;
    notifyListeners();
  }

  /// Mark message tab as read
  void clearUnreadMessages() {
    _unreadMessagesCount = 0;
    notifyListeners();
  }

  /// Update live room active status (shows pulsing green radar on Room tab)
  void setLiveRoomActive(bool active, [String? roomId]) {
    _isLiveRoomActive = active;
    _activeRoomId = roomId;
    notifyListeners();
  }

  /// Open / close Outfit Store
  void setOutfitStoreVisible(bool visible) {
    _isOutfitStoreVisible = visible;
    notifyListeners();
  }

  /// Open / close Recharge Sheet
  void setRechargeSheetVisible(bool visible) {
    _isRechargeSheetVisible = visible;
    notifyListeners();
  }

  /// Open / close Host Dashboard
  void setHostDashboardVisible(bool visible) {
    _isHostDashboardVisible = visible;
    notifyListeners();
  }
}
