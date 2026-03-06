import 'dart:typed_data';
import 'package:flutter/widgets.dart';

/// 플랫폼 공통 카메라 서비스 인터페이스
///
/// 모바일: camera 패키지 (CameraController)
/// 웹: getUserMedia + VideoElement + HtmlElementView
abstract class CameraService {
  /// 카메라 초기화 (권한 요청 포함)
  Future<void> initialize();

  /// 카메라 준비 상태
  bool get isReady;

  /// 프레임 스트림 시작
  /// [onFrame] 콜백의 인자는 플랫폼별:
  ///   모바일 → CameraImage
  ///   웹 → null (DetectionService가 VideoElement에서 직접 읽음)
  Future<void> startFrameStream(void Function(dynamic frameData) onFrame);

  /// 프레임 스트림 중지
  Future<void> stopFrameStream();

  /// 사진 촬영 (Gemini 클라우드 분석용)
  Future<Uint8List?> capturePhoto();

  /// 카메라 프리뷰 위젯 반환
  Widget buildPreview();

  /// 리소스 해제
  Future<void> dispose();
}
