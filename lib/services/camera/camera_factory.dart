import 'camera_service.dart';

// conditional import: 컴파일 타임 플랫폼 분기
import 'camera_factory_mobile.dart'
    if (dart.library.js_interop) 'camera_factory_web.dart' as impl;

/// 플랫폼에 맞는 CameraService 생성
CameraService createCameraService() => impl.createCameraService();
