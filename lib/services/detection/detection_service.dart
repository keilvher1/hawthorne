import 'face_detection_result.dart';
import 'pattern_analysis.dart';

/// 플랫폼 공통 얼굴 감지 서비스 인터페이스
///
/// 모바일: ML Kit + CameraImage
/// 웹: MediaPipe Face Landmarker + VideoElement
abstract class DetectionService {
  /// 서비스 초기화
  Future<void> initialize();

  /// 프레임 분석 후 감지 결과 반환
  /// [frameData]는 플랫폼별 타입:
  ///   모바일 → (CameraImage, CameraDescription)
  ///   웹 → null (VideoElement에서 자동 캡처)
  Future<FaceDetectionResult> detectFrame([dynamic frameData]);

  /// 최근 패턴 분석 결과
  PatternAnalysis? get lastPatternAnalysis;

  /// 눈 감김 지속 시간 (초)
  double get eyeClosedDuration;

  /// 리소스 해제
  void dispose();
}
