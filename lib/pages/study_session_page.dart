import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/env_config.dart';
import '../providers/firestore_provider.dart';
import '../services/camera/camera_factory.dart';
import '../services/camera/camera_service.dart';
import '../services/gemini_vision_service.dart';
import '../services/platform_wiring.dart';
import '../services/study_monitor_service.dart';
import '../utils/sao_theme.dart';
import '../widgets/sao_widgets.dart';

class StudySessionPage extends ConsumerStatefulWidget {
  const StudySessionPage({super.key});

  @override
  ConsumerState<StudySessionPage> createState() => _StudySessionPageState();
}

class _StudySessionPageState extends ConsumerState<StudySessionPage> {
  bool _isActive = false;
  bool _isPaused = false;
  int _elapsedSeconds = 0;
  Timer? _timer;
  Timer? _cloudAnalysisTimer;
  String _selectedSubject = 'Math';
  double _focusScore = 0.0;
  int _xpGained = 0;
  String? _currentSessionId;

  // Camera & Detection fields
  CameraService? _cameraService;
  StudyMonitorService? _monitorService;
  bool _cameraReady = false;
  bool _cameraPermissionDenied = false;
  DateTime? _lastFrameProcessedTime;
  bool _isFaceDetected = false;
  StudyStatus _currentStatus = StudyStatus.studying;
  String _statusDescription = '';
  bool _isCloudAnalysis = false;
  bool _isCapturingPhoto = false;
  bool _isAutoStopped = false;
  bool _isOnline = true;
  GeminiErrorType? _lastGeminiError;
  StreamSubscription<MonitorAlert>? _alertSub;

  final _subjects = ['Math', 'English', 'Coding', 'Physics', 'Science', 'Art'];

