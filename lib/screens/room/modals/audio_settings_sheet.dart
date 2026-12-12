import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../providers/app_state.dart';

class AudioSettingsSheet extends StatefulWidget {
  const AudioSettingsSheet({super.key});

  @override
  State<AudioSettingsSheet> createState() => _AudioSettingsSheetState();
}

class _AudioSettingsSheetState extends State<AudioSettingsSheet> {
  bool _noiseSuppression = true;
  bool _echoCancellation = true;
  bool _stereoMode = false;
  String _audioQuality = 'HQ (48kHz Music)';

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: const BoxDecoration(
        color: Color(0xFF19112E),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune, color: Color(0xFF00E5FF), size: 24),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Stage Audio Settings',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white60),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            title: const Text('AI Noise Suppression', style: TextStyle(color: Colors.white, fontSize: 15)),
            subtitle: const Text('Filters out keyboard clicks, wind and background noise', style: TextStyle(color: Colors.white54, fontSize: 12)),
            value: _noiseSuppression,
            activeThumbColor: const Color(0xFF00E5FF),
            contentPadding: EdgeInsets.zero,
            onChanged: (val) => setState(() => _noiseSuppression = val),
          ),
          const Divider(color: Colors.white12),
          SwitchListTile(
            title: const Text('Echo Cancellation', style: TextStyle(color: Colors.white, fontSize: 15)),
            subtitle: const Text('Prevents speaker feedback loop when on loudspeaker', style: TextStyle(color: Colors.white54, fontSize: 12)),
            value: _echoCancellation,
            activeThumbColor: const Color(0xFF00E5FF),
            contentPadding: EdgeInsets.zero,
            onChanged: (val) => setState(() => _echoCancellation = val),
          ),
          const Divider(color: Colors.white12),
          SwitchListTile(
            title: const Text('Stereo Sound Output', style: TextStyle(color: Colors.white, fontSize: 15)),
            subtitle: const Text('Spatial 3D audio for music rooms and singing', style: TextStyle(color: Colors.white54, fontSize: 12)),
            value: _stereoMode,
            activeThumbColor: const Color(0xFF00E5FF),
            contentPadding: EdgeInsets.zero,
            onChanged: (val) => setState(() => _stereoMode = val),
          ),
          const Divider(color: Colors.white12),
          const SizedBox(height: 8),
          const Text('Voice Bitrate & Quality', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: ['Standard (32kbps)', 'HQ (48kHz Music)', 'Lossless Studio'].map((q) {
              final isSel = _audioQuality == q;
              return ChoiceChip(
                label: Text(q, style: TextStyle(color: isSel ? Colors.black : Colors.white70, fontSize: 12)),
                selected: isSel,
                selectedColor: const Color(0xFF00E5FF),
                backgroundColor: const Color(0xFF281C48),
                onSelected: (sel) {
                  if (sel) setState(() => _audioQuality = q);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF8A2BE2),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    backgroundColor: Color(0xFF10B981),
                    content: Text('Audio profile updated.'),
                  ),
                );
              },
              child: const Text('Apply Settings', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}
