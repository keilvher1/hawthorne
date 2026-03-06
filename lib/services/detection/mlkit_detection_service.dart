import 'dart:io' show Platform;
import 'dart:ui' as ui;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import 'detection_service.dart';
import 'face_detection_result.dart';
import 'pattern_analysis.dart';
import 'pattern_tracker.dart';

/// Google ML Kit 기반 온디바이스 얼굴 감지 서비스 (모바일 전용)
class MLKitDetectionService implements DetectionService {
  late final FaceDetector _faceDetector;
  bool _isInitialized = false;
  bool _isProcessing = false;
  final PatternTracker _tracker = PatternTracker();

  @override
  Future<void> initialize() async {
    if (_isInitialized) return;

    final options = FaceDetectorOptions(
      enableClassification: true,
      enableTracking: true,
      performanceMode: FaceDetectorMode.fast,
      minFaceSize: 0.15,
    );

    _faceDetector = FaceDetector(options: options);
    _isInitialized = true;
  }

  @override
  Future<FaceDetectionResult> detectFrame([dynamic frameData]) async {
    // frameData = [CameraImage, CameraDescription]
    if (frameData is! List || frameData.length < 2) {
      return FaceDetectionResult.absent();
    }
    final cameraImage = frameData[0] as CameraImage;
    final camera = frameData[1] as CameraDescription;
    return _detectFromCameraImage(cameraImage, camera);
  }

  @override
  PatternAnalysis? get lastPatternAnalysis => _tracker.lastPatternAnalysis;

  @override
  double get eyeClosedDuration => _tracker.eyeClosedDuration;

  Future<FaceDetectionResult> _detectFromCameraImage(
    CameraImage cameraImage,
    CameraDescription camera,
  ) async {
    if (!_isInitialized) await initialize();

    if (_isProcessing) {
      return _tracker.lastPatternAnalysis != null
          ? FaceDetectionResult.absent()
          : FaceDetectionResult.absent();
    }

    _isProcessing = true;

    try {
      final inputImage = _convertCameraImage(cameraImage, camera);
      if (inputImage == null) {
        _isProcessing = false;
        return FaceDetectionResult.absent();
      }

      final faces = await _faceDetector.processImage(inputImage);

      if (faces.isEmpty) {
        final result = FaceDetectionResult.absent();
        _tracker.update(result);
        _isProcessing = false;
        return result;
      }

      final face = faces.reduce((a, b) =>
          a.boundingBox.width * a.boundingBox.height >
                  b.boundingBox.width * b.boundingBox.height
              ? a
              : b);

      final result = FaceDetectionResult(
        faceDetected: true,
        eyesOpen: (face.leftEyeOpenProbability ?? 1.0) > 0.5 &&
            (face.rightEyeOpenProbability ?? 1.0) > 0.5,
        leftEyeOpenProbability: face.leftEyeOpenProbability,
        rightEyeOpenProbability: face.rightEyeOpenProbability,
        headEulerAngleY: face.headEulerAngleY,
        headEulerAngleZ: face.headEulerAngleZ,
        smilingProbability: face.smilingProbability,
      );

      _tracker.update(result);
      _isProcessing = false;
      return result;
    } catch (e) {
      _isProcessing = false;
      return FaceDetectionResult.absent();
    }
  }

  InputImage? _convertCameraImage(
    CameraImage cameraImage,
    CameraDescription camera,
  ) {
    try {
      final imageRotation = _getImageRotation(camera);

      InputImageFormat? format = InputImageFormatValue.fromRawValue(
        cameraImage.format.raw as int,
      );

      if (format == null) {
        if (Platform.isAndroid) {
          format = InputImageFormat.nv21;
        } else {
          return null;
        }
      }

      final Uint8List bytes;
      final int bytesPerRow;

      if (Platform.isAndroid && cameraImage.planes.length > 1) {
        final WriteBuffer allBytes = WriteBuffer();
        for (final plane in cameraImage.planes) {
          allBytes.putUint8List(plane.bytes);
        }
        bytes = allBytes.done().buffer.asUint8List();
        bytesPerRow = cameraImage.planes.first.bytesPerRow;
      } else {
        bytes = cameraImage.planes.first.bytes;
        bytesPerRow = cameraImage.planes.first.bytesPerRow;
      }

      return InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: ui.Size(
            cameraImage.width.toDouble(),
            cameraImage.height.toDouble(),
          ),
          rotation: imageRotation,
          format: format,
          bytesPerRow: bytesPerRow,
        ),
      );
    } catch (e) {
      return null;
    }
  }

  InputImageRotation _getImageRotation(CameraDescription camera) {
    final sensorOrientation = camera.sensorOrientation;
    switch (sensorOrientation) {
      case 0:
        return InputImageRotation.rotation0deg;
      case 90:
        return InputImageRotation.rotation90deg;
      case 180:
        return InputImageRotation.rotation180deg;
      case 270:
        return InputImageRotation.rotation270deg;
      default:
        return InputImageRotation.rotation0deg;
    }
  }

  @override
  void dispose() {
    if (_isInitialized) {
      _faceDetector.close();
      _isInitialized = false;
    }
    _tracker.reset();
  }
}
