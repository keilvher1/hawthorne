import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../providers/firestore_provider.dart';
import '../utils/sao_theme.dart';
import '../widgets/sao_widgets.dart';
import 'live_stream_page.dart';
import 'guild_chat_page.dart';
import 'challenges_page.dart';
import 'invitations_page.dart';

class SocialPage extends ConsumerWidget {
  const SocialPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appUserAsync = ref.watch(appUserProvider);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── 길드 헤더 ──
            appUserAsync.when(
              data: (user) {
                if (user?.guildId != null) {
                  return _GuildHeader(guildId: user!.guildId!, guildName: user.guildName ?? 'Unknown');
                } else {
                  return _NoGuildPrompt(onCreateGuild: () => _showCreateGuildDialog(context, ref));
                }
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Text('Error: $err'),
            ),
            const SizedBox(height: 16),

            // ── 리더보드 ──
            const _Leaderboard(),
            const SizedBox(height: 16),

            // ── 소셜 피드 ──
            const _SocialFeed(),
            const SizedBox(height: 16),

            // ── 액션 버튼 ──
            Row(
              children: [
                Expanded(
                  child: NeonButton(
                    text: 'GUILD CHAT',
                    icon: Icons.chat_bubble_outline,
                    onPressed: () {
                      final user = ref.read(appUserProvider).value;
                      if (user?.guildId != null) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => GuildChatPage(
                              guildId: user!.guildId!,
                              guildName: user.guildName ?? 'Guild',
                            ),
                          ),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('길드에 가입한 후 이용할 수 있습니다')),
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: NeonButton(
                    text: 'CHALLENGE',
                    icon: Icons.sports_kabaddi,
                    color: SaoTheme.orange,
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ChallengesPage()),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: NeonButton(
                    text: 'INVITE',
                    icon: Icons.person_add,
                    color: SaoTheme.green,
                    filled: false,
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const InvitationsPage()),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: NeonButton(
                    text: 'LIVE ROOMS',
                    icon: Icons.live_tv,
                    color: SaoTheme.red,
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const LiveStreamPage()),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _showCreateGuildDialog(BuildContext context, WidgetRef ref) {
    final textController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create Guild'),
        content: TextField(
          controller: textController,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: '길드 이름',
            hintText: 'Guild Name',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final guildName = textController.text.trim();
              if (guildName.isNotEmpty) {
                try {
                  final firestoreService = ref.read(firestoreServiceProvider);
                  await firestoreService.createGuild(name: guildName);
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Guild created successfully!')),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('길드 생성에 실패했습니다. 다시 시도해주세요.')),
                    );
                  }
                }
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }
}

/// Guild header showing real guild data
class _GuildHeader extends ConsumerWidget {
  final String guildId;
  final String guildName;

  const _GuildHeader({
    required this.guildId,
    required this.guildName,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guildAsync = ref.watch(guildStreamProvider(guildId));

    return guildAsync.when(
      data: (guildData) {
        if (guildData == null) {
          return const SizedBox.shrink();
        }

        final guildLevel = guildData['level'] as int? ?? 1;
        final members = guildData['members'] as List<dynamic>? ?? [];
        final memberCount = members.length;
        final guildXp = guildData['xp'] as int? ?? 0;
        final maxXp = guildLevel * 10000;
        final progress = maxXp > 0 ? (guildXp / maxXp).clamp(0.0, 1.0) : 0.0;

        return GlassPanel(
          borderColor: SaoTheme.gold.withValues(alpha: 0.4),
          child: Column(
            children: [
              Row(
                children: [
                  // Guild emblem
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: SaoTheme.gold.withValues(alpha: 0.15),
                      border: Border.all(color: SaoTheme.gold, width: 2),
                    ),
                    child: const Icon(Icons.shield, color: SaoTheme.gold, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        NeonText(guildName.toUpperCase(),
                          style: SaoTheme.titleSmall.copyWith(fontSize: 14),
                          glowColor: SaoTheme.gold,
                        ),
                        Text('Guild Level: $guildLevel • Members: $memberCount',
                          style: SaoTheme.labelMedium.copyWith(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              HudProgressBar(
                label: 'GUILD XP',
                progress: progress,
                valueText: '$guildXp / $maxXp',
                color: SaoTheme.gold,
                height: 6,
              ),
            ],
          ),
        );
      },
      loading: () {
        return GlassPanel(
          borderColor: SaoTheme.gold.withValues(alpha: 0.4),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: SaoTheme.gold.withValues(alpha: 0.15),
                  border: Border.all(color: SaoTheme.gold, width: 2),
                ),
                child: const Icon(Icons.shield, color: SaoTheme.gold, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NeonText(guildName.toUpperCase(),
                      style: SaoTheme.titleSmall.copyWith(fontSize: 14),
                      glowColor: SaoTheme.gold,
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 12,
                      width: 100,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          backgroundColor: SaoTheme.gold.withValues(alpha: 0.1),
                          valueColor: AlwaysStoppedAnimation(
                            SaoTheme.gold.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
      error: (err, stack) {
        return GlassPanel(
          borderColor: SaoTheme.gold.withValues(alpha: 0.4),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: SaoTheme.gold.withValues(alpha: 0.15),
                  border: Border.all(color: SaoTheme.gold, width: 2),
                ),
                child: const Icon(Icons.shield, color: SaoTheme.gold, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NeonText(guildName.toUpperCase(),
                      style: SaoTheme.titleSmall.copyWith(fontSize: 14),
                      glowColor: SaoTheme.gold,
                    ),
                    Text('Error loading guild data',
                      style: SaoTheme.labelMedium.copyWith(fontSize: 11, color: SaoTheme.red),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Prompt to create or join a guild
class _NoGuildPrompt extends StatelessWidget {
  final VoidCallback onCreateGuild;

  const _NoGuildPrompt({required this.onCreateGuild});

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      borderColor: SaoTheme.gold.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.shield_outlined, color: SaoTheme.gold, size: 40),
          const SizedBox(height: 12),
          Text('You are not in a guild yet',
            style: SaoTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          NeonButton(
            text: 'CREATE GUILD',
            icon: Icons.add,
            onPressed: onCreateGuild,
          ),
        ],
      ),
    );
  }
}

/// Leaderboard widget with real data
class _Leaderboard extends ConsumerWidget {
  const _Leaderboard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leaderboardAsync = ref.watch(levelLeaderboardProvider);

    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.leaderboard, color: SaoTheme.cyan, size: 18),
              const SizedBox(width: 8),
              Text('TOP PERFORMERS', style: SaoTheme.titleSmall.copyWith(fontSize: 12)),
            ],
          ),
          const SizedBox(height: 12),
          leaderboardAsync.when(
            data: (users) {
              final topUsers = users.take(5).toList();
              if (topUsers.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Text('No users yet', style: SaoTheme.bodyMedium),
                );
              }
              return Column(
                children: List.generate(topUsers.length, (index) {
                  final user = topUsers[index];
                  final rank = index + 1;
                  Color? medal;
                  if (rank == 1) medal = SaoTheme.gold;
                  if (rank == 2) medal = const Color(0xFFC0C0C0);
                  if (rank == 3) medal = const Color(0xFFCD7F32);

                  return _LeaderboardRow(
                    rank: rank,
                    name: user.displayName.toUpperCase(),
                    level: user.level,
                    hours: user.formattedStudyTime,
                    medal: medal,
                  );
                }),
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, stack) => Text('Error: $err', style: SaoTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

/// Social feed widget with real data
class _SocialFeed extends ConsumerWidget {
  const _SocialFeed();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedAsync = ref.watch(socialFeedProvider);

    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.rss_feed, color: SaoTheme.green, size: 18),
              const SizedBox(width: 8),
              Text('LIVE OPERATIONS FEED', style: SaoTheme.titleSmall.copyWith(fontSize: 12)),
            ],
          ),
          const SizedBox(height: 12),
          feedAsync.when(
            data: (feedItems) {
              if (feedItems.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Text('No activities yet', style: SaoTheme.bodyMedium),
                );
              }
              return Column(
                children: feedItems.map((item) => _FeedItemBuilder(item: item)).toList(),
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, stack) => Text('Error: $err', style: SaoTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

/// Builder for individual feed items with action-based icons and colors
class _FeedItemBuilder extends StatelessWidget {
  final Map<String, dynamic> item;

  const _FeedItemBuilder({required this.item});

  @override
  Widget build(BuildContext context) {
    final userName = item['userName'] as String? ?? 'Unknown';
    final action = item['action'] as String? ?? '';
    final createdAt = item['createdAt'] as Timestamp?;

    final relativeTime = _formatRelativeTime(createdAt);
    final (icon, color) = _getIconAndColor(action);

    return _FeedItem(
      user: userName.toUpperCase(),
      action: action,
      time: relativeTime,
      icon: icon,
      color: color,
    );
  }

  String _formatRelativeTime(Timestamp? timestamp) {
    if (timestamp == null) return 'now';

    final now = DateTime.now();
    final feedTime = timestamp.toDate();
    final diff = now.difference(feedTime);

    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';

    return 'long ago';
  }

  (IconData, Color) _getIconAndColor(String action) {
    action = action.toLowerCase();

    if (action.contains('completed')) {
      return (Icons.check_circle, SaoTheme.green);
    } else if (action.contains('level')) {
      return (Icons.arrow_upward, SaoTheme.cyan);
    } else if (action.contains('badge') || action.contains('achievement')) {
      return (Icons.emoji_events, SaoTheme.gold);
    } else if (action.contains('started') || action.contains('session')) {
      return (Icons.play_circle, SaoTheme.purple);
    } else if (action.contains('joined')) {
      return (Icons.person_add, SaoTheme.cyan);
    } else if (action.contains('quest')) {
      return (Icons.task_alt, SaoTheme.green);
    }

    return (Icons.info_outline, SaoTheme.textMuted);
  }
}

/// Leaderboard row widget
class _LeaderboardRow extends StatelessWidget {
  final int rank;
  final String name;
  final int level;
  final String hours;
  final Color? medal;

  const _LeaderboardRow({
    required this.rank,
    required this.name,
    required this.level,
    required this.hours,
    this.medal,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          // Rank / Medal
          SizedBox(
            width: 28,
            child: medal != null
                ? Icon(Icons.emoji_events, color: medal, size: 20)
                : Text('#$rank', style: SaoTheme.labelMedium.copyWith(
                    color: SaoTheme.textMuted, fontSize: 12,
                  )),
          ),
          const SizedBox(width: 8),
          // Avatar
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: SaoTheme.bgSurface,
              border: Border.all(
                color: medal ?? SaoTheme.glassBorder,
                width: medal != null ? 1.5 : 0.5,
              ),
            ),
            child: Icon(Icons.person, color: medal ?? SaoTheme.textMuted, size: 18),
          ),
          const SizedBox(width: 10),
          // Name + Level
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: SaoTheme.labelLarge.copyWith(fontSize: 12)),
                Text('Lv.$level', style: SaoTheme.labelMedium.copyWith(
                  color: SaoTheme.textMuted, fontSize: 10,
                )),
              ],
            ),
          ),
          // Study time
          Text(hours, style: SaoTheme.labelLarge.copyWith(
            color: SaoTheme.cyan, fontSize: 13,
          )),
        ],
      ),
    );
  }
}

/// Feed item widget
class _FeedItem extends StatelessWidget {
  final String user;
  final String action;
  final String time;
  final IconData icon;
  final Color color;

  const _FeedItem({
    required this.user,
    required this.action,
    required this.time,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.15),
            ),
            child: Icon(icon, color: color, size: 14),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: user,
                    style: SaoTheme.labelLarge.copyWith(
                      color: SaoTheme.cyan, fontSize: 12,
                    ),
                  ),
                  TextSpan(
                    text: ' $action',
                    style: SaoTheme.bodyMedium.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          Text(time, style: SaoTheme.labelMedium.copyWith(
            color: SaoTheme.textMuted, fontSize: 9,
          )),
        ],
      ),
    );
  }
}
