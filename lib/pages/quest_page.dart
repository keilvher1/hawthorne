import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../utils/sao_theme.dart';
import '../widgets/sao_widgets.dart';
import '../providers/firestore_provider.dart';
import '../providers/config_provider.dart';
import '../models/game_config.dart';
import '../models/app_user.dart' as app_user;

class QuestPage extends ConsumerStatefulWidget {
  const QuestPage({super.key});

  @override
  ConsumerState<QuestPage> createState() => _QuestPageState();
}

class _QuestPageState extends ConsumerState<QuestPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          // ── 탭 바 ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Container(
              decoration: BoxDecoration(
                color: SaoTheme.bgCard,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: SaoTheme.glassBorder),
              ),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  color: SaoTheme.cyan.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: SaoTheme.cyan),
                ),
                labelStyle: SaoTheme.labelLarge.copyWith(
                  fontSize: 12, letterSpacing: 2,
                ),
                unselectedLabelColor: SaoTheme.textMuted,
                labelColor: SaoTheme.cyan,
                dividerHeight: 0,
                tabs: const [
                  Tab(text: 'QUESTS'),
                  Tab(text: 'STORE'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // ── 탭 내용 ──
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                const _QuestsTab(),
                const _StoreTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════
//  퀘스트 탭
// ══════════════════════════════════════════
class _QuestsTab extends ConsumerStatefulWidget {
  const _QuestsTab();

  @override
  ConsumerState<_QuestsTab> createState() => _QuestsTabState();
}

class _QuestsTabState extends ConsumerState<_QuestsTab> {
  int _weeklyTotalMinutes = 0;

  @override
  void initState() {
    super.initState();
    _loadWeeklyData();
  }

  Future<void> _loadWeeklyData() async {
    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      final weeklyMap = await firestoreService.getWeeklyStudyMinutes();
      final total = weeklyMap.values.fold<int>(0, (sum, v) => sum + v);
      if (mounted) {
        setState(() => _weeklyTotalMinutes = total);
      }
    } catch (_) {}
  }

  /// Helper to get progress for a quest based on titleKey
  ({double progress, String progressText, bool isCompleted, bool isClaimed}) _getProgressForQuest(
    QuestDefinition quest,
    app_user.AppUser user,
    bool focusCompleted,
    String todayString,
  ) {
    final claimedQuests = user.claimedQuests;

    // Determine which metric to use based on titleKey
    late double progress;
    late String progressText;
    late bool isCompleted;
    late String claimKey;

    switch (quest.titleKey) {
      case 'totalStudyMinutes':
        if (quest.type == 'weekly') {
          progress = user.weeklyStudyGoalMinutes > 0
              ? (_weeklyTotalMinutes / user.weeklyStudyGoalMinutes).clamp(0.0, 1.0)
              : 0.0;
          final weeklyHours = _weeklyTotalMinutes / 60;
          final weeklyGoalHours = user.weeklyStudyGoalMinutes / 60;
          progressText = '${weeklyHours.toStringAsFixed(1)} / ${weeklyGoalHours.toStringAsFixed(1)}h';
          isCompleted = progress >= 1.0;
          claimKey = 'weekly_study_$todayString';
        } else {
          progress = user.dailyStudyGoalMinutes > 0
              ? (user.todayStudyMinutes / user.dailyStudyGoalMinutes).clamp(0.0, 1.0)
              : 0.0;
          final studyHours = user.todayStudyMinutes / 60;
          final goalHours = user.dailyStudyGoalMinutes / 60;
          progressText = '${studyHours.toStringAsFixed(1)} / ${goalHours.toStringAsFixed(1)}h';
          isCompleted = progress >= 1.0;
          claimKey = 'daily_study_$todayString';
        }
        break;

      case 'sessionCount':
        progress = user.dailySessionGoal > 0
            ? (user.todaySessions / user.dailySessionGoal).clamp(0.0, 1.0)
            : 0.0;
        progressText = '${user.todaySessions} / ${user.dailySessionGoal}';
        isCompleted = progress >= 1.0;
        claimKey = 'daily_sessions_$todayString';
        break;

      case 'avgFocusScore':
        progress = focusCompleted ? 1.0 : (user.avgFocusScore / 0.8).clamp(0.0, 1.0);
        progressText = focusCompleted ? 'COMPLETE' : '${(user.avgFocusScore * 100).toStringAsFixed(0)}%';
        isCompleted = focusCompleted;
        claimKey = 'daily_focus_$todayString';
        break;

      case 'streakDays':
        progress = (user.questDaysCompleted / 5).clamp(0.0, 1.0);
        progressText = '${user.questDaysCompleted} / 5 days';
        isCompleted = progress >= 1.0;
        claimKey = 'weekly_streak_$todayString';
        break;

      default:
        progress = 0.0;
        progressText = 'N/A';
        isCompleted = false;
        claimKey = '${quest.id}_$todayString';
    }

    final isClaimed = claimedQuests.contains(claimKey);
    return (progress: progress, progressText: progressText, isCompleted: isCompleted, isClaimed: isClaimed);
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(appUserProvider);
    final dailyQuestsAsync = ref.watch(dailyQuestDefinitionsProvider);
    final weeklyQuestsAsync = ref.watch(weeklyQuestDefinitionsProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: userAsync.when(
        data: (user) {
          if (user == null) {
            return Center(
              child: Text(
                'Loading user data...',
                style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textMuted),
              ),
            );
          }

          final today = DateTime.now();
          final todayString = '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
          final focusCompleted = user.avgFocusScore >= 0.8;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── DAILY QUESTS ──
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  NeonText('DAILY QUESTS', style: SaoTheme.titleSmall.copyWith(fontSize: 13)),
                  const Row(
                    children: [
                      Icon(Icons.refresh, color: SaoTheme.textMuted, size: 14),
                      SizedBox(width: 4),
                      _TimerWidget(),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              dailyQuestsAsync.when(
                data: (dailyQuests) {
                  return Column(
                    children: dailyQuests
                        .where((q) => q.isActive)
                        .map((quest) {
                          final questData = _getProgressForQuest(quest, user, focusCompleted, todayString);
                          return _QuestCard(
                            title: quest.title,
                            progress: questData.progress,
                            progressText: questData.progressText,
                            xp: quest.xpReward,
                            difficulty: quest.difficulty,
                            isCompleted: questData.isCompleted,
                            badge: quest.badge,
                            questId: quest.id,
                            coinReward: quest.coinReward,
                            isClaimed: questData.isClaimed,
                          );
                        })
                        .toList(),
                  );
                },
                loading: () => const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(SaoTheme.cyan),
                  ),
                ),
                error: (err, stack) => Center(
                  child: Text(
                    'Failed to load daily quests',
                    style: SaoTheme.labelMedium.copyWith(color: SaoTheme.red),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // ── WEEKLY CHALLENGES ──
              NeonText('WEEKLY CHALLENGES', style: SaoTheme.titleSmall.copyWith(fontSize: 13)),
              const SizedBox(height: 12),
              weeklyQuestsAsync.when(
                data: (weeklyQuests) {
                  return Column(
                    children: weeklyQuests
                        .where((q) => q.isActive)
                        .map((quest) {
                          final questData = _getProgressForQuest(quest, user, focusCompleted, todayString);
                          return _QuestCard(
                            title: quest.title,
                            progress: questData.progress,
                            progressText: questData.progressText,
                            xp: quest.xpReward,
                            difficulty: quest.difficulty,
                            isCompleted: questData.isCompleted,
                            badge: quest.badge,
                            color: SaoTheme.gold,
                            questId: quest.id,
                            coinReward: quest.coinReward,
                            isClaimed: questData.isClaimed,
                          );
                        })
                        .toList(),
                  );
                },
                loading: () => const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(SaoTheme.cyan),
                  ),
                ),
                error: (err, stack) => Center(
                  child: Text(
                    'Failed to load weekly quests',
                    style: SaoTheme.labelMedium.copyWith(color: SaoTheme.red),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          );
        },
        loading: () => const Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(SaoTheme.cyan),
          ),
        ),
        error: (err, stack) => Center(
          child: Text(
            '문제가 발생했습니다. 다시 시도해주세요.',
            style: SaoTheme.labelMedium.copyWith(color: SaoTheme.red),
          ),
        ),
      ),
    );
  }
}

/// Timer widget that updates every second
class _TimerWidget extends StatefulWidget {
  const _TimerWidget();

  @override
  State<_TimerWidget> createState() => _TimerWidgetState();
}

class _TimerWidgetState extends State<_TimerWidget> {
  late String _timeUntilMidnight;

  @override
  void initState() {
    super.initState();
    _updateTime();
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) {
        setState(() => _updateTime());
      }
      return mounted;
    });
  }

  void _updateTime() {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final diff = tomorrow.difference(now);
    final hours = diff.inHours;
    final minutes = diff.inMinutes % 60;
    final seconds = diff.inSeconds % 60;
    _timeUntilMidnight =
        '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Text(_timeUntilMidnight,
        style: SaoTheme.labelMedium.copyWith(
          color: SaoTheme.textMuted,
          fontSize: 10,
        ));
  }
}

