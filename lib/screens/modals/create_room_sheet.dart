import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../data/iso_countries.dart';
import '../../providers/app_state.dart';
import '../../models/room_model.dart';
import '../../theme/vox_theme.dart';
import '../../widgets/country_picker_sheet.dart';
import '../../services/media_upload_service.dart';

class CreateRoomSheet extends StatefulWidget {
  final Function(RoomModel) onRoomCreated;

  const CreateRoomSheet({
    super.key,
    required this.onRoomCreated,
  });

  @override
  State<CreateRoomSheet> createState() => _CreateRoomSheetState();
}

class _CreateRoomSheetState extends State<CreateRoomSheet> {
  final TextEditingController _titleController = TextEditingController();
  String _selectedCategory = 'Music Jam';
  String _selectedTheme = 'midnight-club';
  String _selectedRoomMode = 'Public';
  IsoCountry? _selectedCountry;
  bool _countryInitialized = false;
  bool _isCreating = false;
  bool _isUploadingRoomImage = false;
  bool _roomImagePersisted = false;
  int _selectedSeatCount = 10;
  String? _selectedRoomImageUrl;
  String? _roomImageOwnerUid;

  // PIN locking is a separate action after room creation; never create a locked room without a PIN.
  static const List<String> _roomModes = [
    'Public',
    'Private',
    'VIP Only',
  ];

  final List<String> _categories = const [
    'Music Jam',
    'Late Night Talk',
    'Gaming & Anime',
    'ASMR & Chill',
    'PK Battle',
    'Dating & CP Space',
  ];

  final List<Map<String, String>> _themes = const [
    {'id': 'midnight-club', 'name': 'Midnight Club 🌌'},
    {'id': 'golden-stage', 'name': 'Golden Sovereign 👑'},
    {'id': 'cyber-neon', 'name': 'Cyber Neon ⚡'},
    {'id': 'purple-haze', 'name': 'Purple Haze 💜'},
    {'id': 'emerald-lounge', 'name': 'Emerald Lounge 🌿'},
    {'id': 'ruby-palace', 'name': 'Ruby Palace 💎'},
  ];

