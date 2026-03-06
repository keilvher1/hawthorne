import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/firestore_service.dart';
import '../models/app_user.dart';
import '../models/study_session.dart';
import '../models/study_room.dart';

// FirestoreService 프로바이더
final firestoreServiceProvider = Provider<FirestoreService>((ref) {
  return FirestoreService();
});

// ══════════════════════════════════════════
//  유저 관련
// ══════════════════════════════════════════

/// AppUser 실시간 스트림 (게이미피케이션 데이터 포함)
final appUserProvider = StreamProvider<AppUser?>((ref) {
  final firestoreService = ref.watch(firestoreServiceProvider);
  return firestoreService.getUserStream();
});

/// 유저 프로필 스트림 (raw map — 하위 호환용)
final userProfileProvider = StreamProvider<Map<String, dynamic>?>((ref) {
  final firestoreService = ref.watch(firestoreServiceProvider);
  return firestoreService.getUserProfileStream();
});

// ══════════════════════════════════════════
//  공부 세션 관련
// ══════════════════════════════════════════

/// 내 공부 세션 목록 프로바이더
final myStudySessionsProvider = StreamProvider<List<StudySession>>((ref) {
  final firestoreService = ref.watch(firestoreServiceProvider);
  return firestoreService.getMyStudySessions();
});

// ══════════════════════════════════════════
//  스터디룸 관련
// ══════════════════════════════════════════

/// 활성 스터디룸 목록 프로바이더
final activeStudyRoomsProvider = StreamProvider<List<StudyRoom>>((ref) {
  final firestoreService = ref.watch(firestoreServiceProvider);
  return firestoreService.getActiveStudyRooms();
});

// ══════════════════════════════════════════
//  소셜 피드
// ══════════════════════════════════════════

/// 소셜 피드 스트림
final socialFeedProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  final firestoreService = ref.watch(firestoreServiceProvider);
  return firestoreService.getFeedStream();
});

// ══════════════════════════════════════════
//  리더보드
// ══════════════════════════════════════════

/// 레벨 리더보드
final levelLeaderboardProvider = FutureProvider<List<AppUser>>((ref) async {
  final firestoreService = ref.watch(firestoreServiceProvider);
  return firestoreService.getLevelLeaderboard();
});

// ══════════════════════════════════════════
//  길드
// ══════════════════════════════════════════

/// 길드 정보 스트림 (guildId를 파라미터로 받음)
final guildStreamProvider =
    StreamProvider.family<Map<String, dynamic>?, String>((ref, guildId) {
  final firestoreService = ref.watch(firestoreServiceProvider);
  return firestoreService.getGuildStream(guildId);
});

/// 길드 멤버 스트림
final guildMembersProvider =
    StreamProvider.family<List<AppUser>, String>((ref, guildId) {
  final firestoreService = ref.watch(firestoreServiceProvider);
  return firestoreService.getGuildMembers(guildId);
});

// ══════════════════════════════════════════
//  라이브 채팅
// ══════════════════════════════════════════

/// 스터디룸 채팅 스트림 (roomId를 파라미터로 받음)
final chatStreamProvider =
    StreamProvider.family<List<Map<String, dynamic>>, String>((ref, roomId) {
  final firestoreService = ref.watch(firestoreServiceProvider);
  return firestoreService.getChatStream(roomId);
});