class _QuestCard extends ConsumerWidget {
  final String title;
  final double progress;
  final String progressText;
  final int xp;
  final int difficulty;
  final bool isCompleted;
  final String? badge;
  final Color color;
  final String? questId;
  final int? coinReward;
  final bool isClaimed;

  const _QuestCard({
    required this.title,
    required this.progress,
    required this.progressText,
    required this.xp,
    required this.difficulty,
    required this.isCompleted,
    this.badge,
    this.color = SaoTheme.cyan,
    this.questId,
    this.coinReward,
    this.isClaimed = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassPanel(
        borderColor: isCompleted
            ? SaoTheme.green.withValues(alpha: 0.5)
            : SaoTheme.glassBorder,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // 체크박스
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCompleted ? SaoTheme.green : Colors.transparent,
                    border: Border.all(
                      color: isCompleted ? SaoTheme.green : SaoTheme.textMuted,
                    ),
                  ),
                  child: isCompleted
                      ? Icon(Icons.check, size: 14, color: SaoTheme.textPrimaryOf(context))
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: SaoTheme.labelLarge.copyWith(
                      fontSize: 14,
                      color: isCompleted ? SaoTheme.green : SaoTheme.textPrimary,
                      decoration: isCompleted ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
                // XP 태그 + CLAIM/CLAIMED button
                if (isCompleted && !isClaimed && questId != null)
                  InkWell(
                    onTap: () => _handleClaimReward(context, ref),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: SaoTheme.green.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: SaoTheme.green.withValues(alpha: 0.5)),
                      ),
                      child: Text('CLAIM', style: SaoTheme.labelMedium.copyWith(
                        color: SaoTheme.green, fontSize: 10, fontWeight: FontWeight.w700,
                      )),
                    ),
                  )
                else if (isClaimed)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: SaoTheme.textMuted.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: SaoTheme.textMuted.withValues(alpha: 0.3)),
                    ),
                    child: Text('CLAIMED', style: SaoTheme.labelMedium.copyWith(
                      color: SaoTheme.textMuted, fontSize: 10, fontWeight: FontWeight.w700,
                    )),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: color.withValues(alpha: 0.3)),
                    ),
                    child: Text('+$xp XP', style: SaoTheme.labelMedium.copyWith(
                      color: color, fontSize: 10, fontWeight: FontWeight.w700,
                    )),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                // 난이도 별
                Semantics(
                  label: '난이도: $difficulty / 3',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(3, (i) => Icon(
                      i < difficulty ? Icons.star : Icons.star_border,
                      color: i < difficulty ? SaoTheme.gold : SaoTheme.textMuted,
                      size: 14,
                    )),
                  ),
                ),
                const SizedBox(width: 8),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: SaoTheme.purple.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(badge!, style: SaoTheme.labelMedium.copyWith(
                      color: SaoTheme.purple, fontSize: 8, fontWeight: FontWeight.w700,
                    )),
                  ),
                const Spacer(),
                if (coinReward != null && (isCompleted || isClaimed))
                  Row(
                    children: [
                      const Icon(Icons.monetization_on, color: SaoTheme.gold, size: 12),
                      const SizedBox(width: 3),
                      Text('+$coinReward', style: SaoTheme.labelMedium.copyWith(
                        color: SaoTheme.gold, fontSize: 10, fontWeight: FontWeight.w700,
                      )),
                      const SizedBox(width: 8),
                    ],
                  ),
                Text(progressText, style: SaoTheme.labelMedium.copyWith(
                  color: isCompleted ? SaoTheme.green : SaoTheme.textSecondary,
                  fontSize: 11,
                )),
              ],
            ),
            if (!isCompleted) ...[
              const SizedBox(height: 8),
              HudProgressBar(
                label: '',
                progress: progress,
                valueText: '',
                color: color,
                height: 4,
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _handleClaimReward(BuildContext context, WidgetRef ref) async {
    if (questId == null || coinReward == null) return;

    try {
      final result = await ref.read(firestoreServiceProvider).claimQuestReward(
        questId: questId!,
        xpReward: xp,
        coinReward: coinReward!,
      );

      if (context.mounted) {
        if (result['success'] ?? false) {
          final xpEarned = result['xpEarned'] as int?;
          final coinsEarned = result['coinsEarned'] as int?;
          final newLevel = result['newLevel'] as int?;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Reward claimed! +$xpEarned XP, +$coinsEarned coins'
                '${newLevel != null ? ', Level UP: $newLevel' : ''}',
                style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textPrimary),
              ),
              backgroundColor: SaoTheme.green.withValues(alpha: 0.8),
              duration: const Duration(seconds: 2),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result['message'] ?? 'Failed to claim reward',
                style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textPrimary),
              ),
              backgroundColor: SaoTheme.red.withValues(alpha: 0.8),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '문제가 발생했습니다. 다시 시도해주세요.',
              style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textPrimary),
            ),
            backgroundColor: SaoTheme.red.withValues(alpha: 0.8),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }
}

