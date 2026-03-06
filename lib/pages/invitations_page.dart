import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/sao_theme.dart';
import '../widgets/sao_widgets.dart';
import '../providers/firestore_provider.dart';
import '../models/app_user.dart';
import 'package:flutter/services.dart';

class InvitationsPage extends ConsumerStatefulWidget {
  const InvitationsPage({super.key});

  @override
  ConsumerState<InvitationsPage> createState() => _InvitationsPageState();
}

class _InvitationsPageState extends ConsumerState<InvitationsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Send Invitation state
  String _selectedInviteType = 'guild';
  final _recipientController = TextEditingController();
  bool _sendingInvite = false;

  // Invite Code state
  final _redeemCodeController = TextEditingController();
  bool _redeemingCode = false;
  String? _userInviteCode;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadInviteCode();
  }

  Future<void> _loadInviteCode() async {
    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      String? code = await firestoreService.getUserInviteCode();
      if (code == null || code.isEmpty) {
        code = await firestoreService.generateInviteCode();
      }
      if (mounted) {
        setState(() => _userInviteCode = code);
      }
    } catch (e) {
      // Use fallback on error
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _recipientController.dispose();
    _redeemCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(appUserProvider);

    return SafeArea(
      child: userAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: SaoTheme.cyan),
        ),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (user) {
          if (user == null) return const SizedBox();
          return _buildContent(user);
        },
      ),
    );
  }

  Widget _buildContent(AppUser user) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Page Title with envelope icon
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Icon(
                    Icons.mail_outline,
                    color: SaoTheme.cyan,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  NeonText(
                    'PARTY INVITE',
                    style: SaoTheme.titleLarge.copyWith(fontSize: 26, fontWeight: FontWeight.bold),
                    glowColor: SaoTheme.cyan,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Tab Bar with cyan underline
            Container(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: SaoTheme.cyan.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
              ),
              child: TabBar(
                controller: _tabController,
                tabs: const [
                  Tab(text: 'RECEIVED'),
                  Tab(text: 'SEND'),
                ],
                labelColor: SaoTheme.cyan,
                unselectedLabelColor: SaoTheme.textMuted,
                indicatorColor: SaoTheme.cyan,
                indicatorWeight: 2,
                labelStyle: SaoTheme.labelLarge.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            // KEYCODE ACCESS Section (below tabs)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: _buildKeycodeAccessSection(user),
            ),

            // Tab Views
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // RECEIVED Tab
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: _buildReceivedInvitationsSection(user),
                  ),
                  // SEND Tab
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: _buildSendInvitationSection(user),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // KEYCODE ACCESS SECTION
  // ═══════════════════════════════════════════════════════════════

  Widget _buildKeycodeAccessSection(AppUser user) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // YOUR INVITE CODE section
        Text(
          'YOUR INVITE CODE',
          style: SaoTheme.labelMedium.copyWith(
            fontSize: 11,
            letterSpacing: 1.5,
            color: SaoTheme.textMuted,
          ),
        ),
        const SizedBox(height: 8),

        // Code box with monospace font
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(color: SaoTheme.cyan, width: 1),
            borderRadius: BorderRadius.circular(6),
            color: SaoTheme.bgMain(context).withValues(alpha: 0.5),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _userInviteCode ?? 'LOADING...',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  color: SaoTheme.cyan,
                  fontSize: 14,
                  letterSpacing: 2,
                  fontWeight: FontWeight.bold,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.content_copy, size: 18),
                color: SaoTheme.cyan,
                onPressed: () => _copyToClipboard(_userInviteCode ?? ''),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // REDEEM CODE section
        Text(
          'REDEEM CODE',
          style: SaoTheme.labelMedium.copyWith(
            fontSize: 11,
            letterSpacing: 1.5,
            color: SaoTheme.textMuted,
          ),
        ),
        const SizedBox(height: 8),

        // Redeem input and button
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _redeemCodeController,
                style: SaoTheme.bodyMedium,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: '초대 코드',
                  labelStyle: SaoTheme.labelMedium.copyWith(
                    color: SaoTheme.cyan.withValues(alpha: 0.6),
                    fontSize: 11,
                  ),
                  hintText: 'Enter code',
                  hintStyle: SaoTheme.bodyMedium.copyWith(
                    color: SaoTheme.textMuted.withValues(alpha: 0.5),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: const BorderSide(color: SaoTheme.cyan, width: 0.5),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: BorderSide(
                      color: SaoTheme.cyan.withValues(alpha: 0.3),
                      width: 0.5,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: const BorderSide(color: SaoTheme.cyan, width: 1),
                  ),
                  filled: true,
                  fillColor: SaoTheme.bgMain(context).withValues(alpha: 0.5),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 44,
              child: NeonButton(
                text: _redeemingCode ? 'REDEEMING...' : 'REDEEM',
                color: SaoTheme.green,
                filled: true,
                onPressed: _redeemingCode ? null : () => _redeemInviteCode(user.uid),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // RECEIVED INVITATIONS SECTION
  // ═══════════════════════════════════════════════════════════════

  Widget _buildReceivedInvitationsSection(AppUser user) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Invitations Stream
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('invitations')
              .where('receiverId', isEqualTo: user.uid)
              .where('status', isEqualTo: 'pending')
              .orderBy('createdAt', descending: true)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: SaoTheme.cyan),
              );
            }

            if (snapshot.hasError) {
              return GlassPanel(
                borderColor: SaoTheme.red,
                child: Text(
                  'ERROR: ${snapshot.error}',
                  style: SaoTheme.bodyMedium.copyWith(color: SaoTheme.red),
                ),
              );
            }

            final invitations = snapshot.data?.docs ?? [];

            if (invitations.isEmpty) {
              return GlassPanel(
                borderColor: SaoTheme.cyan.withValues(alpha: 0.3),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Column(
                      children: [
                        Icon(
                          Icons.mail_outline,
                          size: 40,
                          color: SaoTheme.cyan.withValues(alpha: 0.4),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'NO_PENDING_INVITATIONS',
                          style: SaoTheme.labelMedium.copyWith(
                            color: SaoTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            return Column(
              children: List.generate(invitations.length, (index) {
                final invite = invitations[index];
                final data = invite.data() as Map<String, dynamic>;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _buildInvitationCard(data, invite.id),
                );
              }),
            );
          },
        ),
      ],
    );
  }

  Widget _buildInvitationCard(Map<String, dynamic> invite, String inviteId) {
    final type = invite['type'] as String? ?? 'guild';
    final senderName = invite['senderName'] as String? ?? 'Unknown Player';
    final senderLevel = invite['senderLevel'] as int? ?? 1;
    final message = invite['message'] as String? ?? '';
    final createdAt = (invite['createdAt'] as Timestamp?)?.toDate();
    final isExpired = createdAt != null &&
        DateTime.now().difference(createdAt).inDays > 7;

    // Determine badge color and label based on type
    late Color badgeColor;
    late String typeLabel;

    switch (type) {
      case 'room':
        badgeColor = SaoTheme.cyan;
        typeLabel = 'STUDY ROOM';
        break;
      case 'challenge':
        badgeColor = SaoTheme.red;
        typeLabel = 'CHALLENGE';
        break;
      case 'guild':
      default:
        badgeColor = SaoTheme.purple;
        typeLabel = 'GUILD';
    }

    return GlassPanel(
      borderColor: SaoTheme.cyan.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sender info with avatar circle on left
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar circle with initials
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: SaoTheme.cyan, width: 2),
                  color: SaoTheme.cyan.withValues(alpha: 0.1),
                ),
                child: Center(
                  child: Text(
                    senderName.isNotEmpty
                        ? senderName[0].toUpperCase()
                        : '?',
                    style: SaoTheme.titleSmall.copyWith(
                      fontSize: 20,
                      color: SaoTheme.cyan,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Sender name and badge
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            senderName,
                            style: SaoTheme.labelLarge.copyWith(
                              color: SaoTheme.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Type badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: badgeColor, width: 0.8),
                          ),
                          child: Text(
                            typeLabel,
                            style: SaoTheme.labelSmall.copyWith(
                              color: badgeColor,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Level $senderLevel',
                      style: SaoTheme.labelMedium.copyWith(
                        color: SaoTheme.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Message preview in muted color
          if (message.isNotEmpty) ...[
            Text(
              message,
              style: SaoTheme.bodyMedium.copyWith(
                color: SaoTheme.textMuted,
                fontSize: 12,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
          ],

          // Timestamp
          Text(
            _formatTimeAgo(createdAt),
            style: SaoTheme.labelMedium.copyWith(
              color: SaoTheme.textMuted,
              fontSize: 9,
            ),
          ),
          const SizedBox(height: 12),

          // Action buttons: DECLINE (red) and ACCEPT (green) with text
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 40,
                  decoration: BoxDecoration(
                    border: Border.all(color: SaoTheme.red, width: 1),
                    borderRadius: BorderRadius.circular(6),
                    color: SaoTheme.red.withValues(alpha: 0.1),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: isExpired ? null : () => _declineInvitation(inviteId),
                      borderRadius: BorderRadius.circular(6),
                      child: Center(
                        child: Text(
                          'DECLINE',
                          style: SaoTheme.labelLarge.copyWith(
                            color: SaoTheme.red,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 40,
                  decoration: BoxDecoration(
                    border: Border.all(color: SaoTheme.green, width: 1),
                    borderRadius: BorderRadius.circular(6),
                    color: SaoTheme.green.withValues(alpha: 0.2),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: isExpired
                          ? null
                          : () => _acceptInvitation(inviteId),
                      borderRadius: BorderRadius.circular(6),
                      child: Center(
                        child: Text(
                          'ACCEPT',
                          style: SaoTheme.labelLarge.copyWith(
                            color: SaoTheme.green,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // SEND INVITATION SECTION
  // ═══════════════════════════════════════════════════════════════

  Widget _buildSendInvitationSection(AppUser user) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Recipient Search field with search icon
        Text(
          'RECIPIENT SEARCH',
          style: SaoTheme.labelMedium.copyWith(
            fontSize: 11,
            letterSpacing: 1.5,
            color: SaoTheme.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _recipientController,
          style: SaoTheme.bodyMedium,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: '받는 사람',
            labelStyle: SaoTheme.labelMedium.copyWith(
              color: SaoTheme.cyan.withValues(alpha: 0.6),
              fontSize: 11,
            ),
            hintText: 'Search by email or username',
            hintStyle: SaoTheme.bodyMedium.copyWith(
              color: SaoTheme.textMuted.withValues(alpha: 0.5),
            ),
            prefixIcon: Icon(
              Icons.search,
              color: SaoTheme.cyan.withValues(alpha: 0.6),
              size: 20,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: SaoTheme.cyan, width: 0.5),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(
                color: SaoTheme.cyan.withValues(alpha: 0.3),
                width: 0.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: SaoTheme.cyan, width: 1),
            ),
            filled: true,
            fillColor: SaoTheme.bgMain(context).withValues(alpha: 0.5),
          ),
        ),
        const SizedBox(height: 20),

        // Invitation Type Selector
        Text(
          'INVITATION TYPE',
          style: SaoTheme.labelMedium.copyWith(
            fontSize: 11,
            letterSpacing: 1.5,
            color: SaoTheme.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                selected: _selectedInviteType == 'guild',
                label: 'Guild invitation',
                child: InkWell(
                  onTap: () => setState(() => _selectedInviteType = 'guild'),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: _selectedInviteType == 'guild'
                          ? SaoTheme.purple.withValues(alpha: 0.2)
                          : SaoTheme.bgMain(context).withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: _selectedInviteType == 'guild'
                            ? SaoTheme.purple
                            : SaoTheme.textMuted.withValues(alpha: 0.3),
                        width: _selectedInviteType == 'guild' ? 1.5 : 0.5,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.castle,
                          color: _selectedInviteType == 'guild'
                              ? SaoTheme.purple
                              : SaoTheme.textMuted,
                          size: 20,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'GUILD',
                          style: SaoTheme.labelMedium.copyWith(
                            fontSize: 10,
                            color: _selectedInviteType == 'guild'
                                ? SaoTheme.purple
                                : SaoTheme.textMuted,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                button: true,
                selected: _selectedInviteType == 'room',
                label: 'Study room invitation',
                child: InkWell(
                  onTap: () => setState(() => _selectedInviteType = 'room'),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: _selectedInviteType == 'room'
                          ? SaoTheme.cyan.withValues(alpha: 0.2)
                          : SaoTheme.bgMain(context).withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: _selectedInviteType == 'room'
                            ? SaoTheme.cyan
                            : SaoTheme.textMuted.withValues(alpha: 0.3),
                        width: _selectedInviteType == 'room' ? 1.5 : 0.5,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.people,
                          color: _selectedInviteType == 'room'
                              ? SaoTheme.cyan
                              : SaoTheme.textMuted,
                          size: 20,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'STUDY ROOM',
                          style: SaoTheme.labelMedium.copyWith(
                            fontSize: 10,
                            color: _selectedInviteType == 'room'
                                ? SaoTheme.cyan
                                : SaoTheme.textMuted,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Send Invite Button
        SizedBox(
          width: double.infinity,
          height: 44,
          child: NeonButton(
            text: _sendingInvite ? 'SENDING...' : 'SEND INVITE',
            color: SaoTheme.cyan,
            filled: true,
            onPressed: _sendingInvite ? null : () => _sendInvitation(),
          ),
        ),
      ],
    );
  }


  // ═══════════════════════════════════════════════════════════════
  // ACTION HANDLERS
  // ═══════════════════════════════════════════════════════════════

  void _acceptInvitation(String inviteId) async {
    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      await firestoreService.acceptInvitation(inviteId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('INVITATION_ACCEPTED'),
            backgroundColor: SaoTheme.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ERROR: $e'),
            backgroundColor: SaoTheme.red,
          ),
        );
      }
    }
  }

  void _declineInvitation(String inviteId) async {
    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      await firestoreService.declineInvitation(inviteId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('INVITATION_DECLINED'),
            backgroundColor: SaoTheme.orange,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ERROR: $e'),
            backgroundColor: SaoTheme.red,
          ),
        );
      }
    }
  }

  void _sendInvitation() async {
    if (_recipientController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PLEASE_ENTER_RECIPIENT'),
          backgroundColor: SaoTheme.red,
        ),
      );
      return;
    }

    setState(() => _sendingInvite = true);

    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      final recipientData = await firestoreService.findUserByEmail(_recipientController.text);

      if (recipientData == null) {
        throw Exception('USER_NOT_FOUND');
      }

      final recipientId = recipientData['uid'] as String;
      final currentUser = ref.read(appUserProvider).value;
      if (currentUser == null) throw Exception('CURRENT_USER_NOT_FOUND');

      // Determine targetId based on invite type
      String targetId = '';
      if (_selectedInviteType == 'guild') {
        targetId = currentUser.guildId ?? '';
      }
      // For 'room' type, user should select a room — leave empty for now

      await firestoreService.sendInvitation(
        type: _selectedInviteType,
        receiverId: recipientId,
        receiverEmail: _recipientController.text,
        targetId: targetId,
      );

      _recipientController.clear();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('INVITATION_SENT'),
            backgroundColor: SaoTheme.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ERROR: $e'),
            backgroundColor: SaoTheme.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _sendingInvite = false);
      }
    }
  }

  void _redeemInviteCode(String userId) async {
    if (_redeemCodeController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PLEASE_ENTER_CODE'),
          backgroundColor: SaoTheme.red,
        ),
      );
      return;
    }

    setState(() => _redeemingCode = true);

    try {
      final guildQuery = await FirebaseFirestore.instance
          .collection('guilds')
          .where('inviteCode', isEqualTo: _redeemCodeController.text.toUpperCase())
          .limit(1)
          .get();

      if (guildQuery.docs.isEmpty) {
        throw Exception('INVALID_CODE');
      }

      final guildId = guildQuery.docs.first.id;
      final guildData =
          guildQuery.docs.first.data();
      final guildName = guildData['guildName'] as String? ?? 'Unknown Guild';

      // Add user to guild and update user's guildId
      await FirebaseFirestore.instance.collection('users').doc(userId).update({
        'guildId': guildId,
        'guildName': guildName,
      });

      // Add user to guild members array
      await FirebaseFirestore.instance
          .collection('guilds')
          .doc(guildId)
          .update({
        'members': FieldValue.arrayUnion([userId]),
      });

      _redeemCodeController.clear();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('JOINED_GUILD: $guildName'),
            backgroundColor: SaoTheme.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ERROR: $e'),
            backgroundColor: SaoTheme.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _redeemingCode = false);
      }
    }
  }

  void _copyToClipboard(String text) {
    if (text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('COPIED_TO_CLIPBOARD'),
        backgroundColor: SaoTheme.cyan,
        duration: Duration(seconds: 1),
      ),
    );
  }

  String _formatTimeAgo(DateTime? date) {
    if (date == null) return 'UNKNOWN_TIME';

    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return 'JUST_NOW';
    if (diff.inHours < 1) return '${diff.inMinutes}m_AGO';
    if (diff.inDays < 1) return '${diff.inHours}h_AGO';
    if (diff.inDays < 7) return '${diff.inDays}d_AGO';

    return '${date.month}/${date.day}/${date.year}';
  }

}
