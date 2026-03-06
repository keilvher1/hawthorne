import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'detection_service.dart';
import 'face_detection_result.dart';
import 'pattern_analysis.dart';
import 'pattern_tracker.dart';

/// JS interop: mediapipe_bridge.js 함수들
@JS('initMediaPipeFaceLandmarker')
external JSPromise<JSBoolean> _jsInitMediaPipe();

@JS('detectFaceFromVideo')
external JSPromise<JSAny?> _jsDetectFace(web.HTMLVideoElement video);

/// MediaPipe Face Landmarker 기반 웹 얼굴 감지 서비스
class WebDetectionService implements DetectionService {
  bool _isInitialized = false;
  bool _isProcessing = false;
  final PatternTracker _tracker = PatternTracker();

  web.HTMLVideoElement? _videoElement;

  /// WebCameraService의 VideoElement을 연결
  void setVideoElement(web.HTMLVideoElement element) {
    _videoElement = element;
  }

  @override
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      final result = await _jsInitMediaPipe().toDart;
      _isInitialized = result.toDart;
    } catch (e) {
      _isInitialized = false;
    }
  }

  @override
  Future<FaceDetectionResult> detectFrame([dynamic frameData]) async {
    if (!_isInitialized || _videoElement == null) {
      return FaceDetectionResult.absent();
    }

    if (_isProcessing) return FaceDetectionResult.absent();
    _isProcessing = true;

    try {
      final jsResult = await _jsDetectFace(_videoElement!).toDart;

      if (jsResult == null) {
        final result = FaceDetectionResult.absent();
        _tracker.update(result);
        _isProcessing = false;
        return result;
      }

      final result = _parseJsResult(jsResult);
      _tracker.update(result);
      _isProcessing = false;
      return result;
    } catch (e) {
      _isProcessing = false;
      return FaceDetectionResult.absent();
    }
  }

  FaceDetectionResult _parseJsResult(JSAny jsAny) {
    try {
      // Convert JS object to Dart map
      final map = jsAny.dartify();
      if (map is! Map) return FaceDetectionResult.absent();

      final faceDetected = map['faceDetected'] as bool? ?? false;

      if (!faceDetected) return FaceDetectionResult.absent();

      final leftEyeOpen = (map['leftEyeOpenProbability'] as num?)?.toDouble() ?? 1.0;
      final rightEyeOpen = (map['rightEyeOpenProbability'] as num?)?.toDouble() ?? 1.0;
      final headY = (map['headEulerAngleY'] as num?)?.toDouble() ?? 0.0;
      final headZ = (map['headEulerAngleZ'] as num?)?.toDouble() ?? 0.0;
      final smile = (map['smilingProbability'] as num?)?.toDouble() ?? 0.0;

      return FaceDetectionResult(
        faceDetected: true,
        eyesOpen: leftEyeOpen > 0.5 && rightEyeOpen > 0.5,
        leftEyeOpenProbability: leftEyeOpen,
        rightEyeOpenProbability: rightEyeOpen,
        headEulerAngleY: headY,
        headEulerAngleZ: headZ,
        smilingProbability: smile,
      );
    } catch (e) {
      return FaceDetectionResult.absent();
    }
  }

  @override
  PatternAnalysis? get lastPatternAnalysis => _tracker.lastPatternAnalysis;

  @override
  double get eyeClosedDuration => _tracker.eyeClosedDuration;

  @override
  void dispose() {
    _tracker.reset();
    _videoElement = null;
    _isInitialized = false;
  }
}
