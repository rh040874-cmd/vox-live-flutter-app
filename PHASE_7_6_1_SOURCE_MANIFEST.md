# VOX LIVE — Phase 7.6.1 Post-Repair Canonical Flutter Source Manifest

- **Canonical Flutter root:** `flutter_vox_live/`
- **Package name:** `vox_live` (`com.voxlive.app`)
- **Firebase project:** `vox-live-48978` · Firestore: `(default)` · Region: `us-central1`
- **Generated directly from real filesystem:** 2026-12-04
- **Important:** Google AI Studio (`flutter_vox_live/`) and FlutLab hold separate project copies. Transfer the full `flutter_vox_live/` directory (or every file in the transfer list below) into FlutLab before running the authoritative FlutLab build.

## 1. Core Verified Files & Exact Contracts

| Relative Path (`flutter_vox_live/...`) | Exists | Bytes | Lines | SHA-256 (first 16) |
| --- | :---: | ---: | ---: | --- |
| `lib/services/room_backend_api.dart` | YES | 10032 | 324 | `29c3379357d8f36a` |
| `lib/services/vip_service.dart` | YES | 7358 | 227 | `08bc6fff4408b139` |
| `lib/config/app_config.dart` | YES | 3849 | 110 | `4c4f7e575c2f7417` |
| `lib/services/inventory_service.dart` | YES | 6716 | 204 | `33ce80e89de275cd` |
| `lib/providers/app_state.dart` | YES | 86973 | 2661 | `1ec16197343288ab` |
| `lib/models/user_model.dart` | YES | 21807 | 559 | `8ecf88e331d847cc` |
| `lib/services/store_service.dart` | YES | 11195 | 308 | `0ba6580ac824f42e` |
| `lib/services/voice_service.dart` | YES | 22034 | 643 | `6b15341571dda968` |
| `lib/screens/modals/wallet_recharge_sheet.dart` | YES | 26644 | 810 | `352031db7b8a1a4d` |
| `lib/screens/profile/vip_club_screen.dart` | YES | 61195 | 1368 | `4bdebd27fcddcd95` |
| `lib/screens/profile/outfit_store_sheet.dart` | YES | 27452 | 623 | `692594167393fab1` |
| `lib/screens/message/message_screen.dart` | YES | 28815 | 621 | `4e7eba0621352fba` |
| `lib/theme/vox_theme.dart` | YES | 5244 | 151 | `ad6228f7ee0a9b0e` |
| `pubspec.yaml` | YES | 659 | 32 | `03c3462e02f55920` |

### Detailed Declarations, Imports & Key Signatures

#### `lib/services/room_backend_api.dart`
- **Classes / Types:** `RoomBackendException`, `RoomBackendApi`
- **Imports (5):** `dart:async`, `dart:convert`, `package:firebase_auth/firebase_auth.dart`, `package:http/http.dart`, `../config/app_config.dart`
- **Key Signatures:** `const RoomBackendException({required String code, required String message, int? httpStatus, Map<String, dynamic>? details})`, `RoomBackendApi({FirebaseAuth? auth, http.Client? httpClient, String? baseUrlOverride, Duration? timeout})`, `Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body)`, `Future<Map<String, dynamic>> get(String path, {Map<String, String>? queryParams})`

#### `lib/services/vip_service.dart`
- **Classes / Types:** `VipTierEconomyInfo`, `VipMembershipStatus`, `VipClubStatePayload`, `VipPurchaseReceipt`, `VipService`
- **Imports (2):** `gift_service.dart`, `room_backend_api.dart`
- **Key Signatures:** `VipService({RoomBackendApi? roomApi})`, `Future<VipClubStatePayload> fetchVipStatus()` (`GET /v1/vip/status`), `Future<VipPurchaseReceipt> purchaseVipWithCoins({required int tierLevel, String? idempotencyKey})` (`POST /v1/vip/purchase`)

#### `lib/config/app_config.dart`
- **Classes / Types:** `VoxAppConfig`
- **Imports (1):** `package:flutter/foundation.dart`
- **Key Signatures:** `static const String roomApiBaseUrl`, `static String get normalizedRoomApiBaseUrl`, `static bool isValidRoomApiBaseUrl(String? rawUrl)`, `static bool get isRoomApiConfigured`

