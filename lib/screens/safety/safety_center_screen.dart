import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../../providers/app_state.dart';
import '../../services/room_backend_api.dart';

/// Comprehensive Google Play Safety, Privacy, Support & Account Deletion Center
class SafetyCenterScreen extends StatefulWidget {
  final int initialTabIndex;

  const SafetyCenterScreen({
    super.key,
    this.initialTabIndex = 0,
  });

  @override
  State<SafetyCenterScreen> createState() => _SafetyCenterScreenState();
}

class _SafetyCenterScreenState extends State<SafetyCenterScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final RoomBackendApi _backendApi = RoomBackendApi();

  // Support Ticket Form State
  final _ticketSubjectController = TextEditingController();
  final _ticketMessageController = TextEditingController();
  String _selectedCategory = 'account';
  bool _isSubmittingTicket = false;

  // Account Deletion Form State
  final _deletionReasonController = TextEditingController();
  bool _confirmedDeletionCheckbox = false;
  bool _isSubmittingDeletion = false;

  final List<String> _ticketCategories = const [
    'account',
    'billing',
    'harassment',
    'bug',
    'content_appeal',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 5,
      vsync: this,
      initialIndex: widget.initialTabIndex,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _ticketSubjectController.dispose();
    _ticketMessageController.dispose();
    _deletionReasonController.dispose();
    super.dispose();
  }

  Future<void> _submitTicket(String userId) async {
    final subject = _ticketSubjectController.text.trim();
    final message = _ticketMessageController.text.trim();

    if (subject.isEmpty || message.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter both subject and message details.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    setState(() => _isSubmittingTicket = true);

    try {
      // Server-authoritative ticket submission with strict rate limiting & validation
      await _backendApi.post('/v1/support/tickets', <String, dynamic>{
        'category': _selectedCategory,
        'subject': subject,
        'message': message,
      });

      if (mounted) {
        _ticketSubjectController.clear();
        _ticketMessageController.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Support ticket submitted successfully! Our compliance team will review your inquiry.'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
    } on RoomBackendException catch (be) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(be.userFriendlyMessage),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to submit ticket: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmittingTicket = false);
      }
    }
  }

  Future<void> _submitDeletionRequest(String userId, AppState appState) async {
    if (!_confirmedDeletionCheckbox) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You must check the confirmation box to proceed.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    setState(() => _isSubmittingDeletion = true);

    try {
      // Server-authoritative deletion request registration
      await _backendApi.post('/v1/account/deletion-request', <String, dynamic>{
        'reason': _deletionReasonController.text.trim(),
        'confirmDeletion': true,
      });

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF1E1742),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: const [
                Icon(Icons.check_circle_rounded, color: Color(0xFF10B981)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Request Submitted',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            content: const Text(
              'Your account deletion request has been registered. All personal data, profile identifiers, and wallet balances will be permanently expunged following the 30-day regulatory grace period.\n\nYou may cancel this request at any time within 30 days.',
              style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Stay Signed In', style: TextStyle(color: Colors.white70)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFEF4444),
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  Navigator.pop(context);
                  await appState.signOut();
                },
                child: const Text('Sign Out'),
              ),
            ],
          ),
        );
      }
    } on RoomBackendException catch (be) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(be.userFriendlyMessage),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to request deletion: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmittingDeletion = false);
      }
    }
  }

  Future<void> _cancelDeletionRequest() async {
    setState(() => _isSubmittingDeletion = true);
    try {
      await _backendApi.post('/v1/account/deletion-cancel', const <String, dynamic>{});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Account deletion request has been successfully cancelled.'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
    } on RoomBackendException catch (be) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(be.userFriendlyMessage),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to cancel deletion request: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmittingDeletion = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final currentUserId = appState.currentUser.id;

    return Scaffold(
      backgroundColor: const Color(0xFF0F0C20),
      appBar: AppBar(
        backgroundColor: const Color(0xFF140F2D),
        elevation: 0,
        title: const Text(
          'Safety, Privacy & Support',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16),
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: const Color(0xFF00E5FF),
          labelColor: const Color(0xFF00E5FF),
          unselectedLabelColor: Colors.white54,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          tabs: const [
            Tab(text: 'Safety Center', icon: Icon(Icons.shield_outlined, size: 18)),
            Tab(text: 'Child Safety', icon: Icon(Icons.family_restroom_rounded, size: 18)),
            Tab(text: 'Privacy Center', icon: Icon(Icons.lock_outline_rounded, size: 18)),
            Tab(text: 'Help & Support', icon: Icon(Icons.help_outline_rounded, size: 18)),
            Tab(text: 'Account Deletion', icon: Icon(Icons.delete_outline_rounded, size: 18)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildSafetyCenterTab(appState),
          _buildChildSafetyTab(),
          _buildPrivacyCenterTab(),
          _buildHelpSupportTab(currentUserId),
          _buildAccountDeletionTab(currentUserId, appState),
        ],
      ),
    );
  }

  // 1. SAFETY CENTER TAB
  Widget _buildSafetyCenterTab(AppState appState) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildNoticeCard(
          icon: Icons.verified_user_rounded,
          iconColor: const Color(0xFF00E5FF),
          title: 'VOX LIVE Community Standards',
          description:
              'VOX LIVE is committed to maintaining a safe, respectful, and inclusive live voice lounge environment. Harassment, hateful speech, impersonation, illegal activities, and disruptive broadcasting are strictly prohibited.',
        ),
        const SizedBox(height: 16),
        const Text(
          'Reporting & Blocking Tools',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 8),
        _buildInfoTile(
          icon: Icons.report_problem_rounded,
          iconColor: const Color(0xFFF59E0B),
          title: 'How to Report Violations',
          subtitle:
              'In any live voice lounge or user profile, tap the Shield / Report icon to submit a report directly to our 24/7 moderation team.',
        ),
        _buildInfoTile(
          icon: Icons.block_rounded,
          iconColor: const Color(0xFFEF4444),
          title: 'Blocking Users',
          subtitle:
              'Blocking a user prevents them from direct messaging you, entering your hosted lounges, or joining your armchairs.',
        ),
        _buildInfoTile(
          icon: Icons.record_voice_over_rounded,
          iconColor: const Color(0xFF8A2BE2),
          title: 'Host Stage Moderation',
          subtitle:
              'Lounge hosts can mute armchairs, lock empty seats, and immediately kick disruptive speakers from the stage.',
        ),
        const SizedBox(height: 16),
        const Text(
          'Emergency & Designated Contact',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF140F2D),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text('Designated Safety Officer:', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
              SizedBox(height: 4),
              Text('safety@voxlive.app', style: TextStyle(color: Color(0xFF00E5FF), fontWeight: FontWeight.bold, fontSize: 14)),
              SizedBox(height: 8),
              Text('Appeals & Inquiries:', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11)),
              SizedBox(height: 4),
              Text('compliance@voxlive.app', style: TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.bold, fontSize: 14)),
            ],
          ),
        ),
      ],
    );
  }

  // 2. CHILD SAFETY STANDARDS TAB
  Widget _buildChildSafetyTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildNoticeCard(
          icon: Icons.health_and_safety_rounded,
          iconColor: const Color(0xFF10B981),
          title: 'Child Safety & Protection Standards',
          description:
              'VOX LIVE enforces zero tolerance for Child Sexual Abuse Material (CSAM), child sexual exploitation and abuse (CSAE), grooming, or underage usage. All reports involving minors are escalated immediately to law enforcement authorities and NCMEC.',
        ),
        const SizedBox(height: 16),
        _buildSectionTitle('Age Requirements'),
        _buildTextBody(
          '• VOX LIVE is strictly restricted to users aged 13 and older (or 16+ depending on regional requirements).\n'
          '• Users under the minimum age will have their accounts terminated and associated session tokens invalidated.\n'
          '• Hosting live broadcasts and participating in virtual diamond gifting requires account age verification.',
        ),
        const SizedBox(height: 16),
        _buildSectionTitle('Published Safety Policy'),
        _buildTextBody(
          '1. Zero Tolerance: Immediate permanent ban and device hardware hash block for any exploitation or endangerment.\n'
          '2. Proactive Filtering: Live room titles and direct chat messages are screened for forbidden keywords and illicit solicitations.\n'
          '3. Rapid Human Escalation: Trained compliance officers review and act on reported violations.\n'
          '4. Law Enforcement Cooperation: Full compliance with lawful inquiries from international child safety authorities.',
        ),
        const SizedBox(height: 16),
        _buildSectionTitle('Report Underage or Child Safety Violations'),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF140F2D),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'Designated Child Safety Contact:',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
              ),
              SizedBox(height: 6),
              Text(
                'Configurable Contact: child-safety@voxlive.app\nReports are routed directly to our designated Trust & Safety compliance team for priority review.',
                style: TextStyle(color: Color(0xFFEF4444), fontSize: 12, height: 1.4, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 3. PRIVACY CENTER TAB
  Widget _buildPrivacyCenterTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildNoticeCard(
          icon: Icons.privacy_tip_rounded,
          iconColor: const Color(0xFF00E5FF),
          title: 'Privacy Center & Data Transparency',
          description:
              'We respect your privacy. This section explains what data VOX LIVE collects, how it is used, and how you retain complete control over your personal information.',
        ),
        const SizedBox(height: 16),
        _buildSectionTitle('Permissions We Request'),
        _buildInfoTile(
          icon: Icons.mic_rounded,
          iconColor: const Color(0xFF00E5FF),
          title: 'Microphone Permission',
          subtitle:
              'Used exclusively when you actively claim an armchair or host a live audio broadcast. Audio is transmitted via WebRTC/SFU in real-time and is never recorded or stored on our servers.',
        ),
        _buildInfoTile(
          icon: Icons.photo_library_rounded,
          iconColor: const Color(0xFF8A2BE2),
          title: 'Photos / Storage Permission',
          subtitle:
              'Used only when you choose to upload a custom profile picture or lounge cover. We do not access other media.',
        ),
        const SizedBox(height: 16),
        _buildSectionTitle('Data Storage & Security Boundaries'),
        _buildTextBody(
          '• Encrypted in Transit: All data exchanged between your device and Google Cloud/Firebase uses TLS 1.3 encryption.\n'
          '• Server-Authoritative Wallets: Coin and diamond balances are managed strictly through Cloud Functions; client apps cannot forge transactions.\n'
          '• Private User Profile Isolation: Private email addresses and billing transactions are accessible only to your authenticated UID.\n'
          '• No Third-Party Ad Trackers: VOX LIVE does not sell user data to data brokers or third-party ad networks.',
        ),
        const SizedBox(height: 16),
        _buildSectionTitle('Full Policies Online'),
        _buildTextBody(
          '• Privacy Policy: https://voxlive.app/privacy\n'
          '• Terms of Service: https://voxlive.app/terms\n'
          '• Community Guidelines: https://voxlive.app/guidelines',
        ),
      ],
    );
  }

  // 4. HELP & SUPPORT TAB
  Widget _buildHelpSupportTab(String userId) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildNoticeCard(
          icon: Icons.support_agent_rounded,
          iconColor: const Color(0xFFF59E0B),
          title: 'Help Desk & Ticket Center',
          description:
              'Encountering a bug, billing issue with Google Play, or account problem? Submit a support ticket directly below.',
        ),
        const SizedBox(height: 16),
        _buildSectionTitle('Submit a New Ticket'),
        const SizedBox(height: 8),

        // Category dropdown
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: const Color(0xFF140F2D),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedCategory,
              isExpanded: true,
              dropdownColor: const Color(0xFF1E1742),
              items: _ticketCategories.map((cat) {
                return DropdownMenuItem(
                  value: cat,
                  child: Text(
                    cat.replaceAll('_', ' ').toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedCategory = val);
              },
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Subject
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: const Color(0xFF140F2D),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: TextField(
            controller: _ticketSubjectController,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: const InputDecoration(
              hintText: 'Brief summary of issue...',
              hintStyle: TextStyle(color: Colors.white38),
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Message
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF140F2D),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: TextField(
            controller: _ticketMessageController,
            maxLines: 4,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: const InputDecoration(
              hintText: 'Detailed explanation of the issue (steps to reproduce, order ID if billing)...',
              hintStyle: TextStyle(color: Colors.white38),
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 12),

        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF00E5FF),
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: _isSubmittingTicket ? null : () => _submitTicket(userId),
          icon: _isSubmittingTicket
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
              : const Icon(Icons.send_rounded, size: 16),
          label: Text(
            _isSubmittingTicket ? 'Submitting...' : 'Submit Support Ticket',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ),

        const SizedBox(height: 24),
        _buildSectionTitle('Your Previous Tickets'),
        const SizedBox(height: 8),

        // Stream user tickets
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('support_tickets')
              .where('userId', isEqualTo: userId)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(strokeWidth: 2));
            }
            final docs = snapshot.data?.docs ?? [];
            if (docs.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF140F2D),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Text(
                    'No open support tickets found.',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ),
              );
            }

            return Column(
              children: docs.map((d) {
                final data = d.data() as Map<String, dynamic>;
                final ticketId = data['ticketId'] ?? d.id;
                final status = data['status'] ?? 'open';
                final subject = data['subject'] ?? 'Support Inquiry';

                final statusColor = status == 'resolved'
                    ? const Color(0xFF10B981)
                    : (status == 'in_review' ? const Color(0xFFF59E0B) : const Color(0xFF00E5FF));

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF140F2D),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: statusColor, width: 0.8),
                        ),
                        child: Text(
                          status.toString().toUpperCase(),
                          style: TextStyle(color: statusColor, fontSize: 9, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(subject, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                            Text('ID: $ticketId', style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10)),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  // 5. ACCOUNT DELETION TAB (Google Play Required)
  Widget _buildAccountDeletionTab(String userId, AppState appState) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance.collection('deletion_requests').doc(userId).snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data() as Map<String, dynamic>?;
        final isPendingPurge = snapshot.data?.exists == true && data?['status'] == 'pending_purge';

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildNoticeCard(
              icon: Icons.warning_amber_rounded,
              iconColor: const Color(0xFFEF4444),
              title: 'Permanent Account Deletion Notice',
              description:
                  'In accordance with Google Play User Data policies, you can request the permanent deletion of your VOX LIVE account and all associated personal data directly within the app.',
            ),
            const SizedBox(height: 16),

            if (isPendingPurge) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.hourglass_top_rounded, color: Color(0xFFEF4444), size: 22),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Active Deletion Request: Pending Purge',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Your account is currently scheduled for permanent deletion pursuant to the 30-day regulatory grace period. During this period, your profile remains dormant and ledger transactions are retained for compliance audit.\n\nYou can cancel this request at any time before the deadline.',
                      style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.undo_rounded, size: 18),
                        label: _isSubmittingDeletion
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Text('Cancel Account Deletion Request', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        onPressed: _isSubmittingDeletion ? null : _cancelDeletionRequest,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ] else ...[
              _buildSectionTitle('What Happens When You Delete Your Account?'),
              _buildTextBody(
                '• Your profile, name, avatar, bio, and login credentials will be irreversibly erased.\n'
                '• All unused gold coin and diamond wallet balances will be permanently forfeited.\n'
                '• Your owned outfit inventory, badges, and broadcaster history will be cleared.\n'
                '• Regulatory 30-Day Grace Period: In accordance with financial auditing requirements, data is placed in a pending_purge state for 30 days before permanent irreversible sanitization.',
              ),
              const SizedBox(height: 16),
              _buildSectionTitle('Reason for Leaving (Optional)'),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF140F2D),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                child: TextField(
                  controller: _deletionReasonController,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: const InputDecoration(
                    hintText: 'Tell us why you are deleting your account...',
                    hintStyle: TextStyle(color: Colors.white38),
                    border: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              CheckboxListTile(
                value: _confirmedDeletionCheckbox,
                onChanged: (val) => setState(() => _confirmedDeletionCheckbox = val ?? false),
                activeColor: const Color(0xFFEF4444),
                title: const Text(
                  'I understand that deleting my account is irreversible and that all wallet assets will be lost.',
                  style: TextStyle(color: Colors.white70, fontSize: 11),
                ),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 12),

              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFEF4444),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: _isSubmittingDeletion ? null : () => _submitDeletionRequest(userId, appState),
                child: _isSubmittingDeletion
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Submit Account Deletion Request', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
            ],

            const SizedBox(height: 20),
            _buildSectionTitle('Web Deletion Alternative'),
            _buildTextBody(
              'If you cannot access the app, you may also request account deletion via our web portal at:\n'
              'https://voxlive.app/delete-account',
            ),
          ],
        );
      },
    );
  }

  // --- Helper Widgets ---

  Widget _buildNoticeCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF140F2D),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: iconColor.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 4),
                Text(description, style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF140F2D),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11, height: 1.3)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
    );
  }

  Widget _buildTextBody(String body) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF140F2D),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Text(
        body,
        style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.5),
      ),
    );
  }
}
