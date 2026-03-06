// GUILD_CHAT
// ═════════════════════════════════════════════════════════════════════════════
//
// SAO-inspired Guild Chat interface with real-time messaging.
// Features:
//   - Live chat streaming from Firestore
//   - User level/rank indicators
//   - Online status tracking
//   - Guild member drawer
//   - Cyan neon aesthetic
//
// ═════════════════════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../utils/sao_theme.dart';
import '../widgets/sao_widgets.dart';
import '../providers/firestore_provider.dart';
import '../providers/config_provider.dart';
import '../models/app_user.dart';

class GuildChatPage extends ConsumerStatefulWidget {
  final String guildId;
  final String guildName;

  const GuildChatPage({
    super.key,
    required this.guildId,
    required this.guildName,
  });

  @override
  ConsumerState<GuildChatPage> createState() => _GuildChatPageState();
}

class _GuildChatPageState extends ConsumerState<GuildChatPage> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _showScrollButton = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.hasClients) {
      final showButton = _scrollController.offset <
          _scrollController.position.maxScrollExtent - 200;
      if (showButton != _showScrollButton) {
        setState(() => _showScrollButton = showButton);
      }
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _sendMessage(WidgetRef ref) async {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;

    try {
      final userAsync = ref.read(appUserProvider);
      userAsync.whenData((user) async {
        if (user != null) {
          await FirebaseFirestore.instance
              .collection('guilds')
              .doc(widget.guildId)
              .collection('chat')
              .add({
                'userId': user.uid,
                'userName': user.displayName,
                'level': user.level,
                'message': message,
                'createdAt': Timestamp.now(),
              });
          _messageController.clear();
          Future.delayed(const Duration(milliseconds: 100), _scrollToBottom);
        }
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('메시지 전송에 실패했습니다. 다시 시도해주세요.')),
      );
    }
  }

