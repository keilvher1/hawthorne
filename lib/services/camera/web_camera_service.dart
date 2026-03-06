import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'camera_service.dart';

/// 웹 카메라 서비스 (getUserMedia + VideoElement)
class WebCameraService implements CameraService {
  web.HTMLVideoElement? _videoElement;
  web.MediaStream? _mediaStream;
  bool _isReady = false;
  Timer? _frameTimer;
  String? _viewId;

  /// 내부 VideoElement 접근 (WebDetectionService에서 사용)
  web.HTMLVideoElement? get videoElement => _videoElement;

  @override
  bool get isReady => _isReady;

  @override
  Future<void> initialize() async {
    _videoElement = web.HTMLVideoElement()
      ..autoplay = true
      ..muted = true
      ..setAttribute('playsinline', 'true')
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'cover'
      ..style.transform = 'scaleX(-1)'; // mirror for front camera

    final constraints = web.MediaStreamConstraints(
      video: {
        'facingMode': 'user',
        'width': {'ideal': 640},
        'height': {'ideal': 480},
      }.jsify()!,
      audio: false.toJS,
    );

    _mediaStream = await web.window.navigator.mediaDevices
        .getUserMedia(constraints)
        .toDart;

    _videoElement!.srcObject = _mediaStream;
    await _videoElement!.play().toDart;

    // HtmlElementView에 등록
    _viewId = 'hawthorne-camera-${DateTime.now().millisecondsSinceEpoch}';

    ui_web.platformViewRegistry.registerViewFactory(
      _viewId!,
      (int viewId, {Object? params}) => _videoElement!,
    );

    _isReady = true;
  }

  @override
  Future<void> startFrameStream(
      void Function(dynamic frameData) onFrame) async {
    if (!_isReady || _frameTimer != null) return;

    // 웹에서는 약 1초 간격으로 콜백 (frameData = null, detection이 video에서 직접 읽음)
    _frameTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      onFrame(null);
    });
  }

  @override
  Future<void> stopFrameStream() async {
    _frameTimer?.cancel();
    _frameTimer = null;
  }

  @override
  Future<Uint8List?> capturePhoto() async {
    if (_videoElement == null || !_isReady) return null;

    try {
      final canvas = web.HTMLCanvasElement()
        ..width = _videoElement!.videoWidth
        ..height = _videoElement!.videoHeight;

      final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
      ctx.drawImage(_videoElement!, 0, 0);

      final dataUrl = canvas.toDataURL('image/jpeg', 0.7.toJS);
      final base64Str = dataUrl.split(',').last;
      return base64Decode(base64Str);
    } catch (e) {
      return null;
    }
  }

  @override
  Widget buildPreview() {
    if (_viewId == null || !_isReady) {
      return const SizedBox.shrink();
    }
    return HtmlElementView(viewType: _viewId!);
  }

  @override
  Future<void> dispose() async {
    _frameTimer?.cancel();
    _frameTimer = null;

    _mediaStream?.getTracks().toDart.forEach((track) {
      track.stop();
    });
    _mediaStream = null;

    _videoElement?.srcObject = null;
    _videoElement = null;
    _isReady = false;
  }
}
