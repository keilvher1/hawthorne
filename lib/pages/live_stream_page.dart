import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../providers/firestore_provider.dart';
import '../models/study_room.dart';
import '../utils/sao_theme.dart';
import '../widgets/sao_widgets.dart';

class LiveStreamPage extends ConsumerWidget {
  const LiveStreamPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch activeStudyRoomsProvider for real-time data
    final activeRoomsAsync = ref.watch(activeStudyRoomsProvider);
    final firestoreService = ref.watch(firestoreServiceProvider);

    return Scaffold(
      backgroundColor: SaoTheme.bgMain(context),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── 뒤로가기 + 헤더 ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back, color: SaoTheme.cyan),
                      onPressed: () => Navigator.pop(context),
                    ),
                    NeonText('LIVE STUDY ROOMS',
                      style: SaoTheme.titleSmall.copyWith(fontSize: 14)),
                  ],
                ),
              ),

              // ── 메인 스트림 영역 (Featured Stream) ──
              activeRoomsAsync.when(
                data: (rooms) {
                  // Find first live room
                  final featuredRoom = rooms.cast<StudyRoom?>().firstWhere(
                    (room) => room?.isLive == true,
                    orElse: () => null,
                  );

                  return GestureDetector(
                    onTap: featuredRoom != null ? () {
                      Navigator.push(context, MaterialPageRoute(
                        builder: (_) => _RoomInteriorPage(
                          roomId: featuredRoom.id,
                          roomName: featuredRoom.name,
                        ),
                      ));
                    } : null,
                    child: Container(
                    height: 220,
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: SaoTheme.bgCard,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: SaoTheme.cyan.withValues(alpha: 0.3)),
                    ),
                    child: Stack(
                      children: [
                        // 비디오 대체
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.live_tv, color: SaoTheme.cyan.withValues(alpha: 0.5), size: 48),
                              const SizedBox(height: 8),
                              Text(
                                featuredRoom != null ? 'FEATURED STREAM' : 'NO ACTIVE STREAMS',
                                style: SaoTheme.labelMedium.copyWith(
                                  color: SaoTheme.textMuted, fontSize: 11, letterSpacing: 2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // LIVE 뱃지(only if featured room exists)
                        if (featuredRoom != null)
                          Positioned(
                            top: 10,
                            left: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: SaoTheme.red,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text('LIVE', style: SaoTheme.labelMedium.copyWith(
                                    color: Colors.white, fontSize: 10,
                                    fontWeight: FontWeight.w800, letterSpacing: 1.5,
                                  )),
                                ],
                              ),
                            ),
                          ),
                        // 시청자 수 (only if featured room exists)
                        if (featuredRoom != null)
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: SaoTheme.bgMain(context).withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.visibility, color: SaoTheme.textPrimary, size: 12),
                                  const SizedBox(width: 4),
                                  Text('${featuredRoom.viewerCount}', style: SaoTheme.labelMedium.copyWith(
                                    color: SaoTheme.textPrimary, fontSize: 11,
                                  )),
                                ],
                              ),
                            ),
                          ),
                        // HUD 오버레이
                        if (featuredRoom != null)
                          Positioned(
                            bottom: 10,
                            right: 10,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                _HudOverlay('SUBJECT', featuredRoom.subject, SaoTheme.cyan),
                                const SizedBox(height: 4),
                                _HudOverlay('MEMBERS', '${featuredRoom.memberCount}', SaoTheme.green),
                                const SizedBox(height: 4),
                                _HudOverlay('OWNER', featuredRoom.ownerName, SaoTheme.orange),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  );
                },
                loading: () => Container(
                  height: 220,
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: SaoTheme.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SaoTheme.cyan.withValues(alpha: 0.3)),
                  ),
                  child: const Center(
                    child: CircularProgressIndicator(color: SaoTheme.cyan),
                  ),
                ),
                error: (err, stack) => Container(
                  height: 220,
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: SaoTheme.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SaoTheme.red.withValues(alpha: 0.3)),
                  ),
                  child: Center(
                    child: Text('스트림을 불러올 수 없습니다. 새로고침해주세요.', style: SaoTheme.bodyMedium.copyWith(color: SaoTheme.red)),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // ── 스트리머 정보 ──
              activeRoomsAsync.when(
                data: (rooms) {
                  final featuredRoom = rooms.cast<StudyRoom?>().firstWhere(
                    (room) => room?.isLive == true,
                    orElse: () => null,
                  );

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: GlassPanel(
                      padding: const EdgeInsets.all(10),
                      child: featuredRoom != null
                          ? Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: SaoTheme.cyan),
                                  ),
                                  child: const Icon(Icons.person, color: SaoTheme.cyan, size: 20),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(featuredRoom.ownerName, style: SaoTheme.labelLarge.copyWith(fontSize: 13)),
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: SaoTheme.cyan.withValues(alpha: 0.15),
                                              borderRadius: BorderRadius.circular(3),
                                            ),
                                            child: Text('${featuredRoom.memberCount}', style: SaoTheme.labelMedium.copyWith(
                                              color: SaoTheme.cyan, fontSize: 9,
                                            )),
                                          ),
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: SaoTheme.purple.withValues(alpha: 0.15),
                                              borderRadius: BorderRadius.circular(3),
                                            ),
                                            child: Text(featuredRoom.subject, style: SaoTheme.labelMedium.copyWith(
                                              color: SaoTheme.purple, fontSize: 9,
                                            )),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Text('${featuredRoom.viewerCount}👁️', style: SaoTheme.labelLarge.copyWith(
                                  color: SaoTheme.cyan, fontSize: 13,
                                )),
                              ],
                            )
                          : Center(
                              child: Text('No active streams', style: SaoTheme.bodyMedium.copyWith(color: SaoTheme.textMuted)),
                            ),
                    ),
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: GlassPanel(
                    padding: EdgeInsets.all(10),
                    child: Center(
                      child: CircularProgressIndicator(color: SaoTheme.cyan),
                    ),
                  ),
                ),
                error: (err, stack) => const SizedBox.shrink(),
              ),
              const SizedBox(height: 12),

              // ── 채팅 패널 ──
              activeRoomsAsync.when(
                data: (rooms) {
                  final featuredRoom = rooms.cast<StudyRoom?>().firstWhere(
                    (room) => room?.isLive == true,
                    orElse: () => null,
                  );

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: featuredRoom != null
                        ? _ChatSection(roomId: featuredRoom.id, firestoreService: firestoreService)
                        : GlassPanel(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.chat_bubble_outline, color: SaoTheme.cyan, size: 16),
                                    const SizedBox(width: 6),
                                    Text('LIVE CHAT', style: SaoTheme.titleSmall.copyWith(fontSize: 11)),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  height: 140,
                                  child: Center(
                                    child: Text('No active chat', style: SaoTheme.bodyMedium.copyWith(color: SaoTheme.textMuted)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  );
                },
                loading: () => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: GlassPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.chat_bubble_outline, color: SaoTheme.cyan, size: 16),
                            const SizedBox(width: 6),
                            Text('LIVE CHAT', style: SaoTheme.titleSmall.copyWith(fontSize: 11)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const SizedBox(
                          height: 140,
                          child: Center(
                            child: CircularProgressIndicator(color: SaoTheme.cyan),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                error: (err, stack) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: GlassPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.chat_bubble_outline, color: SaoTheme.cyan, size: 16),
                            const SizedBox(width: 6),
                            Text('LIVE CHAT', style: SaoTheme.titleSmall.copyWith(fontSize: 11)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 140,
                          child: Center(
                            child: Text('Error loading chat', style: SaoTheme.bodyMedium.copyWith(color: SaoTheme.red)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ── STUDY ROOMS 그리드 ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: NeonText('STUDY ROOMS', style: SaoTheme.titleSmall.copyWith(fontSize: 12)),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: activeRoomsAsync.when(
                  data: (rooms) {
                    if (rooms.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text('No active study rooms', style: SaoTheme.bodyMedium.copyWith(color: SaoTheme.textMuted)),
                        ),
                      );
                    }

                    return GridView.builder(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        childAspectRatio: 1.2,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                      ),
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: rooms.length,
                      itemBuilder: (context, index) {
                        final room = rooms[index];
                        return _RoomCard(
                          room: room,
                          onJoin: () async {
                            try {
                              await firestoreService.joinStudyRoom(room.id);
                              if (context.mounted) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => _RoomInteriorPage(
                                      roomId: room.id,
                                      roomName: room.name,
                                    ),
                                  ),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('입장 실패: ${e.toString()}'),
                                    backgroundColor: SaoTheme.red,
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              }
                            }
                          },
                        );
                      },
                    );
                  },
                  loading: () => GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.2,
                    children: List.generate(
                      4,
                      (index) => const GlassPanel(
                        child: Center(
                          child: CircularProgressIndicator(color: SaoTheme.cyan),
                        ),
                      ),
                    ),
                  ),
                  error: (err, stack) => Center(
                    child: Text('Error loading rooms', style: SaoTheme.bodyMedium.copyWith(color: SaoTheme.red)),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ── GO LIVE 버튼 ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: NeonButton(
                  text: 'GO LIVE',
                  icon: Icons.videocam,
                  onPressed: () => _showCreateRoomDialog(context, firestoreService),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  void _showCreateRoomDialog(BuildContext context, dynamic firestoreService) {
    final nameController = TextEditingController();
    final subjectController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: SaoTheme.bgCard,
        title: Text('CREATE STUDY ROOM', style: SaoTheme.titleSmall.copyWith(color: SaoTheme.cyan)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              textInputAction: TextInputAction.next,
              style: SaoTheme.bodyMedium,
              decoration: InputDecoration(
                labelText: 'Room name',
                labelStyle: SaoTheme.bodyMedium.copyWith(color: SaoTheme.cyan),
                hintText: 'Room name',
                hintStyle: SaoTheme.bodyMedium.copyWith(color: SaoTheme.textMuted),
                filled: true,
                fillColor: SaoTheme.bgMain(context),
                border: OutlineInputBorder(
                  borderSide: const BorderSide(color: SaoTheme.cyan),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: subjectController,
              textInputAction: TextInputAction.done,
              keyboardType: TextInputType.text,
              style: SaoTheme.bodyMedium,
              decoration: InputDecoration(
                labelText: 'Subject',
                labelStyle: SaoTheme.bodyMedium.copyWith(color: SaoTheme.cyan),
                hintText: 'Subject',
                hintStyle: SaoTheme.bodyMedium.copyWith(color: SaoTheme.textMuted),
                filled: true,
                fillColor: SaoTheme.bgMain(context),
                border: OutlineInputBorder(
                  borderSide: const BorderSide(color: SaoTheme.cyan),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('CANCEL', style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textMuted)),
          ),
          TextButton(
            onPressed: () async {
              if (nameController.text.isEmpty || subjectController.text.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please fill in all fields'),
                    backgroundColor: SaoTheme.red,
                  ),
                );
                return;
              }

              try {
                await firestoreService.createStudyRoom(
                  name: nameController.text,
                  subject: subjectController.text,
                );

                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Room created and going live!'),
                      backgroundColor: SaoTheme.green,
                      duration: Duration(seconds: 2),
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('방 생성에 실패했습니다. 다시 시도해주세요.'),
                      backgroundColor: SaoTheme.red,
                    ),
                  );
                }
              }
            },
            child: Text('CREATE', style: SaoTheme.labelMedium.copyWith(color: SaoTheme.green)),
          ),
        ],
      ),
    );
  }
}

