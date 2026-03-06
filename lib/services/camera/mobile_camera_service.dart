import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';

import 'camera_service.dart';

/// 모바일 카메라 서비스 (camera 패키지 래퍼)
class MobileCameraService implements CameraService {
  CameraController? _controller;
  bool _isReady = false;
  bool _isStreaming = false;

  /// 내부 CameraController 접근 (cloud analysis 시 takePicture 용)
  CameraController? get controller => _controller;

  /// 내부 CameraDescription 접근 (ML Kit에 전달용)
  CameraDescription? get cameraDescription => _controller?.description;

  @override
  bool get isReady => _isReady;

  @override
  Future<void> initialize() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) throw Exception('No cameras available');

    final frontCamera = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );

    _controller = CameraController(
      frontCamera,
      ResolutionPreset.medium,
      enableAudio: false,
    );

    await _controller!.initialize();
    _isReady = true;
  }

  @override
  Future<void> startFrameStream(void Function(dynamic frameData) onFrame) async {
    if (_controller == null || !_isReady || _isStreaming) return;
    await _controller!.startImageStream((CameraImage image) {
      // 모바일에서는 [CameraImage, CameraDescription] 전달
      onFrame([image, _controller!.description]);
    });
    _isStreaming = true;
  }

  @override
  Future<void> stopFrameStream() async {
    if (!_isStreaming || _controller == null) return;
    await _controller!.stopImageStream();
    _isStreaming = false;
  }

  @override
  Future<Uint8List?> capturePhoto() async {
    if (_controller == null || !_isReady) return null;

    // takePicture requires stopping image stream first
    if (_isStreaming) {
      await _controller!.stopImageStream();
      _isStreaming = false;
    }

    try {
      final file = await _controller!.takePicture();
      return await file.readAsBytes();
    } catch (e) {
      return null;
    }
  }

  @override
  Widget buildPreview() {
    if (_controller == null || !_isReady) {
      return const SizedBox.shrink();
    }
    return CameraPreview(_controller!);
  }

  @override
  Future<void> dispose() async {
    if (_isStreaming) {
      try {
        await _controller?.stopImageStream();
      } catch (_) {}
      _isStreaming = false;
    }
    await _controller?.dispose();
    _controller = null;
    _isReady = false;
  }
}
