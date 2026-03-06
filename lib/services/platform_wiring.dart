import 'camera/camera_service.dart';
import 'detection/detection_service.dart';

// conditional import: 웹에서만 VideoElement → DetectionService 연결
import 'platform_wiring_stub.dart'
    if (dart.library.js_interop) 'platform_wiring_web.dart' as wiring;

/// 플랫폼별 카메라↔감지 서비스 연결
void wirePlatformServices(CameraService camera, DetectionService detection) {
  wiring.wirePlatformServices(camera, detection);
}