// ══════════════════════════════════════════
//  스토어 탭
// ══════════════════════════════════════════
class _StoreTab extends ConsumerWidget {
  const _StoreTab();

  /// Convert icon name string to IconData
  IconData _getIconForName(String? iconName) {
    switch (iconName?.toLowerCase()) {
      case 'shield':
        return Icons.shield;
      case 'water':
        return Icons.water;
      case 'forest':
        return Icons.forest;
      case 'auto_awesome':
        return Icons.auto_awesome;
      case 'person':
        return Icons.person;
      case 'auto_fix_high':
        return Icons.auto_fix_high;
      case 'school':
        return Icons.school;
      case 'nightlight':
        return Icons.nightlight;
      case 'blur_on':
        return Icons.blur_on;
      case 'local_fire_department':
        return Icons.local_fire_department;
      case 'grid_4x4':
        return Icons.grid_4x4;
      case 'gradient':
        return Icons.gradient;
      default:
        return Icons.shopping_bag;
    }
  }

  /// Get color for store item based on category or default
  Color _getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'hud_theme':
        return SaoTheme.cyan;
      case 'avatar_skin':
        return SaoTheme.purple;
      case 'timer_effect':
        return SaoTheme.orange;
      default:
        return SaoTheme.cyan;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(appUserProvider);
    final storeItemsAsync = ref.watch(storeItemsProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: userAsync.when(
        data: (user) {
          // Format coins with comma separator
          final formattedCoins = NumberFormat('#,###').format(user?.coins ?? 0);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 코인 잔고
              GlassPanel(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.monetization_on, color: SaoTheme.gold, size: 24),
                        const SizedBox(width: 8),
                        Text('YOUR COINS', style: SaoTheme.labelMedium.copyWith(
                          fontSize: 11, letterSpacing: 2,
                        )),
                      ],
                    ),
                    NeonText(formattedCoins, style: SaoTheme.statNumber.copyWith(
                      fontSize: 22, color: SaoTheme.gold,
                    ), glowColor: SaoTheme.gold),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Dynamic store items grouped by category
              storeItemsAsync.when(
                data: (storeItems) {
                  // Group items by category
                  final itemsByCategory = <String, List<StoreItem>>{};
                  for (final item in storeItems.where((i) => i.isActive)) {
                    itemsByCategory.putIfAbsent(item.category, () => []).add(item);
                  }

                  // Sort categories for consistent display
                  final categoryOrder = ['hud_theme', 'avatar_skin', 'timer_effect'];
                  final sortedCategories = itemsByCategory.keys
                      .toList()
                      ..sort((a, b) => (categoryOrder.indexOf(a) - categoryOrder.indexOf(b)));

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: sortedCategories.map((category) {
                      final items = itemsByCategory[category] ?? [];
                      final categoryLabel = _getCategoryLabelFromKey(category);

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          NeonText(categoryLabel, style: SaoTheme.titleSmall.copyWith(fontSize: 12)),
                          const SizedBox(height: 8),
                          _StoreItemGrid(
                            items: items,
                            getIcon: _getIconForName,
                            getCategoryColor: _getCategoryColor,
                          ),
                          const SizedBox(height: 16),
                        ],
                      );
                    }).toList(),
                  );
                },
                loading: () => const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(SaoTheme.cyan),
                  ),
                ),
                error: (err, stack) => Center(
                  child: Text(
                    'Failed to load store items',
                    style: SaoTheme.labelMedium.copyWith(color: SaoTheme.red),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          );
        },
        loading: () => const Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(SaoTheme.cyan),
          ),
        ),
        error: (err, stack) => Center(
          child: Text(
            '문제가 발생했습니다. 다시 시도해주세요.',
            style: SaoTheme.labelMedium.copyWith(color: SaoTheme.red),
          ),
        ),
      ),
    );
  }

  /// Convert category key to display label
  String _getCategoryLabelFromKey(String category) {
    switch (category.toLowerCase()) {
      case 'hud_theme':
        return 'HUD THEMES';
      case 'avatar_skin':
        return 'AVATAR SKINS';
      case 'timer_effect':
        return 'TIMER EFFECTS';
      default:
        return category.toUpperCase();
    }
  }
}


