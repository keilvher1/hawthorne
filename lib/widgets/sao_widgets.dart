import 'dart:math';
import 'package:flutter/material.dart';
import '../utils/sao_theme.dart';
import 'sao_animation_provider.dart';

// ═══════════════════════════════════════════════════════════
//  글래스 패널 (투명 + 네온 보더)
// ═══════════════════════════════════════════════════════════
class GlassPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color borderColor;
  final double borderRadius;
  final bool animate;

  const GlassPanel({
    super.key,
    required this.child,
    this.padding,
    this.borderColor = SaoTheme.glassBorder,
    this.borderRadius = 12,
    this.animate = true,
  });

  @override
  Widget build(BuildContext context) {
    final scope = animate ? SaoAnimationScope.maybeOf(context) : null;

    if (scope == null) {
      return _buildPanel(context, null);
    }

    return AnimatedBuilder(
      animation: scope.animation,
      builder: (context, child) => _buildPanel(context, scope.animation.value, child: child),
      child: Padding(
        padding: padding ?? const EdgeInsets.all(16),
        child: child,
      ),
    );
  }

  Widget _buildPanel(BuildContext context, double? t, {Widget? child}) {
    final isDark = SaoTheme.isDark(context);
    // Breathing: border alpha 0.4↔0.8, glow blur 4↔12
    final borderAlpha = t != null ? 0.4 + 0.4 * t : (isDark ? 1.0 : 0.6);
    final glowBlur = t != null ? 4.0 + 8.0 * t : 8.0;
    final glowAlpha = t != null
        ? (isDark ? 0.1 + 0.1 * t : 0.05 + 0.1 * t)
        : (isDark ? 0.15 : 0.1);

    return Container(
      padding: child == null ? (padding ?? const EdgeInsets.all(16)) : null,
      decoration: BoxDecoration(
        color: SaoTheme.bgCardOf(context).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor.withValues(alpha: borderAlpha),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: borderColor.withValues(alpha: glowAlpha),
            blurRadius: glowBlur,
            spreadRadius: 0,
          ),
        ],
      ),
      child: child ?? Padding(
        padding: padding ?? const EdgeInsets.all(16),
        child: this.child,
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  네온 텍스트 (글로우 효과)
// ═══════════════════════════════════════════════════════════
class NeonText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final Color glowColor;
  final double glowRadius;
  final double? fontSize;
  final String? fontFamily;
  final bool animate;

  const NeonText(
    this.text, {
    super.key,
    this.style,
    this.glowColor = SaoTheme.cyan,
    this.glowRadius = 8,
    this.fontSize,
    this.fontFamily,
    this.animate = true,
  });

  @override
  Widget build(BuildContext context) {
    final scope = animate ? SaoAnimationScope.maybeOf(context) : null;

    if (scope == null) {
      return _buildText(context, null);
    }

    return AnimatedBuilder(
      animation: scope.animation,
      builder: (context, _) => _buildText(context, scope.animation.value),
    );
  }

  Widget _buildText(BuildContext context, double? t) {
    var effectiveStyle = style ?? SaoTheme.titleMedium;
    if (fontSize != null) effectiveStyle = effectiveStyle.copyWith(fontSize: fontSize);
    if (fontFamily != null) effectiveStyle = effectiveStyle.copyWith(fontFamily: fontFamily);

    final glowAlpha = SaoTheme.isDark(context) ? 0.6 : 0.4;
    final glowAlpha2 = SaoTheme.isDark(context) ? 0.3 : 0.15;
    // Breathing: shadow blur 70%↔130% of base
    final scale = t != null ? 0.7 + 0.6 * t : 1.0;

    return Text(
      text,
      style: effectiveStyle.copyWith(
        color: glowColor,
        shadows: [
          Shadow(color: glowColor.withValues(alpha: glowAlpha), blurRadius: glowRadius * scale),
          Shadow(color: glowColor.withValues(alpha: glowAlpha2), blurRadius: glowRadius * 2 * scale),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  HP/MP 스타일 프로그레스 바
// ═══════════════════════════════════════════════════════════
class HudProgressBar extends StatefulWidget {
  final String? label;
  final double progress; // 0.0 ~ 1.0
  final String? valueText;
  final Color color;
  final double height;
  final bool animate;

  const HudProgressBar({
    super.key,
    this.label,
    double? progress,
    double? value,
    this.valueText,
    this.color = SaoTheme.cyan,
    this.height = 8,
    this.animate = true,
  }) : progress = progress ?? value ?? 0.0;

  @override
  State<HudProgressBar> createState() => _HudProgressBarState();
}

class _HudProgressBarState extends State<HudProgressBar>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2000),
      )..repeat();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null || widget.valueText != null) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (widget.label != null)
                Text(widget.label!, style: SaoTheme.labelMedium.copyWith(
                  color: widget.color, letterSpacing: 2, fontSize: 11,
                )),
              if (widget.valueText != null)
                Text(widget.valueText!, style: SaoTheme.labelMedium.copyWith(
                  color: widget.color, fontWeight: FontWeight.w700, fontSize: 12,
                )),
            ],
          ),
          const SizedBox(height: 4),
        ],
        Container(
          height: widget.height,
          decoration: BoxDecoration(
            color: SaoTheme.bgMain(context),
            borderRadius: BorderRadius.circular(widget.height / 2),
            border: Border.all(color: widget.color.withValues(alpha: 0.3), width: 0.5),
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: widget.progress.clamp(0.0, 1.0),
            child: _controller != null
                ? AnimatedBuilder(
                    animation: _controller!,
                    builder: (context, child) {
                      return ShaderMask(
                        shaderCallback: (bounds) {
                          final shimmerPos = _controller!.value;
                          return LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              Colors.white,
                              Colors.white.withValues(alpha: 0.3),
                              Colors.white,
                            ],
                            stops: [
                              (shimmerPos - 0.3).clamp(0.0, 1.0),
                              shimmerPos.clamp(0.0, 1.0),
                              (shimmerPos + 0.3).clamp(0.0, 1.0),
                            ],
                          ).createShader(bounds);
                        },
                        blendMode: BlendMode.srcATop,
                        child: child,
                      );
                    },
                    child: _barFill(),
                  )
                : _barFill(),
          ),
        ),
      ],
    );
  }

  Widget _barFill() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [widget.color.withValues(alpha: 0.8), widget.color],
        ),
        borderRadius: BorderRadius.circular(widget.height / 2),
        boxShadow: [
          BoxShadow(
            color: widget.color.withValues(alpha: 0.5),
            blurRadius: 6,
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  원형 포커스 게이지 (대시보드 중앙)
// ═══════════════════════════════════════════════════════════
class CircularGauge extends StatefulWidget {
  final double value; // 0 ~ 100
  final double size;
  final Color color;
  final String? label;
  final bool animate;

  const CircularGauge({
    super.key,
    required this.value,
    this.size = 180,
    this.color = SaoTheme.cyan,
    this.label,
    this.animate = true,
  });

  @override
  State<CircularGauge> createState() => _CircularGaugeState();
}

class _CircularGaugeState extends State<CircularGauge>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 8000),
      )..repeat();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final centerContent = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null)
          Text(widget.label!, style: SaoTheme.labelMedium.copyWith(
            color: widget.color, fontSize: 10, letterSpacing: 2,
          )),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${widget.value.toInt()}',
              style: SaoTheme.statNumber.copyWith(
                color: widget.color, fontSize: widget.size * 0.22,
                shadows: [
                  Shadow(color: widget.color.withValues(alpha: 0.5), blurRadius: 12),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('%', style: SaoTheme.titleSmall.copyWith(
                color: widget.color, fontSize: widget.size * 0.08,
              )),
            ),
          ],
        ),
      ],
    );

    return Semantics(
      label: '${widget.label ?? 'Progress'}: ${widget.value.toInt()}%',
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            _controller != null
                ? AnimatedBuilder(
                    animation: _controller!,
                    builder: (context, _) => CustomPaint(
                      size: Size(widget.size, widget.size),
                      painter: _GaugePainter(
                        progress: widget.value / 100,
                        color: widget.color,
                        bgColor: widget.color.withValues(alpha: 0.15),
                        strokeWidth: 8,
                        rotationAngle: _controller!.value * 2 * pi,
                      ),
                    ),
                  )
                : CustomPaint(
                    size: Size(widget.size, widget.size),
                    painter: _GaugePainter(
                      progress: widget.value / 100,
                      color: widget.color,
                      bgColor: widget.color.withValues(alpha: 0.15),
                      strokeWidth: 8,
                    ),
                  ),
            centerContent,
          ],
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color bgColor;
  final double strokeWidth;
  final double rotationAngle;

  _GaugePainter({
    required this.progress,
    required this.color,
    required this.bgColor,
    required this.strokeWidth,
    this.rotationAngle = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    // 배경 원
    canvas.drawCircle(
      center, radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = bgColor,
    );

    // 프로그레스 아크 with rotating gradient
    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -pi / 2 + rotationAngle,
        endAngle: 3 * pi / 2 + rotationAngle,
        colors: [color.withValues(alpha: 0.3), color],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi * progress,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) =>
      old.progress != progress || old.color != color || old.rotationAngle != rotationAngle;
}