  @override
  void dispose() {
    final uploadedUrl = _selectedRoomImageUrl;
    final ownerUid = _roomImageOwnerUid;
    if (uploadedUrl != null && ownerUid != null && !_roomImagePersisted) {
      unawaited(
        MediaUploadService()
            .deleteUploadedImageIfOwned(
              uid: ownerUid,
              folder: 'room-covers',
              downloadUrl: uploadedUrl,
            )
            .catchError((Object error) {
          debugPrint('[CreateRoomSheet] Uncommitted room cover cleanup failed: $error');
        }),
      );
    }
    _titleController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_countryInitialized) {
      _countryInitialized = true;
      final userCode = context.read<AppState>().currentUser.countryCode;
      if (userCode != null && userCode.isNotEmpty) {
        _selectedCountry = IsoCountries.findByCode(userCode);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();

    return PopScope(
      canPop: !_isCreating && !_isUploadingRoomImage,
      child: Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF140F2D),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: Color(0xFF8A2BE2), width: 1.5)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.mic_external_on_rounded, color: Color(0xFF00E5FF)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Start Live Audio Stage',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF10B981)),
                  ),
                  child: const Text('FREE HOSTING', style: TextStyle(color: Color(0xFF10B981), fontSize: 9, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Host as ${appState.currentUser.name} (#${appState.currentUser.numericId})',
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
            const SizedBox(height: 16),

            // Room Title Input
            const Text('Room Title', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1742),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
              ),
              child: TextField(
                controller: _titleController,
                enabled: !_isCreating,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  hintText: '${appState.currentUser.name}\'s VIP Voice Party 🎸',
                  hintStyle: const TextStyle(color: Colors.white30, fontSize: 13),
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Optional custom room cover image.
            const Text('Room Picture (Optional)', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1742),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: _selectedRoomImageUrl == null
                          ? const ColoredBox(
                              color: Color(0xFF34245C),
                              child: Icon(Icons.add_photo_alternate_rounded, color: Colors.white54, size: 26),
                            )
                          : Image.network(_selectedRoomImageUrl!, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('Choose a cover picture for your room. It will appear in the room list.', style: TextStyle(color: Colors.white60, fontSize: 10)),
                  ),
                  OutlinedButton.icon(
                    onPressed: (_isCreating || _isUploadingRoomImage)
                        ? null
                        : () async {
                            setState(() => _isUploadingRoomImage = true);
                            try {
                              final url = await MediaUploadService().pickAndUploadImage(
                                uid: appState.currentUser.id,
                                folder: 'room-covers',
                              );
                              if (url != null && mounted) {
                                final previousUrl = _selectedRoomImageUrl;
                                 final ownerUid = appState.currentUser.id;
                                 setState(() {
                                   _selectedRoomImageUrl = url;
                                   _roomImageOwnerUid = ownerUid;
                                   _roomImagePersisted = false;
                                 });
                                 if (previousUrl != null) {
                                   try {
                                     await MediaUploadService().deleteUploadedImageIfOwned(
                                       uid: ownerUid,
                                       folder: 'room-covers',
                                       downloadUrl: previousUrl,
                                     );
                                   } catch (cleanupError) {
                                     debugPrint('[CreateRoomSheet] Previous room cover cleanup failed: $cleanupError');
                                   }
                                 }
                              }
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: const Color(0xFFEF4444)),
                                );
                              }
                            } finally {
                              if (mounted) setState(() => _isUploadingRoomImage = false);
                            }
                          },
                    icon: _isUploadingRoomImage
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.upload_rounded, size: 15),
                    label: const Text('Upload', style: TextStyle(fontSize: 10)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Room Category Selection
            const Text('Audio Category', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _categories.map((cat) {
                final isSel = _selectedCategory == cat;
                return GestureDetector(
                  onTap: _isCreating ? null : () => setState(() => _selectedCategory = cat),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSel ? VoxTheme.primaryPurple : const Color(0xFF1E1742),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isSel ? const Color(0xFF00E5FF) : Colors.white12),
                    ),
                    child: Text(
                      cat,
                      style: TextStyle(
                        color: isSel ? Colors.white : Colors.white70,
                        fontSize: 11,
                        fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Theme Atmosphere Selection
            const Text('Stage Atmosphere & Lighting', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _themes.map((th) {
                final isSel = _selectedTheme == th['id'];
                return GestureDetector(
                  onTap: _isCreating ? null : () => setState(() => _selectedTheme = th['id']!),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSel ? const Color(0xFF8A2BE2) : const Color(0xFF1E1742),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isSel ? const Color(0xFFF59E0B) : Colors.white12),
                    ),
                    child: Text(
                      th['name']!,
                      style: TextStyle(
                        color: isSel ? Colors.white : Colors.white70,
                        fontSize: 11,
                        fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Room Mode Selection
            const Text('Room Access Mode', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _roomModes.map((mode) {
                final isSel = _selectedRoomMode == mode;
                return GestureDetector(
                  onTap: _isCreating ? null : () => setState(() => _selectedRoomMode = mode),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSel ? const Color(0xFF00E5FF).withValues(alpha: 0.22) : const Color(0xFF1E1742),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: isSel ? const Color(0xFF00E5FF) : Colors.white12),
                    ),
                    child: Text(
                      mode,
                      style: TextStyle(
                        color: isSel ? const Color(0xFF00E5FF) : Colors.white70,
                        fontSize: 11,
                        fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Select the room's persistent stage size.
            const Text('Seat Mode', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [10, 15, 20].map((count) {
                final selected = _selectedSeatCount == count;
                return ChoiceChip(
                  label: Text('$count Seats'),
                  selected: selected,
                  onSelected: _isCreating ? null : (_) => setState(() => _selectedSeatCount = count),
                  selectedColor: const Color(0xFF8A2BE2),
                  labelStyle: TextStyle(color: selected ? Colors.white : Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                  backgroundColor: const Color(0xFF1E1742),
                  side: BorderSide(color: selected ? const Color(0xFF00E5FF) : Colors.white12),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Room Country Selector (ISO-3166-1 alpha-2, not ALL)
            const Text('Room Country / Region', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _isCreating
                  ? null
                  : () async {
                      final picked = await CountryPickerSheet.show(
                        context,
                        selectedCode: _selectedCountry?.code,
                        allowWorldwide: false,
                        title: 'Select Room Country',
                      );
                      if (picked != null && mounted) {
                        setState(() => _selectedCountry = picked);
                      }
                    },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1742),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _selectedCountry != null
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
                        _selectedCountry != null
                            ? '${_selectedCountry!.flagEmoji} ${_selectedCountry!.name} (${_selectedCountry!.code})'
                            : 'Select Room Country (Optional)',
                        style: TextStyle(
                          color: _selectedCountry != null ? Colors.white : Colors.white54,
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
            const SizedBox(height: 24),

            // Launch Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF8A2BE2),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 8,
                  shadowColor: const Color(0xFF8A2BE2).withValues(alpha: 0.5),
                ),
                onPressed: (_isCreating || _isUploadingRoomImage) ? null : () async {
                  setState(() => _isCreating = true);
                  try {
                    final newRoom = await appState.createRoom(
                      title: _titleController.text.trim().isEmpty
                          ? '${appState.currentUser.name}\'s VIP Voice Party 🎸'
                          : _titleController.text.trim(),
                      category: _selectedCategory,
                      theme: _selectedTheme,
                      roomMode: _selectedRoomMode,
                      countryCode: _selectedCountry?.code,
                      seatCount: _selectedSeatCount,
                      thumbnailUrl: _selectedRoomImageUrl,
                    );
                    final messenger = ScaffoldMessenger.of(context);
                    final unsupported = <String>[];
                    if (newRoom.seatCount != _selectedSeatCount) {
                      unsupported.add('Seat Mode was created with ${newRoom.seatCount} seats by the current room server');
                    }
                    if (_selectedRoomImageUrl != null) {
                      if (newRoom.thumbnail == _selectedRoomImageUrl) {
                        _roomImagePersisted = true;
                      } else {
                        unsupported.add('the uploaded room picture was not saved by the current room server');
                        final uploadedUrl = _selectedRoomImageUrl!;
                        _selectedRoomImageUrl = null;
                        try {
                          await MediaUploadService().deleteUploadedImageIfOwned(
                            uid: _roomImageOwnerUid ?? appState.currentUser.id,
                            folder: 'room-covers',
                            downloadUrl: uploadedUrl,
                          );
                        } catch (cleanupError) {
                          debugPrint('[CreateRoomSheet] Uncommitted room cover cleanup failed: $cleanupError');
                        }
                      }
                    }
                    if (mounted) {
                      Navigator.pop(context);
                      widget.onRoomCreated(newRoom);
                      if (unsupported.isNotEmpty) {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(unsupported.join('; ')),
                            backgroundColor: const Color(0xFFB45309),
                            duration: const Duration(seconds: 6),
                          ),
                        );
                      }
                    }
                  } catch (e) {
                    if (mounted) {
                      setState(() => _isCreating = false);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            e.toString().replaceAll('Exception: ', ''),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          backgroundColor: const Color(0xFFEF4444),
                          duration: const Duration(seconds: 4),
                        ),
                      );
                    }
                  }
                },
                child: _isCreating
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22),
                          SizedBox(width: 8),
                          Text(
                            'Go Live On Voice Stage',
                            style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
