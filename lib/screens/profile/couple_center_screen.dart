import 'package:material_ui/material_ui.dart';
import '../../models/couple_model.dart';
import '../../services/couple_service.dart';

class CoupleCenterScreen extends StatefulWidget {
  const CoupleCenterScreen({
    super.key,
    required this.userId,
  });

  final String userId;

  @override
  State<CoupleCenterScreen> createState() => _CoupleCenterScreenState();
}

class _CoupleCenterScreenState extends State<CoupleCenterScreen> {
  final CoupleService _service = CoupleService();
  final TextEditingController _partnerUidController = TextEditingController();

  late final Stream<CoupleModel?> _coupleStream;
  Map<String, dynamic> _status = const <String, dynamic>{};
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _coupleStream = _service.streamActiveCoupleForUser(widget.userId);
    _refresh();
  }

  @override
  void dispose() {
    _partnerUidController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final status = await _service.getMyStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _invite() async {
    final target = _partnerUidController.text.trim();
    if (target.isEmpty) {
      _message('Enter the other account UID.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _service.invitePartner(target);
      _partnerUidController.clear();
      await _refresh();
      _message('CP invitation sent. The other person must accept it.');
    } catch (error) {
      _message(error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _respond(bool accept) async {
    final invite = _status['pendingInvite'];
    if (invite is! Map) return;
    final inviteId = (invite['inviteId'] ?? '').toString();
    setState(() => _busy = true);
    try {
      await _service.respondToInvitation(inviteId: inviteId, accept: accept);
      await _refresh();
      _message(accept ? 'CP connection accepted.' : 'CP invitation declined or cancelled.');
    } catch (error) {
      _message(error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _endRelationship() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF21162F),
        title: const Text('End CP relationship?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'This will unlink both accounts and remove the active CP badge.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep CP'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('End CP'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final couple = _status['couple'];
      final coupleId = couple is Map ? (couple['coupleId'] ?? '').toString() : '';
      await _service.endRelationship(coupleId);
      await _refresh();
      _message('CP relationship ended.');
    } catch (error) {
      _message(error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: const Color(0xFF21162F),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEC4899).withValues(alpha: 0.22)),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final invite = _status['pendingInvite'];
    final hasInvite = invite is Map && (invite['status'] ?? '') == 'pending';
    final isIncoming = hasInvite && (invite['invitedUserId'] ?? '') == widget.userId;

    return Scaffold(
      backgroundColor: const Color(0xFF120C1E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF21162F),
        title: const Text('Couple / CP Center', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading || _busy ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: Color(0xFFEC4899)))
            : ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  _card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.favorite_rounded, color: Color(0xFFFF5E9C), size: 26),
                            SizedBox(width: 9),
                            Text('VOX Couple Bond', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'A CP relationship starts only after both accounts agree. Either partner can end the relationship at any time.',
                          style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_error != null)
                    _card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('CP service unavailable', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          Text(_error!, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                          TextButton(onPressed: _refresh, child: const Text('Retry')),
                        ],
                      ),
                    )
                  else if (hasInvite)
                    _card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isIncoming ? 'CP invitation received' : 'CP invitation pending',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isIncoming
                                ? 'Invitation from: ' + (invite['senderUserId'] ?? '').toString()
                                : 'Waiting for: ' + (invite['invitedUserId'] ?? '').toString(),
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                          const SizedBox(height: 12),
                          if (isIncoming)
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: _busy ? null : () => _respond(false),
                                    child: const Text('Decline'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: _busy ? null : () => _respond(true),
                                    child: const Text('Accept'),
                                  ),
                                ),
                              ],
                            )
                          else
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton(
                                onPressed: _busy ? null : () => _respond(false),
                                child: const Text('Cancel Invitation'),
                              ),
                            ),
                        ],
                      ),
                    )
                  else
                    StreamBuilder<CoupleModel?>(
                      stream: _coupleStream,
                      builder: (context, snapshot) {
                        final couple = snapshot.data;
                        if (couple != null && couple.isActive) {
                          final partnerId = couple.partnerIdFor(widget.userId) ?? '';
                          final tier = couple.tierInfo;
                          return _card(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Your active CP', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Text(tier.emoji, style: const TextStyle(fontSize: 34)),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(tier.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                                          Text('CP Level ' + couple.badgeLevel.toString(), style: const TextStyle(color: Color(0xFFFF78B5), fontSize: 12)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text('Partner UID: ' + partnerId, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                                Text('Intimacy points: ' + couple.intimacyPoints.toString(), style: const TextStyle(color: Colors.white60, fontSize: 12)),
                                const SizedBox(height: 14),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton(
                                    onPressed: _busy ? null : _endRelationship,
                                    child: const Text('End CP Relationship'),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        return _card(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Create a CP connection', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                              const SizedBox(height: 8),
                              const Text(
                                'Enter the other person’s account UID and send an invitation. Their acceptance is required before CP becomes active.',
                                style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.5),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _partnerUidController,
                                style: const TextStyle(color: Colors.white),
                                decoration: const InputDecoration(
                                  labelText: 'Partner User UID',
                                  labelStyle: TextStyle(color: Colors.white60),
                                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
                                  focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFFFF5E9C))),
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: _busy ? null : _invite,
                                  icon: const Icon(Icons.favorite_rounded),
                                  label: const Text('Send CP Invitation'),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.only(top: 16),
                      child: Center(child: CircularProgressIndicator(color: Color(0xFFEC4899))),
                    ),
                ],
              ),
      ),
    );
  }
}
