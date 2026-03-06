import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'firestore_provider.dart';

part 'theme_provider.g.dart';

/// SAO 테마 모드
enum SaoThemeMode { light, dark }

/// 테마 Provider (Riverpod v3)
@riverpod
class ThemeNotifier extends _$ThemeNotifier {
  @override
  SaoThemeMode build() {
    return SaoThemeMode.light;
  }

  /// Firestore에서 테마 설정 로드
  Future<void> loadFromFirestore() async {
    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      final mode = await firestoreService.getThemePreference();
      state = mode == 'dark' ? SaoThemeMode.dark : SaoThemeMode.light;
    } catch (e) {
      // 기본값 light 유지
    }
  }

  /// 테마 설정
  void setTheme(SaoThemeMode mode) {
    state = mode;
    _saveToFirestore(mode);
  }

  /// 테마 토글
  void toggle() {
    final newMode =
        state == SaoThemeMode.light ? SaoThemeMode.dark : SaoThemeMode.light;
    state = newMode;
    _saveToFirestore(newMode);
  }

  /// Firestore에 저장
  Future<void> _saveToFirestore(SaoThemeMode mode) async {
    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      await firestoreService.saveThemePreference(
        mode == SaoThemeMode.dark ? 'dark' : 'light',
      );
    } catch (e) {
      // 저장 실패해도 로컬 상태는 유지
    }
  }
}

/// Flutter ThemeMode 변환 헬퍼
ThemeMode toFlutterThemeMode(SaoThemeMode mode) {
  return mode == SaoThemeMode.dark ? ThemeMode.dark : ThemeMode.light;
}
