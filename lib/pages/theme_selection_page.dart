import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../utils/sao_theme.dart';
import '../providers/theme_provider.dart';
import 'main_shell.dart';

/// 가입 후 테마 선택 화면 — SAO 스타일
class ThemeSelectionPage extends ConsumerWidget {
  const ThemeSelectionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentTheme = ref.watch(themeProvider);

    return Scaffold(
      backgroundColor: SaoTheme.bgMain(context),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            children: [
              const SizedBox(height: 40),

              // 타이틀
              Text(
                'SELECT INTERFACE',
                style: SaoTheme.titleLarge.copyWith(
                  fontSize: 22,
                  color: SaoTheme.cyan,
                  shadows: [
                    Shadow(
                      color: SaoTheme.cyan.withValues(alpha: 0.5),
                      blurRadius: 12,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Choose your preferred visual mode',
                style: SaoTheme.bodyMedium.copyWith(
                  color: SaoTheme.textSecondaryOf(context),
                ),
              ),
              const SizedBox(height: 48),

              // 테마 선택 카드들
              Expanded(
                child: Row(
                  children: [
                    // Light Theme Card
                    Expanded(
                      child: _ThemeCard(
                        label: 'LIGHT',
                        sublabel: 'DAY MODE',
                        isSelected: currentTheme == SaoThemeMode.light,
                        bgColor: SaoTheme.bgLight,
                        cardColor: SaoTheme.bgCardLight,
                        textColor: SaoTheme.textPrimaryLight,
                        accentColor: SaoTheme.cyan,
                        onTap: () {
                          ref
                              .read(themeProvider.notifier)
                              .setTheme(SaoThemeMode.light);
                        },
                      ),
                    ),
                    const SizedBox(width: 16),

                    // Dark Theme Card
                    Expanded(
                      child: _ThemeCard(
                        label: 'DARK',
                        sublabel: 'NIGHT MODE',
                        isSelected: currentTheme == SaoThemeMode.dark,
                        bgColor: SaoTheme.bgDark,
                        cardColor: SaoTheme.bgCard,
                        textColor: SaoTheme.textPrimary,
                        accentColor: SaoTheme.cyan,
                        onTap: () {
                          ref
                              .read(themeProvider.notifier)
                              .setTheme(SaoThemeMode.dark);
                        },
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // 확인 버튼
              SizedBox(
                width: double.infinity,
                height: 52,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      // 메인 화면으로 이동 (모든 이전 라우트 제거)
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(
                          builder: (_) => const MainShell(),
                        ),
                        (route) => false,
                      );
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: SaoTheme.cyanGradient,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: SaoTheme.cyanGlow(blur: 16),
                      ),
                      child: Center(
                        child: Text(
                          'CONFIRM',
                          style: SaoTheme.labelLarge.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 3,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),
              Text(
                'You can change this anytime in Settings',
                style: SaoTheme.labelSmall.copyWith(
                  color: SaoTheme.textMutedOf(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 테마 프리뷰 카드
class _ThemeCard extends StatelessWidget {
  final String label;
  final String sublabel;
  final bool isSelected;
  final Color bgColor;
  final Color cardColor;
  final Color textColor;
  final Color accentColor;
  final VoidCallback onTap;

  const _ThemeCard({
    required this.label,
    required this.sublabel,
    required this.isSelected,
    required this.bgColor,
    required this.cardColor,
    required this.textColor,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? accentColor : accentColor.withValues(alpha: 0.2),
            width: isSelected ? 2.5 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: accentColor.withValues(alpha: 0.3),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ]
              : [],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // 선택 표시
              Align(
                alignment: Alignment.topRight,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected
                        ? accentColor
                        : accentColor.withValues(alpha: 0.1),
                    border: Border.all(
                      color: isSelected
                          ? accentColor
                          : accentColor.withValues(alpha: 0.3),
                      width: 2,
                    ),
                  ),
                  child: isSelected
                      ? const Icon(Icons.check, color: Colors.white, size: 14)
                      : null,
                ),
              ),

              const Spacer(),

              // 미니 프리뷰 영역
              Container(
                height: 80,
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.3),
                    width: 0.5,
                  ),
                ),
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 6,
                      width: 50,
                      decoration: BoxDecoration(
                        color: accentColor,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      height: 4,
                      width: 70,
                      decoration: BoxDecoration(
                        color: textColor.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: 4,
                      width: 55,
                      decoration: BoxDecoration(
                        color: textColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          height: 20,
                          width: 20,
                          decoration: BoxDecoration(
                            color: SaoTheme.green.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          height: 20,
                          width: 20,
                          decoration: BoxDecoration(
                            color: accentColor.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // 라벨
              Text(
                label,
                style: SaoTheme.titleSmall.copyWith(
                  color: isSelected ? accentColor : textColor,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                sublabel,
                style: SaoTheme.labelSmall.copyWith(
                  color: textColor.withValues(alpha: 0.5),
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
