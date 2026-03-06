import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../providers/firestore_provider.dart';
import '../providers/config_provider.dart';
import '../models/app_user.dart';
import '../utils/sao_theme.dart';
import '../widgets/sao_widgets.dart';
import 'main_shell.dart';
import 'notifications_page.dart';
import 'settings_page.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(appUserProvider);

    return SafeArea(
      child: userAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: SaoTheme.cyan),
        ),
        error: (e, _) => Center(
          child: Text('Error: $e', style: SaoTheme.bodyLarge),
        ),
        data: (user) {
          if (user == null) {
            return const Center(
              child: Text('유저 데이터 로딩 중...', style: TextStyle(color: SaoTheme.textMuted)),
            );
          }
          return _buildContent(context, ref, user);
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, WidgetRef ref, AppUser user) {
    final dailyGoalHours = user.dailyStudyGoalMinutes / 60;
    final todayHours = user.todayStudyMinutes / 60;
    final dailyProgress = (todayHours / dailyGoalHours).clamp(0.0, 1.0);

    final levelConfigAsync = ref.watch(levelConfigProvider);
    final streakGoal = levelConfigAsync.when(
      data: (config) => config.streakGoal ?? 30,
      loading: () => 30,
      error: (_, __) => 30,
    );
    final streakProgress = user.currentStreak / streakGoal;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 프로필 헤더 ──
          _buildProfileHeader(context, ref, user),
          const SizedBox(height: 16),

          // ── HP / MP 바 ──
          GlassPanel(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                HudProgressBar(
                  label: 'HP // DAILY STUDY',
                  progress: dailyProgress,
                  valueText: '${todayHours.toStringAsFixed(1)}H / ${dailyGoalHours.toStringAsFixed(0)}H',
                  color: SaoTheme.cyan,
                ),
                const SizedBox(height: 12),
                HudProgressBar(
                  label: 'MP // STREAK POWER',
                  progress: streakProgress.clamp(0.0, 1.0),
                  valueText: '${user.currentStreak} DAYS',
                  color: SaoTheme.green,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ── 포커스 게이지 ──
          Center(
            child: Column(
              children: [
                Text('CURRENT FOCUS', style: SaoTheme.labelMedium.copyWith(
                  color: SaoTheme.cyan, letterSpacing: 3, fontSize: 11,
                )),
                const SizedBox(height: 8),
                CircularGauge(
                  value: (user.avgFocusScore * 100),
                  size: 180,
                  color: SaoTheme.cyan,
                ),
                const SizedBox(height: 4),
                Text(
                  user.avgFocusScore > 0 ? 'FOCUS AVG SYNCED' : 'START A SESSION TO SYNC',
                  style: SaoTheme.labelMedium.copyWith(
                    color: SaoTheme.textMuted, fontSize: 10, letterSpacing: 2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ── 스탯 카드 ──
          Row(
            children: [
              StatCard(label: 'TOTAL TIME', value: user.formattedStudyTime),
              const SizedBox(width: 8),
              StatCard(
                label: 'SESSIONS',
                value: '${user.todaySessions}/${user.dailySessionGoal}',
              ),
              const SizedBox(width: 8),
              StatCard(
                label: 'FOCUS AVG',
                value: '${(user.avgFocusScore * 100).toInt()}%',
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── 퀵 액션 ──
          Row(
            children: [
              Expanded(
                child: NeonButton(
                  text: 'START STUDY',
                  icon: Icons.play_arrow_rounded,
                  onPressed: () {
                    ref.read(tabIndexProvider.notifier).state = 1;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: NeonButton(
                  text: 'VIEW QUESTS',
                  icon: Icons.map_rounded,
                  color: SaoTheme.green,
                  onPressed: () {
                    ref.read(tabIndexProvider.notifier).state = 3;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── 스킬 분포 레이더 차트 ──
          GlassPanel(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.radar, color: SaoTheme.cyan, size: 18),
                        const SizedBox(width: 8),
                        Text('SKILL DISTRIBUTION',
                            style: SaoTheme.titleSmall.copyWith(fontSize: 12)),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: SaoTheme.cyan.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: SaoTheme.cyan.withValues(alpha: 0.3)),
                      ),
                      child: Text('${user.rank}-RANK', style: SaoTheme.labelMedium.copyWith(
                        color: SaoTheme.cyan, fontSize: 10, fontWeight: FontWeight.w700,
                      )),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Center(
                  child: RadarChart(
                    values: user.skillValues,
                    labels: AppUser.skillLabels,
                    size: 200,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildProfileHeader(BuildContext context, WidgetRef ref, AppUser user) {
    final displayName = user.displayName.isNotEmpty
        ? user.displayName.toUpperCase()
        : user.email.split('@').first.toUpperCase();

    return GlassPanel(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          // 아바타 + 레벨
          Stack(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: SaoTheme.cyan, width: 2),
                  boxShadow: SaoTheme.cyanGlow(blur: 8),
                ),
                child: CircleAvatar(
                  backgroundColor: SaoTheme.bgSurface,
                  backgroundImage: user.photoURL.isNotEmpty
                      ? NetworkImage(user.photoURL)
                      : null,
                  child: user.photoURL.isEmpty
                      ? const Icon(Icons.person, color: SaoTheme.cyan, size: 28)
                      : null,
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: SaoTheme.cyan,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text('LV.${user.level}', style: SaoTheme.labelMedium.copyWith(
                    color: SaoTheme.textPrimaryOf(context), fontSize: 8, fontWeight: FontWeight.w800,
                  )),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),

          // 유저명 + 클래스
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(displayName,
                    style: SaoTheme.titleSmall.copyWith(fontSize: 14)),
                Text('${user.playerClass} CLASS',
                    style: SaoTheme.labelMedium.copyWith(
                      color: SaoTheme.gold, fontSize: 10, letterSpacing: 1.5,
                    )),
              ],
            ),
          ),

          // 알림 (실시간 unread count)
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('notifications')
                .where('userId', isEqualTo: user.uid)
                .where('isRead', isEqualTo: false)
                .snapshots(),
            builder: (context, snapshot) {
              final unreadCount = snapshot.data?.docs.length ?? 0;
              return IconButton(
                tooltip: '알림',
                icon: Stack(
                  children: [
                    const Icon(Icons.notifications_none, color: SaoTheme.cyan, size: 24),
                    if (unreadCount > 0)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
                          decoration: BoxDecoration(
                            color: SaoTheme.red,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: SaoTheme.red.withValues(alpha: 0.6), blurRadius: 4),
                            ],
                          ),
                          child: Text(
                            unreadCount > 9 ? '9+' : '$unreadCount',
                            style: SaoTheme.labelMedium.copyWith(
                              color: Colors.white, fontSize: 8, fontWeight: FontWeight.w800,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const NotificationsPage()),
                  );
                },
              );
            },
          ),

          // 설정
          IconButton(
            tooltip: '설정',
            icon: const Icon(Icons.settings_outlined, color: SaoTheme.textMuted, size: 20),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsPage()),
              );
            },
          ),
        ],
      ),
    );
  }

}
