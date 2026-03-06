import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // 현재 유저
  User? get currentUser => _auth.currentUser;

  // 인증 상태 스트림
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // 이메일/비밀번호 회원가입
  Future<UserCredential> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    // 프로필 이름 설정
    await credential.user?.updateDisplayName(displayName);

    // Firestore에 유저 문서 생성
    await _createUserDocument(credential.user!);

    return credential;
  }

  // 이메일/비밀번호 로그인
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );

    // 로그인 시간 업데이트 + 스트릭 체크
    await _updateLoginAndStreak(credential.user!.uid);

    return credential;
  }

  // Google 로그인 (웹 + 모바일 호환)
  Future<UserCredential?> signInWithGoogle() async {
    UserCredential userCredential;

    if (kIsWeb) {
      // 웹: signInWithPopup 사용 (micemore 레퍼런스)
      final GoogleAuthProvider googleProvider = GoogleAuthProvider();
      googleProvider.setCustomParameters({'prompt': 'select_account'});
      userCredential = await _auth.signInWithPopup(googleProvider);
    } else {
      // 모바일: GoogleSignIn v7 패키지 사용
      await _googleSignIn.initialize();
      final GoogleSignInAccount googleUser = await _googleSignIn.authenticate();

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;

      // v7에서는 idToken만 사용 (accessToken은 별도 클라이언트 인증 필요)
      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      userCredential = await _auth.signInWithCredential(credential);
    }

    // 첫 로그인이면 Firestore에 유저 문서 생성
    if (userCredential.additionalUserInfo?.isNewUser ?? false) {
      await _createUserDocument(userCredential.user!);
    } else {
      await _updateLoginAndStreak(userCredential.user!.uid);
    }

    return userCredential;
  }

  // Apple 로그인 (웹 + 모바일 호환)
  Future<UserCredential?> signInWithApple() async {
    final appleProvider = AppleAuthProvider();
    appleProvider.addScope('email');
    appleProvider.addScope('name');

    UserCredential userCredential;

    if (kIsWeb) {
      // 웹: signInWithPopup 사용 (micemore 레퍼런스)
      userCredential = await _auth.signInWithPopup(appleProvider);
    } else {
      // 모바일: signInWithProvider 사용
      userCredential = await _auth.signInWithProvider(appleProvider);
    }

    if (userCredential.additionalUserInfo?.isNewUser ?? false) {
      await _createUserDocument(userCredential.user!);
    } else {
      await _updateLoginAndStreak(userCredential.user!.uid);
    }

    return userCredential;
  }

  // 로그아웃 (웹 + 모바일 호환)
  Future<void> signOut() async {
    if (!kIsWeb) {
      // 모바일에서만 GoogleSignIn.disconnect() 호출 (v7)
      try {
        await _googleSignIn.disconnect();
      } catch (_) {
        // Google 로그인이 아닌 경우 무시
      }
    }
    await _auth.signOut();
  }

  // 비밀번호 재설정 이메일 발송
  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  // 계정 삭제
  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('로그인이 필요합니다');
    await user.delete();
  }

  // Firestore에 유저 문서 생성 (게이미피케이션 필드 포함)
  Future<void> _createUserDocument(User user) async {
    final userDoc = _firestore.collection('users').doc(user.uid);
    final docSnapshot = await userDoc.get();

    if (!docSnapshot.exists) {
      await userDoc.set({
        'uid': user.uid,
        'email': user.email,
        'displayName': user.displayName ?? '',
        'photoURL': user.photoURL ?? '',
        'createdAt': FieldValue.serverTimestamp(),
        'lastLoginAt': FieldValue.serverTimestamp(),

        // 기본 스탯
        'totalStudyTime': 0,
        'currentStreak': 0,
        'longestStreak': 0,
        'totalSessions': 0,

        // 게이미피케이션
        'xp': 0,
        'level': 1,
        'coins': 100, // 시작 보너스 코인
        'rank': 'D',
        'playerClass': 'NOVICE',

        // 스킬 (0.0 ~ 1.0)
        'skills': {
          'math': 0.0,
          'code': 0.0,
          'language': 0.0,
          'science': 0.0,
          'arts': 0.0,
          'social': 0.0,
        },
        'skillLevels': {
          'math': 1,
          'code': 1,
          'language': 1,
          'science': 1,
          'arts': 1,
          'social': 1,
        },

        // 길드
        'guildId': null,
        'guildName': null,

        // 퀘스트
        'dailyStudyGoalMinutes': 120,
        'dailySessionGoal': 3,
        'weeklyStudyGoalMinutes': 600,
        'questDaysCompleted': 0,

        // 업적
        'achievements': <String>[],

        // 인벤토리 / 퀘스트
        'inventory': <String>[],
        'claimedQuests': <String>[],

        // 테마 설정
        'themeMode': 'light',

        // 오늘 통계
        'todayStudyMinutes': 0,
        'todaySessions': 0,
        'avgFocusScore': 0.0,
        'lastStudyDate': null,
      });
    } else {
      await _updateLoginAndStreak(user.uid);
    }
  }

  /// 로그인 시 lastLoginAt 업데이트 + 스트릭 체크
  Future<void> _updateLoginAndStreak(String uid) async {
    final userDoc = _firestore.collection('users').doc(uid);
    final snapshot = await userDoc.get();

    if (!snapshot.exists) return;

    final data = snapshot.data()!;
    final lastStudyDate = data['lastStudyDate'] as String?;
    final today = _todayString();

    Map<String, dynamic> updates = {
      'lastLoginAt': FieldValue.serverTimestamp(),
    };

    // 오늘 통계 리셋 (날짜가 바뀌었을 때)
    if (lastStudyDate != today) {
      updates['todayStudyMinutes'] = 0;
      updates['todaySessions'] = 0;
    }

    await userDoc.update(updates);
  }

  String _todayString() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }
}
