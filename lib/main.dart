import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'firebase_options.dart';
import 'config/env_config.dart';
import 'utils/sao_theme.dart';
import 'pages/main_shell.dart';
import 'providers/theme_provider.dart';
import 'services/fcm_service.dart';
import 'services/config_seeder.dart';
import 'widgets/sao_animation_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 환경변수 로드 (.env)
  await EnvConfig.initialize();

  // Firebase 초기화
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 게임 설정 데이터 시딩 (최초 1회만 실행)
  await ConfigSeeder().seedIfNeeded();

  // FCM 백그라운드 메시지 핸들러 등록 (웹에서는 Service Worker가 처리)
  if (!kIsWeb) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  // 화면 방향 세로 고정
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(
    const ProviderScope(
      child: HawthorneApp(),
    ),
  );
}

class HawthorneApp extends ConsumerStatefulWidget {
  const HawthorneApp({super.key});

  @override
  ConsumerState<HawthorneApp> createState() => _HawthorneAppState();
}

class _HawthorneAppState extends ConsumerState<HawthorneApp> {
  @override
  void initState() {
    super.initState();
    // Firestore에서 테마 설정 로드
    Future.microtask(() {
      ref.read(themeProvider.notifier).loadFromFirestore();
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentTheme = ref.watch(themeProvider);
    final isDark = currentTheme == SaoThemeMode.dark;

    // 시스템 UI 스타일 동적 적용
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: isDark ? SaoTheme.bgCard : SaoTheme.bgCardLight,
      systemNavigationBarIconBrightness:
          isDark ? Brightness.light : Brightness.dark,
    ));

    return SaoAnimationProvider(
      child: MaterialApp(
        title: 'Hawthorne',
        debugShowCheckedModeBanner: false,
        theme: SaoTheme.lightTheme,
        darkTheme: SaoTheme.darkTheme,
        themeMode: toFlutterThemeMode(currentTheme),
        // Flutter Web 스크롤 버그 수정: 마우스/트랙패드 드래그 스크롤 활성화
        scrollBehavior: const MaterialScrollBehavior().copyWith(
          dragDevices: {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
            PointerDeviceKind.trackpad,
            PointerDeviceKind.stylus,
          },
        ),
        home: const MainShell(),
      ),
    );
  }
}
