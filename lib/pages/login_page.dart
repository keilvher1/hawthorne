import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../utils/sao_theme.dart';
import '../widgets/sao_widgets.dart';
import 'signup_page.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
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
    _emailController.dispose();
    _passwordController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _signInWithEmail() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final authService = ref.read(authServiceProvider);
      await authService.signInWithEmail(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('로그인 실패: ${_getErrorMessage(e)}'),
            backgroundColor: SaoTheme.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _isLoading = true);
    try {
      final authService = ref.read(authServiceProvider);
      await authService.signInWithGoogle();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Google 로그인 실패: ${_getErrorMessage(e)}'),
            backgroundColor: SaoTheme.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _signInWithApple() async {
    setState(() => _isLoading = true);
    try {
      final authService = ref.read(authServiceProvider);
      await authService.signInWithApple();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Apple 로그인 실패: ${_getErrorMessage(e)}'),
            backgroundColor: SaoTheme.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _resetPassword() async {
    final emailController = TextEditingController(text: _emailController.text);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SaoTheme.bgCardOf(ctx),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: SaoTheme.cyan.withValues(alpha: 0.4)),
        ),
        title: NeonText('PASSWORD RESET', style: SaoTheme.titleSmall, glowColor: SaoTheme.cyan),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('가입한 이메일 주소를 입력하면\n비밀번호 재설정 링크를 보내드립니다.',
              style: SaoTheme.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            TextFormField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              style: SaoTheme.bodyLarge.copyWith(color: SaoTheme.textPrimary),
              decoration: InputDecoration(
                labelText: 'EMAIL',
                labelStyle: SaoTheme.labelMedium.copyWith(
                  color: SaoTheme.cyan.withValues(alpha: 0.6), fontSize: 11, letterSpacing: 2),
                prefixIcon: Icon(Icons.email_outlined, color: SaoTheme.cyan.withValues(alpha: 0.6), size: 20),
                filled: true,
                fillColor: SaoTheme.bgMain(ctx).withValues(alpha: 0.5),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: SaoTheme.cyan.withValues(alpha: 0.3)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: SaoTheme.cyan.withValues(alpha: 0.2)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: SaoTheme.cyan, width: 1.5),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('CANCEL', style: SaoTheme.labelMedium.copyWith(color: SaoTheme.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('SEND LINK', style: SaoTheme.labelMedium.copyWith(color: SaoTheme.cyan)),
          ),
        ],
      ),
    );

    if (result == true) {
      final email = emailController.text.trim();
      if (email.isEmpty || !email.contains('@')) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('올바른 이메일을 입력해주세요.'), backgroundColor: SaoTheme.red),
          );
        }
        return;
      }
      try {
        final authService = ref.read(authServiceProvider);
        await authService.sendPasswordResetEmail(email);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$email로 비밀번호 재설정 링크를 보냈습니다.'),
              backgroundColor: SaoTheme.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('전송 실패: ${_getErrorMessage(e)}'),
              backgroundColor: SaoTheme.red,
            ),
          );
        }
      }
    }
    emailController.dispose();
  }

  String _getErrorMessage(dynamic error) {
    final msg = error.toString();
    if (msg.contains('user-not-found')) return '등록되지 않은 이메일입니다.';
    if (msg.contains('wrong-password')) return '비밀번호가 올바르지 않습니다.';
    if (msg.contains('invalid-email')) return '이메일 형식이 올바르지 않습니다.';
    if (msg.contains('too-many-requests')) return '잠시 후 다시 시도해주세요.';
    return '오류가 발생했습니다.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SaoTheme.bgMain(context),
      body: ParticleBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              children: [
                const SizedBox(height: 60),

                // ── 로고 ──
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
                const SizedBox(height: 8),
                Text(
                  'STUDY MONITORING SYSTEM V1.0',
                  style: SaoTheme.labelMedium.copyWith(
                    fontSize: 11,
                    letterSpacing: 3,
                    color: SaoTheme.cyan.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 40),

                // ── 로그인 폼 ──
                GlassPanel(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('// AUTHENTICATION',
                            style: SaoTheme.labelMedium.copyWith(
                              color: SaoTheme.cyan.withValues(alpha: 0.5),
                              fontSize: 10,
                              letterSpacing: 2,
                            )),
                        const SizedBox(height: 16),

                        // 이메일
                        _buildInputField(
                          controller: _emailController,
                          label: 'EMAIL_ADDRESS',
                          icon: Icons.alternate_email,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return '이메일을 입력해주세요.';
                            if (!v.contains('@')) return '올바른 이메일 형식을 입력해주세요.';
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // 비밀번호
                        _buildInputField(
                          controller: _passwordController,
                          label: 'PASSWORD',
                          icon: Icons.lock_outline,
                          obscure: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword ? Icons.visibility_off : Icons.visibility,
                              color: SaoTheme.textMuted,
                              size: 20,
                            ),
                            tooltip: _obscurePassword ? '비밀번호 표시' : '비밀번호 숨기기',
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          ),
                          validator: (v) {
                            if (v == null || v.isEmpty) return '비밀번호를 입력해주세요.';
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // ── 비밀번호 찾기 ──
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _resetPassword,
                    child: Text('비밀번호를 잊으셨나요?',
                      style: SaoTheme.labelMedium.copyWith(
                        color: SaoTheme.cyan.withValues(alpha: 0.7),
                        fontSize: 12,
                      )),
                  ),
                ),
                const SizedBox(height: 8),

                // ── LINK START 버튼 ──
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: _isLoading
                      ? const Center(
                          child: CircularProgressIndicator(color: SaoTheme.cyan),
                        )
                      : NeonButton(
                          text: 'LINK START',
                          icon: Icons.play_arrow_rounded,
                          onPressed: _signInWithEmail,
                        ),
                ),
                const SizedBox(height: 16),

                // ── 소셜 로그인 구분선 ──
                Row(
                  children: [
                    Expanded(child: Divider(color: SaoTheme.textMuted.withValues(alpha: 0.3))),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text('OR', style: SaoTheme.labelMedium.copyWith(
                        color: SaoTheme.textMuted,
                        fontSize: 11,
                      )),
                    ),
                    Expanded(child: Divider(color: SaoTheme.textMuted.withValues(alpha: 0.3))),
                  ],
                ),
                const SizedBox(height: 16),

                // ── Google 로그인 ──
                SizedBox(
                  width: double.infinity,
                  child: NeonButton(
                    text: 'GOOGLE',
                    icon: Icons.g_mobiledata,
                    filled: false,
                    onPressed: _isLoading ? null : _signInWithGoogle,
                  ),
                ),
                const SizedBox(height: 12),

                // ── Apple 로그인 (웹 + iOS 지원, micemore 레퍼런스) ──
                if (kIsWeb || defaultTargetPlatform == TargetPlatform.iOS)
                  SizedBox(
                    width: double.infinity,
                    child: NeonButton(
                      text: 'APPLE',
                      icon: Icons.apple,
                      filled: false,
                      color: SaoTheme.textPrimary,
                      onPressed: _isLoading ? null : _signInWithApple,
                    ),
                  ),
                const SizedBox(height: 24),

                // ── 회원가입 링크 ──
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('계정이 없으신가요?', style: SaoTheme.bodyMedium),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SignupPage()),
                      ),
                      child: Text('CREATE ACCOUNT',
                          style: SaoTheme.labelMedium.copyWith(
                            color: SaoTheme.cyan,
                            fontWeight: FontWeight.w700,
                          )),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    Iterable<String>? autofillHints,
    bool obscure = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofillHints: autofillHints,
      obscureText: obscure,
      style: SaoTheme.bodyLarge.copyWith(color: SaoTheme.textPrimary),
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: SaoTheme.labelMedium.copyWith(
          color: SaoTheme.cyan.withValues(alpha: 0.6),
          fontSize: 11,
          letterSpacing: 2,
        ),
        prefixIcon: Icon(icon, color: SaoTheme.cyan.withValues(alpha: 0.6), size: 20),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: SaoTheme.bgMain(context).withValues(alpha: 0.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: SaoTheme.cyan.withValues(alpha: 0.3)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: SaoTheme.cyan.withValues(alpha: 0.2)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: SaoTheme.cyan, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: SaoTheme.red),
        ),
      ),
    );
  }
}
