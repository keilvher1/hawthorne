import 'detection_service.dart';

// conditional import: 컴파일 타임 플랫폼 분기
import 'detection_factory_mobile.dart'
    if (dart.library.js_interop) 'detection_factory_web.dart' as impl;

/// 플랫폼에 맞는 DetectionService 생성
DetectionService createDetectionService() => impl.createDetectionService();
