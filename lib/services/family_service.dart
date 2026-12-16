import 'package:flutter/foundation.dart';

import 'room_backend_api.dart';

class FamilyMember {
  const FamilyMember({
    required this.userId,
    required this.name,
    required this.avatar,
    required this.role,
  });

  final String userId;
  final String name;
  final String avatar;
  final String role;

  factory FamilyMember.fromMap(Map<String, dynamic> map) {
    return FamilyMember(
      userId: (map['userId'] ?? '').toString(),
      name: (map['name'] ?? 'VOX Member').toString(),
      avatar: (map['avatar'] ?? '').toString(),
      role: (map['role'] ?? 'member').toString(),
    );
  }
}

class FamilySnapshot {
  const FamilySnapshot({
    this.family,
    this.members = const <FamilyMember>[],
    this.pendingInvite,
  });

  final Map<String, dynamic>? family;
  final List<FamilyMember> members;
  final Map<String, dynamic>? pendingInvite;

  bool get hasFamily => family != null && (family!['familyId'] ?? '').toString().isNotEmpty;
  bool get hasPendingInvite => pendingInvite != null;

  String get familyId => (family?['familyId'] ?? '').toString();
  String get familyName => (family?['familyName'] ?? 'VOX Family').toString();
  String get ownerUserId => (family?['ownerUserId'] ?? '').toString();

  factory FamilySnapshot.fromMap(Map<String, dynamic> map) {
    final rawFamily = map['family'];
    final family = rawFamily is Map
        ? Map<String, dynamic>.from(rawFamily)
        : null;
    final rawMembers = map['members'];
    final members = rawMembers is List
        ? rawMembers
            .whereType<Map>()
            .map((item) => FamilyMember.fromMap(Map<String, dynamic>.from(item)))
            .toList(growable: false)
        : const <FamilyMember>[];
    final rawInvite = map['pendingInvite'];
    return FamilySnapshot(
      family: family,
      members: members,
      pendingInvite: rawInvite is Map ? Map<String, dynamic>.from(rawInvite) : null,
    );
  }
}

/// Family actions are sent to the authenticated Worker. The Flutter client
/// never reads or writes /families directly; Firestore rules intentionally deny
/// direct client access to the trusted membership records.
class FamilyService {
  FamilyService({RoomBackendApi? api}) : _api = api ?? RoomBackendApi();

  final RoomBackendApi _api;

  Future<FamilySnapshot> getStatus() async {
    final result = await _api.post('/v1/family/status', const <String, dynamic>{});
    return FamilySnapshot.fromMap(result);
  }

  Future<Map<String, dynamic>> createFamily(String familyName) {
    return _api.post('/v1/family/create', <String, dynamic>{
      'familyName': familyName.trim(),
    });
  }

  Future<Map<String, dynamic>> inviteMember({
    required String familyId,
    required String inviteeUserId,
  }) {
    return _api.post('/v1/family/invite', <String, dynamic>{
      'familyId': familyId.trim(),
      'inviteeUserId': inviteeUserId.trim(),
    });
  }

  Future<Map<String, dynamic>> respondToInvite({
    required String familyId,
    required String inviteId,
    required bool accept,
  }) {
    return _api.post('/v1/family/respond', <String, dynamic>{
      'familyId': familyId.trim(),
      'inviteId': inviteId.trim(),
      'accept': accept,
    });
  }

  Future<Map<String, dynamic>> leaveFamily(String familyId) {
    return _api.post('/v1/family/leave', <String, dynamic>{
      'familyId': familyId.trim(),
    });
  }

  Future<Map<String, dynamic>> transferOwnership({
    required String familyId,
    required String newOwnerUserId,
  }) {
    return _api.post('/v1/family/transfer-owner', <String, dynamic>{
      'familyId': familyId.trim(),
      'newOwnerUserId': newOwnerUserId.trim(),
    });
  }

  Future<Map<String, dynamic>> closeFamily(String familyId) {
    return _api.post('/v1/family/close', <String, dynamic>{
      'familyId': familyId.trim(),
    });
  }

  Future<Map<String, dynamic>> removeMember({
    required String familyId,
    required String targetUserId,
  }) {
    return _api.post('/v1/family/remove-member', <String, dynamic>{
      'familyId': familyId.trim(),
      'targetUserId': targetUserId.trim(),
    });
  }

  @visibleForTesting
  RoomBackendApi get debugApi => _api;
}
