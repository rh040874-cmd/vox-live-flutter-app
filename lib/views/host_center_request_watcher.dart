import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:material_ui/material_ui.dart';
import '../models/agency_model.dart';
import '../providers/app_state.dart';

class HostCenterRequestWatcher extends StatefulWidget {
  final AppState appState;

  const HostCenterRequestWatcher({super.key, required this.appState});

  @override
  State<HostCenterRequestWatcher> createState() => _HostCenterRequestWatcherState();
}

class _IncomingHostCenterRequest {
  final AgencyHostInvitation? hostInvitation;
  final AgencyAssignmentRequest? agencyAssignment;

  const _IncomingHostCenterRequest.host(this.hostInvitation)
      : agencyAssignment = null;
  const _IncomingHostCenterRequest.assignment(this.agencyAssignment)
      : hostInvitation = null;

  String get key => hostInvitation != null
      ? 'host:${hostInvitation!.invitationId}'
      : 'agency:${agencyAssignment!.requestId}';
}

class _HostCenterRequestWatcherState extends State<HostCenterRequestWatcher> {
  StreamSubscription<List<AgencyHostInvitation>>? _hostInvitationSubscription;
  StreamSubscription<List<AgencyAssignmentRequest>>? _agencyAssignmentSubscription;
  final Set<String> _seenRequestKeys = <String>{};
  final List<_IncomingHostCenterRequest> _queue = <_IncomingHostCenterRequest>[];
  bool _dialogOpen = false;
  bool _scheduled = false;
  String? _watchedUserId;

  @override
  void initState() {
    super.initState();
    _startWatching();
  }

  @override
  void didUpdateWidget(covariant HostCenterRequestWatcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextUserId = widget.appState.currentUser.id;
    if (oldWidget.appState != widget.appState || _watchedUserId != nextUserId) {
      _stopWatching();
      _seenRequestKeys.clear();
      _queue.clear();
      _startWatching();
    }
  }

  void _startWatching() {
    final uid = widget.appState.currentUser.id.trim();
    if (uid.isEmpty || uid == 'guest') return;
    _watchedUserId = uid;

    _hostInvitationSubscription =
        widget.appState.agencyService.streamMyHostInvitations(uid).listen(
      (requests) {
        for (final request in requests) {
          if (request.status == 'pending' &&
              _seenRequestKeys.add('host:${request.invitationId}')) {
            _queue.add(_IncomingHostCenterRequest.host(request));
          }
        }
        _scheduleNext();
      },
      onError: (Object error) {
        debugPrint('[HostCenterRequestWatcher] Host invitations: $error');
      },
    );

    _agencyAssignmentSubscription = widget.appState.agencyService
        .streamMyAgencyAssignmentRequests(uid)
        .listen(
      (requests) {
        for (final request in requests) {
          if (request.status == 'pending' &&
              _seenRequestKeys.add('agency:${request.requestId}')) {
            _queue.add(_IncomingHostCenterRequest.assignment(request));
          }
        }
        _scheduleNext();
      },
      onError: (Object error) {
        debugPrint('[HostCenterRequestWatcher] Agency assignments: $error');
      },
    );
  }

  void _stopWatching() {
    _hostInvitationSubscription?.cancel();
    _agencyAssignmentSubscription?.cancel();
    _hostInvitationSubscription = null;
    _agencyAssignmentSubscription = null;
  }