#### `lib/services/inventory_service.dart`
- **Classes / Types:** `InventoryService`
- **Imports (8):** `dart:async`, `package:cloud_firestore/cloud_firestore.dart`, `package:firebase_auth/firebase_auth.dart`, `package:flutter/foundation.dart`, `../models/outfit_model.dart`, `../models/user_model.dart`, `gift_service.dart`, `room_backend_api.dart`
- **Key Signatures:** `Future<bool> purchaseOutfit({required String userId, required OutfitItem item, required OutfitDurationOption duration, String? idempotencyKey})`, `Future<bool> purchaseItem({required String userId, required OutfitItem item, required OutfitDurationOption duration, String? idempotencyKey})`, `Future<void> toggleEquipOutfit({required String userId, required String category, required String itemId, required bool isCurrentlyEquipped})`, `Future<void> equipItem(...)`, `Future<void> unequipItem(...)`

#### `lib/providers/app_state.dart`
- **Classes / Types:** `AppState`
- **Imports (41):** `dart:async`, `dart:math`, `dart:ui`, `package:flutter/foundation.dart`, `package:firebase_auth/firebase_auth.dart`, `../models/user_model.dart`, `../models/room_model.dart`, `../models/gift_model.dart`, `../models/banner_model.dart`, `../models/outfit_model.dart`, `../models/notification_model.dart`, `../models/room_leaderboard_model.dart`, `../models/couple_model.dart`, `../models/store_item_model.dart`, ... (+27 more)
- **Key Signatures:** `Future<void> loadVipStatus()`, `Future<VipPurchaseReceipt?> purchaseVipWithCoins(int tierLevel, {String? idempotencyKey})`, `Future<bool> purchaseOutfit(OutfitItem item, OutfitDurationOption duration, {String? idempotencyKey})`, `Future<bool> toggleEquipOutfit(OutfitItem item)`

## 2. FlutLab Transfer List vs `VOX_LIVE_COMPLETE_PACK_3_2_2_6.zip` (Baseline Pass 3.2.2.6)
- **Added (10):** `android/app/build.gradle`, `android/build.gradle`, `lib/screens/auth/complete_profile_screen.dart`, `lib/screens/profile/vip_club_screen.dart`, `lib/services/pending_registration_store.dart`, `lib/services/registration_validation.dart`, `lib/services/room_backend_api.dart`, `lib/services/vip_service.dart`, `test/auth_recovery_and_validation_test.dart`, `test/room_worker_migration_test.dart`
- **Modified (32):** `lib/config/app_config.dart`, `lib/main.dart`, `lib/models/notification_model.dart`, `lib/models/room_model.dart`, `lib/models/user_model.dart`, `lib/providers/app_state.dart`, `lib/screens/auth/auth_screen.dart`, `lib/screens/main_shell_screen.dart`, `lib/screens/message/message_screen.dart`, `lib/screens/modals/wallet_recharge_sheet.dart`, `lib/screens/profile/modals/vip_privilege_sheet.dart`, `lib/screens/profile/my_bag_screen.dart`, `lib/screens/profile/outfit_store_sheet.dart`, `lib/screens/profile/profile_screen.dart`, `lib/screens/room/room_lounges_screen.dart`, `lib/screens/safety/safety_center_screen.dart`, `lib/services/admin_service.dart`, `lib/services/agency_service.dart`, `lib/services/auth_service.dart`, `lib/services/direct_chat_service.dart`, `lib/services/gift_service.dart`, `lib/services/inventory_service.dart`, `lib/services/moderation_service.dart`, `lib/services/notification_service.dart`, `lib/services/room_service.dart`, `lib/services/store_service.dart`, `lib/services/voice_service.dart`, `lib/services/wallet_service.dart`, `lib/theme/vox_theme.dart`, `lib/views/store_screen.dart`, `lib/widgets/gift_bottom_sheet.dart`, `pubspec.yaml`

