import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/agency_model.dart';
import '../providers/app_state.dart';
import '../theme/vox_theme.dart';

/// Join/create entry point shown when the signed-in user is not already
/// linked to a Host Agency. Agency owners continue to use the dashboard.
class HostCenterApplication extends StatefulWidget {
  final AppState appState;

  const HostCenterApplication({super.key, required this.appState});

  @override
  State<HostCenterApplication> createState() => _HostCenterApplicationState();
}

class _HostCenterApplicationState extends State<HostCenterApplication> {
  final _agencyIdController = TextEditingController();
  final _phoneController = TextEditingController();
  final _agencyNameController = TextEditingController();
  final _bdIdController = TextEditingController();
  bool _joining = false;
  bool _creating = false;
  String? _createdAgencyId;

  @override
  void dispose() {
    _agencyIdController.dispose();
    _phoneController.dispose();
    _agencyNameController.dispose();
    _bdIdController.dispose();
    super.dispose();
  }

  Future<void> _submitJoinRequest() async {
    final agencyId = _agencyIdController.text.trim();
    if (agencyId.isEmpty) {
      _showMessage('Please enter the Agent ID.');
      return;
    }
    setState(() => _joining = true);
    try {
      final user = widget.appState.currentUser;
      await widget.appState.agencyService.submitJoinRequest(
        agencyId: agencyId,
        applicantUid: user.id,
        applicantNumericId: user.numericId,
        applicantName: user.name,
        applicantAvatar: user.avatar,
      );
      if (!mounted) return;
      _agencyIdController.clear();
      _showMessage('Your request has been sent to the agency owner.');
    } catch (error) {
      if (!mounted) return;
      _showMessage(error.toString().replaceFirst('Bad state: ', '').replaceFirst('StateError: ', ''));
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  Future<void> _createAgency() async {
    final rawPhone = _phoneController.text.trim();
    final name = _agencyNameController.text.trim();
    final bdId = _bdIdController.text.trim();
    if (rawPhone.isEmpty || name.isEmpty) {
      _showMessage('Phone number and agency name are required.');
      return;
    }
    final phoneDigits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final nationalNumber = phoneDigits.startsWith('92')
        ? phoneDigits.substring(2)
        : phoneDigits.startsWith('0')
            ? phoneDigits.substring(1)
            : phoneDigits;
    final phone = '+92$nationalNumber';
    if (nationalNumber.length < 7 || nationalNumber.length > 12) {
      _showMessage('Please enter a valid Pakistan phone number.');
      return;
    }

    setState(() => _creating = true);
    final agencyId = (Random.secure().nextInt(90000000) + 10000000).toString();
    try {
      await widget.appState.agencyService.createAgency(
        agencyId: agencyId,
        agencyName: name,
        ownerUserId: widget.appState.currentUser.id,
        commissionRate: 0.20,
      );
      try {
        await widget.appState.agencyService.saveAgencyPrivateDetails(
          agencyId: agencyId,
          phoneNumber: phone,
          bdId: bdId.isEmpty ? null : bdId,
        );
      } catch (detailsError) {
        debugPrint('[HostCenter] Agency created but private contact details failed: $detailsError');
      }
      if (!mounted) return;
      setState(() => _createdAgencyId = agencyId);
      _showMessage('Host Agency created successfully.');
      _phoneController.clear();
      _agencyNameController.clear();
      _bdIdController.clear();
    } catch (error) {
      if (!mounted) return;
      _showMessage(error.toString().replaceFirst('Bad state: ', '').replaceFirst('StateError: ', ''));
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: VoxTheme.surface,
      ),
    );
  }

  Widget _label(String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      );

  InputDecoration _inputDecoration(String hint, {String? prefix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white38),
      prefixText: prefix,
      prefixStyle: const TextStyle(color: Colors.white, fontSize: 14),
      filled: true,
      fillColor: const Color(0xFF211A37),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: Colors.white10),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: Color(0xFF9148F4), width: 1.4),
      ),
    );
  }

  Widget _gradientButton({
    required String title,
    required VoidCallback? onPressed,
    bool busy = false,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 58,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFB14EFF), Color(0xFF6336E8)],
          ),
          borderRadius: BorderRadius.circular(32),
          boxShadow: const [
            BoxShadow(
              color: Color(0x553D1A91),
              blurRadius: 18,
              offset: Offset(0, 7),
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(32),
            ),
          ),
          child: busy
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  title,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
        ),
      ),
    );
  }

  Widget _joinTab() {
    final uid = widget.appState.currentUser.id;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF1C1731),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('Agent ID'),
              TextField(
                controller: _agencyIdController,
                textCapitalization: TextCapitalization.none,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Please enter the agent ID'),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF24183F),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                  'Enter the Host Agency ID and send your request. You will become a host member only after the agency owner reviews and approves it.',
                  style: TextStyle(
                    color: Color(0xFFB77BFF),
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _gradientButton(
          title: 'Apply',
          busy: _joining,
          onPressed: _joining ? null : _submitJoinRequest,
        ),
        const SizedBox(height: 22),
        StreamBuilder<List<AgencyJoinRequest>>(
          stream: widget.appState.agencyService.streamMyJoinRequests(uid),
          builder: (context, snapshot) {
            final requests = snapshot.data ?? const <AgencyJoinRequest>[];
            if (requests.isEmpty) return const SizedBox.shrink();
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF171329),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'My Agency Requests',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  ...requests.map((request) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    request.agencyName,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Agency ID: ${request.agencyId}',
                                    style: const TextStyle(color: Color(0xFFB77BFF), fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                            _statusChip(request.status),
                          ],
                        ),
                      )),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        StreamBuilder<List<AgencyHostInvitation>>(
          stream: widget.appState.agencyService.streamMyHostInvitations(uid),
          builder: (context, snapshot) {
            final invitations = snapshot.data ?? const <AgencyHostInvitation>[];
            if (invitations.isEmpty) return const SizedBox.shrink();
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF171329),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Host Agency Invitations', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 9),
                  ...invitations.map((invite) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.business_center_rounded, color: Color(0xFFB77BFF), size: 20),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(invite.agencyName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11)),
                              const SizedBox(height: 2),
                              Text('Agency ID: ${invite.agencyId} · From ${invite.agencyOwnerName}', style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 9)),
                            ],
                          ),
                        ),
                        _statusChip(invite.status),
                      ],
                    ),
                  )),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        StreamBuilder<List<AgencyAssignmentRequest>>(
          stream: widget.appState.agencyService.streamMyAgencyAssignmentRequests(uid),
          builder: (context, snapshot) {
            final assignments = snapshot.data ?? const <AgencyAssignmentRequest>[];
            if (assignments.isEmpty) return const SizedBox.shrink();
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF171329),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Agency Assignments', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 9),
                  ...assignments.map((request) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.apartment_rounded, color: Color(0xFFB77BFF), size: 20),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(request.agencyName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11)),
                              const SizedBox(height: 2),
                              Text('Agency ID: ${request.agencyId}', style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 9)),
                            ],
                          ),
                        ),
                        _statusChip(request.status),
                      ],
                    ),
                  )),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _statusChip(String status) {
    final color = status == 'approved'
        ? const Color(0xFF10B981)
        : status == 'rejected'
            ? const Color(0xFFEF4444)
            : const Color(0xFFB77BFF);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget _createTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF1C1731),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label('Phone Number'),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Enter phone number', prefix: '+92  '),
              ),
              const SizedBox(height: 18),
              _label('Agency Name'),
              TextField(
                controller: _agencyNameController,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Enter Agency Name'),
              ),
              const SizedBox(height: 18),
              _label('BD ID (Optional)'),
              TextField(
                controller: _bdIdController,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Enter BD ID'),
              ),
              if (_createdAgencyId != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF24183F),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF9A55F5)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Your Host Agency ID', style: TextStyle(color: Colors.white70, fontSize: 11)),
                            const SizedBox(height: 4),
                            Text(_createdAgencyId!, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copy Agency ID',
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: _createdAgencyId!));
                          if (mounted) _showMessage('Agency ID copied.');
                        },
                        icon: const Icon(Icons.copy_rounded, color: Color(0xFFB77BFF)),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        _gradientButton(
          title: 'Create Agency',
          busy: _creating,
          onPressed: _creating ? null : _createAgency,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.appState.currentUser.isAgencyMember) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Your agency membership is being verified. Please contact the agency owner if this message remains visible.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, height: 1.5),
          ),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF32126F), Color(0xFF110B25), Color(0xFF080719)],
          stops: [0, 0.32, 1],
        ),
      ),
      child: DefaultTabController(
        length: 2,
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white60, width: 1),
                borderRadius: BorderRadius.circular(32),
                color: const Color(0x22000000),
              ),
              child: TabBar(
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                indicator: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFB14EFF), Color(0xFF6336E8)],
                  ),
                  borderRadius: BorderRadius.circular(28),
                ),
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                labelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                tabs: const [
                  Tab(text: 'Join Agency'),
                  Tab(text: 'Create Agency'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _joinTab(),
                  _createTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