// ═══════════════════════════════════════════════════════════
//  스탯 카드 (작은 통계 박스)
// ═══════════════════════════════════════════════════════════
class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;

  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GlassPanel(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            if (icon != null) ...[
              Icon(icon, color: SaoTheme.cyan, size: 18),
              const SizedBox(height: 4),
            ],
            Text(label, style: SaoTheme.labelMedium.copyWith(
              fontSize: 9, letterSpacing: 1.5,
              color: SaoTheme.textMutedOf(context),
            )),
            const SizedBox(height: 4),
            Text(value, style: SaoTheme.labelLarge.copyWith(
              color: SaoTheme.textPrimaryOf(context), fontSize: 16,
              fontWeight: FontWeight.w700,
            )),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  네온 버튼
// ═══════════════════════════════════════════════════════════
class NeonButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final Color color;
  final bool filled;
  final IconData? icon;
  final double? width;
  final double? fontSize;
  final bool animate;

  const NeonButton({
    super.key,
    required this.text,
    this.onPressed,
    this.color = SaoTheme.cyan,
    this.filled = true,
    this.icon,
    this.width,
    this.fontSize,
    this.animate = true,
  });

  @override
  Widget build(BuildContext context) {
    final scope = (animate && filled) ? SaoAnimationScope.maybeOf(context) : null;
    final contrastColor = SaoTheme.isDark(context) ? SaoTheme.bgDark : Colors.white;

    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, color: filled ? contrastColor : color, size: 20),
          const SizedBox(width: 8),
        ],
        Text(
          text,
          style: SaoTheme.labelLarge.copyWith(
            color: filled ? contrastColor : color,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
            fontSize: fontSize,
          ),
        ),
      ],
    );

    if (scope == null) {
      return _buildButton(context, contrastColor, null, child);
    }

    return AnimatedBuilder(
      animation: scope.animation,
      builder: (context, c) => _buildButton(context, contrastColor, scope.animation.value, c!),
      child: child,
    );
  }

  Widget _buildButton(BuildContext context, Color contrastColor, double? t, Widget child) {
    // Breathing: glow alpha 0.3↔0.5, blur 8↔14
    final glowAlpha = t != null ? 0.3 + 0.2 * t : 0.4;
    final glowBlur = t != null ? 8.0 + 6.0 * t : 12.0;

    return Tooltip(
      message: text,
      child: SizedBox(
        width: width,
        height: 48,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              decoration: BoxDecoration(
                gradient: filled
                    ? LinearGradient(
                        colors: [color, color.withValues(alpha: 0.7)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      )
                    : null,
                color: filled ? null : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color, width: filled ? 0 : 1.5),
                boxShadow: filled
                    ? [BoxShadow(color: color.withValues(alpha: glowAlpha), blurRadius: glowBlur)]
                    : null,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  하단 내비게이션 바 (SAO 스타일)
// ═══════════════════════════════════════════════════════════
class SaoBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const SaoBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const _items = [
    _NavItem(Icons.home_rounded, 'HOME'),
    _NavItem(Icons.timer_rounded, 'STUDY'),
    _NavItem(Icons.bar_chart_rounded, 'STATUS'),
    _NavItem(Icons.map_rounded, 'QUEST'),
    _NavItem(Icons.people_rounded, 'SOCIAL'),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final isDark = SaoTheme.isDark(context);
    final scope = SaoAnimationScope.maybeOf(context);

    Widget buildNavItems(double? t) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(_items.length, (i) {
          final selected = i == currentIndex;
          final item = _items[i];
          // Breathing: selected icon shadow blur 4↔12
          final shadowBlur = selected && t != null ? 4.0 + 8.0 * t : 8.0;
          return Semantics(
            button: true,
            label: item.label,
            selected: selected,
            child: GestureDetector(
              onTap: () => onTap(i),
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                width: 60,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      item.icon,
                      color: selected
                          ? SaoTheme.cyan
                          : SaoTheme.textMutedOf(context),
                      size: 24,
                      shadows: selected
                          ? [Shadow(color: SaoTheme.cyan.withValues(alpha: 0.5), blurRadius: shadowBlur)]
                          : null,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.label,
                      style: SaoTheme.labelMedium.copyWith(
                        fontSize: 9,
                        letterSpacing: 1,
                        color: selected
                            ? SaoTheme.cyan
                            : SaoTheme.textMutedOf(context),
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      );
    }

    return Container(
      padding: EdgeInsets.only(bottom: bottomPadding),
      decoration: BoxDecoration(
        color: SaoTheme.bgCardOf(context).withValues(alpha: 0.95),
        border: Border(
          top: BorderSide(color: SaoTheme.cyan.withValues(alpha: isDark ? 0.2 : 0.3)),
        ),
      ),
      child: SizedBox(
        height: 72,
        child: scope != null
            ? AnimatedBuilder(
                animation: scope.animation,
                builder: (context, _) => buildNavItems(scope.animation.value),
              )
            : buildNavItems(null),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  const _NavItem(this.icon, this.label);
}

// ═══════════════════════════════════════════════════════════
//  레이더 차트 (스킬 분포)
// ═══════════════════════════════════════════════════════════
class RadarChart extends StatelessWidget {
  final List<double> values; // 0.0 ~ 1.0
  final List<String> labels;
  final double size;
  final Color color;

  const RadarChart({
    super.key,
    required this.values,
    required this.labels,
    this.size = 200,
    this.color = SaoTheme.cyan,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Skill distribution chart',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RadarPainter(
            values: values,
            labels: labels,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final List<double> values;
  final List<String> labels;
  final Color color;

  _RadarPainter({
    required this.values,
    required this.labels,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.38;
    final sides = values.length;

    // 격자선
    for (int level = 1; level <= 4; level++) {
      final r = radius * level / 4;
      final path = Path();
      for (int i = 0; i <= sides; i++) {
        final angle = (2 * pi * (i % sides) / sides) - pi / 2;
        final point = Offset(
          center.dx + r * cos(angle),
          center.dy + r * sin(angle),
        );
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = color.withValues(alpha: 0.15)
          ..strokeWidth = 0.5,
      );
    }

    // 축 선
    for (int i = 0; i < sides; i++) {
      final angle = (2 * pi * i / sides) - pi / 2;
      canvas.drawLine(
        center,
        Offset(center.dx + radius * cos(angle), center.dy + radius * sin(angle)),
        Paint()
          ..color = color.withValues(alpha: 0.15)
          ..strokeWidth = 0.5,
      );
    }

    // 데이터 영역
    final dataPath = Path();
    for (int i = 0; i <= sides; i++) {
      final idx = i % sides;
      final angle = (2 * pi * idx / sides) - pi / 2;
      final r = radius * values[idx].clamp(0.0, 1.0);
      final point = Offset(center.dx + r * cos(angle), center.dy + r * sin(angle));
      if (i == 0) {
        dataPath.moveTo(point.dx, point.dy);
      } else {
        dataPath.lineTo(point.dx, point.dy);
      }
    }

    canvas.drawPath(
      dataPath,
      Paint()..color = color.withValues(alpha: 0.2)..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      dataPath,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // 꼭짓점 점
    for (int i = 0; i < sides; i++) {
      final angle = (2 * pi * i / sides) - pi / 2;
      final r = radius * values[i].clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(center.dx + r * cos(angle), center.dy + r * sin(angle)),
        3,
        Paint()..color = color,
      );
    }

    // 라벨
    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    for (int i = 0; i < sides; i++) {
      final angle = (2 * pi * i / sides) - pi / 2;
      final labelR = radius + 18;
      final pos = Offset(
        center.dx + labelR * cos(angle),
        center.dy + labelR * sin(angle),
      );
      textPainter.text = TextSpan(
        text: labels[i],
        style: TextStyle(
          color: color.withValues(alpha: 0.7),
          fontSize: 9,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.5,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(pos.dx - textPainter.width / 2, pos.dy - textPainter.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) =>
      old.values != values || old.color != color;
}

// ═══════════════════════════════════════════════════════════
//  파티클 배경 애니메이션
// ═══════════════════════════════════════════════════════════
class ParticleBackground extends StatefulWidget {
  final Widget child;
  final int particleCount;

  const ParticleBackground({
    super.key,
    required this.child,
    this.particleCount = 40,
  });

  @override
  State<ParticleBackground> createState() => _ParticleBackgroundState();
}

class _ParticleBackgroundState extends State<ParticleBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    final rng = Random();
    _particles = List.generate(widget.particleCount, (_) => _Particle(rng));
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = SaoTheme.isDark(context);

    return Stack(
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _ParticlePainter(
                _particles,
                _controller.value,
                isDark: isDark,
              ),
              size: Size.infinite,
            );
          },
        ),
        widget.child,
      ],
    );
  }
}

class _Particle {
  final double x, y, speed, size;
  final double opacity;

  _Particle(Random rng)
      : x = rng.nextDouble(),
        y = rng.nextDouble(),
        speed = 0.1 + rng.nextDouble() * 0.3,
        size = 1 + rng.nextDouble() * 2,
        opacity = 0.1 + rng.nextDouble() * 0.3;
}

class _ParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  final double animValue;
  final bool isDark;

  _ParticlePainter(this.particles, this.animValue, {this.isDark = true});

  @override
  void paint(Canvas canvas, Size size) {
    final particleColor = isDark ? SaoTheme.cyan : SaoTheme.cyan.withValues(alpha: 0.6);

    for (final p in particles) {
      final y = ((p.y + animValue * p.speed) % 1.0) * size.height;
      final alpha = isDark ? p.opacity : p.opacity * 0.5;
      canvas.drawCircle(
        Offset(p.x * size.width, y),
        p.size,
        Paint()..color = particleColor.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter old) => true;
}
