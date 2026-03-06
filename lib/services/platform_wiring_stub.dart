import 'camera/camera_service.dart';
import 'detection/detection_service.dart';

/// 모바일: 추가 와이어링 불필요 (CameraImage가 processFrame으로 직접 전달됨)
void wirePlatformServices(CameraService camera, DetectionService detection) {
  // no-op on mobile
}
