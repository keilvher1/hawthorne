// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'main_shell.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 탭 인덱스 Provider (페이지 간 탭 전환용)

@ProviderFor(TabIndex)
final tabIndexProvider = TabIndexProvider._();

/// 탭 인덱스 Provider (페이지 간 탭 전환용)
final class TabIndexProvider extends $NotifierProvider<TabIndex, int> {
  /// 탭 인덱스 Provider (페이지 간 탭 전환용)
  TabIndexProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'tabIndexProvider',
          isAutoDispose: true,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$tabIndexHash();

  @$internal
  @override
  TabIndex create() => TabIndex();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$tabIndexHash() => r'2943fba28ad48496ea9bcf69b7d8eb774d23e047';

/// 탭 인덱스 Provider (페이지 간 탭 전환용)

abstract class _$TabIndex extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element = ref.element
        as $ClassProviderElement<AnyNotifier<int, int>, int, Object?, Object?>;
    element.handleCreate(ref, build);
  }
}
