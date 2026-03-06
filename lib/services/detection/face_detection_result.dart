/// 플랫폼 공통 얼굴 감지 결과
class FaceDetectionResult {
  final bool faceDetected;
  final bool eyesOpen;
  final double? leftEyeOpenProbability;
  final double? rightEyeOpenProbability;
  final double? headEulerAngleY; // 좌우 회전
  final double? headEulerAngleZ; // 기울임
  final double? smilingProbability;
  final DateTime detectedAt;

  FaceDetectionResult({
    required this.faceDetected,
    this.eyesOpen = true,
    this.leftEyeOpenProbability,
    this.rightEyeOpenProbability,
    this.headEulerAngleY,
    this.headEulerAngleZ,
    this.smilingProbability,
    DateTime? detectedAt,
  }) : detectedAt = detectedAt ?? DateTime.now();

  /// 졸음 상태 판별 (양쪽 눈 감김 확률 기반)
  bool get isLikelySleeping {
    if (leftEyeOpenProbability == null || rightEyeOpenProbability == null) {
      return false;
    }
    return leftEyeOpenProbability! < 0.3 && rightEyeOpenProbability! < 0.3;
  }

  /// 자리비움 판별
  bool get isAbsent => !faceDetected;

  /// 집중도 추정 (0.0 ~ 1.0)
  double get estimatedFocus {
    if (!faceDetected) return 0.0;
    if (isLikelySleeping) return 0.1;

    double focus = 0.5;

    // 눈 뜸 정도 반영 (0~0.3 가중치)
    if (leftEyeOpenProbability != null && rightEyeOpenProbability != null) {
      double eyeAvg =
          (leftEyeOpenProbability! + rightEyeOpenProbability!) / 2.0;
      focus += eyeAvg * 0.3;
    }

    // 고개 방향 반영 — 정면일수록 집중 (0~0.2 감점)
    if (headEulerAngleY != null) {
      double yDeviation = headEulerAngleY!.abs() / 45.0;
      focus -= yDeviation * 0.2;
    }

    // 고개 기울기 반영 (0~0.1 감점)
    if (headEulerAngleZ != null) {
      double zDeviation = headEulerAngleZ!.abs() / 30.0;
      focus -= zDeviation * 0.1;
    }

    return focus.clamp(0.0, 1.0);
  }

  factory FaceDetectionResult.absent() {
    return FaceDetectionResult(faceDetected: false);
  }
}