class _HudOverlay extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _HudOverlay(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: SaoTheme.bgMain(context).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: SaoTheme.labelMedium.copyWith(
            color: color.withValues(alpha: 0.7), fontSize: 8, letterSpacing: 1,
          )),
          const SizedBox(width: 6),
          Text(value, style: SaoTheme.labelLarge.copyWith(
            color: color, fontSize: 11, fontWeight: FontWeight.w700,
          )),
        ],
      ),
    );
  }
}

class _ChatMessage extends StatelessWidget {
  final String user;
  final int level;
  final String msg;

  const _ChatMessage({required this.user, required this.level, required this.msg});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: SaoTheme.cyan.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text('$level', style: SaoTheme.labelMedium.copyWith(
              color: SaoTheme.cyan, fontSize: 8,
            )),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: '$user: ',
                    style: SaoTheme.labelLarge.copyWith(
                      color: SaoTheme.cyan, fontSize: 11,
                    ),
                  ),
                  TextSpan(
                    text: msg,
                    style: SaoTheme.bodyMedium.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatSection extends ConsumerStatefulWidget {
  final String roomId;
  final dynamic firestoreService;

  const _ChatSection({
    required this.roomId,
    required this.firestoreService,
  });

  @override
  ConsumerState<_ChatSection> createState() => _ChatSectionState();
}

class _ChatSectionState extends ConsumerState<_ChatSection> {
  late TextEditingController _messageController;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;

    setState(() => _isSending = true);

    try {
      await widget.firestoreService.sendChatMessage(
        roomId: widget.roomId,
        message: message,
      );
      _messageController.clear();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send: ${e.toString()}'),
            backgroundColor: SaoTheme.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatAsync = ref.watch(chatStreamProvider(widget.roomId));

    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.chat_bubble_outline, color: SaoTheme.cyan, size: 16),
              const SizedBox(width: 6),
              Text('LIVE CHAT', style: SaoTheme.titleSmall.copyWith(fontSize: 11)),
            ],
          ),
          const SizedBox(height: 10),
          chatAsync.when(
            data: (messages) {
              // Reverse messages for display (newest last)
              final reversedMessages = messages.reversed.toList();

              return SizedBox(
                height: 140,
                child: reversedMessages.isEmpty
                    ? Center(
                        child: Text('No messages yet', style: SaoTheme.bodyMedium.copyWith(color: SaoTheme.textMuted)),
                      )
                    : ListView.builder(
                        itemCount: reversedMessages.length,
                        itemBuilder: (context, index) {
                          final msg = reversedMessages[index];
                          return _ChatMessage(
                            user: msg['userName'] ?? 'Unknown',
                            level: (msg['level'] as num?)?.toInt() ?? 1,
                            msg: msg['message'] ?? '',
                          );
                        },
                      ),
              );
            },
            loading: () => const SizedBox(
              height: 140,
              child: Center(
                child: CircularProgressIndicator(color: SaoTheme.cyan),
              ),
            ),
            error: (err, stack) => SizedBox(
              height: 140,
              child: Center(
                child: Text('Error loading chat', style: SaoTheme.bodyMedium.copyWith(color: SaoTheme.red)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 40,
            decoration: BoxDecoration(
              color: SaoTheme.bgMain(context),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: SaoTheme.glassBorder),
            ),
            child: Row(
              children: [
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    style: SaoTheme.bodyMedium.copyWith(fontSize: 12),
                    decoration: InputDecoration(
                      hintText: '메시지를 입력하세요...',
                      hintStyle: SaoTheme.bodyMedium.copyWith(
                        color: SaoTheme.textMuted, fontSize: 12,
                      ),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                    enabled: !_isSending,
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, color: SaoTheme.cyan, size: 18),
                  onPressed: _isSending ? null : _sendMessage,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════
//  Room Interior Page — 방 입장 후 화면
// ══════════════════════════════════════════

class _RoomInteriorPage extends ConsumerWidget {
  final String roomId;
  final String roomName;

  const _RoomInteriorPage({required this.roomId, required this.roomName});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final firestoreService = ref.watch(firestoreServiceProvider);

    return Scaffold(
      backgroundColor: SaoTheme.bgMain(context),
      body: SafeArea(
        child: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('studyRooms')
              .doc(roomId)
              .snapshots(),
          builder: (context, snapshot) {
            final roomData = snapshot.data?.data() as Map<String, dynamic>?;
            final members = List<String>.from(roomData?['members'] ?? []);
            final subject = roomData?['subject'] ?? '';
            final ownerName = roomData?['ownerName'] ?? '';
            final isLive = roomData?['isLive'] ?? false;
            final viewerCount = (roomData?['viewerCount'] as num?)?.toInt() ?? 0;

            return Column(
              children: [
                // ── 헤더 ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: SaoTheme.cyan),
                        onPressed: () => Navigator.pop(context),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            NeonText(roomName.toUpperCase(),
                                style: SaoTheme.titleSmall.copyWith(fontSize: 13)),
                            Row(
                              children: [
                                if (isLive)
                                  Container(
                                    margin: const EdgeInsets.only(right: 6),
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: SaoTheme.red,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: Text('LIVE', style: SaoTheme.labelMedium.copyWith(
                                      color: Colors.white, fontSize: 8, fontWeight: FontWeight.w800,
                                    )),
                                  ),
                                Text(subject, style: SaoTheme.labelMedium.copyWith(
                                  color: SaoTheme.purple, fontSize: 10,
                                )),
                                const SizedBox(width: 8),
                                const Icon(Icons.visibility, color: SaoTheme.textMuted, size: 11),
                                const SizedBox(width: 2),
                                Text('$viewerCount', style: SaoTheme.labelMedium.copyWith(fontSize: 10)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // LEAVE 버튼
                      TextButton.icon(
                        icon: const Icon(Icons.exit_to_app, color: SaoTheme.red, size: 16),
                        label: Text('LEAVE', style: SaoTheme.labelMedium.copyWith(
                          color: SaoTheme.red, fontSize: 10,
                        )),
                        onPressed: () async {
                          try {
                            await firestoreService.leaveStudyRoom(roomId);
                          } catch (_) {}
                          if (context.mounted) Navigator.pop(context);
                        },
                      ),
                    ],
                  ),
                ),

                // ── 멤버 목록 (가로 스크롤) ──
                Container(
                  height: 60,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  child: GlassPanel(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.group, color: SaoTheme.cyan, size: 14),
                        const SizedBox(width: 6),
                        Text('MEMBERS (${members.length})',
                            style: SaoTheme.labelMedium.copyWith(
                                color: SaoTheme.cyan, fontSize: 9, letterSpacing: 1)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: members.isEmpty
                              ? Text('참여자 없음',
                                  style: SaoTheme.bodyMedium.copyWith(
                                      color: SaoTheme.textMuted, fontSize: 10))
                              : ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: members.length,
                                  itemBuilder: (context, index) {
                                    return _MemberChip(
                                      userId: members[index],
                                      isOwner: members[index] == (roomData?['ownerId'] ?? ''),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // ── 스트림 영역 (상단) ──
                Container(
                  height: 160,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: SaoTheme.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SaoTheme.cyan.withValues(alpha: 0.3)),
                  ),
                  child: Stack(
                    children: [
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.live_tv, color: SaoTheme.cyan.withValues(alpha: 0.4), size: 36),
                            const SizedBox(height: 6),
                            Text('함께 공부하는 중...',
                                style: SaoTheme.bodyMedium.copyWith(
                                    color: SaoTheme.textMuted, fontSize: 11)),
                            const SizedBox(height: 4),
                            Text('$ownerName님의 스터디룸',
                                style: SaoTheme.labelMedium.copyWith(
                                    color: SaoTheme.cyan, fontSize: 10)),
                          ],
                        ),
                      ),
                      // HUD 오버레이
                      Positioned(
                        bottom: 8,
                        right: 8,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _HudOverlay('SUBJECT', subject, SaoTheme.cyan),
                            const SizedBox(height: 3),
                            _HudOverlay('MEMBERS', '${members.length}', SaoTheme.green),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // ── 채팅 영역 (확장됨) ──
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: _ChatSection(roomId: roomId, firestoreService: firestoreService),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MemberChip extends StatelessWidget {
  final String userId;
  final bool isOwner;

  const _MemberChip({required this.userId, required this.isOwner});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('users').doc(userId).get(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data() as Map<String, dynamic>?;
        final displayName = data?['displayName'] ?? data?['email']?.toString().split('@').first ?? '...';
        final level = (data?['level'] as num?)?.toInt() ?? 1;

        return Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isOwner
                ? SaoTheme.orange.withValues(alpha: 0.15)
                : SaoTheme.cyan.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isOwner
                  ? SaoTheme.orange.withValues(alpha: 0.4)
                  : SaoTheme.cyan.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 온라인 표시
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: SaoTheme.green,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: SaoTheme.green.withValues(alpha: 0.5), blurRadius: 4),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Text('Lv.$level', style: SaoTheme.labelMedium.copyWith(
                color: SaoTheme.cyan, fontSize: 8,
              )),
              const SizedBox(width: 3),
              Text(displayName, style: SaoTheme.labelMedium.copyWith(
                color: isOwner ? SaoTheme.orange : SaoTheme.textPrimary, fontSize: 9,
              )),
              if (isOwner) ...[
                const SizedBox(width: 3),
                const Icon(Icons.star, color: SaoTheme.orange, size: 9),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _RoomCard extends StatelessWidget {
  final StudyRoom room;
  final VoidCallback onJoin;

  const _RoomCard({
    required this.room,
    required this.onJoin,
  });

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (room.isLive)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: SaoTheme.red.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text('LIVE', style: SaoTheme.labelMedium.copyWith(
                    color: SaoTheme.red, fontSize: 8, fontWeight: FontWeight.w800,
                  )),
                ),
              Row(
                children: [
                  const Icon(Icons.visibility, color: SaoTheme.textMuted, size: 10),
                  const SizedBox(width: 3),
                  Text('${room.viewerCount}', style: SaoTheme.labelMedium.copyWith(
                    fontSize: 9,
                  )),
                ],
              ),
            ],
          ),
          // 아이콘
          Center(
            child: Icon(Icons.person_outline, color: SaoTheme.cyan.withValues(alpha: 0.5), size: 28),
          ),
          // 정보
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(room.name, style: SaoTheme.labelLarge.copyWith(fontSize: 10),
                overflow: TextOverflow.ellipsis, maxLines: 1),
              Row(
                children: [
                  const Icon(Icons.person_outline, color: SaoTheme.textMuted, size: 9),
                  const SizedBox(width: 2),
                  Text(room.ownerName, style: SaoTheme.labelMedium.copyWith(
                    color: SaoTheme.textMuted, fontSize: 8,
                  )),
                  const SizedBox(width: 6),
                  Text(room.subject, style: SaoTheme.labelMedium.copyWith(
                    color: SaoTheme.purple, fontSize: 8,
                  )),
                ],
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  const Icon(Icons.group, color: SaoTheme.green, size: 9),
                  const SizedBox(width: 2),
                  Text('${room.memberCount}/${room.maxMembers}',
                    style: SaoTheme.labelMedium.copyWith(color: SaoTheme.green, fontSize: 8)),
                ],
              ),
            ],
          ),
          // Join 버튼
          SizedBox(
            width: double.infinity,
            height: 24,
            child: NeonButton(
              text: 'JOIN',
              onPressed: onJoin,
            ),
          ),
        ],
      ),
    );
  }
}
