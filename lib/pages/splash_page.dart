import 'package:flutter/material.dart';
import '../utils/sao_theme.dart';
import '../widgets/sao_widgets.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SaoTheme.bgMain(context),
      body: ParticleBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Logo with pulse animation
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  final glow = 8 + _pulseController.value * 12;
                  return Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: SaoTheme.cyan.withValues(alpha: 0.5),
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: SaoTheme.cyan.withValues(alpha: 0.3),
                          blurRadius: glow,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.visibility_rounded,
                      size: 48,
                      color: SaoTheme.cyan,
                      shadows: [
                        Shadow(
                          color: SaoTheme.cyan.withValues(alpha: 0.6),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),

              NeonText(
                'HAWTHORNE',
                style: SaoTheme.titleLarge.copyWith(fontSize: 32),
                glowRadius: 12,
              ),
              const SizedBox(height: 32),

              // Loading indicator
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  color: SaoTheme.cyan,
                  strokeWidth: 2,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'SYSTEM INITIALIZING...',
                style: SaoTheme.labelMedium.copyWith(
                  fontSize: 11,
                  letterSpacing: 3,
                  color: SaoTheme.cyan.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