## 3. FlutLab Transfer List vs `VOX_LIVE_COMPLETE_ALL_WORK_PASS_3_2_2_6.zip`
- **Added (4):** `android/app/build.gradle`, `android/build.gradle`, `lib/screens/profile/vip_club_screen.dart`, `lib/services/vip_service.dart`
- **Modified (32):** `lib/config/app_config.dart`, `lib/main.dart`, `lib/models/notification_model.dart`, `lib/models/room_model.dart`, `lib/models/user_model.dart`, `lib/providers/app_state.dart`, `lib/screens/message/message_screen.dart`, `lib/screens/modals/wallet_recharge_sheet.dart`, `lib/screens/profile/modals/vip_privilege_sheet.dart`, `lib/screens/profile/my_bag_screen.dart`, `lib/screens/profile/outfit_store_sheet.dart`, `lib/screens/profile/profile_screen.dart`, `lib/screens/room/room_lounges_screen.dart`, `lib/screens/safety/safety_center_screen.dart`, `lib/services/admin_service.dart`, `lib/services/agency_service.dart`, `lib/services/auth_service.dart`, `lib/services/direct_chat_service.dart`, `lib/services/gift_service.dart`, `lib/services/inventory_service.dart`, `lib/services/moderation_service.dart`, `lib/services/notification_service.dart`, `lib/services/room_backend_api.dart`, `lib/services/room_service.dart`, `lib/services/store_service.dart`, `lib/services/voice_service.dart`, `lib/services/wallet_service.dart`, `lib/theme/vox_theme.dart`, `lib/views/store_screen.dart`, `lib/widgets/gift_bottom_sheet.dart`, `pubspec.yaml`, `test/room_worker_migration_test.dart`

## 4. Complete Canonical Dart Inventory (87 files)

