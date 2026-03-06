import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/auth_service.dart';

// AuthService 프로바이더
final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});

// 인증 상태 스트림 프로바이더
final authStateProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

// 현재 유저 프로바이더
final currentUserProvider = Provider<User?>((ref) {
  return ref.watch(authStateProvider).value;
});
