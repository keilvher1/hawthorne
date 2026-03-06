// ignore_for_file: avoid_web_libraries_in_flutter
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:web/web.dart' as web;

import '../config/env_config.dart';

/// 웹에서는 Service Worker가 백그라운드 메시지를 처리하므로 no-op
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

class FcmService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// FCM 초기화 (웹): 권한 요청 → VAPID 토큰 획득 → 리스너 등록
  Future<void> initialize() async {
    // 알림 권한 요청
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      return;
    }

    // 웹에서는 VAPID key로 토큰 획득
    final vapidKey = EnvConfig.webPushVapidKey;
    final token = await _messaging.getToken(
      vapidKey: vapidKey.isNotEmpty ? vapidKey : null,
    );
    if (token != null) {
      await _saveTokenToFirestore(token);
    }

    // 토큰 갱신 리스너
    _messaging.onTokenRefresh.listen(_onTokenRefresh);

    // 포그라운드 메시지 핸들러 (브라우저 Notification API)
    _setupForegroundHandler();
  }

  Future<void> _onTokenRefresh(String token) async {
    await _saveTokenToFirestore(token);
  }

  Future<void> _saveTokenToFirestore(String token) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;

    await _firestore.collection('users').doc(uid).update({
      'fcmToken': token,
    });
  }

  /// 포그라운드 메시지 → 브라우저 Notification API로 표시
  void _setupForegroundHandler() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      if (notification == null) return;

      // 브라우저 Notification API 사용
      web.Notification(
        notification.title ?? 'Hawthorne',
        web.NotificationOptions(
          body: notification.body ?? '',
          icon: '/icons/Icon-192.png',
        ),
      );
    });
  }
}
