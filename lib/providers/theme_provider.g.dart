// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'theme_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 테마 Provider (Riverpod v3)

@ProviderFor(ThemeNotifier)
final themeProvider = ThemeNotifierProvider._();

/// 테마 Provider (Riverpod v3)
final class ThemeNotifierProvider
    extends $NotifierProvider<ThemeNotifier, SaoThemeMode> {
  /// 테마 Provider (Riverpod v3)
  ThemeNotifierProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'themeProvider',
          isAutoDispose: true,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$themeNotifierHash();

  @$internal
  @override
  ThemeNotifier create() => ThemeNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SaoThemeMode value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SaoThemeMode>(value),
    );
  }
}

String _$themeNotifierHash() => r'b0ac23339468b376e194aeabf6a77e66028c93e1';

/// 테마 Provider (Riverpod v3)

abstract class _$ThemeNotifier extends $Notifier<SaoThemeMode> {
  SaoThemeMode build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<SaoThemeMode, SaoThemeMode>;
    final element = ref.element as $ClassProviderElement<
        AnyNotifier<SaoThemeMode, SaoThemeMode>,
        SaoThemeMode,
        Object?,
        Object?>;
    element.handleCreate(ref, build);
  }
}
