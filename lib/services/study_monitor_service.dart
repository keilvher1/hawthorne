import 'dart:async';
import 'dart:typed_data';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../config/env_config.dart';
import 'detection/detection_service.dart';
import 'detection/detection_factory.dart';
import 'detection/face_detection_result.dart';
import 'detection/pattern_analysis.dart';
import 'gemini_vision_service.dart';

/// 알림 심각도
enum AlertSeverity { info, warning, critical }

/// 알림 데이터
class MonitorAlert {
  final String message;
  final AlertSeverity severity;
  final DateTime timestamp;

  MonitorAlert({
    required this.message,
    required this.severity,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

/// 종합 공부 상태 (온디바이스 + 클라우드 분석 결합)
class MonitorState {
  final StudyStatus status;
  final double confidence;
  final String description;
  final bool fromCloud;
  final double focusScore;
  final DateTime timestamp;
  final bool isOnline;
  final GeminiErrorType? geminiError;

  MonitorState({
    required this.status,
    required this.confidence,
    required this.description,
    required this.fromCloud,
    required this.focusScore,
    this.isOnline = true,
    this.geminiError,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

/// 공부 감시 통합 서비스
///
/// 핵심 기능:
/// 1. 상태 머신: 히스테리시스로 노이즈 필터링 (N프레임 연속 감지 후 전환)
/// 2. 적응형 클라우드 분석: 의심스러운 패턴 감지 시 즉시 트리거
/// 3. 오프라인 모드: 네트워크 없으면 패턴 분석만으로 동작
/// 4. 포커스 점수 EMA 평활화 + 분당 히스토리
/// 5. 자동 일시정지/재개/종료
/// 6. 상태별 체류 시간 + 세션 분석 데이터
class StudyMonitorService {
  final DetectionService _detectionService;
  final GeminiVisionService _geminiService;

  // ── 상태 스트림 ──
  final StreamController<MonitorState> _stateController =
      StreamController<MonitorState>.broadcast();
  Stream<MonitorState> get stateStream => _stateController.stream;

  // ── 알림 스트림 ──
  final StreamController<MonitorAlert> _alertController =
      StreamController<MonitorAlert>.broadcast();
  Stream<MonitorAlert> get alertStream => _alertController.stream;

  // ── 현재 상태 ──
  MonitorState? _currentState;
  MonitorState? get currentState => _currentState;

  FaceDetectionResult? _lastDetectionResult;
  FaceDetectionResult? get lastDetectionResult => _lastDetectionResult;
  DetectionService get detectionService => _detectionService;

  // ── 상태 머신 (히스테리시스) ──
  StudyStatus _confirmedStatus = StudyStatus.studying;
  StudyStatus _pendingStatus = StudyStatus.studying;
  int _pendingStatusCount = 0;
  static const int _stateChangeThreshold = 3;

  // ── 연속 상태 카운터 ──
  int _consecutiveAbsentSeconds = 0;
  int _consecutiveSleepingSeconds = 0;
  int _consecutiveDistractedSeconds = 0;

  // ── 콜백 ──
  Function(String message)? onAlert;
  Function()? onAutoPause;
  Function()? onAutoResume;
  Function()? onAutoEnd;

  // ── Gemini 분석 ──
  DateTime? _lastCloudAnalysis;
  bool _cloudAnalysisInProgress = false;

  // ── 네트워크 상태 ──
  bool _isOnline = true;
  bool get isOnline => _isOnline;
  StreamSubscription? _connectivitySub;

  // ── 적응형 분석 간격 ──
  int _adaptiveIntervalSeconds = EnvConfig.cloudAnalysisIntervalSeconds;
  int get currentAnalysisInterval => _adaptiveIntervalSeconds;

  // ── 포커스 점수 EMA ──
  double _smoothedFocusScore = 0.0;
  double get smoothedFocusScore => _smoothedFocusScore;
  static const double _emaAlpha = 0.3;

  // ── 포커스 히스토리 (분당 기록) ──
  final List<double> _focusHistory = [];
  List<double> get focusHistory => List.unmodifiable(_focusHistory);
  final List<double> _currentMinuteFocusReadings = [];
  int _lastRecordedMinute = 0;

  // ── 상태별 체류 시간 (초) ──
  int _studyingSeconds = 0;
  int _distractedSeconds = 0;
  int _sleepingSeconds = 0;
  int _absentSeconds = 0;
  int get studyingSeconds => _studyingSeconds;
  int get distractedSeconds => _distractedSeconds;
  int get sleepingSeconds => _sleepingSeconds;
  int get absentSeconds => _absentSeconds;
  int get effectiveStudySeconds => _studyingSeconds;

  // ── 세션 평균 포커스 ──
  double get sessionAverageFocus {
    if (_focusHistory.isEmpty) return _smoothedFocusScore;
    return _focusHistory.reduce((a, b) => a + b) / _focusHistory.length;
  }

  // ── 자동 일시정지 ──
  bool _isAutoPaused = false;
  bool get isAutoPaused => _isAutoPaused;

  // ── Gemini 서비스 상태 ──
  bool get isGeminiAvailable => _geminiService.isAvailable && _isOnline;
  int get geminiConsecutiveErrors => _geminiService.consecutiveErrors;
  DateTime? get lastCloudAnalysisTime => _lastCloudAnalysis;

  StudyMonitorService({
    DetectionService? detectionService,
    GeminiVisionService? geminiService,
  })  : _detectionService = detectionService ?? createDetectionService(),
        _geminiService = geminiService ?? GeminiVisionService();

  /// 서비스 초기화
  Future<void> initialize() async {
    await _detectionService.initialize();

    // 네트워크 상태 모니터링
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final wasOnline = _isOnline;
      _isOnline = !results.contains(ConnectivityResult.none);

      if (!wasOnline && _isOnline) {
        _geminiService.resetErrors();
        _emitAlert('네트워크 연결이 복구되었습니다. AI 정밀분석이 재개됩니다.', AlertSeverity.info);
      } else if (wasOnline && !_isOnline) {
        _emitAlert('네트워크 연결이 끊겼습니다. 온디바이스 모드로 전환합니다.', AlertSeverity.warning);
      }
    });

    // 초기 네트워크 체크
    Connectivity().checkConnectivity().then((results) {
      _isOnline = !results.contains(ConnectivityResult.none);
    });
  }

  /// 카메라 프레임 처리 (매 초 호출)
  /// [frameData]는 플랫폼별:
  ///   모바일 → [CameraImage, CameraDescription]
  ///   웹 → null
  Future<void> processFrame([dynamic frameData]) async {
    final result = await _detectionService.detectFrame(frameData);
    _lastDetectionResult = result;

    // 패턴 분석 결과 가져오기
    final pattern = _detectionService.lastPatternAnalysis;

    // 상태 결정
    StudyStatus rawStatus;
    String description;

    if (result.isAbsent) {
      rawStatus = StudyStatus.absent;
      description = '자리를 비웠습니다.';
    } else if (_isSleeping(result, pattern)) {
      rawStatus = StudyStatus.sleeping;
      description = _sleepingReason(result, pattern);
    } else if (_isDistracted(result, pattern)) {
      rawStatus = StudyStatus.distracted;
      description = _distractionReason(result, pattern);
    } else {
      rawStatus = StudyStatus.studying;
      final focusPct = (result.estimatedFocus * 100).toInt();
      description = '공부 중입니다. (집중도: $focusPct%)';
    }

    // ── 상태 머신: 히스테리시스 ──
    final confirmedStatus = _applyHysteresis(rawStatus);

    // ── 연속 카운터 업데이트 ──
    _updateConsecutiveCounters(confirmedStatus);

    // ── 포커스 점수 EMA ──
    final rawFocus = result.faceDetected
        ? (pattern != null
            ? (result.estimatedFocus * 0.6 + pattern.patternFocusScore * 0.4)
            : result.estimatedFocus)
        : 0.0;
    _smoothedFocusScore =
        _emaAlpha * rawFocus + (1 - _emaAlpha) * _smoothedFocusScore;

    // ── 분당 포커스 기록 ──
    _currentMinuteFocusReadings.add(_smoothedFocusScore);
    final totalSeconds =
        _studyingSeconds + _distractedSeconds + _sleepingSeconds + _absentSeconds;
    final currentMinute = totalSeconds ~/ 60;
    if (currentMinute > _lastRecordedMinute &&
        _currentMinuteFocusReadings.isNotEmpty) {
      final avgForMinute = _currentMinuteFocusReadings.reduce((a, b) => a + b) /
          _currentMinuteFocusReadings.length;
      _focusHistory.add(double.parse(avgForMinute.toStringAsFixed(2)));
      _currentMinuteFocusReadings.clear();
      _lastRecordedMinute = currentMinute;
    }

    // ── 상태별 체류 시간 ──
    switch (confirmedStatus) {
      case StudyStatus.studying:
        _studyingSeconds++;
        break;
      case StudyStatus.distracted:
        _distractedSeconds++;
        break;
      case StudyStatus.sleeping:
        _sleepingSeconds++;
        break;
      case StudyStatus.absent:
        _absentSeconds++;
        break;
      case StudyStatus.unknown:
        break;
    }

    // ── 적응형 클라우드 트리거 체크 ──
    _checkAdaptiveCloudTrigger(rawStatus, result, pattern);

    // ── 상태 방출 ──
    final state = MonitorState(
      status: confirmedStatus,
      confidence: _smoothedFocusScore,
      description: description,
      fromCloud: false,
      focusScore: _smoothedFocusScore,
      isOnline: _isOnline,
    );

    _currentState = state;
    _stateController.add(state);

    // ── 알림 및 자동 정지/재개/종료 ──
    _checkAlerts();
    _checkAutoPauseResume(confirmedStatus);
  }

  /// 상태 머신 히스테리시스 적용
  StudyStatus _applyHysteresis(StudyStatus rawStatus) {
    if (rawStatus == _pendingStatus) {
      _pendingStatusCount++;
    } else {
      _pendingStatus = rawStatus;
      _pendingStatusCount = 1;
    }

    final threshold = (rawStatus == StudyStatus.absent ||
            rawStatus == StudyStatus.sleeping)
        ? 2
        : _stateChangeThreshold;

    if (_pendingStatusCount >= threshold) {
      _confirmedStatus = rawStatus;
    }

    return _confirmedStatus;
  }

  /// 졸음 판별 (감지 결과 + 패턴 분석 결합)
  bool _isSleeping(FaceDetectionResult result, PatternAnalysis? pattern) {
    if (result.isLikelySleeping) return true;
    if (_detectionService.eyeClosedDuration > 2.0) return true;
    if (pattern != null && pattern.isDrowsy) return true;
    return false;
  }

  String _sleepingReason(FaceDetectionResult result, PatternAnalysis? pattern) {
    if (_detectionService.eyeClosedDuration > 2.0) {
      return '눈을 ${_detectionService.eyeClosedDuration.toStringAsFixed(0)}초간 감고 있습니다.';
    }
    if (pattern != null && pattern.isDrowsy && pattern.avgEyeOpenness < 0.4) {
      return '눈이 점점 감기고 있습니다. 졸음 패턴이 감지되었습니다.';
    }
    return '졸고 있는 것 같습니다.';
  }

  /// 딴짓 판별 (감지 결과 + 패턴 분석 결합)
  bool _isDistracted(FaceDetectionResult result, PatternAnalysis? pattern) {
    if (result.headEulerAngleY != null && result.headEulerAngleY!.abs() > 25) {
      return true;
    }
    if (result.estimatedFocus < 0.4) return true;
    if (pattern != null && pattern.isFidgeting) return true;
    if (pattern != null && pattern.avgHeadDeviation > 20) return true;
    return false;
  }

  String _distractionReason(
      FaceDetectionResult result, PatternAnalysis? pattern) {
    if (result.headEulerAngleY != null && result.headEulerAngleY!.abs() > 25) {
      return '다른 곳을 보고 있습니다. 화면에 집중하세요.';
    }
    if (pattern != null && pattern.isFidgeting) {
      return '고개를 자주 움직이고 있습니다. 집중해보세요.';
    }
    if (pattern != null && pattern.avgHeadDeviation > 20) {
      return '시선이 자주 벗어나고 있습니다.';
    }
    return '집중력이 떨어지고 있습니다. (${(result.estimatedFocus * 100).toInt()}%)';
  }

  /// 연속 카운터 업데이트
  void _updateConsecutiveCounters(StudyStatus status) {
    switch (status) {
      case StudyStatus.absent:
        _consecutiveAbsentSeconds++;
        _consecutiveSleepingSeconds = 0;
        _consecutiveDistractedSeconds = 0;
        break;
      case StudyStatus.sleeping:
        _consecutiveSleepingSeconds++;
        _consecutiveAbsentSeconds = 0;
        _consecutiveDistractedSeconds = 0;
        break;
      case StudyStatus.distracted:
        _consecutiveDistractedSeconds++;
        _consecutiveAbsentSeconds = 0;
        _consecutiveSleepingSeconds = 0;
        break;
      case StudyStatus.studying:
        _consecutiveAbsentSeconds = 0;
        _consecutiveSleepingSeconds = 0;
        _consecutiveDistractedSeconds = 0;
        break;
      case StudyStatus.unknown:
        break;
    }
  }

  /// 적응형 클라우드 분석 트리거 체크
  void _checkAdaptiveCloudTrigger(
    StudyStatus rawStatus,
    FaceDetectionResult result,
    PatternAnalysis? pattern,
  ) {
    if (rawStatus == StudyStatus.studying &&
        pattern != null &&
        pattern.patternFocusScore < 0.5) {
      _adaptiveIntervalSeconds =
          (EnvConfig.cloudAnalysisIntervalSeconds / 3).round().clamp(60, 300);
    } else if (rawStatus == StudyStatus.distracted) {
      _adaptiveIntervalSeconds =
          (EnvConfig.cloudAnalysisIntervalSeconds / 2).round().clamp(60, 300);
    } else {
      _adaptiveIntervalSeconds = EnvConfig.cloudAnalysisIntervalSeconds;
    }
  }

  /// Gemini 클라우드 분석 (적응형 간격)
  Future<void> performCloudAnalysis(Uint8List imageBytes) async {
    if (_cloudAnalysisInProgress) return;

    final now = DateTime.now();

    if (_lastCloudAnalysis != null) {
      final elapsed = now.difference(_lastCloudAnalysis!).inSeconds;
      if (elapsed < _adaptiveIntervalSeconds) return;
    }

    if (!isGeminiAvailable) return;

    _cloudAnalysisInProgress = true;
    _lastCloudAnalysis = now;

    try {
      final result = await _geminiService.analyzeStudyStatus(
        imageBytes,
        previousStatus: _confirmedStatus,
      );

      if (result.isError) {
        final state = MonitorState(
          status: _confirmedStatus,
          confidence: _smoothedFocusScore,
          description: 'AI 분석 오류: ${result.description}',
          fromCloud: true,
          focusScore: _smoothedFocusScore,
          isOnline: _isOnline,
          geminiError: result.errorType,
        );
        _currentState = state;
        _stateController.add(state);
        return;
      }

      if (result.status != StudyStatus.unknown) {
        final cloudFocusScore = result.status == StudyStatus.studying
            ? result.confidence
            : result.status == StudyStatus.distracted
                ? 0.3
                : 0.0;

        _smoothedFocusScore =
            0.4 * _smoothedFocusScore + 0.6 * cloudFocusScore;

        final state = MonitorState(
          status: result.status,
          confidence: result.confidence,
          description: '${result.description} (AI 정밀분석)',
          fromCloud: true,
          focusScore: _smoothedFocusScore,
          isOnline: _isOnline,
        );

        _confirmedStatus = result.status;
        _pendingStatus = result.status;
        _pendingStatusCount = _stateChangeThreshold;

        _currentState = state;
        _stateController.add(state);

        if (result.status == StudyStatus.distracted) {
          _consecutiveDistractedSeconds += _adaptiveIntervalSeconds;
        }
      }
    } catch (e) {
      // 실패해도 세션은 계속
    } finally {
      _cloudAnalysisInProgress = false;
    }
  }

  /// 클라우드 분석 필요 여부
  bool shouldTriggerCloudAnalysis() {
    if (!isGeminiAvailable) return false;
    if (_cloudAnalysisInProgress) return false;
    if (_lastCloudAnalysis == null) return true;

    final elapsed =
        DateTime.now().difference(_lastCloudAnalysis!).inSeconds;
    return elapsed >= _adaptiveIntervalSeconds;
  }

  /// 알림 체크
  void _checkAlerts() {
    if (_consecutiveSleepingSeconds == EnvConfig.sleepAlertAfterSeconds) {
      _emitAlert('졸고 있는 것 같아요! 스트레칭을 해보세요.', AlertSeverity.warning);
    }

    if (_consecutiveDistractedSeconds == EnvConfig.distractedAlertAfterSeconds) {
      _emitAlert('집중력이 흐려지고 있어요. 다시 공부에 집중해볼까요?', AlertSeverity.warning);
    }

    if (_consecutiveDistractedSeconds > 0 &&
        _consecutiveDistractedSeconds % 120 == 0 &&
        _consecutiveDistractedSeconds > EnvConfig.distractedAlertAfterSeconds) {
      _emitAlert(
        '${_consecutiveDistractedSeconds ~/ 60}분째 집중하지 못하고 있습니다.',
        AlertSeverity.critical,
      );
    }
  }

  /// 자동 일시정지/재개/종료
  void _checkAutoPauseResume(StudyStatus status) {
    if (!_isAutoPaused &&
        (status == StudyStatus.sleeping || status == StudyStatus.absent)) {
      if (_consecutiveSleepingSeconds >= 10 ||
          _consecutiveAbsentSeconds >= 5) {
        _isAutoPaused = true;
        onAutoPause?.call();
        _emitAlert(
          status == StudyStatus.sleeping
              ? '졸음이 감지되어 세션을 일시정지합니다.'
              : '자리비움이 감지되어 세션을 일시정지합니다.',
          AlertSeverity.critical,
        );
      }
    }

    if (_isAutoPaused && status == StudyStatus.studying) {
      _isAutoPaused = false;
      onAutoResume?.call();
      _emitAlert('복귀가 감지되었습니다. 세션을 재개합니다.', AlertSeverity.info);
    }

    if (_consecutiveAbsentSeconds >=
        EnvConfig.autoEndSessionAfterAbsentMinutes * 60) {
      onAutoEnd?.call();
    }
  }

  /// 알림 방출
  void _emitAlert(String message, AlertSeverity severity) {
    _alertController.add(MonitorAlert(message: message, severity: severity));
    onAlert?.call(message);
  }

  /// 카운터 리셋
  void resetCounters() {
    _consecutiveAbsentSeconds = 0;
    _consecutiveSleepingSeconds = 0;
    _consecutiveDistractedSeconds = 0;
  }

  /// 전체 분석 데이터 리셋
  void resetAnalytics() {
    resetCounters();
    _smoothedFocusScore = 0.0;
    _focusHistory.clear();
    _currentMinuteFocusReadings.clear();
    _lastRecordedMinute = 0;
    _studyingSeconds = 0;
    _distractedSeconds = 0;
    _sleepingSeconds = 0;
    _absentSeconds = 0;
    _isAutoPaused = false;
    _confirmedStatus = StudyStatus.studying;
    _pendingStatus = StudyStatus.studying;
    _pendingStatusCount = 0;
    _adaptiveIntervalSeconds = EnvConfig.cloudAnalysisIntervalSeconds;
  }

  /// 세션 분석 데이터 맵 (Firestore 저장용)
  Map<String, dynamic> getSessionAnalytics() {
    final totalSeconds =
        _studyingSeconds + _distractedSeconds + _sleepingSeconds + _absentSeconds;
    return {
      'averageFocus': double.parse(sessionAverageFocus.toStringAsFixed(2)),
      'focusTimeline': _focusHistory,
      'effectiveStudySeconds': effectiveStudySeconds,
      'totalMonitoredSeconds': totalSeconds,
      'statusBreakdown': {
        'studying': _studyingSeconds,
        'distracted': _distractedSeconds,
        'sleeping': _sleepingSeconds,
        'absent': _absentSeconds,
      },
      'studyingPercent': totalSeconds > 0
          ? double.parse(
              (_studyingSeconds / totalSeconds * 100).toStringAsFixed(1))
          : 0.0,
      'distractedPercent': totalSeconds > 0
          ? double.parse(
              (_distractedSeconds / totalSeconds * 100).toStringAsFixed(1))
          : 0.0,
      'geminiAnalysisCount':
          _lastCloudAnalysis != null ? _focusHistory.length : 0,
      'wasOffline': !_isOnline,
    };
  }

  /// 리소스 해제
  void dispose() {
    _connectivitySub?.cancel();
    _stateController.close();
    _alertController.close();
    _detectionService.dispose();
  }
}
