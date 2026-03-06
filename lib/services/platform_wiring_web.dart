import 'camera/camera_service.dart';
import 'camera/web_camera_service.dart';
import 'detection/detection_service.dart';
import 'detection/web_detection_service.dart';

/// 웹: WebCameraService의 VideoElement → WebDetectionService에 연결
void wirePlatformServices(CameraService camera, DetectionService detection) {
  if (camera is WebCameraService && detection is WebDetectionService) {
    final videoElement = camera.videoElement;
    if (videoElement != null) {
      detection.setVideoElement(videoElement);
    }
  }
}
