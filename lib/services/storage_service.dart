import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _uid => _auth.currentUser?.uid;

  /// 프로필 이미지 업로드
  Future<String> uploadProfileImage(File imageFile) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final ref = _storage.ref().child('profile_images/$_uid.jpg');
    final uploadTask = ref.putFile(
      imageFile,
      SettableMetadata(contentType: 'image/jpeg'),
    );

    final snapshot = await uploadTask;
    return await snapshot.ref.getDownloadURL();
  }

  /// 공부 인증 이미지 업로드
  Future<String> uploadStudyProof(File imageFile, String sessionId) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final uuid = const Uuid().v4();
    final ref = _storage
        .ref()
        .child('study_proofs/$_uid/${sessionId}_$uuid.jpg');

    final uploadTask = ref.putFile(
      imageFile,
      SettableMetadata(contentType: 'image/jpeg'),
    );

    final snapshot = await uploadTask;
    return await snapshot.ref.getDownloadURL();
  }

  /// 파일 삭제
  Future<void> deleteFile(String url) async {
    try {
      await _storage.refFromURL(url).delete();
    } catch (e) {
      // 파일이 이미 삭제되었거나 존재하지 않는 경우 무시
      print('Storage delete error: $e');
    }
  }
}