  void _showMembersDrawer(WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      backgroundColor: SaoTheme.bgMain(context),
      builder: (_) => _MembersSheet(guildId: widget.guildId),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        Navigator.pop(context);
        return false;
      },
      child: Scaffold(
        backgroundColor: SaoTheme.bgMain(context),
        appBar: _buildAppBar(ref),
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  // ── Chat Messages Area ──
                  Expanded(
                    child: _ChatMessagesArea(
                      guildId: widget.guildId,
                      scrollController: _scrollController,
                    ),
                  ),

                  // ── Input Bar ──
                  _buildInputBar(ref),

                  // ── Bottom Action Bar ──
                  _buildActionBar(),
                ],
              ),

              // ── Floating Scroll-to-Bottom Button ──
              if (_showScrollButton)
                Positioned(
                  bottom: 120,
                  right: 16,
                  child: Semantics(
                    button: true,
                    label: '최신 메시지로 이동',
                    child: InkWell(
                      onTap: _scrollToBottom,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              SaoTheme.cyan,
                              SaoTheme.cyan.withValues(alpha: 0.7),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                          boxShadow: SaoTheme.cyanGlow(blur: 12),
                        ),
                        child: const Icon(
                          Icons.arrow_downward,
                          color: SaoTheme.bgDark,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(WidgetRef ref) {
    return AppBar(
      backgroundColor: SaoTheme.bgCard.withValues(alpha: 0.8),
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        color: SaoTheme.cyan,
        onPressed: () => Navigator.pop(context),
      ),
      title: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // ── Guild Name with Cyan Glow ──
            NeonText(
              widget.guildName.toUpperCase(),
              style: SaoTheme.titleSmall.copyWith(
                fontWeight: FontWeight.w700,
              ),
              glowColor: SaoTheme.cyan,
            ),
            const SizedBox(height: 4),
            // ── Member Count Badge (from Firestore) ──
            Consumer(
              builder: (context, ref, _) {
                final guildAsync = ref.watch(guildStreamProvider(widget.guildId));
                return guildAsync.when(
                  data: (guildData) {
                    final members = guildData?['members'] as List<dynamic>? ?? [];
                    final maxMembers = (guildData?['maxMembers'] as num?)?.toInt() ?? 50;
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: SaoTheme.cyan.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: SaoTheme.cyan.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        '👥 ${members.length}/$maxMembers',
                        style: SaoTheme.labelMedium.copyWith(
                          fontSize: 10,
                          color: SaoTheme.cyan,
                        ),
                      ),
                    );
                  },
                  loading: () => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    child: Text(
                      '👥 --/--',
                      style: SaoTheme.labelMedium.copyWith(
                        fontSize: 10,
                        color: SaoTheme.cyan,
                      ),
                    ),
                  ),
                  error: (_, __) => const SizedBox.shrink(),
                );
              },
            ),
          ],
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.menu),
          color: SaoTheme.cyan,
          onPressed: () => _showMembersDrawer(ref),
          tooltip: 'Guild Members',
        ),
      ],
      shape: Border(
        bottom: BorderSide(
          color: SaoTheme.cyan.withValues(alpha: 0.15),
          width: 1,
        ),
      ),
    );
  }

  Widget _buildInputBar(WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: GlassPanel(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        borderColor: SaoTheme.cyan.withValues(alpha: 0.3),
        borderRadius: 12,
        child: Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: SaoTheme.bgMain(context).withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: SaoTheme.cyan.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: TextField(
                  controller: _messageController,
                  textInputAction: TextInputAction.send,
                  style: SaoTheme.bodyLarge.copyWith(
                    color: SaoTheme.textPrimary,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    labelText: '메시지',
                    labelStyle: SaoTheme.bodyLarge.copyWith(
                      color: SaoTheme.textMuted.withValues(alpha: 0.6),
                      fontSize: 12,
                    ),
                    hintText: 'TYPE_MESSAGE\u2026',
                    hintStyle: SaoTheme.bodyLarge.copyWith(
                      color: SaoTheme.textMuted,
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                  maxLines: null,
                  minLines: 1,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _sendMessage(ref),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        SaoTheme.cyan,
                        SaoTheme.cyan.withValues(alpha: 0.7),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: SaoTheme.cyanGlow(blur: 12),
                  ),
                  child: const Icon(
                    Icons.arrow_forward,
                    color: SaoTheme.bgDark,
                    size: 20,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: GlassPanel(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        borderColor: SaoTheme.cyan.withValues(alpha: 0.2),
        borderRadius: 12,
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _ActionIconButton(icon: Icons.flag_outlined, tooltip: 'Report'),
            _ActionIconButton(icon: Icons.groups_outlined, tooltip: 'Group'),
            _ActionIconButton(icon: Icons.grid_3x3, tooltip: 'Grid'),
            _ActionIconButton(icon: Icons.close, tooltip: 'Close'),
            _ActionIconButton(icon: Icons.settings_outlined, tooltip: 'Settings'),
          ],
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Action Icon Button
// ═════════════════════════════════════════════════════════════════════════════

class _ActionIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;

  const _ActionIconButton({
    required this.icon,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {},
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.all(8),
            child: Icon(
              icon,
              color: SaoTheme.cyan,
              size: 18,
            ),
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Chat Messages Area
// ═════════════════════════════════════════════════════════════════════════════

class _ChatMessagesArea extends ConsumerWidget {
  final String guildId;
  final ScrollController scrollController;

  const _ChatMessagesArea({
    required this.guildId,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUserAsync = ref.watch(appUserProvider);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('guilds')
          .doc(guildId)
          .collection('chat')
          .orderBy('createdAt', descending: false)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        final messages = snapshot.data!.docs;

        if (messages.isEmpty) {
          return const _EmptyChat();
        }

        WidgetsBinding.instance.addPostFrameCallback((_) {
          scrollController.jumpTo(scrollController.position.maxScrollExtent);
        });

        return ListView.builder(
          controller: scrollController,
          padding: const EdgeInsets.all(16),
          itemCount: messages.length,
          itemBuilder: (context, index) {
            final msgData = messages[index].data() as Map<String, dynamic>;
            final userId = msgData['userId'] as String? ?? '';
            final userName = msgData['userName'] as String? ?? 'Unknown';
            final level = msgData['level'] as int? ?? 1;
            final messageText = msgData['message'] as String? ?? '';
            final timestamp = msgData['createdAt'] as Timestamp?;

            final isOwn = currentUserAsync.maybeWhen(
              data: (user) => user?.uid == userId,
              orElse: () => false,
            );

            return _ChatMessage(
              isOwn: isOwn,
              userName: userName,
              level: level,
              message: messageText,
              timestamp: timestamp,
            );
          },
        );
      },
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Individual Chat Message
// ═════════════════════════════════════════════════════════════════════════════

class _ChatMessage extends StatelessWidget {
  final bool isOwn;
  final String userName;
  final int level;
  final String message;
  final Timestamp? timestamp;

  const _ChatMessage({
    required this.isOwn,
    required this.userName,
    required this.level,
    required this.message,
    this.timestamp,
  });

  String _formatTime(Timestamp? ts) {
    if (ts == null) return '';
    final time = ts.toDate();
    return DateFormat('HH:mm').format(time);
  }

  @override
  Widget build(BuildContext context) {
    if (message.contains('JOINED_THE_PARTY') || message.contains('LEFT_THE_PARTY')) {
      // ── System Message ──
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Center(
          child: Text(
            message.toUpperCase(),
            style: SaoTheme.labelMedium.copyWith(
              color: SaoTheme.textMuted,
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            isOwn ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isOwn) ...[
            // ── Avatar Placeholder (Left) ──
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    SaoTheme.cyan.withValues(alpha: 0.6),
                    SaoTheme.cyan.withValues(alpha: 0.3),
                  ],
                ),
                border: Border.all(
                  color: SaoTheme.cyan.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              child: Center(
                child: Text(
                  userName.isNotEmpty ? userName[0].toUpperCase() : '?',
                  style: SaoTheme.labelMedium.copyWith(
                    color: SaoTheme.bgDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          // ── Message Bubble ──
          Flexible(
            child: Column(
              crossAxisAlignment: isOwn
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                // ── Sender Name (Received Messages) ──
                if (!isOwn)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4, left: 2),
                    child: Text(
                      userName.toUpperCase(),
                      style: SaoTheme.labelMedium.copyWith(
                        color: SaoTheme.gold,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ),
                // ── YOU Label (Sent Messages) ──
                if (isOwn)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4, right: 2),
                    child: Text(
                      'YOU',
                      style: SaoTheme.labelMedium.copyWith(
                        color: SaoTheme.cyan,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ),
                // ── Message Bubble ──
                GlassPanel(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  borderColor: isOwn
                      ? SaoTheme.cyan.withValues(alpha: 0.5)
                      : SaoTheme.cyan.withValues(alpha: 0.15),
                  borderRadius: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        message,
                        style: SaoTheme.bodyMedium.copyWith(
                          color: SaoTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _formatTime(timestamp),
                        style: SaoTheme.labelMedium.copyWith(
                          fontSize: 9,
                          color: SaoTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (isOwn) ...[
            const SizedBox(width: 8),
            // ── Avatar Placeholder (Right) ──
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    SaoTheme.cyan.withValues(alpha: 0.6),
                    SaoTheme.cyan.withValues(alpha: 0.3),
                  ],
                ),
                border: Border.all(
                  color: SaoTheme.cyan.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              child: Center(
                child: Text(
                  userName.isNotEmpty ? userName[0].toUpperCase() : '?',
                  style: SaoTheme.labelMedium.copyWith(
                    color: SaoTheme.bgDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Empty Chat State
// ═════════════════════════════════════════════════════════════════════════════

class _EmptyChat extends StatelessWidget {
  const _EmptyChat();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.chat_bubble_outline,
            size: 64,
            color: SaoTheme.cyan.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          Text(
            'NO_MESSAGES_YET',
            style: SaoTheme.titleSmall.copyWith(
              color: SaoTheme.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Be the first to send a message!',
            style: SaoTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Guild Members Bottom Sheet
// ═════════════════════════════════════════════════════════════════════════════

class _MembersSheet extends ConsumerWidget {
  final String guildId;

  const _MembersSheet({required this.guildId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(guildMembersProvider(guildId));

    return DraggableScrollableSheet(
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: SaoTheme.bgCard,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(24),
            ),
            border: Border(
              top: BorderSide(
                color: SaoTheme.cyan.withValues(alpha: 0.2),
                width: 2,
              ),
            ),
          ),
          child: Column(
            children: [
              // ── Header ──
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(
                      Icons.group,
                      color: SaoTheme.cyan,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    NeonText(
                      'GUILD_MEMBERS',
                      style: SaoTheme.titleSmall,
                      glowColor: SaoTheme.cyan,
                    ),
                  ],
                ),
              ),
              // ── Members List ──
              Expanded(
                child: membersAsync.when(
                  data: (members) {
                    if (members.isEmpty) {
                      return Center(
                        child: Text(
                          'No members found',
                          style: SaoTheme.bodyMedium,
                        ),
                      );
                    }
                    return ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: members.length,
                      itemBuilder: (context, index) {
                        final member = members[index];
                        return _MemberTile(member: member);
                      },
                    );
                  },
                  loading: () => const Center(
                    child: CircularProgressIndicator(),
                  ),
                  error: (err, stack) => Center(
                    child: Text(
                      'Error: $err',
                      style: SaoTheme.bodyMedium.copyWith(
                        color: SaoTheme.red,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Member Tile
// ═════════════════════════════════════════════════════════════════════════════

class _MemberTile extends ConsumerWidget {
  final AppUser member;

  const _MemberTile({required this.member});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Determine rank color
    final rankColor = _getRankColor(member.rank, ref);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassPanel(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        borderColor: SaoTheme.cyan.withValues(alpha: 0.15),
        borderRadius: 8,
        child: Row(
          children: [
            // ── Avatar ──
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    rankColor.withValues(alpha: 0.6),
                    rankColor.withValues(alpha: 0.3),
                  ],
                ),
                border: Border.all(
                  color: rankColor.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              child: Center(
                child: Text(
                  member.displayName.isNotEmpty
                      ? member.displayName[0].toUpperCase()
                      : '?',
                  style: SaoTheme.labelMedium.copyWith(
                    color: SaoTheme.bgDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // ── Member Info ──
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          member.displayName,
                          style: SaoTheme.labelMedium.copyWith(
                            color: SaoTheme.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: SaoTheme.green,
                          boxShadow: SaoTheme.greenGlow(blur: 6),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      // ── Level ──
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: SaoTheme.purple.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(
                            color: SaoTheme.purple.withValues(alpha: 0.4),
                            width: 0.5,
                          ),
                        ),
                        child: Text(
                          'Lv.${member.level}',
                          style: SaoTheme.labelMedium.copyWith(
                            fontSize: 9,
                            color: SaoTheme.purple,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // ── Rank ──
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: rankColor.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(
                            color: rankColor.withValues(alpha: 0.4),
                            width: 0.5,
                          ),
                        ),
                        child: Text(
                          member.rank,
                          style: SaoTheme.labelMedium.copyWith(
                            fontSize: 9,
                            color: rankColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // ── Class ──
                      Expanded(
                        child: Text(
                          member.playerClass,
                          style: SaoTheme.labelMedium.copyWith(
                            fontSize: 9,
                            color: SaoTheme.textMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getRankColor(String rank, WidgetRef ref) {
    final levelConfigAsync = ref.read(levelConfigProvider);
    final levelConfig = levelConfigAsync.when(
      data: (config) => config,
      loading: () => null,
      error: (_, __) => null,
    );
    if (levelConfig != null) {
      for (final r in levelConfig.ranks) {
        if (r.rank == rank) {
          return Color(int.parse('FF${r.colorHex}', radix: 16));
        }
      }
    }
    // Fallback to hardcoded mapping
    switch (rank) {
      case 'S':
        return SaoTheme.gold;
      case 'A':
        return SaoTheme.purple;
      case 'B':
        return SaoTheme.cyan;
      case 'C':
        return SaoTheme.green;
      default:
        return Colors.grey;
    }
  }
}