  void _scheduleNext() {
    if (!mounted || _scheduled || _dialogOpen || _queue.isEmpty) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted || _dialogOpen || _queue.isEmpty) return;
      // Do not cover a full-screen live stage. The request appears after the
      // user minimizes the room or returns to the normal app shell.
      if (widget.appState.activeRoom != null &&
          !widget.appState.isStageMinimized) {
        return;
      }
      _showNext();
    });
  }

  Future<void> _showNext() async {
    if (!mounted || _dialogOpen || _queue.isEmpty) return;
    _dialogOpen = true;
    final request = _queue.removeAt(0);
    try {
      if (request.hostInvitation != null) {
        await _showHostInvitation(request.hostInvitation!);
      } else if (request.agencyAssignment != null) {
        await _showAgencyAssignment(request.agencyAssignment!);
      }
    } finally {
      _dialogOpen = false;
      _scheduleNext();
    }
  }

  Future<void> _showHostInvitation(AgencyHostInvitation invitation) async {
    final decision = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _ApprovalDialog(
        label: 'HOST INVITATION',
        title: 'Join a Host Agency?',
        subtitle: '${invitation.agencyOwnerName} invited you to join their agency roster.',
        icon: Icons.mic_external_on_rounded,
        accent: const Color(0xFFB14EFF),
        sections: [
          _ApprovalInfo(
            heading: 'YOUR HOST ACCOUNT',
            title: invitation.hostName,
            line1: 'VOX ID  #${invitation.hostNumericId}',
            line2: 'Monthly target: ${invitation.monthlyTarget} diamonds',
          ),
          _ApprovalInfo(
            heading: 'HOST AGENCY',
            title: invitation.agencyName,
            line1: 'Agency ID  ${invitation.agencyId}',
            line2: 'Invited by  ${invitation.agencyOwnerName}',
          ),
        ],
        rejectLabel: 'Reject',
        approveLabel: 'Approve',
      ),
    );
    if (decision == null || !mounted) return;

    try {
      await widget.appState.agencyService.respondToHostInvitation(
        invitation: invitation,
        hostUid: widget.appState.currentUser.id,
        accept: decision,
      );
      if (!mounted) return;
      _message(
        decision
            ? 'Invitation accepted. The agency owner can now finalize your membership.'
            : 'Host Agency invitation rejected.',
      );
    } catch (error) {
      if (mounted) _message('Could not update invitation: $error');
    }
  }

  Future<void> _showAgencyAssignment(
    AgencyAssignmentRequest request,
  ) async {
    final decision = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _ApprovalDialog(
        label: 'AGENCY ASSIGNMENT',
        title: 'A Host Agency is assigned to you',
        subtitle: '${request.requestedByName} sent an agency assignment request. Review the details before accepting.',
        icon: Icons.business_center_rounded,
        accent: const Color(0xFFB14EFF),
        sections: [
          _ApprovalInfo(
            heading: 'AGENCY DETAILS',
            title: request.agencyName,
            line1: 'Agency ID  ${request.agencyId}',
            line2: 'Assigned by  ${request.requestedByName}',
          ),
          _ApprovalInfo(
            heading: 'RECIPIENT ACCOUNT',
            title: request.targetOwnerName,
            line1: 'VOX ID  #${request.targetOwnerNumericId}',
            line2: 'You become the agency owner only after approval.',
          ),
        ],
        rejectLabel: 'Reject',
        approveLabel: 'Approve & Create',
      ),
    );
    if (decision == null || !mounted) return;

    try {
      await widget.appState.agencyService.respondToAgencyAssignmentRequest(
        request: request,
        targetOwnerUid: widget.appState.currentUser.id,
        accept: decision,
      );
      if (!mounted) return;
      _message(
        decision
            ? 'Agency created and linked to your account.'
            : 'Agency assignment request rejected.',
      );
    } catch (error) {
      if (mounted) _message('Could not process agency assignment: $error');
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF211A36),
      ),
    );
  }

  @override
  void dispose() {
    _stopWatching();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Retry displaying a queued request after the stage has been minimized.
    _scheduleNext();
    return const SizedBox.shrink();
  }
}

class _ApprovalInfo {
  final String heading;
  final String title;
  final String line1;
  final String line2;

  const _ApprovalInfo({
    required this.heading,
    required this.title,
    required this.line1,
    required this.line2,
  });
}

class _ApprovalDialog extends StatelessWidget {
  final String label;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final List<_ApprovalInfo> sections;
  final String rejectLabel;
  final String approveLabel;

  const _ApprovalDialog({
    required this.label,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.sections,
    required this.rejectLabel,
    required this.approveLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF251644), Color(0xFF151027), Color(0xFF100D20)],
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: accent.withValues(alpha: 0.55)),
          boxShadow: [
            BoxShadow(color: accent.withValues(alpha: 0.17), blurRadius: 28, spreadRadius: 1),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [accent, const Color(0xFF6336E8)]),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(icon, color: Colors.white, size: 23),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: TextStyle(color: accent, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
                        const SizedBox(height: 4),
                        Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              Text(subtitle, style: const TextStyle(color: Color(0xFFB9B1CA), fontSize: 11, height: 1.45)),
              const SizedBox(height: 16),
              ...sections.map((section) => Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: const Color(0xFF201936),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(section.heading, style: TextStyle(color: accent, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 0.9)),
                      const SizedBox(height: 6),
                      Text(section.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 4),
                      Text(section.line1, style: const TextStyle(color: Color(0xFFE1D8F0), fontWeight: FontWeight.w700, fontSize: 10)),
                      const SizedBox(height: 2),
                      Text(section.line2, style: const TextStyle(color: Color(0xFF9B91B0), fontSize: 9)),
                    ],
                  ),
                ),
              )),
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFFCA5A5),
                        side: const BorderSide(color: Color(0x88EF4444)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                      ),
                      child: Text(rejectLabel, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [accent, const Color(0xFF6336E8)]),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          shadowColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                        ),
                        child: Text(approveLabel, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
