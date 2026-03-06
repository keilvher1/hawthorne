import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/fcm_service.dart';

// FCM 서비스 프로바이더
final fcmServiceProvider = Provider<FcmService>((ref) {
  return FcmService();
});
