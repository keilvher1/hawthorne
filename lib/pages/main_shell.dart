import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../providers/auth_provider.dart';
import '../providers/fcm_provider.dart';
import '../utils/sao_theme.dart';
import '../widgets/sao_widgets.dart';
import 'login_page.dart';
import 'splash_page.dart';
import 'dashboard_page.dart';
import 'study_session_page.dart';
import 'status_page.dart';
import 'quest_page.dart';
import 'social_page.dart';

part 'main_shell.g.dart';

/// 탭 인덱스 Provider (페이지 간 탭 전환용)
@riverpod
class TabIndex extends _$TabIndex {
  @override
  int build() => 0;

  void setIndex(int index) {
    state = index;
  }
}

/// 인증 상태에 따라 스플래시 → 로그인 or 메인 셸을 표시
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  bool _minTimeElapsed = false;
  bool _fcmInitialized = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _minTimeElapsed = true);
    });
  }

  void _initFcm() {
    if (_fcmInitialized) return;
    _fcmInitialized = true;
    ref.read(fcmServiceProvider).initialize();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);

    final showSplash = !_minTimeElapsed || authState is AsyncLoading;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      child: showSplash
          ? const SplashPage(key: ValueKey('splash'))
          : authState.when(
              data: (user) {
                if (user == null) {
                  _fcmInitialized = false;
                  return const LoginPage(key: ValueKey('login'));
                }
                _initFcm();
                return const _NavShell(key: ValueKey('nav'));
              },
              loading: () => const SplashPage(key: ValueKey('splash')),
              error: (e, _) => Scaffold(
                key: const ValueKey('error'),
                backgroundColor: SaoTheme.bgMain(context),
                body: Center(
                  child: Text('오류: $e', style: SaoTheme.bodyLarge),
                ),
              ),
            ),
    );
  }
}

/// 하단 내비게이션 셸
class _NavShell extends ConsumerWidget {
  const _NavShell({super.key});

  static const _pages = [
    DashboardPage(),
    StudySessionPage(),
    StatusPage(),
    QuestPage(),
    SocialPage(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = ref.watch(tabIndexProvider);

    return Scaffold(
      backgroundColor: SaoTheme.bgMain(context),
      body: IndexedStack(
        index: currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: SaoBottomNav(
        currentIndex: currentIndex,
        onTap: (i) => ref.read(tabIndexProvider.notifier).setIndex(i),
      ),
    );
  }
}
