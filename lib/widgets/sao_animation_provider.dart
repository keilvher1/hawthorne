import 'package:flutter/material.dart';

/// Shared breathing animation (0.0 ↔ 1.0, 3s cycle) broadcast via InheritedWidget.
/// Wrap MaterialApp with [SaoAnimationProvider] so all SAO widgets can
/// access the same controller — avoids 50+ individual controllers.
class SaoAnimationProvider extends StatefulWidget {
  final Widget child;

  const SaoAnimationProvider({super.key, required this.child});

  @override
  State<SaoAnimationProvider> createState() => _SaoAnimationProviderState();
}

class _SaoAnimationProviderState extends State<SaoAnimationProvider>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SaoAnimationScope._(
      animation: _controller,
      child: widget.child,
    );
  }
}

/// InheritedWidget that exposes the shared breathing [Animation<double>].
class SaoAnimationScope extends InheritedWidget {
  final Animation<double> animation;

  const SaoAnimationScope._({
    required this.animation,
    required super.child,
  });

  static SaoAnimationScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<SaoAnimationScope>();
  }

  static SaoAnimationScope of(BuildContext context) {
    final scope = maybeOf(context);
    assert(scope != null, 'No SaoAnimationScope found in context');
    return scope!;
  }

  @override
  bool updateShouldNotify(SaoAnimationScope oldWidget) =>
      animation != oldWidget.animation;
}
