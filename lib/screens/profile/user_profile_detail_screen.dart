import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../data/iso_countries.dart';
import '../../providers/app_state.dart';
import '../../services/media_upload_service.dart';
import '../../services/social_service.dart';
import '../../models/user_model.dart';
import '../../theme/vox_theme.dart';
import '../modals/report_modal_sheet.dart';
import '../modals/block_confirm_dialog.dart';
import '../modals/admin_moderation_sheet.dart';
import 'outfit_store_sheet.dart';
import 'social_connections_screen.dart';
import '../../widgets/avatar_frame_widget.dart';
import '../../widgets/country_picker_sheet.dart';
import '../../widgets/couple_badge_widget.dart';
import '../../views/agency_dashboard_screen.dart';
import '../../views/admin_dashboard_screen.dart';

/// VOX LIVE Full Profile Detail Screen
/// Features:
/// 1. Header & Cover Section with Avatar, Frame option, Name, ID copy, Gender/Age badge
/// 2. Profile Settings & Edit Dialog (Name change & Picture change)
/// 3. Levels & Badges (Level 6 & Level 3, Active Days counter, Owner Special Badges)
/// 4. Stats Section (Friends, Following, Followers)
/// 5. Cards: Support Card, Guardian Card, My CP, Agency, Gift Wall, Moments, Voice Room Activity
class UserProfileDetailScreen extends StatefulWidget {
  final UserModel? user;
  final bool isCurrentUser;

  const UserProfileDetailScreen({
    super.key,
    this.user,
    this.isCurrentUser = true,
  });

  @override
  State<UserProfileDetailScreen> createState() => _UserProfileDetailScreenState();
}

