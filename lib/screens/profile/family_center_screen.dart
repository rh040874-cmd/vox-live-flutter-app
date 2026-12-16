import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/app_state.dart';
import '../../services/family_service.dart';

class FamilyCenterScreen extends StatefulWidget {
  const FamilyCenterScreen({super.key});

  @override
  State<FamilyCenterScreen> createState() => _FamilyCenterScreenState();
}

class _FamilyCenterScreenState extends State<FamilyCenterScreen> {
  final FamilyService _service = FamilyService();
  final TextEditingController _familyNameController = TextEditingController();
  final TextEditingController _memberIdController = TextEditingController();

  FamilySnapshot _snapshot = const FamilySnapshot();
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _familyNameController.dispose();
    _memberIdController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final snapshot = await _service.getStatus();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _createFamily() async {
    final name = _familyNameController.text.trim();
    if (name.length < 2 || name.length > 40) {
      _showMessage('Family name must be 2 to 40 characters.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _service.createFamily(name);
      _familyNameController.clear();
      await _refresh();
      _showMessage('Your VOX Family has been created.');
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _inviteMember() async {
    final familyId = _snapshot.familyId;
    final targetId = _memberIdController.text.trim();
    if (familyId.isEmpty || targetId.isEmpty) {
      _showMessage('Enter the member account UID.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _service.inviteMember(
        familyId: familyId,
        inviteeUserId: targetId,
      );
      _memberIdController.clear();
      await _refresh();
      _showMessage('Family invitation sent.');
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _respondToInvite(bool accept) async {
    final invite = _snapshot.pendingInvite;
    if (invite == null) return;
    final familyId = (invite['familyId'] ?? '').toString();
    final inviteId = (invite['inviteId'] ?? '').toString();
    setState(() => _busy = true);
    try {
      await _service.respondToInvite(
        familyId: familyId,
        inviteId: inviteId,
        accept: accept,
      );
      await _refresh();
      _showMessage(accept ? 'You joined the family.' : 'Invitation declined.');
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _transferOwnership() async {
    final candidates = _snapshot.members
        .where((member) => member.userId != context.read<AppState>().currentUser.id)
        .toList(growable: false);
    if (candidates.isEmpty) {
      _showMessage('Add another member before transferring ownership.');
      return;
    }
    final selectedUid = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        title: const Text('Transfer Family Ownership', style: TextStyle(color: Colors.white)),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final member in candidates)
                ListTile(
                  leading: CircleAvatar(
                    backgroundImage: member.avatar.trim().isNotEmpty ? NetworkImage(member.avatar) : null,
                    child: member.avatar.trim().isEmpty ? const Icon(Icons.person_rounded) : null,
                  ),
                  title: Text(member.name, style: const TextStyle(color: Colors.white)),
                  subtitle: Text(member.userId, style: const TextStyle(color: Colors.white54, fontSize: 10)),
                  onTap: () => Navigator.pop(dialogContext, member.userId),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (selectedUid == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await _service.transferOwnership(
        familyId: _snapshot.familyId,
        newOwnerUserId: selectedUid,
      );
      await _refresh();
      _showMessage('Family ownership transferred.');
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _closeFamily() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        title: const Text('Close this Family?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'This will close the family and remove all members from it. This action cannot be undone.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Close Family'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _service.closeFamily(_snapshot.familyId);
      await _refresh();
      _showMessage('Family closed. All members have been unlinked.');
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leaveFamily() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        title: const Text('Leave Family?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'You will lose access to this family space.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _service.leaveFamily(_snapshot.familyId);
      await _refresh();
      _showMessage('You have left the family.');
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeMember(FamilyMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1742),
        title: const Text('Remove family member?', style: TextStyle(color: Colors.white)),
        content: Text(
          'Remove ' + member.name + ' from this family?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _service.removeMember(
        familyId: _snapshot.familyId,
        targetUserId: member.userId,
      );
      await _refresh();
      _showMessage('Member removed.');
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _panel({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1742),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white10),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppState>().currentUser;
    final isOwner = _snapshot.hasFamily && _snapshot.ownerUserId == user.id;

    return Scaffold(
      backgroundColor: const Color(0xFF0F0C20),
      appBar: AppBar(
        backgroundColor: const Color(0xFF140F2D),
        title: const Text(
          'Family Center',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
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
            ? const Center(child: CircularProgressIndicator(color: Color(0xFFE879F9)))
            : ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  _panel(
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 27,
                          backgroundColor: const Color(0xFF8A2BE2).withValues(alpha: 0.25),
                          backgroundImage: user.avatar.trim().isNotEmpty
                              ? NetworkImage(user.avatar)
                              : null,
                          child: user.avatar.trim().isEmpty
                              ? const Icon(Icons.person_rounded, color: Colors.white70)
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Your VOX Family Space',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Welcome, ' + user.name,
                                style: const TextStyle(color: Colors.white70, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.groups_rounded, color: Color(0xFFE879F9), size: 30),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_error != null)
                    _panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Family service unavailable', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          Text(_error!, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(onPressed: _refresh, child: const Text('Retry')),
                          ),
                        ],
                      ),
                    )
                  else if (_snapshot.hasPendingInvite && !_snapshot.hasFamily)
                    _panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Family invitation', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                          const SizedBox(height: 8),
                          Text(
                            'You have been invited to join ' +
                                (_snapshot.pendingInvite?['familyName'] ?? 'a VOX Family').toString(),
                            style: const TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Invited by: ' + (_snapshot.pendingInvite?['inviterUserId'] ?? '').toString(),
                            style: const TextStyle(color: Colors.white54, fontSize: 11),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _busy ? null : () => _respondToInvite(false),
                                  child: const Text('Decline'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton(
                                  onPressed: _busy ? null : () => _respondToInvite(true),
                                  child: const Text('Accept'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                  else if (!_snapshot.hasFamily)
                    _panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Create your family', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17)),
                          const SizedBox(height: 8),
                          const Text(
                            'Create a private family space and invite people you trust. A user can belong to one family at a time.',
                            style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.5),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _familyNameController,
                            maxLength: 40,
                            style: const TextStyle(color: Colors.white),
                            decoration: const InputDecoration(
                              labelText: 'Family name',
                              labelStyle: TextStyle(color: Colors.white60),
                              counterStyle: TextStyle(color: Colors.white38),
                              enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
                              focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFFE879F9))),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _busy ? null : _createFamily,
                              icon: const Icon(Icons.add_rounded),
                              label: Text(_busy ? 'Please wait…' : 'Create Family'),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    _panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_snapshot.familyName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 19)),
                          const SizedBox(height: 5),
                          Text(
                            _snapshot.members.length.toString() + ' / 20 members',
                            style: const TextStyle(color: Colors.white60, fontSize: 12),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => Clipboard.setData(ClipboardData(text: _snapshot.familyId)),
                                  icon: const Icon(Icons.copy_rounded, size: 16),
                                  label: const Text('Copy Family ID'),
                                ),
                              ),
                              if (!isOwner) ...[
                                const SizedBox(width: 9),
                                OutlinedButton(
                                  onPressed: _busy ? null : _leaveFamily,
                                  child: const Text('Leave'),
                                ),
                              ],
                            ],
                          ),
                          if (isOwner)
                            const Padding(
                              padding: EdgeInsets.only(top: 5),
                              child: Text(
                                'You are the Family Owner. Transfer ownership or close the family before leaving.',
                                style: TextStyle(color: Colors.white54, fontSize: 11),
                              ),
                            ),
                          if (isOwner && _snapshot.members.any((member) => member.userId != user.id))
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: _busy ? null : _transferOwnership,
                                  icon: const Icon(Icons.swap_horiz_rounded),
                                  label: const Text('Transfer Ownership'),
                                ),
                              ),
                            ),
                          if (isOwner)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: _busy ? null : _closeFamily,
                                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                                  label: const Text('Close Family', style: TextStyle(color: Colors.redAccent)),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (isOwner)
                      _panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Invite a member', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            const Text(
                              'Enter the other account’s Firebase User UID. The invited user must accept before joining.',
                              style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.5),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _memberIdController,
                              style: const TextStyle(color: Colors.white),
                              decoration: const InputDecoration(
                                labelText: 'Member User UID',
                                labelStyle: TextStyle(color: Colors.white60),
                                enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
                                focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFFE879F9))),
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: _busy ? null : _inviteMember,
                                icon: const Icon(Icons.person_add_alt_1_rounded),
                                label: const Text('Send Invitation'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 14),
                    _panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Family Members', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                          const SizedBox(height: 10),
                          for (final member in _snapshot.members)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundImage: member.avatar.trim().isNotEmpty ? NetworkImage(member.avatar) : null,
                                    child: member.avatar.trim().isEmpty
                                        ? const Icon(Icons.person_rounded, color: Colors.white70)
                                        : null,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(member.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                                        Text(member.role.toUpperCase(), style: const TextStyle(color: Color(0xFFE879F9), fontSize: 10)),
                                      ],
                                    ),
                                  ),
                                  if (isOwner && member.userId != user.id)
                                    IconButton(
                                      tooltip: 'Remove member',
                                      onPressed: _busy ? null : () => _removeMember(member),
                                      icon: const Icon(Icons.person_remove_alt_1_rounded, color: Colors.redAccent),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.only(top: 16),
                      child: Center(child: CircularProgressIndicator(color: Color(0xFFE879F9))),
                    ),
                ],
              ),
      ),
    );
  }
}