- `lib/config/app_config.dart` (`4c4f7e575c2f`)
- `lib/controllers/vox_navigation_controller.dart` (`4e3a6a3b90ed`)
- `lib/data/iso_countries.dart` (`4a9196a22726`)
- `lib/firebase_options.dart` (`d31f05e560d7`)
- `lib/main.dart` (`2b1f1bd136ab`)
- `lib/models/admin_model.dart` (`7601642eebdd`)
- `lib/models/agency_model.dart` (`3352221d3072`)
- `lib/models/banner_model.dart` (`0fb185fe3326`)
- `lib/models/couple_model.dart` (`94d4cbea36e8`)
- `lib/models/gift_model.dart` (`cb5de71367f8`)
- `lib/models/notification_model.dart` (`51214ba3c6b3`)
- `lib/models/outfit_model.dart` (`c9a0536b9c1e`)
- `lib/models/room_leaderboard_model.dart` (`95c65f9085c6`)
- `lib/models/room_model.dart` (`9181f82e0964`)
- `lib/models/safety_report_model.dart` (`37ceab27ea2a`)
- `lib/models/store_item_model.dart` (`04146efb1edc`)
- `lib/models/user_model.dart` (`8ecf88e331d8`)
- `lib/models/wallet_model.dart` (`f573fee2c434`)
- `lib/providers/app_state.dart` (`1ec161973432`)
- `lib/screens/auth/auth_screen.dart` (`19d4320cf7cd`)
- `lib/screens/auth/complete_profile_screen.dart` (`6ff7f10729b9`)
- `lib/screens/discover/discover_screen.dart` (`7c715a7e478e`)
- `lib/screens/main_shell_screen.dart` (`24830aa15a10`)
- `lib/screens/message/message_screen.dart` (`4e7eba062135`)
- `lib/screens/modals/admin_moderation_sheet.dart` (`f2b55cf2ffe4`)
- `lib/screens/modals/block_confirm_dialog.dart` (`c33680a63d96`)
- `lib/screens/modals/create_room_sheet.dart` (`b7f62dd2aa01`)
- `lib/screens/modals/report_modal_sheet.dart` (`8027ffb76db9`)
- `lib/screens/modals/room_leaderboard_dialog.dart` (`24cff5e7b5e4`)
- `lib/screens/modals/wallet_recharge_sheet.dart` (`352031db7b8a`)
- `lib/screens/profile/badge_center_screen.dart` (`d3b1a6ff2a7d`)
- `lib/screens/profile/modals/cp_space_sheet.dart` (`a8e996e884b3`)
- `lib/screens/profile/modals/family_agency_sheet.dart` (`4925971b4107`)
- `lib/screens/profile/modals/host_center_sheet.dart` (`9c040277de1a`)
- `lib/screens/profile/modals/settings_sheet.dart` (`96429c4b5716`)
- `lib/screens/profile/modals/vip_privilege_sheet.dart` (`eb82ada19d7b`)
- `lib/screens/profile/modals/visitors_sheet.dart` (`cd4e5a2e254e`)
- `lib/screens/profile/my_bag_screen.dart` (`41c7ce2469f1`)
- `lib/screens/profile/outfit_store_sheet.dart` (`692594167393`)
- `lib/screens/profile/profile_screen.dart` (`86e7879737bb`)
- `lib/screens/profile/user_profile_detail_screen.dart` (`05bcd0f0b274`)
- `lib/screens/profile/vip_club_screen.dart` (`4bdebd27fcdd`)
- `lib/screens/room/live_audio_stage_overlay.dart` (`6ffa9451ca90`)
- `lib/screens/room/modals/audio_settings_sheet.dart` (`15e3e08c26ed`)
- `lib/screens/room/modals/gift_selection_sheet.dart` (`185bbf2b954b`)
- `lib/screens/room/modals/room_tools_sheet.dart` (`94d84ac80b50`)
- `lib/screens/room/room_lounges_screen.dart` (`02a6cdd969a9`)
- `lib/screens/safety/safety_center_screen.dart` (`76988559b214`)
- `lib/services/action_persistence_service.dart` (`331d8a4f311a`)
- `lib/services/admin_service.dart` (`707168671f15`)
- `lib/services/agency_service.dart` (`013376742fa0`)
- `lib/services/audio_connection_manager.dart` (`38422f3b3711`)
- `lib/services/auth_service.dart` (`cbb53c363f11`)
- `lib/services/banner_service.dart` (`cf1eb5f28e47`)
- `lib/services/chat_service.dart` (`24386288ae32`)
- `lib/services/couple_service.dart` (`e18d157b916b`)
- `lib/services/direct_chat_service.dart` (`805ba2cfd156`)
- `lib/services/gift_service.dart` (`a12ea649d0ab`)
- `lib/services/inventory_service.dart` (`33ce80e89de2`)
- `lib/services/local_cache_service.dart` (`04ed4f731722`)
- `lib/services/moderation_service.dart` (`62bcdd8888cb`)
- `lib/services/notification_service.dart` (`535c67de9d82`)
- `lib/services/pending_registration_store.dart` (`2fab9e0c943b`)
- `lib/services/registration_validation.dart` (`6c71300e87db`)
- `lib/services/room_backend_api.dart` (`29c3379357d8`)
- `lib/services/room_service.dart` (`da6e484b6ac7`)
- `lib/services/social_service.dart` (`fbe54e7235b5`)
- `lib/services/store_service.dart` (`0ba6580ac824`)
- `lib/services/vip_service.dart` (`08bc6fff4408`)
- `lib/services/voice_service.dart` (`6b15341571dd`)
- `lib/services/wallet_service.dart` (`087337daeac2`)
- `lib/services/webrtc_audio_engine.dart` (`30229daeb563`)
- `lib/services/webrtc_signaling_service.dart` (`4cc9746a3e8a`)
- `lib/theme/room_themes.dart` (`db0f6234a2a6`)
- `lib/theme/vox_theme.dart` (`ad6228f7ee0a`)
- `lib/views/admin_dashboard_screen.dart` (`83ca158dbd67`)
- `lib/views/agency_dashboard_screen.dart` (`b91c0d0a137e`)
- `lib/views/store_screen.dart` (`31f0d51c53c8`)
- `lib/widgets/avatar_frame_widget.dart` (`4269ba3ab535`)
- `lib/widgets/chat_bubble_widget.dart` (`059a1e4e2142`)
- `lib/widgets/country_picker_sheet.dart` (`db330fa85524`)
- `lib/widgets/couple_badge_widget.dart` (`d21d99f203e0`)
- `lib/widgets/gift_bottom_sheet.dart` (`6bb6447b939d`)
- `lib/widgets/room_top_contributors_bar.dart` (`2092d4c48094`)
- `lib/widgets/vox_bottom_nav_bar.dart` (`14542041a766`)
- `test/auth_recovery_and_validation_test.dart` (`0398ca72a050`)
- `test/room_worker_migration_test.dart` (`a0e03d0779c9`)
