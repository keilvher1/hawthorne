import 'dart:collection';
import 'face_detection_result.dart';
import 'pattern_analysis.dart';

/// 플랫폼 공통 패턴 추적 (깜빡임, 눈 감김 지속, 고개 움직임)
class PatternTracker {
  // ── 히스토리 버퍼 (최근 30초) ──
  static const int _historyBufferSize = 30;
  final Queue<FaceDetectionResult> _historyBuffer = Queue();

  // ── 깜빡임 추적 ──
  bool _wasEyeOpen = true;
  int _blinkCount = 0;
  DateTime _blinkCountStartTime = DateTime.now();

  // ── 눈 감김 지속 시간 추적 ──
  DateTime? _eyeClosedSince;
  static const Duration _sleepThreshold = Duration(seconds: 2);

  // ── 고개 움직임 추적 ──
  double? _lastHeadAngleY;
  int _headMovementCount = 0;
  DateTime _headMovementStartTime = DateTime.now();
  static const double _headMovementThreshold = 5.0;

  // ── 패턴 분석 결과 ──
  PatternAnalysis? _lastPatternAnalysis;
  PatternAnalysis? get lastPatternAnalysis => _lastPatternAnalysis;

  /// 눈이 연속으로 감겨 있는 시간 (초)
  double get eyeClosedDuration {
    if (_eyeClosedSince == null) return 0;
    return DateTime.now().difference(_eyeClosedSince!).inMilliseconds / 1000.0;
  }

  /// 새 결과를 추적에 반영
  void update(FaceDetectionResult result) {
    _addToHistory(result);
    _updateEyeTracking(result);
    if (result.faceDetected) {
      _updateHeadTracking(result);
    }
    _updatePatternAnalysis();
  }

  void reset() {
    _historyBuffer.clear();
    _wasEyeOpen = true;
    _blinkCount = 0;
    _blinkCountStartTime = DateTime.now();
    _eyeClosedSince = null;
    _lastHeadAngleY = null;
    _headMovementCount = 0;
    _headMovementStartTime = DateTime.now();
    _lastPatternAnalysis = null;
  }

  void _addToHistory(FaceDetectionResult result) {
    _historyBuffer.addLast(result);
    while (_historyBuffer.length > _historyBufferSize) {
      _historyBuffer.removeFirst();
    }
  }

  void _updateEyeTracking(FaceDetectionResult result) {
    if (!result.faceDetected) {
      _eyeClosedSince = null;
      return;
    }

    final eyeOpen = result.eyesOpen;

    if (_wasEyeOpen && !eyeOpen) {
      _blinkCount++;
    }
    _wasEyeOpen = eyeOpen;

    if (!eyeOpen) {
      _eyeClosedSince ??= DateTime.now();
    } else {
      _eyeClosedSince = null;
    }

    final elapsed = DateTime.now().difference(_blinkCountStartTime);
    if (elapsed.inSeconds >= 60) {
      _blinkCount = 0;
      _blinkCountStartTime = DateTime.now();
    }
  }

  void _updateHeadTracking(FaceDetectionResult result) {
    if (!result.faceDetected || result.headEulerAngleY == null) return;

    final currentAngle = result.headEulerAngleY!;

    if (_lastHeadAngleY != null) {
      final delta = (currentAngle - _lastHeadAngleY!).abs();
      if (delta > _headMovementThreshold) {
        _headMovementCount++;
      }
    }
    _lastHeadAngleY = currentAngle;

    final elapsed = DateTime.now().difference(_headMovementStartTime);
    if (elapsed.inSeconds >= 30) {
      _headMovementCount = 0;
      _headMovementStartTime = DateTime.now();
    }
  }

  void _updatePatternAnalysis() {
    if (_historyBuffer.length < 5) return;

    final faceResults = _historyBuffer.where((r) => r.faceDetected).toList();
    if (faceResults.isEmpty) return;

    // 평균 눈 뜸 정도
    double totalEyeOpenness = 0;
    int eyeCount = 0;
    for (final r in faceResults) {
      if (r.leftEyeOpenProbability != null &&
          r.rightEyeOpenProbability != null) {
        totalEyeOpenness +=
            (r.leftEyeOpenProbability! + r.rightEyeOpenProbability!) / 2.0;
        eyeCount++;
      }
    }
    final avgEyeOpenness = eyeCount > 0 ? totalEyeOpenness / eyeCount : 0.5;

    // 평균 고개 돌림 각도
    double totalHeadDev = 0;
    int headCount = 0;
    for (final r in faceResults) {
      if (r.headEulerAngleY != null) {
        totalHeadDev += r.headEulerAngleY!.abs();
        headCount++;
      }
    }
    final avgHeadDeviation = headCount > 0 ? totalHeadDev / headCount : 0.0;

    // 깜빡임 빈도 (분당)
    final blinkElapsed =
        DateTime.now().difference(_blinkCountStartTime).inSeconds;
    final blinkRate =
        blinkElapsed > 0 ? _blinkCount * 60.0 / blinkElapsed : 0.0;

    // 고개 움직임 빈도 (30초당)
    final headElapsed =
        DateTime.now().difference(_headMovementStartTime).inSeconds;
    final headMovementFreq =
        headElapsed > 0 ? _headMovementCount * 30.0 / headElapsed : 0.0;

    // 졸음 패턴
    final isDrowsy = avgEyeOpenness < 0.4 ||
        (_eyeClosedSince != null &&
            DateTime.now().difference(_eyeClosedSince!) > _sleepThreshold) ||
        (blinkRate > 0 && blinkRate < 5 && avgEyeOpenness < 0.5);

    // 안절부절 패턴
    final isFidgeting = headMovementFreq > 10;

    // 패턴 기반 종합 집중도
    double patternFocus = 0.5;
    patternFocus += (avgEyeOpenness - 0.5) * 0.4;
    patternFocus -= (avgHeadDeviation / 45.0) * 0.2;
    if (isDrowsy) patternFocus -= 0.3;
    if (isFidgeting) patternFocus -= 0.15;
    patternFocus = patternFocus.clamp(0.0, 1.0);

    _lastPatternAnalysis = PatternAnalysis(
      blinkRate: blinkRate,
      avgEyeOpenness: avgEyeOpenness,
      headMovementFreq: headMovementFreq,
      avgHeadDeviation: avgHeadDeviation,
      isDrowsy: isDrowsy,
      isFidgeting: isFidgeting,
      patternFocusScore: patternFocus,
    );
  }
}