class _StoreItemGrid extends ConsumerWidget {
  final List<StoreItem> items;
  final IconData Function(String?) getIcon;
  final Color Function(String) getCategoryColor;

  const _StoreItemGrid({
    required this.items,
    required this.getIcon,
    required this.getCategoryColor,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(appUserProvider);

    return userAsync.when(
      data: (user) {
        final inventory = user?.inventory ?? [];
        final equippedTheme = user?.equippedTheme;
        final equippedAvatar = user?.equippedAvatar;
        final equippedEffect = user?.equippedEffect;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.1,
          ),
          itemCount: items.length,
          itemBuilder: (context, i) {
            final item = items[i];
            final isOwned = inventory.contains(item.id);
            final isEquipped = (item.category == 'hud_theme' && equippedTheme == item.id) ||
                (item.category == 'avatar_skin' && equippedAvatar == item.id) ||
                (item.category == 'timer_effect' && equippedEffect == item.id);

            final icon = getIcon(item.iconName);
            final color = getCategoryColor(item.category);

            return Semantics(
              button: true,
              label: isEquipped
                  ? '${item.name} (장착 중)'
                  : isOwned
                      ? '${item.name} (보유 중)'
                      : '${item.name} 구매',
              child: GestureDetector(
                onTap: () {
                  if (!isOwned) {
                    _handlePurchase(context, ref, item);
                  } else if (isEquipped) {
                    _handleUnequip(context, ref, item);
                  } else {
                    _handleEquip(context, ref, item);
                  }
                },
                child: GlassPanel(
                  padding: const EdgeInsets.all(12),
                  borderColor: isEquipped
                      ? SaoTheme.gold.withValues(alpha: 0.7)
                      : isOwned
                          ? SaoTheme.green.withValues(alpha: 0.5)
                          : SaoTheme.glassBorder,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, color: color, size: 28),
                      const SizedBox(height: 6),
                      Text(item.name, style: SaoTheme.labelLarge.copyWith(fontSize: 12)),
                      const SizedBox(height: 4),
                      if (isEquipped)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: SaoTheme.gold.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(color: SaoTheme.gold.withValues(alpha: 0.5)),
                          ),
                          child: Text('EQUIPPED', style: SaoTheme.labelMedium.copyWith(
                            color: SaoTheme.gold, fontSize: 10, fontWeight: FontWeight.w700,
                          )),
                        )
                      else if (isOwned)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: SaoTheme.green.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(color: SaoTheme.green.withValues(alpha: 0.5)),
                          ),
                          child: Text('EQUIP', style: SaoTheme.labelMedium.copyWith(
                            color: SaoTheme.green, fontSize: 10, fontWeight: FontWeight.w700,
                          )),
                        )
                      else
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.monetization_on, color: SaoTheme.gold, size: 14),
                            const SizedBox(width: 4),
                            Text('${item.price}', style: SaoTheme.labelMedium.copyWith(
                              color: SaoTheme.gold, fontWeight: FontWeight.w700, fontSize: 12,
                            )),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
      loading: () => GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.3,
        ),
        itemCount: items.length,
        itemBuilder: (context, i) => const GlassPanel(
          padding: EdgeInsets.all(12),
          child: Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(SaoTheme.cyan),
              ),
            ),
          ),
        ),
      ),
      error: (err, stack) => Center(
        child: Text(
          '인벤토리를 불러올 수 없습니다.',
          style: SaoTheme.labelMedium.copyWith(color: SaoTheme.red),
        ),
      ),
    );
  }

  void _handleEquip(BuildContext context, WidgetRef ref, StoreItem item) async {
    try {
      await ref.read(firestoreServiceProvider).equipItem(
        itemId: item.id,
        category: item.category,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${item.name} equipped!',
              style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textPrimary),
            ),
            backgroundColor: SaoTheme.gold.withValues(alpha: 0.8),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '장착에 실패했습니다.',
              style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textPrimary),
            ),
            backgroundColor: SaoTheme.red.withValues(alpha: 0.8),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _handleUnequip(BuildContext context, WidgetRef ref, StoreItem item) async {
    try {
      await ref.read(firestoreServiceProvider).unequipItem(
        category: item.category,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${item.name} unequipped.',
              style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textPrimary),
            ),
            backgroundColor: SaoTheme.textMuted.withValues(alpha: 0.8),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '장착 해제에 실패했습니다.',
              style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textPrimary),
            ),
            backgroundColor: SaoTheme.red.withValues(alpha: 0.8),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _handlePurchase(BuildContext context, WidgetRef ref, StoreItem item) async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: SaoTheme.bgCard,
        title: Text('Buy Item?', style: SaoTheme.labelLarge.copyWith(color: SaoTheme.cyan)),
        content: Text(
          'Buy ${item.name} for ${item.price} coins?',
          style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Buy', style: SaoTheme.labelMedium.copyWith(color: SaoTheme.green)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final result = await ref.read(firestoreServiceProvider).purchaseItem(
        itemId: item.id,
        itemName: item.name,
        category: item.category,
        price: item.price,
      );

      if (context.mounted) {
        if (result['success'] ?? false) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result['message'] ?? 'Purchase successful!',
                style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textPrimary),
              ),
              backgroundColor: SaoTheme.green.withValues(alpha: 0.8),
              duration: const Duration(seconds: 2),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result['message'] ?? 'Purchase failed',
                style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textPrimary),
              ),
              backgroundColor: SaoTheme.red.withValues(alpha: 0.8),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '문제가 발생했습니다. 다시 시도해주세요.',
              style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textPrimary),
            ),
            backgroundColor: SaoTheme.red.withValues(alpha: 0.8),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }
}