  Future<void> _startSession() async {
    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      final sessionId = await firestoreService.startStudySession(
        subject: _selectedSubject,
      );

      setState(() {
        _currentSessionId = sessionId;
        _isActive = true;
        _isPaused = false;
        _elapsedSeconds = 0;
        _xpGained = 0;
        _focusScore = 0.0;
        _isFaceDetected = false;
      });

      // Initialize camera and StudyMonitorService
      await _initializeCamera();
      await _initializeMonitorService();

      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!_isPaused) {
          setState(() {
            _elapsedSeconds++;
            if (_elapsedSeconds % 60 == 0) {
              final focusMultiplier =
                  _focusScore > 0.7 ? 1.5 : (_focusScore > 0.4 ? 1.0 : 0.5);
              _xpGained += (4 * focusMultiplier).round();
            }
          });
        }
      });

      // Adaptive cloud analysis timer
      _cloudAnalysisTimer = Timer.periodic(
        const Duration(seconds: 10),
        (_) {
          if (_monitorService?.shouldTriggerCloudAnalysis() == true) {
            _captureAndAnalyzeCloud();
          }
        },
      );

      // 피드에 기록
      await firestoreService.postFeedEvent(
        action: 'started a study session',
        detail: _selectedSubject,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('세션 시작 실패: $e')),
        );
      }
    }
  }

  Future<void> _initializeCamera() async {
    try {
      _cameraService = createCameraService();
      await _cameraService!.initialize();

      if (!mounted) return;

      // Start frame stream
      await _cameraService!.startFrameStream(_onCameraFrame);

      setState(() {
        _cameraReady = true;
        _cameraPermissionDenied = false;
      });
    } catch (e) {
      final msg = e.toString();
      _showCameraError(msg.contains('permission') || msg.contains('Permission')
          ? 'Camera permission denied'
          : 'Camera error: $msg');
      setState(() {
        _cameraPermissionDenied = true;
      });
    }
  }

  Future<void> _initializeMonitorService() async {
    _monitorService = StudyMonitorService();
    await _monitorService!.initialize();

    // Wire platform services (웹: VideoElement → DetectionService 연결)
    if (_cameraService != null) {
      wirePlatformServices(
          _cameraService!, _monitorService!.detectionService);
    }

    // Listen to monitor state changes
    _monitorService!.stateStream.listen(
      (state) {
        if (mounted && _isActive) {
          setState(() {
            _focusScore = state.focusScore;
            _isFaceDetected = state.status != StudyStatus.absent;
            _currentStatus = state.status;
            _statusDescription = state.description;
            _isCloudAnalysis = state.fromCloud;
            _isOnline = state.isOnline;
            _lastGeminiError = state.geminiError;
          });
        }
      },
      onError: (e) {
        print('Monitor state stream error: $e');
      },
    );

    // Subscribe to structured alert stream
    _alertSub = _monitorService!.alertStream.listen((alert) {
      if (!mounted) return;

      Color bgColor;
      switch (alert.severity) {
        case AlertSeverity.critical:
          bgColor = SaoTheme.red.withValues(alpha: 0.9);
          HapticFeedback.vibrate();
          break;
        case AlertSeverity.warning:
          bgColor = SaoTheme.orange.withValues(alpha: 0.9);
          HapticFeedback.heavyImpact();
          break;
        case AlertSeverity.info:
          bgColor = SaoTheme.cyan.withValues(alpha: 0.9);
          HapticFeedback.mediumImpact();
          break;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                alert.severity == AlertSeverity.critical
                    ? Icons.error
                    : alert.severity == AlertSeverity.warning
                        ? Icons.warning_amber_rounded
                        : Icons.info_outline,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(alert.message)),
            ],
          ),
          backgroundColor: bgColor,
          duration: alert.severity == AlertSeverity.critical
              ? const Duration(seconds: 6)
              : const Duration(seconds: 4),
        ),
      );
    });

    // Auto-pause when sleeping/absent detected
    _monitorService!.onAutoPause = () {
      if (mounted && _isActive && !_isPaused) {
        HapticFeedback.vibrate();
        setState(() => _isPaused = true);
      }
    };

    // Auto-resume when user returns
    _monitorService!.onAutoResume = () {
      if (mounted && _isActive && _isPaused) {
        HapticFeedback.mediumImpact();
        setState(() => _isPaused = false);
      }
    };

    // Auto-end session after prolonged absence
    _monitorService!.onAutoEnd = () {
      if (mounted && _isActive && !_isAutoStopped) {
        _isAutoStopped = true;
        HapticFeedback.vibrate();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
                '${EnvConfig.autoEndSessionAfterAbsentMinutes}분 이상 자리를 비워 세션을 자동 종료합니다.'),
            backgroundColor: SaoTheme.red.withValues(alpha: 0.9),
            duration: const Duration(seconds: 5),
          ),
        );
        _endSession();
      }
    };
  }

  void _onCameraFrame(dynamic frameData) {
    // 일시정지 또는 사진 촬영 중이면 프레임 무시
    if (_isPaused || _isCapturingPhoto) return;

    // Throttle frame processing
    final now = DateTime.now();
    if (_lastFrameProcessedTime != null) {
      final elapsed = now.difference(_lastFrameProcessedTime!).inMilliseconds;
      if (elapsed < EnvConfig.onDeviceAnalysisIntervalMs) {
        return;
      }
    }
    _lastFrameProcessedTime = now;

    // Process frame with detection service
    if (_monitorService != null) {
      _monitorService!.processFrame(frameData).catchError((e) {
        print('Detection error: $e');
      });
    }
  }

  Future<void> _captureAndAnalyzeCloud() async {
    if (!_isActive || _isPaused || _cameraService == null ||
        !_cameraReady || _isCapturingPhoto) {
      return;
    }

    _isCapturingPhoto = true;

    try {
      final imageBytes = await _cameraService!.capturePhoto();

      // Restart frame stream after capture (mobile stops stream for takePicture)
      await _cameraService!.startFrameStream(_onCameraFrame);

      if (imageBytes != null) {
        await _monitorService?.performCloudAnalysis(imageBytes);
      }
    } catch (e) {
      print('Cloud analysis error: $e');
    } finally {
      _isCapturingPhoto = false;
    }
  }

  void _showCameraError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: SaoTheme.red.withValues(alpha: 0.8),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _pauseSession() {
    setState(() => _isPaused = true);
  }

  void _resumeSession() {
    setState(() => _isPaused = false);
  }

  Future<void> _endSession() async {
    _timer?.cancel();
    _cloudAnalysisTimer?.cancel();
    _alertSub?.cancel();
    _alertSub = null;

    // 세션 분석 데이터 수집 (dispose 전에)
    final analytics = _monitorService?.getSessionAnalytics();
    final avgFocus = _monitorService?.sessionAverageFocus ?? _focusScore;
    final effectiveMinutes =
        (_monitorService?.effectiveStudySeconds ?? _elapsedSeconds) ~/ 60;

    // Stop camera and dispose
    try {
      await _cameraService?.dispose();
      _monitorService?.dispose();
    } catch (e) {
      print('Error disposing camera/monitor: $e');
    }

    if (_currentSessionId != null) {
      try {
        final firestoreService = ref.read(firestoreServiceProvider);

        final baseXp = effectiveMinutes * 2;
        final focusBonus = (baseXp * avgFocus).round();
        final finalXp = _xpGained > 0
            ? _xpGained
            : (baseXp + focusBonus).clamp(0, 9999);

        final result = await firestoreService.endStudySession(
          sessionId: _currentSessionId!,
          focusScore: avgFocus,
          xpEarned: finalXp,
          analytics: analytics,
        );

        if (mounted) {
          _showSessionResult(result, analytics);
        }

        final minutes = _elapsedSeconds ~/ 60;
        await firestoreService.updateChallengeProgress(
          subject: _selectedSubject,
          sessionMinutes: minutes,
        );
        await firestoreService.settleExpiredChallenges();
        await firestoreService.postFeedEvent(
          action: 'completed a ${effectiveMinutes}min study session',
          detail:
              '$_selectedSubject • Focus ${(avgFocus * 100).toInt()}% • Effective ${effectiveMinutes}min',
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('세션 종료 실패: $e')),
          );
        }
      }
    }

    setState(() {
      _isActive = false;
      _isPaused = false;
      _elapsedSeconds = 0;
      _xpGained = 0;
      _currentSessionId = null;
      _cameraReady = false;
      _isFaceDetected = false;
      _currentStatus = StudyStatus.studying;
      _statusDescription = '';
      _isCloudAnalysis = false;
      _isCapturingPhoto = false;
      _isAutoStopped = false;
      _isOnline = true;
      _lastGeminiError = null;
    });
  }

  void _showSessionResult(Map<String, dynamic> result,
      [Map<String, dynamic>? analytics]) {
    if (result.isEmpty) return;

    final studyPct = analytics?['studyingPercent'] ?? 0.0;
    final distractedPct = analytics?['distractedPercent'] ?? 0.0;
    final avgFocus = analytics?['averageFocus'] ?? 0.0;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SaoTheme.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: SaoTheme.cyan),
        ),
        title: NeonText('SESSION COMPLETE',
            style: SaoTheme.titleSmall.copyWith(fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ResultRow('DURATION', '${result['duration'] ?? 0}분'),
            _ResultRow('XP EARNED', '+${result['xpEarned'] ?? 0}'),
            _ResultRow('COINS', '+${result['coinsEarned'] ?? 0}'),
            if (result['newLevel'] != null)
              _ResultRow('LEVEL', 'Lv.${result['newLevel']}'),
            if (result['skillKey'] != null)
              _ResultRow('SKILL UP',
                  '${result['skillKey']} +${((result['skillIncrease'] as double?) ?? 0 * 100).toStringAsFixed(1)}%'),
            if (analytics != null) ...[
              const SizedBox(height: 8),
              Container(height: 1, color: SaoTheme.glassBorder),
              const SizedBox(height: 8),
              Text(
                'AI ANALYSIS',
                style: SaoTheme.labelMedium.copyWith(
                  fontSize: 9,
                  letterSpacing: 2,
                  color: SaoTheme.purple,
                ),
              ),
              const SizedBox(height: 4),
              _ResultRow('AVG FOCUS', '${(avgFocus * 100).toInt()}%'),
              _ResultRow('STUDY TIME', '${studyPct.toStringAsFixed(0)}%'),
              _ResultRow('DISTRACTED', '${distractedPct.toStringAsFixed(0)}%'),
            ],
          ],
        ),
        actions: [
          NeonButton(
            text: 'CONFIRM',
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }

  String _formatTime(int totalSeconds) {
    final h = (totalSeconds ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  Color _statusColor(StudyStatus status) {
    switch (status) {
      case StudyStatus.studying:
        return SaoTheme.green;
      case StudyStatus.distracted:
        return SaoTheme.orange;
      case StudyStatus.sleeping:
        return SaoTheme.red;
      case StudyStatus.absent:
        return SaoTheme.textMuted;
      case StudyStatus.unknown:
        return SaoTheme.textMuted;
    }
  }

  String _statusLabel(StudyStatus status) {
    switch (status) {
      case StudyStatus.studying:
        return 'STUDYING';
      case StudyStatus.distracted:
        return 'DISTRACTED';
      case StudyStatus.sleeping:
        return 'SLEEPING';
      case StudyStatus.absent:
        return 'ABSENT';
      case StudyStatus.unknown:
        return 'UNKNOWN';
    }
  }

  Widget _buildMiniStatusBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 0.5),
      ),
      child: Text(
        label,
        style: SaoTheme.labelMedium.copyWith(
          color: color,
          fontSize: 7,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
        ),
      ),
    );
  }

  Widget _buildDetectionStatusPanel() {
    final color = _statusColor(_currentStatus);
    final mlResult = _monitorService?.lastDetectionResult;

    return GlassPanel(
      borderColor: color.withValues(alpha: 0.6),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 상단 행: 상태 + 분석 소스 배지
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.6),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _statusLabel(_currentStatus),
                style: SaoTheme.labelLarge.copyWith(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: (_isCloudAnalysis ? SaoTheme.purple : SaoTheme.cyan)
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color:
                        _isCloudAnalysis ? SaoTheme.purple : SaoTheme.cyan,
                    width: 0.5,
                  ),
                ),
                child: Text(
                  _isCloudAnalysis ? 'AI 정밀분석' : 'On-Device',
                  style: SaoTheme.labelMedium.copyWith(
                    color:
                        _isCloudAnalysis ? SaoTheme.purple : SaoTheme.cyan,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // 상태 설명
          if (_statusDescription.isNotEmpty)
            Text(
              _statusDescription,
              style: SaoTheme.bodyMedium.copyWith(fontSize: 12),
            ),

          // 세부 정보
          if (mlResult != null && mlResult.faceDetected) ...[
            const SizedBox(height: 8),
            Container(height: 1, color: color.withValues(alpha: 0.2)),
            const SizedBox(height: 8),
            Row(
              children: [
                _buildDetailChip(
                  '눈',
                  mlResult.eyesOpen ? '열림' : '감김',
                  mlResult.eyesOpen ? SaoTheme.green : SaoTheme.red,
                ),
                const SizedBox(width: 12),
                _buildDetailChip(
                  '고개',
                  _headDirection(mlResult.headEulerAngleY),
                  (mlResult.headEulerAngleY?.abs() ?? 0) < 15
                      ? SaoTheme.green
                      : SaoTheme.orange,
                ),
                if (mlResult.smilingProbability != null) ...[
                  const SizedBox(width: 12),
                  _buildDetailChip(
                    '표정',
                    mlResult.smilingProbability! > 0.5 ? '미소' : '보통',
                    SaoTheme.cyan,
                  ),
                ],
              ],
            ),
            // 패턴 분석 상세 정보
            if (_monitorService?.lastDetectionResult != null) ...[
              const SizedBox(height: 6),
              _buildPatternAnalysisRow(),
            ],
          ],

          // Gemini 에러 표시
          if (_lastGeminiError != null &&
              _lastGeminiError != GeminiErrorType.none) ...[
            const SizedBox(height: 8),
            Container(
                height: 1, color: SaoTheme.red.withValues(alpha: 0.2)),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.cloud_off, color: SaoTheme.red, size: 12),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _geminiErrorLabel(_lastGeminiError!),
                    style: SaoTheme.labelMedium.copyWith(
                      color: SaoTheme.red,
                      fontSize: 9,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailChip(String label, String value, Color valueColor) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: SaoTheme.labelMedium.copyWith(
            fontSize: 10,
            color: SaoTheme.textMuted,
          ),
        ),
        Text(
          value,
          style: SaoTheme.labelMedium.copyWith(
            fontSize: 10,
            color: valueColor,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  String _headDirection(double? angleY) {
    if (angleY == null) return '—';
    if (angleY.abs() < 15) return '정면';
    if (angleY > 0) return '좌회전';
    return '우회전';
  }

  Widget _buildPatternAnalysisRow() {
    final pattern = _monitorService?.detectionService.lastPatternAnalysis;
    if (pattern == null) return const SizedBox.shrink();

    return Row(
      children: [
        _buildDetailChip(
          '깜빡임',
          '${pattern.blinkRate.toStringAsFixed(0)}/분',
          pattern.blinkRate < 5 && pattern.blinkRate > 0
              ? SaoTheme.orange
              : SaoTheme.cyan,
        ),
        const SizedBox(width: 12),
        _buildDetailChip(
          '움직임',
          '${pattern.headMovementFreq.toStringAsFixed(0)}/30s',
          pattern.isFidgeting ? SaoTheme.orange : SaoTheme.cyan,
        ),
        const SizedBox(width: 12),
        _buildDetailChip(
          '패턴',
          pattern.isDrowsy
              ? '졸음'
              : (pattern.isFidgeting ? '산만' : '정상'),
          pattern.isDrowsy
              ? SaoTheme.red
              : (pattern.isFidgeting ? SaoTheme.orange : SaoTheme.green),
        ),
      ],
    );
  }

  String _geminiErrorLabel(GeminiErrorType error) {
    switch (error) {
      case GeminiErrorType.noApiKey:
        return 'API 키가 설정되지 않았습니다.';
      case GeminiErrorType.noNetwork:
        return '네트워크 없음 - 온디바이스 모드';
      case GeminiErrorType.timeout:
        return 'AI 응답 시간 초과';
      case GeminiErrorType.rateLimited:
        return 'API 요청 제한 - 잠시 후 재시도';
      case GeminiErrorType.authError:
        return 'API 인증 실패';
      case GeminiErrorType.serverError:
        return 'Gemini 서버 오류';
      case GeminiErrorType.parseError:
        return 'AI 응답 해석 실패';
      case GeminiErrorType.unknown:
        return 'AI 분석 오류';
      case GeminiErrorType.none:
        return '';
    }
  }

  Widget _buildFocusTrendSparkline() {
    final history = _monitorService?.focusHistory ?? [];
    if (history.length < 2) return const SizedBox.shrink();

    final data =
        history.length > 20 ? history.sublist(history.length - 20) : history;

    return GlassPanel(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'FOCUS TREND',
                style: SaoTheme.labelMedium.copyWith(
                  fontSize: 9,
                  letterSpacing: 2,
                  color: SaoTheme.textMuted,
                ),
              ),
              const Spacer(),
              Text(
                'Last ${data.length}min',
                style: SaoTheme.labelMedium.copyWith(
                  fontSize: 8,
                  color: SaoTheme.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 40,
            child: CustomPaint(
              size: const Size(double.infinity, 40),
              painter: _SparklinePainter(data: data),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _cloudAnalysisTimer?.cancel();
    _alertSub?.cancel();
    _cameraService?.dispose();
    _monitorService?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // ── 시스템 헤더 ──
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NeonText('HAWTHORNE',
                        style: SaoTheme.titleSmall.copyWith(fontSize: 14)),
                    Text(
                      'SYSTEM V1.0',
                      style: SaoTheme.labelMedium.copyWith(
                        color: SaoTheme.textMuted,
                        fontSize: 10,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _isActive
                            ? SaoTheme.green.withValues(alpha: 0.15)
                            : SaoTheme.textMuted.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color:
                              _isActive ? SaoTheme.green : SaoTheme.textMuted,
                          width: 0.5,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: _isActive
                                  ? SaoTheme.green
                                  : SaoTheme.textMuted,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _isActive
                                ? (_isPaused
                                    ? 'PAUSED'
                                    : 'LIVE_LINK_ESTABLISHED')
                                : 'STANDBY',
                            style: SaoTheme.labelMedium.copyWith(
                              color: _isActive
                                  ? SaoTheme.green
                                  : SaoTheme.textMuted,
                              fontSize: 9,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isActive) ...[
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildMiniStatusBadge(
                            _isOnline ? 'ONLINE' : 'OFFLINE',
                            _isOnline ? SaoTheme.green : SaoTheme.red,
                          ),
                          const SizedBox(width: 4),
                          _buildMiniStatusBadge(
                            _monitorService?.isGeminiAvailable == true
                                ? 'AI ON'
                                : 'AI OFF',
                            _monitorService?.isGeminiAvailable == true
                                ? SaoTheme.purple
                                : SaoTheme.textMuted,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── 카메라 프리뷰 ──
            GlassPanel(
              padding: const EdgeInsets.all(4),
              borderColor: _isActive
                  ? SaoTheme.green.withValues(alpha: 0.5)
                  : SaoTheme.glassBorder,
              child: Container(
                height: 280,
                decoration: BoxDecoration(
                  color: SaoTheme.bgMain(context),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Stack(
                  children: [
                    // Camera feed or standby placeholder
                    if (_isActive && _cameraReady && _cameraService != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: _cameraService!.buildPreview(),
                      )
                    else if (_isActive && _cameraPermissionDenied)
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.lock_outline,
                              color: SaoTheme.orange,
                              size: 48,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'CAMERA_PERMISSION_DENIED',
                              style: SaoTheme.labelMedium.copyWith(
                                color: SaoTheme.orange,
                                fontSize: 10,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '(using fallback mode)',
                              style: SaoTheme.labelMedium.copyWith(
                                color: SaoTheme.textMuted,
                                fontSize: 8,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _isActive ? Icons.videocam : Icons.videocam_off,
                              color: _isActive
                                  ? SaoTheme.cyan
                                  : SaoTheme.textMuted,
                              size: 48,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _isActive
                                  ? 'INITIALIZING...'
                                  : 'CAMERA STANDBY',
                              style: SaoTheme.labelMedium.copyWith(
                                color: _isActive
                                    ? SaoTheme.cyan
                                    : SaoTheme.textMuted,
                                fontSize: 10,
                                letterSpacing: 2,
                              ),
                            ),
                          ],
                        ),
                      ),

                    // HUD overlay
                    if (_isActive && _isFaceDetected && _cameraReady)
                      Positioned(
                        top: 20,
                        left: 100,
                        child: Container(
                          width: 120,
                          height: 100,
                          decoration: BoxDecoration(
                            border: Border.all(
                                color: SaoTheme.green, width: 1.5),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 1),
                              color: SaoTheme.green,
                              child: Text(
                                'FACE_DETECTED',
                                style: SaoTheme.labelMedium.copyWith(
                                  color: SaoTheme.textPrimaryOf(context),
                                  fontSize: 7,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Sensor label
                    if (_isActive && _cameraReady)
                      Positioned(
                        bottom: 8,
                        right: 8,
                        child: Text(
                          'SENS_04',
                          style: SaoTheme.labelMedium.copyWith(
                            color: SaoTheme.green.withValues(alpha: 0.6),
                            fontSize: 9,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // ── 감지 상태 패널 ──
            if (_isActive) _buildDetectionStatusPanel(),
            if (_isActive) const SizedBox(height: 8),

            // ── 포커스 트렌드 스파크라인 ──
            if (_isActive) _buildFocusTrendSparkline(),
            const SizedBox(height: 12),

            // ── 타이머 ──
            CircularGauge(
              value: _isActive ? (_focusScore * 100) : 0,
              size: 200,
              color: SaoTheme.cyan,
              label: 'ELAPSED_TIME',
            ),
            NeonText(
              _formatTime(_elapsedSeconds),
              style: SaoTheme.statNumber.copyWith(fontSize: 42),
              glowRadius: 16,
            ),
            const SizedBox(height: 8),
            if (_isActive)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: _isPaused
                      ? SaoTheme.orange.withValues(alpha: 0.15)
                      : SaoTheme.green.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: _isPaused ? SaoTheme.orange : SaoTheme.green,
                    width: 0.5,
                  ),
                ),
                child: Text(
                  _isPaused ? 'SESSION_PAUSED' : 'FOCUS_MODE_ACTIVE',
                  style: SaoTheme.labelMedium.copyWith(
                    color: _isPaused ? SaoTheme.orange : SaoTheme.green,
                    fontSize: 11,
                    letterSpacing: 2,
                  ),
                ),
              ),
            const SizedBox(height: 20),

            // ── 포커스 점수 + XP ──
            Row(
              children: [
                Expanded(
                  child: GlassPanel(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Text(
                          'FOCUS SCORE',
                          style: SaoTheme.labelMedium.copyWith(
                            fontSize: 9,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${(_focusScore * 100).toInt()}%',
                          style: SaoTheme.statNumber.copyWith(
                            fontSize: 24,
                            color: SaoTheme.cyan,
                          ),
                        ),
                        const SizedBox(height: 4),
                        HudProgressBar(
                          label: '',
                          progress: _focusScore,
                          valueText: '',
                          height: 4,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GlassPanel(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Text(
                          'XP GAINED',
                          style: SaoTheme.labelMedium.copyWith(
                            fontSize: 9,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '+$_xpGained',
                          style: SaoTheme.statNumber.copyWith(
                            fontSize: 24,
                            color: SaoTheme.green,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── 과목 선택 ──
            Text(
              'CURRENT SUBJECT',
              style: SaoTheme.labelMedium.copyWith(
                fontSize: 10,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _subjects.map((s) {
                final selected = s == _selectedSubject;
                return Semantics(
                  button: true,
                  selected: selected,
                  label: '과목: $s',
                  child: GestureDetector(
                    onTap: _isActive
                        ? null
                        : () => setState(() => _selectedSubject = s),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected
                            ? SaoTheme.cyan.withValues(alpha: 0.2)
                            : SaoTheme.bgCard,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color:
                              selected ? SaoTheme.cyan : SaoTheme.glassBorder,
                        ),
                      ),
                      child: Text(
                        s,
                        style: SaoTheme.labelLarge.copyWith(
                          color: selected
                              ? SaoTheme.cyan
                              : SaoTheme.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // ── AI 모니터링 상태 패널 ──
            if (_isActive && !_isPaused)
              GlassPanel(
                borderColor: (_isOnline &&
                            _monitorService?.isGeminiAvailable == true
                        ? SaoTheme.purple
                        : SaoTheme.orange)
                    .withValues(alpha: 0.5),
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(
                      _isOnline
                          ? Icons.psychology
                          : Icons.psychology_outlined,
                      color: _isOnline ? SaoTheme.purple : SaoTheme.orange,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'HAWTHORNE_MONITORING',
                            style: SaoTheme.labelMedium.copyWith(
                              color: _isOnline
                                  ? SaoTheme.purple
                                  : SaoTheme.orange,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            _monitorService?.isGeminiAvailable == true
                                ? 'On-Device + Gemini AI (${_monitorService?.currentAnalysisInterval ?? 300}s 간격)'
                                : _isOnline
                                    ? '온디바이스 모드 (AI 일시 비활성)'
                                    : '오프라인 모드',
                            style:
                                SaoTheme.bodyMedium.copyWith(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),

            // ── 컨트롤 버튼 ──
            Row(
              children: [
                Expanded(
                  child: NeonButton(
                    text: _isActive
                        ? (_isPaused ? 'RESUME' : 'PAUSE')
                        : 'START',
                    icon: _isActive
                        ? (_isPaused ? Icons.play_arrow : Icons.pause)
                        : Icons.play_arrow_rounded,
                    filled: !_isActive || _isPaused,
                    color: SaoTheme.cyan,
                    onPressed: _isActive
                        ? (_isPaused ? _resumeSession : _pauseSession)
                        : _startSession,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: NeonButton(
                    text: 'END SESSION',
                    icon: Icons.stop_rounded,
                    color: SaoTheme.red,
                    onPressed: _isActive ? _endSession : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  final String label;
  final String value;
  const _ResultRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: SaoTheme.labelMedium.copyWith(
              color: SaoTheme.textMuted,
              fontSize: 12,
            ),
          ),
          Text(
            value,
            style: SaoTheme.labelLarge.copyWith(
              color: SaoTheme.cyan,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

/// Focus trend sparkline painter (mini line chart)
class _SparklinePainter extends CustomPainter {
  final List<double> data;

  _SparklinePainter({required this.data});

  @override
  void paint(Canvas canvas, Size size) {
    if (data.length < 2) return;

    final maxVal = data.reduce(math.max).clamp(0.5, 1.0);
    final minVal = data.reduce(math.min).clamp(0.0, 0.5);
    final range = (maxVal - minVal).clamp(0.1, 1.0);

    final refPaint = Paint()
      ..color = SaoTheme.glassBorder.withValues(alpha: 0.3)
      ..strokeWidth = 0.5;
    canvas.drawLine(
      Offset(0, size.height * 0.5),
      Offset(size.width, size.height * 0.5),
      refPaint,
    );

    final path = Path();
    final fillPath = Path();
    final stepX = size.width / (data.length - 1);

    for (int i = 0; i < data.length; i++) {
      final x = i * stepX;
      final normalized = (data[i] - minVal) / range;
      final y = size.height - (normalized * size.height);

      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          SaoTheme.cyan.withValues(alpha: 0.2),
          SaoTheme.cyan.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = SaoTheme.cyan
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, linePaint);

    if (data.isNotEmpty) {
      final lastX = (data.length - 1) * stepX;
      final lastNorm = (data.last - minVal) / range;
      final lastY = size.height - (lastNorm * size.height);

      final dotPaint = Paint()
        ..color = SaoTheme.cyan
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(lastX, lastY), 3, dotPaint);

      final glowPaint = Paint()
        ..color = SaoTheme.cyan.withValues(alpha: 0.3)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(lastX, lastY), 6, glowPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) {
    return oldDelegate.data.length != data.length ||
        (data.isNotEmpty &&
            oldDelegate.data.isNotEmpty &&
            oldDelegate.data.last != data.last);
  }
}
