import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/firestore_provider.dart';
import '../models/app_user.dart';
import '../utils/sao_theme.dart';
import '../widgets/sao_widgets.dart';
import 'settings_page.dart';

class StatusPage extends ConsumerWidget {
  const StatusPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(appUserProvider);

    return SafeArea(
      child: userAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: SaoTheme.cyan),
        ),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (user) {
          if (user == null) return const SizedBox();
          return _buildContent(context, ref, user);
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, WidgetRef ref, AppUser user) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 프로필 + 클래스 ──
          GlassPanel(
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: SaoTheme.gold, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: SaoTheme.gold.withValues(alpha: 0.3),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: const CircleAvatar(
                    backgroundColor: SaoTheme.bgSurface,
                    child: Icon(Icons.person, color: SaoTheme.gold, size: 32),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      NeonText('${user.playerClass} CLASS',
                        style: SaoTheme.titleSmall.copyWith(fontSize: 13),
                        glowColor: SaoTheme.gold,
                      ),
                      const SizedBox(height: 2),
                      Text('LEVEL ${user.level} • RANK ${user.rank}',
                        style: SaoTheme.labelMedium.copyWith(
                          color: SaoTheme.textSecondary, fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.settings, color: SaoTheme.textMuted, size: 22),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const SettingsPage()),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── XP 진행률 ──
          GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CURRENT PROGRESS', style: SaoTheme.labelMedium.copyWith(
                  fontSize: 10, letterSpacing: 2,
                )),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${user.currentLevelXp}', style: SaoTheme.statNumber.copyWith(fontSize: 32)),
                    const SizedBox(width: 4),
                    Text('/ ${user.xpForNextLevel} XP', style: SaoTheme.labelMedium.copyWith(
                      color: SaoTheme.textMuted, fontSize: 13,
                    )),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: SaoTheme.green.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text('+${user.todayStudyMinutes > 0 ? (user.todayStudyMinutes * 2) : 0} XP TODAY',
                        style: SaoTheme.labelMedium.copyWith(
                          color: SaoTheme.green, fontSize: 10, fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                HudProgressBar(
                  label: '',
                  progress: user.xpProgress,
                  valueText: '',
                  color: SaoTheme.cyan,
                  height: 10,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── 스킬 레이더 차트 ──
          GlassPanel(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('SKILL MATRIX', style: SaoTheme.titleSmall.copyWith(fontSize: 13)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: SaoTheme.cyan.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text('${user.skills.length} SKILLS', style: SaoTheme.labelMedium.copyWith(
                        color: SaoTheme.cyan, fontSize: 9,
                      )),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Center(
                  child: RadarChart(
                    values: user.skillValues,
                    labels: AppUser.skillLabels,
                    size: 220,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── 개별 스킬 카드 ──
          Text('SKILL PROFICIENCIES', style: SaoTheme.titleSmall.copyWith(fontSize: 12)),
          const SizedBox(height: 8),
          ..._buildSkillCards(user),
          const SizedBox(height: 16),

          // ── 업적 ──
          GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.emoji_events, color: SaoTheme.gold, size: 20),
                    const SizedBox(width: 8),
                    Text('ACHIEVEMENTS', style: SaoTheme.titleSmall.copyWith(fontSize: 13)),
                  ],
                ),
                const SizedBox(height: 12),
                user.achievements.isEmpty
                    ? Text('No achievements yet. Keep studying!',
                        style: SaoTheme.bodyMedium.copyWith(
                          color: SaoTheme.textMuted, fontSize: 12,
                        ))
                    : Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: user.achievements.map((id) {
                          return _AchievementBadge(
                            icon: _achievementIcon(id),
                            label: id, // Simplified for web build
                            color: _achievementColor(id),
                          );
                        }).toList(),
                      ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── 코인 잔고 ──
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
                NeonText('${user.coins}',
                  style: SaoTheme.statNumber.copyWith(fontSize: 22, color: SaoTheme.gold),
                  glowColor: SaoTheme.gold,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  List<Widget> _buildSkillCards(AppUser user) {
    final colors = [SaoTheme.cyan, SaoTheme.green, SaoTheme.purple, SaoTheme.orange, SaoTheme.gold, SaoTheme.red];

    // Fallback to hardcoded skills if config is not available
    final skillKeys = ['math', 'code', 'language', 'science', 'arts', 'social'];
    final skillNames = ['Mathematics', 'Programming', 'Language', 'Science', 'Arts', 'Social'];

    return List.generate(skillKeys.length, (i) {
      final key = skillKeys[i];
      final value = user.skills[key] ?? 0.0;
      final level = user.skillLevels[key] ?? 1;

      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GlassPanel(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colors[i].withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text('Lv.$level', style: SaoTheme.labelMedium.copyWith(
                  color: colors[i], fontSize: 11, fontWeight: FontWeight.w700,
                )),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(skillNames[i], style: SaoTheme.labelLarge.copyWith(fontSize: 13)),
                    const SizedBox(height: 4),
                    HudProgressBar(
                      label: '',
                      progress: value,
                      valueText: '${(value * 100).toInt()}%',
                      color: colors[i],
                      height: 6,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }


  IconData _achievementIcon(String id) {
    switch (id) {
      case '7_day_streak': return Icons.local_fire_department;
      case '30_day_streak': return Icons.whatshot;
      case '100_hours': return Icons.timer;
      case '1000_hours': return Icons.hourglass_full;
      case 'level_10': return Icons.star;
      case 'level_30': return Icons.star_border;
      default: return Icons.emoji_events;
    }
  }

  Color _achievementColor(String id) {
    switch (id) {
      case '7_day_streak': return SaoTheme.orange;
      case '30_day_streak': return SaoTheme.red;
      case '100_hours': return SaoTheme.cyan;
      case '1000_hours': return SaoTheme.gold;
      case 'level_10': return SaoTheme.green;
      case 'level_30': return SaoTheme.purple;
      default: return SaoTheme.cyan;
    }
  }
}

class _AchievementBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _AchievementBadge({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.15),
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(height: 4),
        Text(label, style: SaoTheme.labelMedium.copyWith(fontSize: 9)),
      ],
    );
  }
}