class _UserProfileDetailScreenState extends State<UserProfileDetailScreen> {
  void _copyNumericId(String id) {
    Clipboard.setData(ClipboardData(text: id));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E1438),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 18),
            const SizedBox(width: 8),
            Text('ID #$id copied to clipboard! 📋', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  void _showEditProfileDialog(BuildContext context, AppState appState) {
    final nameController = TextEditingController(text: appState.currentUser.name);
    final bioController = TextEditingController(text: appState.currentUser.bio);
    String selectedAvatar = appState.currentUser.avatar;
    String? pendingAvatarUploadUrl;
    bool isUploadingPicture = false;
    bool isSavingProfile = false;
    int selectedAge = appState.currentUser.age;
    String selectedGender = appState.currentUser.gender;
    IsoCountry? selectedCountry = appState.currentUser.countryCode != null
        ? IsoCountries.findByCode(appState.currentUser.countryCode!)
        : null;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: const Color(0xFF140F2D),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => PopScope(
          canPop: !isUploadingPicture && !isSavingProfile,
          child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.edit_note_rounded, color: Color(0xFFF59E0B)),
                        SizedBox(width: 8),
                        Text('Edit Profile & Settings', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white54),
                      onPressed: (isUploadingPicture || isSavingProfile)
                          ? null
                          : () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Upload a personal profile picture; preset avatars are removed.
                const Text(
                  'Profile Picture:',
                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1742),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: const Color(0xFF34245C),
                        backgroundImage: selectedAvatar.trim().isNotEmpty
                            ? NetworkImage(selectedAvatar)
                            : null,
                        child: selectedAvatar.trim().isEmpty
                            ? const Icon(Icons.person_rounded, color: Colors.white70, size: 30)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text('Upload from Gallery', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                            SizedBox(height: 3),
                            Text('JPG, PNG or WEBP · up to 8 MB', style: TextStyle(color: Colors.white54, fontSize: 10)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: isUploadingPicture
                            ? null
                            : () async {
                                setModalState(() => isUploadingPicture = true);
                                try {
                                  final imageUrl = await MediaUploadService().pickAndUploadImage(
                                    uid: appState.currentUser.id,
                                    folder: 'profile',
                                  );
                                  if (imageUrl != null) {
                                    final previousPendingUrl = pendingAvatarUploadUrl;
                                    pendingAvatarUploadUrl = imageUrl;
                                    setModalState(() => selectedAvatar = imageUrl);
                                    if (previousPendingUrl != null) {
                                      try {
                                        await MediaUploadService().deleteUploadedImageIfOwned(
                                          uid: appState.currentUser.id,
                                          folder: 'profile',
                                          downloadUrl: previousPendingUrl,
                                        );
                                      } catch (cleanupError) {
                                        debugPrint('[Profile] Previous temporary avatar cleanup failed: $cleanupError');
                                      }
                                    }
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(e.toString().replaceAll('Exception: ', '')),
                                        backgroundColor: const Color(0xFFEF4444),
                                      ),
                                    );
                                  }
                                } finally {
                                  if (ctx.mounted) {
                                    setModalState(() => isUploadingPicture = false);
                                  }
                                }
                              },
                        icon: isUploadingPicture
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.upload_rounded, size: 16),
                        label: const Text('Upload', style: TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Name TextField
                const Text('User Name:', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1742),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: TextField(
                    controller: nameController,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: const InputDecoration(border: InputBorder.none),
                  ),
                ),
                const SizedBox(height: 14),

                // Bio TextField
                const Text('Bio / Signature:', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1742),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: TextField(
                    controller: bioController,
                    maxLines: 2,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: const InputDecoration(border: InputBorder.none),
                  ),
                ),
                const SizedBox(height: 14),

                // Gender & Age Selectors
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Gender:', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              ChoiceChip(
                                label: const Text('♂ Male', style: TextStyle(fontSize: 11)),
                                selected: selectedGender == 'male',
                                selectedColor: const Color(0xFF00E5FF),
                                onSelected: (_) => setModalState(() => selectedGender = 'male'),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('♀ Female', style: TextStyle(fontSize: 11)),
                                selected: selectedGender == 'female',
                                selectedColor: const Color(0xFFFF2E93),
                                onSelected: (_) => setModalState(() => selectedGender = 'female'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Age: $selectedAge', style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12, fontWeight: FontWeight.bold)),
                          Slider(
                            value: selectedAge.toDouble(),
                            min: 16,
                            max: 60,
                            activeColor: const Color(0xFFF59E0B),
                            onChanged: (val) => setModalState(() => selectedAge = val.toInt()),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Country / Region Picker
                const Text('Country / Region:', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () async {
                    final picked = await CountryPickerSheet.show(
                      ctx,
                      selectedCode: selectedCountry?.code,
                      allowWorldwide: false,
                      title: 'Select Country / Region',
                    );
                    if (picked != null) {
                      setModalState(() => selectedCountry = picked);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1742),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selectedCountry != null
                            ? const Color(0xFF00E5FF).withValues(alpha: 0.5)
                            : Colors.white12,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.public_rounded, color: Color(0xFF00E5FF), size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            selectedCountry != null
                                ? '${selectedCountry!.flagEmoji} ${selectedCountry!.name} (${selectedCountry!.code})'
                                : 'Not specified — Tap to select country',
                            style: TextStyle(
                              color: selectedCountry != null ? Colors.white : Colors.white54,
                              fontSize: 13,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white54, size: 18),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Save Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8A2BE2),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: (isUploadingPicture || isSavingProfile)
                        ? null
                        : () async {
                            setModalState(() => isSavingProfile = true);
                            try {
                              await appState.updateProfile(
                                name: nameController.text.trim(),
                                bio: bioController.text.trim(),
                                avatar: selectedAvatar,
                                gender: selectedGender,
                                age: selectedAge,
                                countryCode: selectedCountry?.code,
                              );
                              // Firestore now references this uploaded image.
                              pendingAvatarUploadUrl = null;
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Profile updated successfully! ✨')),
                                );
                              }
                            } catch (error) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(error.toString().replaceAll('Exception: ', '')),
                                    backgroundColor: const Color(0xFFEF4444),
                                  ),
                                );
                              }
                            } finally {
                              if (ctx.mounted) {
                                setModalState(() => isSavingProfile = false);
                              }
                            }
                          },
                    child: isSavingProfile
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save Profile Changes', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
          ),
        ),
    ).whenComplete(() async {
      final uncommittedUrl = pendingAvatarUploadUrl;
      pendingAvatarUploadUrl = null;
      if (uncommittedUrl != null) {
        try {
          await MediaUploadService().deleteUploadedImageIfOwned(
            uid: appState.currentUser.id,
            folder: 'profile',
            downloadUrl: uncommittedUrl,
          );
        } catch (error) {
          debugPrint('[Profile] Uncommitted avatar cleanup failed: $error');
        }
      }
      nameController.dispose();
      bioController.dispose();
    });
  }

  void _showAssignBadgeModal(BuildContext context, AppState appState) {
    UserModel targetUser = appState.allUsers[0];
    SpecialBadge selectedBadge = AppState.availableSpecialBadges[0];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF140F2D),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Icon(Icons.verified_user_rounded, color: Color(0xFFF59E0B)),
                  SizedBox(width: 8),
                  Text('Assign Special Owner Badge', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Only platform owner Rana Husnain has privilege to grant or assign these rare honorary badges.',
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
              ),
              const SizedBox(height: 14),

              // Target User
              const Text('Select User:', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              DropdownButton<UserModel>(
                value: targetUser,
                isExpanded: true,
                dropdownColor: const Color(0xFF1B1438),
                items: [appState.currentUser, ...appState.allUsers].map((u) {
                  return DropdownMenuItem(
                    value: u,
                    child: Text('${u.name} (#${u.numericId}) ${u.isOwner ? "👑" : ""}', style: const TextStyle(color: Colors.white)),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setModalState(() => targetUser = val);
                },
              ),
              const SizedBox(height: 14),

              // Badge Selection
              const Text('Select Rare Badge:', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Column(
                children: AppState.availableSpecialBadges.map((badge) {
                  final isSel = selectedBadge.id == badge.id;
                  return GestureDetector(
                    onTap: () => setModalState(() => selectedBadge = badge),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSel ? const Color(0xFF2A1B54) : const Color(0xFF1E1742),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: isSel ? const Color(0xFFF59E0B) : Colors.white12, width: isSel ? 1.5 : 1),
                      ),
                      child: Row(
                        children: [
                          Text(badge.icon, style: const TextStyle(fontSize: 22)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(badge.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                                Text(badge.description, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10)),
                              ],
                            ),
                          ),
                          if (isSel) const Icon(Icons.check_circle_rounded, color: Color(0xFFF59E0B), size: 18),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // Confirm Grant Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () {
                    appState.grantSpecialBadge(targetUser: targetUser, badge: selectedBadge);
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Granted ${selectedBadge.name} ${selectedBadge.icon} to ${targetUser.name}!')),
                    );
                  },
                  child: const Text('Confirm Badge Assignment', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showOutfitStore(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const FlutterOutfitStoreSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final user = widget.isCurrentUser ? appState.currentUser : (widget.user ?? appState.currentUser);
    final hasRegisteredAgency = user.hasVerifiedAgency;

    return Scaffold(
      backgroundColor: VoxTheme.backgroundStart,
      body: Container(
        decoration: const BoxDecoration(
          gradient: VoxTheme.backgroundGradient,
        ),
        child: CustomScrollView(
          slivers: [
            // =========================================================================
            // 1. HEADER & COVER SECTION: Cover Image, Back & Edit Buttons
            // =========================================================================
            SliverAppBar(
              expandedHeight: 220,
              pinned: true,
              backgroundColor: const Color(0xFF0F0C20),
              leading: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Icon(Icons.arrow_back_ios_new_rounded, size: 16, color: Colors.white),
                ),
              ),
              actions: [
                if (widget.isCurrentUser) ...[
                  if (appState.currentUser.isOwner ||
                      ['admin', 'superadmin', 'super_admin']
                          .contains(appState.currentUser.role.toLowerCase())) ...[
                    IconButton(
                      icon: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          color: Color(0xFF8A2BE2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.admin_panel_settings_rounded, color: Colors.white, size: 18),
                      ),
                      tooltip: 'Admin Control Center',
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
                        );
                      },
                    ),
                    IconButton(
                      icon: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          color: Color(0xFFEF4444),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.security_rounded, color: Colors.white, size: 18),
                      ),
                      tooltip: 'Moderation Center',
                      onPressed: () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (ctx) => const AdminModerationSheet(),
                        );
                      },
                    ),
                  ],
                  IconButton(
                    icon: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: Colors.black45,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.edit_rounded, color: Colors.white, size: 18),
                    ),
                    onPressed: () => _showEditProfileDialog(context, appState),
                  ),
                ],
                IconButton(
                  icon: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: Colors.black45,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.share_rounded, color: Colors.white, size: 18),
                  ),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Profile link copied for sharing! 🔗')),
                    );
                  },
                ),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(user.coverImage, fit: BoxFit.cover),
                    // Dark Gradient Sweep
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.5),
                            const Color(0xFF0F0C20),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // =========================================================================
            // MAIN BODY: Profile Card, Avatar Frame, Badges, Stats & Content Sections
            // =========================================================================
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(
                  children: [
                    // Avatar & Identification Header
                    Transform.translate(
                      offset: const Offset(0, -40),
                      child: Column(
                        children: [
                          // Circular Profile Picture with Avatar Frame
                          Stack(
                            alignment: Alignment.center,
                            clipBehavior: Clip.none,
                            children: [
                              // Server-backed AvatarFrameWidget across Public Profile
                              AvatarFrameWidget(
                                avatarUrl: user.avatar,
                                frameId: user.avatarFrame,
                                size: 80,
                                showBadge: user.isOwner,
                              ),

                              // Quick Frame Change Shortcut Button
                              Positioned(
                                bottom: -4,
                                right: -4,
                                child: GestureDetector(
                                  onTap: () => _showOutfitStore(context),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF8A2BE2),
                                      shape: BoxShape.circle,
                                      boxShadow: [BoxShadow(color: Colors.black45, blurRadius: 4)],
                                    ),
                                    child: const Icon(Icons.checkroom_rounded, color: Colors.white, size: 14),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 10),

                          // Name, Verification & Live Couple Status Badge
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Text(
                                user.name,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18),
                              ),
                              if (user.isOwner)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF59E0B),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text('OWNER', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 8)),
                                ),
                              CoupleBadgeWidget(
                                userId: user.id,
                                fallbackLevel: user.cpLevel,
                              ),
                            ],
                          ),

                          const SizedBox(height: 6),

                          // Numeric ID (with interactive Copy button) & Gender/Age badge
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              GestureDetector(
                                onTap: () => _copyNumericId(user.numericId),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E1742),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.white12),
                                  ),
                                  child: Row(
                                    children: [
                                      Text(
                                        'ID: ${user.numericId}',
                                        style: const TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.bold, fontSize: 11),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.copy_rounded, color: Colors.white70, size: 11),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),

                              // Gender & Age Badge
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: user.gender == 'male' ? const Color(0xFF0284C7) : const Color(0xFFDB2777),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      user.gender == 'male' ? Icons.male_rounded : Icons.female_rounded,
                                      color: Colors.white,
                                      size: 12,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      '${user.age}',
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10),
                                    ),
                                  ],
                                ),
                              ),

                              if (user.resolvedCountry.isKnown) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E1742),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.white12),
                                  ),
                                  child: Text(
                                    '${user.resolvedCountry.flag} ${user.resolvedCountry.name}',
                                    style: const TextStyle(
                                      color: Color(0xFF00E5FF),
                                      fontWeight: FontWeight.w600,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),

                          const SizedBox(height: 8),

                          // Bio
                          Text(
                            user.bio,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                          ),

                          if (!widget.isCurrentUser) ...[
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: appState.isFollowing(user.id)
                                        ? const Color(0xFF281C48)
                                        : const Color(0xFFFF2E93),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  ),
                                  icon: Icon(
                                    appState.isFollowing(user.id) ? Icons.check : Icons.person_add,
                                    size: 16,
                                  ),
                                  label: Text(
                                    appState.isFollowing(user.id) ? 'Following' : 'Follow',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                  ),
                                  onPressed: () async {
                                    await appState.toggleFollowUser(user.id, user.name);
                                  },
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(Icons.shield_outlined, color: Colors.white54, size: 20),
                                  tooltip: 'Report User',
                                  onPressed: () {
                                    showModalBottomSheet(
                                      context: context,
                                      isScrollControlled: true,
                                      backgroundColor: Colors.transparent,
                                      builder: (_) => ReportModalSheet(
                                        targetType: 'user',
                                        targetId: user.id,
                                        targetName: user.name,
                                      ),
                                    );
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.block, color: Colors.white54, size: 20),
                                  tooltip: 'Block User',
                                  onPressed: () {
                                    showDialog(
                                      context: context,
                                      builder: (_) => BlockConfirmDialog(
                                        targetUserId: user.id,
                                        targetUserName: user.name,
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                    Transform.translate(
                      offset: const Offset(0, -20),
                      child: Column(
                        children: [
                          // =========================================================================
                          // 2. LEVELS & BADGES: Dual Levels, Active Days & Owner-Granted Badges
                          // =========================================================================
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF140F2D),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white12),
                            ),
                            child: Column(
                              children: [
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    // Wealth / Giver Level
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF59E0B).withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.5)),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.workspace_premium_rounded, color: Color(0xFFF59E0B), size: 14),
                                          const SizedBox(width: 4),
                                          Text('Wealth Lv. ${user.level}', style: const TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.bold, fontSize: 11)),
                                        ],
                                      ),
                                    ),

                                    // Charm / Broadcaster Level 3
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF8A2BE2).withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: const Color(0xFF8A2BE2).withValues(alpha: 0.5)),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.mic_rounded, color: Color(0xFFC084FC), size: 14),
                                          const SizedBox(width: 4),
                                          Text('Charm Lv. ${user.charmLevel}', style: const TextStyle(color: Color(0xFFC084FC), fontWeight: FontWeight.bold, fontSize: 11)),
                                        ],
                                      ),
                                    ),

                                    // Active Days Counter
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFF2E93).withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: const Color(0xFFFF2E93).withValues(alpha: 0.5)),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.local_fire_department_rounded, color: Color(0xFFFF2E93), size: 14),
                                          const SizedBox(width: 4),
                                          Text('${user.activeDays} Days', style: const TextStyle(color: Color(0xFFFF2E93), fontWeight: FontWeight.bold, fontSize: 11)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 12),
                                const Divider(color: Colors.white10, height: 1),
                                const SizedBox(height: 10),

                                // Special Owner-Granted Badges Row
                                Row(
                                  children: [
                                    const Icon(Icons.verified_rounded, color: Color(0xFFF59E0B), size: 16),
                                    const SizedBox(width: 6),
                                    const Text(
                                      'Owner-Granted Badges:',
                                      style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                    const Spacer(),
                                    if (appState.currentUser.isOwner)
                                      GestureDetector(
                                        onTap: () => _showAssignBadgeModal(context, appState),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF8A2BE2),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: const Text('Assign Badge +', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),

                                // Badges Display Chips
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: user.specialBadges.map((badge) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: badge.color.withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: badge.color.withValues(alpha: 0.6)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(badge.icon, style: const TextStyle(fontSize: 13)),
                                          const SizedBox(width: 4),
                                          Text(badge.name, style: TextStyle(color: badge.color, fontSize: 10, fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 12),

                          // =========================================================================
                          // 3. STATS SECTION: Friends, Following, Followers Counts
                          // =========================================================================
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF140F2D),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                SocialStatButton(socialService: appState.socialService, userId: user.id, label: 'Friends', type: SocialConnectionType.friends, initialCount: user.friendsCount),
                                Container(width: 1, height: 24, color: Colors.white10),
                                SocialStatButton(socialService: appState.socialService, userId: user.id, label: 'Following', type: SocialConnectionType.following, initialCount: user.followingCount),
                                Container(width: 1, height: 24, color: Colors.white10),
                                SocialStatButton(socialService: appState.socialService, userId: user.id, label: 'Followers', type: SocialConnectionType.followers, initialCount: user.followersCount),
                              ],
                            ),
                          ),

                          const SizedBox(height: 12),

                          // =========================================================================
                          // 4. CARDS & SECTIONS: Support, Guardian, My CP, Agency
                          // =========================================================================
                          // Support & Guardian Dual Cards
                          Row(
                            children: [
                              // Support Card
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF140F2D),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: Colors.white10),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: const [
                                          Icon(Icons.military_tech_rounded, color: Color(0xFFF59E0B), size: 16),
                                          SizedBox(width: 4),
                                          Text('Support Card', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11)),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          CircleAvatar(radius: 14, backgroundImage: NetworkImage(user.topSupporterAvatar)),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(user.topSupporterName, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), maxLines: 1),
                                                Text('🪙 850K', style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 9)),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),

                              // Guardian Card
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF140F2D),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: Colors.white10),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: const [
                                          Icon(Icons.shield_rounded, color: Color(0xFF00E5FF), size: 16),
                                          SizedBox(width: 4),
                                          Text('Guardian Card', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11)),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          CircleAvatar(radius: 14, backgroundImage: NetworkImage(user.guardianAvatar)),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(user.guardianName, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold), maxLines: 1),
                                                Text('${user.guardianDaysRemaining} Days left', style: const TextStyle(color: Color(0xFF00E5FF), fontSize: 9)),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 10),

                          // My CP Section Card
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: const LinearGradient(
                                colors: [Color(0xFF38152B), Color(0xFF1E1438)],
                              ),
                              border: Border.all(color: const Color(0xFFFF2E93).withValues(alpha: 0.4)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFF2E93),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 22),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          const Text('My CP Space', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                                          CoupleBadgeWidget(
                                            userId: user.id,
                                            fallbackLevel: user.cpLevel,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Partner: ${user.cpPartnerName} · Together ${user.cpDays} Days 💖',
                                        style: const TextStyle(color: Color(0xFFF9A8D4), fontSize: 10),
                                      ),
                                    ],
                                  ),
                                ),
                                CircleAvatar(radius: 16, backgroundImage: NetworkImage(user.cpPartnerAvatar)),
                              ],
                            ),
                          ),

                          const SizedBox(height: 10),

                          // Agency Card
                          GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AgencyDashboardScreen(
                                    agencyId: hasRegisteredAgency ? user.agencyId : null,
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF140F2D),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: Colors.white10),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.corporate_fare_rounded, color: Color(0xFF10B981), size: 24),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          hasRegisteredAgency
                                              ? user.agencyName!.trim()
                                              : 'No Verified Agency Linked',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                        Text(
                                          hasRegisteredAgency
                                              ? 'Tap to open Agency Commission Dashboard'
                                              : 'Open to check or create an agency',
                                          style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 9),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    hasRegisteredAgency
                                        ? Icons.verified_rounded
                                        : Icons.arrow_forward_ios_rounded,
                                    color: hasRegisteredAgency
                                        ? const Color(0xFF10B981)
                                        : const Color(0xFF94A3B8),
                                    size: hasRegisteredAgency ? 18 : 14,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 12),

                          // =========================================================================
                          // 5. GIFT WALL SECTION: Items and Quantities
                          // =========================================================================
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF140F2D),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: const [
                                    Text('Gift Wall (Collected Treasures)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                                    Icon(Icons.card_giftcard_rounded, color: Color(0xFFF59E0B), size: 16),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    crossAxisSpacing: 8,
                                    mainAxisSpacing: 8,
                                    childAspectRatio: 1.6,
                                  ),
                                  itemCount: user.giftWall.length,
                                  itemBuilder: (ctx, index) {
                                    final entry = user.giftWall.entries.elementAt(index);
                                    return Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1E1742),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: Colors.white10),
                                      ),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(entry.key, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold), maxLines: 1),
                                          const SizedBox(height: 2),
                                          Text('x${entry.value}', style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 10, fontWeight: FontWeight.w900)),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 12),

                          // =========================================================================
                          // 6. VOICE ROOM ACTIVITY & MOMENTS CARD
                          // =========================================================================
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF140F2D),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: const [
                                    Icon(Icons.graphic_eq_rounded, color: Color(0xFF00E5FF), size: 18),
                                    SizedBox(width: 8),
                                    Text('Voice Room Activity & Moments', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E1742),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.radio_rounded, color: Color(0xFF8A2BE2), size: 24),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: const [
                                            Text('Rana Husnain\'s Sovereign Lounge', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11)),
                                            Text('Last Live: 2 hours ago · 1,842 listeners', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 9)),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF10B981),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: const Text('Open Room', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 30),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

}
