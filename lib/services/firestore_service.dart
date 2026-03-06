import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_user.dart';
import '../models/study_session.dart';
import '../models/study_room.dart';
import 'config_service.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final ConfigService _configService = ConfigService();

  String? get _uid => _auth.currentUser?.uid;

  // ============================================================
  // 유저 프로필
  // ============================================================

  /// AppUser 스트림 (실시간)
  Stream<AppUser?> getUserStream() {
    if (_uid == null) return Stream.value(null);
    return _firestore
        .collection('users')
        .doc(_uid)
        .snapshots()
        .map((doc) => doc.exists ? AppUser.fromFirestore(doc) : null);
  }

  /// 유저 프로필 조회
  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    return doc.data();
  }

  /// 유저 프로필 스트림 (raw map)
  Stream<Map<String, dynamic>?> getUserProfileStream() {
    if (_uid == null) return Stream.value(null);
    return _firestore
        .collection('users')
        .doc(_uid)
        .snapshots()
        .map((doc) => doc.data());
  }

  // ============================================================
  // 공부 세션 (Study Sessions)
  // ============================================================

  /// 공부 세션 시작
  Future<String> startStudySession({
    required String subject,
    String? roomId,
  }) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final docRef = await _firestore.collection('study_sessions').add({
      'userId': _uid,
      'subject': subject,
      'roomId': roomId,
      'startTime': FieldValue.serverTimestamp(),
      'endTime': null,
      'duration': 0,
      'focusScore': 0.0,
      'xpEarned': 0,
      'isActive': true,
      'createdAt': FieldValue.serverTimestamp(),
    });

    return docRef.id;
  }

  /// 공부 세션 종료 + XP/코인/스킬 보상 계산
  Future<Map<String, dynamic>> endStudySession({
    required String sessionId,
    required double focusScore,
    required int xpEarned,
    Map<String, dynamic>? analytics,
  }) async {
    final sessionDoc =
        _firestore.collection('study_sessions').doc(sessionId);
    final snapshot = await sessionDoc.get();

    if (!snapshot.exists) return {};

    final data = snapshot.data()!;
    final startTime = (data['startTime'] as Timestamp).toDate();
    final now = DateTime.now();
    final duration = now.difference(startTime).inMinutes;
    final subject = data['subject'] as String? ?? 'Math';

    // 세션 업데이트 (AI 분석 데이터 포함)
    final sessionUpdate = <String, dynamic>{
      'endTime': FieldValue.serverTimestamp(),
      'duration': duration,
      'focusScore': focusScore,
      'xpEarned': xpEarned,
      'isActive': false,
    };

    if (analytics != null) {
      sessionUpdate['analytics'] = analytics;
      sessionUpdate['effectiveStudyMinutes'] =
          (analytics['effectiveStudySeconds'] as int? ?? 0) ~/ 60;
    }

    await sessionDoc.update(sessionUpdate);

    // 유저 스탯 업데이트
    if (_uid != null) {
      final userDoc = _firestore.collection('users').doc(_uid);
      final userSnapshot = await userDoc.get();
      final userData = userSnapshot.data() ?? {};

      final currentXp = (userData['xp'] as num?)?.toInt() ?? 0;
      final newXp = currentXp + xpEarned;
      final newLevel = AppUser.calculateLevel(newXp);
      final newRank = AppUser.calculateRank(newLevel);
      final newClass = AppUser.calculateClass(newLevel);

      // Load formula config for reward calculations
      final formulaConfig = await _configService.getFormulaConfig();

      // 코인 보상: 공부시간 + 포커스 보너스 (config-driven)
      final coinReward = (duration * formulaConfig.coinBaseMultiplier + duration * focusScore * formulaConfig.coinFocusBonusRate).round();

      // 스킬 업데이트
      String skillKey = AppUser.subjectToSkillKey(subject);
      // Try config-driven skill key lookup as primary, fallback to AppUser method
      try {
        skillKey = await _configService.subjectToSkillKey(subject);
      } catch (e) {
        // Fallback to original method if config lookup fails
        skillKey = AppUser.subjectToSkillKey(subject);
      }
      final currentSkills = Map<String, dynamic>.from(userData['skills'] ?? {});
      final currentSkillLevels = Map<String, dynamic>.from(userData['skillLevels'] ?? {});

      double currentSkillValue = (currentSkills[skillKey] as num?)?.toDouble() ?? 0.0;
      int currentSkillLevel = (currentSkillLevels[skillKey] as num?)?.toInt() ?? 1;

      // 스킬 값 증가: 공부 시간 기반 (config-driven)
      double skillIncrease = (duration / 60.0) * formulaConfig.skillIncreaseBase * (1 + focusScore);
      currentSkillValue = (currentSkillValue + skillIncrease).clamp(0.0, 1.0);
      currentSkills[skillKey] = currentSkillValue;

      // 스킬 레벨: 스킬 값 기반 (config-driven)
      currentSkillLevel = (currentSkillValue * formulaConfig.skillLevelDivisor).ceil().clamp(1, formulaConfig.skillLevelMax);
      currentSkillLevels[skillKey] = currentSkillLevel;

      // 오늘 날짜 관련
      final today = _todayString();
      final lastStudyDate = userData['lastStudyDate'] as String?;
      int todayMinutes = (userData['todayStudyMinutes'] as num?)?.toInt() ?? 0;
      int todaySessions = (userData['todaySessions'] as num?)?.toInt() ?? 0;

      // 날짜가 바뀌었으면 리셋
      if (lastStudyDate != today) {
        todayMinutes = 0;
        todaySessions = 0;
      }
      todayMinutes += duration;
      todaySessions += 1;

      // 스트릭 체크
      int currentStreak = (userData['currentStreak'] as num?)?.toInt() ?? 0;
      int longestStreak = (userData['longestStreak'] as num?)?.toInt() ?? 0;

      if (lastStudyDate != today) {
        // 어제 공부했으면 스트릭 유지, 아니면 리셋
        final yesterday = _yesterdayString();
        if (lastStudyDate == yesterday) {
          currentStreak += 1;
        } else if (lastStudyDate != today) {
          currentStreak = 1;
        }
        if (currentStreak > longestStreak) {
          longestStreak = currentStreak;
        }
      }

      // 포커스 평균 업데이트
      final totalSessions = (userData['totalSessions'] as num?)?.toInt() ?? 0;
      final oldAvgFocus = (userData['avgFocusScore'] as num?)?.toDouble() ?? 0.0;
      final newAvgFocus = totalSessions > 0
          ? ((oldAvgFocus * totalSessions) + focusScore) / (totalSessions + 1)
          : focusScore;

      await userDoc.update({
        'xp': newXp,
        'level': newLevel,
        'rank': newRank,
        'playerClass': newClass,
        'coins': FieldValue.increment(coinReward),
        'totalStudyTime': FieldValue.increment(duration),
        'totalSessions': FieldValue.increment(1),
        'skills': currentSkills,
        'skillLevels': currentSkillLevels,
        'todayStudyMinutes': todayMinutes,
        'todaySessions': todaySessions,
        'avgFocusScore': newAvgFocus,
        'lastStudyDate': today,
        'currentStreak': currentStreak,
        'longestStreak': longestStreak,
      });

      // 업적 체크
      await _checkAndGrantAchievements(
        uid: _uid!,
        totalMinutes: (userData['totalStudyTime'] as num?)?.toInt() ?? 0 + duration,
        streak: currentStreak,
        newLevel: newLevel,
      );

      // 길드 XP 누적
      await addGuildXp(xpAmount: xpEarned);

      // 챌린지 진행률 업데이트
      await updateChallengeProgress(subject: subject, sessionMinutes: duration);

      // 만료된 챌린지 자동 정산
      await settleExpiredChallenges();

      // 소셜 피드에 기록
      await postFeedEvent(
        action: 'study_complete',
        detail: '$subject $duration분 공부 (XP +$xpEarned)',
      );

      return {
        'duration': duration,
        'xpEarned': xpEarned,
        'coinsEarned': coinReward,
        'newLevel': newLevel,
        'newRank': newRank,
        'skillKey': skillKey,
        'skillIncrease': skillIncrease,
      };
    }

    return {'duration': duration};
  }

  /// 내 공부 세션 목록 (최근순)
  Stream<List<StudySession>> getMyStudySessions() {
    if (_uid == null) return Stream.value([]);

    return _firestore
        .collection('study_sessions')
        .where('userId', isEqualTo: _uid)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => StudySession.fromFirestore(doc))
            .toList());
  }

  /// 오늘 공부 시간 조회
  Future<int> getTodayStudyMinutes() async {
    if (_uid == null) return 0;

    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);

    final snapshot = await _firestore
        .collection('study_sessions')
        .where('userId', isEqualTo: _uid)
        .where('startTime', isGreaterThanOrEqualTo: startOfDay)
        .where('isActive', isEqualTo: false)
        .get();

    int totalMinutes = 0;
    for (final doc in snapshot.docs) {
      totalMinutes += (doc.data()['duration'] as num).toInt();
    }
    return totalMinutes;
  }

  /// 이번 주 공부 시간 (일별)
  Future<Map<String, int>> getWeeklyStudyMinutes() async {
    if (_uid == null) return {};

    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final startOfWeek = DateTime(monday.year, monday.month, monday.day);

    final snapshot = await _firestore
        .collection('study_sessions')
        .where('userId', isEqualTo: _uid)
        .where('startTime', isGreaterThanOrEqualTo: startOfWeek)
        .where('isActive', isEqualTo: false)
        .get();

    final weekDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final Map<String, int> daily = {for (var d in weekDays) d: 0};

    for (final doc in snapshot.docs) {
      final startTime = (doc.data()['startTime'] as Timestamp).toDate();
      final dayIndex = startTime.weekday - 1; // 0=Mon
      final dayLabel = weekDays[dayIndex];
      daily[dayLabel] = (daily[dayLabel] ?? 0) +
          (doc.data()['duration'] as num).toInt();
    }

    return daily;
  }

  /// 활성 세션 체크 (현재 진행 중인 세션)
  Future<StudySession?> getActiveSession() async {
    if (_uid == null) return null;

    final snapshot = await _firestore
        .collection('study_sessions')
        .where('userId', isEqualTo: _uid)
        .where('isActive', isEqualTo: true)
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) return null;
    return StudySession.fromFirestore(snapshot.docs.first);
  }

  // ============================================================
  // 스터디룸 (Study Rooms)
  // ============================================================

  /// 스터디룸 생성
  Future<String> createStudyRoom({
    required String name,
    required String subject,
    String description = '',
    int maxMembers = 10,
  }) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final userDoc = await _firestore.collection('users').doc(_uid).get();
    final displayName = userDoc.data()?['displayName'] ?? 'Unknown';

    final docRef = await _firestore.collection('study_rooms').add({
      'name': name,
      'description': description,
      'subject': subject,
      'ownerId': _uid,
      'ownerName': displayName,
      'members': [_uid],
      'maxMembers': maxMembers,
      'isActive': true,
      'isLive': true,
      'viewerCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });

    return docRef.id;
  }

  /// 스터디룸 참가
  Future<void> joinStudyRoom(String roomId) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    await _firestore.collection('study_rooms').doc(roomId).update({
      'members': FieldValue.arrayUnion([_uid]),
      'viewerCount': FieldValue.increment(1),
    });
  }

  /// 스터디룸 나가기
  Future<void> leaveStudyRoom(String roomId) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    await _firestore.collection('study_rooms').doc(roomId).update({
      'members': FieldValue.arrayRemove([_uid]),
      'viewerCount': FieldValue.increment(-1),
    });
  }

  /// 활성 스터디룸 목록
  Stream<List<StudyRoom>> getActiveStudyRooms() {
    return _firestore
        .collection('study_rooms')
        .where('isActive', isEqualTo: true)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => StudyRoom.fromFirestore(doc))
            .toList());
  }

  /// 특정 스터디룸의 현재 공부 중인 멤버들
  Stream<List<Map<String, dynamic>>> getRoomActiveStudiers(String roomId) {
    return _firestore
        .collection('study_sessions')
        .where('roomId', isEqualTo: roomId)
        .where('isActive', isEqualTo: true)
        .snapshots()
        .asyncMap((snapshot) async {
      List<Map<String, dynamic>> studiers = [];
      for (final doc in snapshot.docs) {
        final userId = doc.data()['userId'] as String;
        final userDoc =
            await _firestore.collection('users').doc(userId).get();
        if (userDoc.exists) {
          studiers.add({
            ...userDoc.data()!,
            'sessionId': doc.id,
            'subject': doc.data()['subject'],
            'startTime': doc.data()['startTime'],
          });
        }
      }
      return studiers;
    });
  }

  // ============================================================
  // 길드 시스템
  // ============================================================

  /// 길드 생성
  Future<String> createGuild({required String name}) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    // Generate invite code for the guild
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    String inviteCode = '';
    final random = DateTime.now().microsecondsSinceEpoch;
    for (int i = 0; i < 6; i++) {
      inviteCode += chars[(random ~/ (i + 1) + i * 11) % chars.length];
    }

    final docRef = await _firestore.collection('guilds').add({
      'name': name,
      'ownerId': _uid,
      'members': [_uid],
      'level': 1,
      'xp': 0,
      'maxMembers': 30,
      'inviteCode': inviteCode,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // 유저에게 길드 연결
    await _firestore.collection('users').doc(_uid).update({
      'guildId': docRef.id,
      'guildName': name,
    });

    return docRef.id;
  }

  /// 길드 가입
  Future<void> joinGuild(String guildId) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final guildDoc = _firestore.collection('guilds').doc(guildId);
    final guildSnap = await guildDoc.get();
    if (!guildSnap.exists) throw Exception('길드를 찾을 수 없습니다');

    final guildName = guildSnap.data()!['name'] ?? '';

    await guildDoc.update({
      'members': FieldValue.arrayUnion([_uid]),
    });

    await _firestore.collection('users').doc(_uid).update({
      'guildId': guildId,
      'guildName': guildName,
    });
  }

  /// 길드 멤버 목록 (AppUser 스트림)
  Stream<List<AppUser>> getGuildMembers(String guildId) {
    return _firestore
        .collection('users')
        .where('guildId', isEqualTo: guildId)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => AppUser.fromFirestore(doc)).toList());
  }

  /// 길드 정보 스트림
  Stream<Map<String, dynamic>?> getGuildStream(String guildId) {
    return _firestore
        .collection('guilds')
        .doc(guildId)
        .snapshots()
        .map((doc) => doc.data());
  }

  // ============================================================
  // 리더보드
  // ============================================================

  /// 주간 리더보드 (공부 시간 기준 상위 10명)
  Future<List<AppUser>> getWeeklyLeaderboard() async {
    final snapshot = await _firestore
        .collection('users')
        .orderBy('todayStudyMinutes', descending: true)
        .limit(10)
        .get();

    return snapshot.docs.map((doc) => AppUser.fromFirestore(doc)).toList();
  }

  /// 레벨 리더보드
  Future<List<AppUser>> getLevelLeaderboard() async {
    final snapshot = await _firestore
        .collection('users')
        .orderBy('level', descending: true)
        .limit(10)
        .get();

    return snapshot.docs.map((doc) => AppUser.fromFirestore(doc)).toList();
  }

  // ============================================================
  // 업적 시스템
  // ============================================================

  Future<void> _checkAndGrantAchievements({
    required String uid,
    required int totalMinutes,
    required int streak,
    required int newLevel,
  }) async {
    final userDoc = _firestore.collection('users').doc(uid);
    final snapshot = await userDoc.get();
    final data = snapshot.data() ?? {};
    final achievements = List<String>.from(data['achievements'] ?? []);

    List<String> newAchievements = [];

    // 시간 기반
    if (totalMinutes >= 6000 && !achievements.contains('100_hours')) {
      newAchievements.add('100_hours');
    }
    if (totalMinutes >= 60000 && !achievements.contains('1000_hours')) {
      newAchievements.add('1000_hours');
    }

    // 스트릭 기반
    if (streak >= 7 && !achievements.contains('7_day_streak')) {
      newAchievements.add('7_day_streak');
    }
    if (streak >= 30 && !achievements.contains('30_day_streak')) {
      newAchievements.add('30_day_streak');
    }

    // 레벨 기반
    if (newLevel >= 10 && !achievements.contains('level_10')) {
      newAchievements.add('level_10');
    }
    if (newLevel >= 30 && !achievements.contains('level_30')) {
      newAchievements.add('level_30');
    }

    if (newAchievements.isNotEmpty) {
      await userDoc.update({
        'achievements': FieldValue.arrayUnion(newAchievements),
      });

      // 업적 달성 알림 생성
      for (final achievement in newAchievements) {
        final label = await achievementLabel(achievement);
        await createNotification(
          targetUserId: uid,
          type: 'achievement',
          title: 'Achievement Unlocked!',
          message: '$label 업적을 달성했습니다!',
        );
      }
    }
  }

  /// 업적 이름 매핑 (database-driven)
  Future<String> achievementLabel(String achievementId) async {
    try {
      final achievements = await _configService.getAchievements();
      final match = achievements.where((a) => a.id == achievementId);
      if (match.isNotEmpty) {
        return match.first.label;
      }
    } catch (e) {
      // Fallback on error
    }
    // Fallback to hardcoded values if config not available
    switch (achievementId) {
      case '7_day_streak': return '7일 연속';
      case '30_day_streak': return '30일 연속';
      case '100_hours': return '100시간';
      case '1000_hours': return '1000시간';
      case 'level_10': return 'Lv.10 달성';
      case 'level_30': return 'Lv.30 달성';
      default: return achievementId;
    }
  }

  // ============================================================
  // 소셜 피드
  // ============================================================

  /// 피드 이벤트 기록
  Future<void> postFeedEvent({
    required String action,
    String? detail,
  }) async {
    if (_uid == null) return;

    final userDoc = await _firestore.collection('users').doc(_uid).get();
    final displayName = userDoc.data()?['displayName'] ?? 'Unknown';

    await _firestore.collection('feed').add({
      'userId': _uid,
      'userName': displayName,
      'action': action,
      'detail': detail,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// 최근 피드 스트림
  Stream<List<Map<String, dynamic>>> getFeedStream({int limit = 20}) {
    return _firestore
        .collection('feed')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data();
              data['id'] = doc.id;
              return data;
            }).toList());
  }

  // ============================================================
  // 스토어 시스템
  // ============================================================

  /// 아이템 구매
  Future<Map<String, dynamic>> purchaseItem({
    required String itemId,
    required String itemName,
    required String category,
    required int price,
  }) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final userDoc = _firestore.collection('users').doc(_uid);
    final snapshot = await userDoc.get();
    final data = snapshot.data() ?? {};

    final currentCoins = (data['coins'] as num?)?.toInt() ?? 0;
    if (currentCoins < price) {
      return {'success': false, 'message': '코인이 부족합니다'};
    }

    final inventory = List<String>.from(data['inventory'] ?? []);
    if (inventory.contains(itemId)) {
      return {'success': false, 'message': '이미 보유한 아이템입니다'};
    }

    // 코인 차감 + 인벤토리 추가
    await userDoc.update({
      'coins': FieldValue.increment(-price),
      'inventory': FieldValue.arrayUnion([itemId]),
    });

    // 구매 기록
    await _firestore.collection('purchases').add({
      'userId': _uid,
      'itemId': itemId,
      'itemName': itemName,
      'category': category,
      'price': price,
      'purchasedAt': FieldValue.serverTimestamp(),
    });

    return {
      'success': true,
      'message': '$itemName 구매 완료!',
      'remainingCoins': currentCoins - price,
    };
  }

  /// 유저 인벤토리 조회
  Future<List<String>> getUserInventory() async {
    if (_uid == null) return [];
    final doc = await _firestore.collection('users').doc(_uid).get();
    return List<String>.from(doc.data()?['inventory'] ?? []);
  }

  /// 아이템 장착
  Future<void> equipItem({
    required String itemId,
    required String category,
  }) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final fieldMap = {
      'theme': 'equippedTheme',
      'avatar': 'equippedAvatar',
      'effect': 'equippedEffect',
    };

    final field = fieldMap[category];
    if (field == null) throw Exception('Unknown item category: $category');

    await _firestore.collection('users').doc(_uid).update({
      field: itemId,
    });
  }

  /// 아이템 장착 해제
  Future<void> unequipItem({required String category}) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final fieldMap = {
      'theme': 'equippedTheme',
      'avatar': 'equippedAvatar',
      'effect': 'equippedEffect',
    };

    final field = fieldMap[category];
    if (field == null) throw Exception('Unknown item category: $category');

    await _firestore.collection('users').doc(_uid).update({
      field: null,
    });
  }

  // ============================================================
  // 퀘스트 보상 시스템
  // ============================================================

  /// 퀘스트 보상 수령
  Future<Map<String, dynamic>> claimQuestReward({
    required String questId,
    required int xpReward,
    required int coinReward,
  }) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final userDoc = _firestore.collection('users').doc(_uid);
    final snapshot = await userDoc.get();
    final data = snapshot.data() ?? {};

    final claimedQuests = List<String>.from(data['claimedQuests'] ?? []);
    final today = _todayString();
    final questKey = '${questId}_$today';

    if (claimedQuests.contains(questKey)) {
      return {'success': false, 'message': '이미 수령한 보상입니다'};
    }

    final currentXp = (data['xp'] as num?)?.toInt() ?? 0;
    final newXp = currentXp + xpReward;
    final newLevel = AppUser.calculateLevel(newXp);
    final newRank = AppUser.calculateRank(newLevel);
    final newClass = AppUser.calculateClass(newLevel);

    await userDoc.update({
      'xp': newXp,
      'level': newLevel,
      'rank': newRank,
      'playerClass': newClass,
      'coins': FieldValue.increment(coinReward),
      'claimedQuests': FieldValue.arrayUnion([questKey]),
      'questDaysCompleted': FieldValue.increment(1),
    });

    return {
      'success': true,
      'xpEarned': xpReward,
      'coinsEarned': coinReward,
      'newLevel': newLevel,
    };
  }

  /// 오늘 수령한 퀘스트 목록
  Future<List<String>> getTodayClaimedQuests() async {
    if (_uid == null) return [];
    final doc = await _firestore.collection('users').doc(_uid).get();
    final data = doc.data() ?? {};
    final claimedQuests = List<String>.from(data['claimedQuests'] ?? []);
    final today = _todayString();
    return claimedQuests.where((q) => q.endsWith('_$today')).toList();
  }

  // ============================================================
  // 라이브 채팅 시스템
  // ============================================================

  /// 채팅 메시지 보내기
  Future<void> sendChatMessage({
    required String roomId,
    required String message,
  }) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final userDoc = await _firestore.collection('users').doc(_uid).get();
    final userData = userDoc.data() ?? {};

    await _firestore
        .collection('study_rooms')
        .doc(roomId)
        .collection('chat')
        .add({
      'userId': _uid,
      'userName': userData['displayName'] ?? 'Unknown',
      'level': (userData['level'] as num?)?.toInt() ?? 1,
      'message': message,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// 채팅 메시지 스트림
  Stream<List<Map<String, dynamic>>> getChatStream(String roomId,
      {int limit = 50}) {
    return _firestore
        .collection('study_rooms')
        .doc(roomId)
        .collection('chat')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data();
              data['id'] = doc.id;
              return data;
            }).toList());
  }

  // ============================================================
  // 유틸
  // ============================================================

  String _todayString() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  String _yesterdayString() {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    return '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
  }

  // ============================================================
  // 유저 설정 (User Settings / Preferences)
  // ============================================================

  /// 알림 설정 저장
  Future<void> saveNotificationPreferences({
    required bool studyReminders,
    required bool guildNotifications,
    required bool achievementAlerts,
  }) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');
    await _firestore.collection('users').doc(_uid).update({
      'notificationPrefs': {
        'studyReminders': studyReminders,
        'guildNotifications': guildNotifications,
        'achievementAlerts': achievementAlerts,
      },
    });
  }

  /// 알림 설정 조회
  Future<Map<String, bool>> getNotificationPreferences() async {
    if (_uid == null) return {'studyReminders': true, 'guildNotifications': true, 'achievementAlerts': true};
    final doc = await _firestore.collection('users').doc(_uid).get();
    final data = doc.data();
    if (data == null || data['notificationPrefs'] == null) {
      return {'studyReminders': true, 'guildNotifications': true, 'achievementAlerts': true};
    }
    final prefs = data['notificationPrefs'] as Map<String, dynamic>;
    return {
      'studyReminders': prefs['studyReminders'] as bool? ?? true,
      'guildNotifications': prefs['guildNotifications'] as bool? ?? true,
      'achievementAlerts': prefs['achievementAlerts'] as bool? ?? true,
    };
  }

  // ============================================================
  // 초대 시스템 (Invitation System)
  // ============================================================

  /// 유저 초대 코드 생성 및 저장
  Future<String> generateInviteCode() async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    // Check if user already has an invite code
    final userDoc = await _firestore.collection('users').doc(_uid).get();
    final data = userDoc.data();
    if (data != null && data['inviteCode'] != null && (data['inviteCode'] as String).isNotEmpty) {
      return data['inviteCode'] as String;
    }

    // Generate unique 8-char code
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    String code = '';
    final random = DateTime.now().microsecondsSinceEpoch;
    for (int i = 0; i < 8; i++) {
      code += chars[(random ~/ (i + 1) + i * 7) % chars.length];
    }

    await _firestore.collection('users').doc(_uid).update({
      'inviteCode': code,
    });

    return code;
  }

  /// 유저 초대 코드 조회
  Future<String?> getUserInviteCode() async {
    if (_uid == null) return null;
    final doc = await _firestore.collection('users').doc(_uid).get();
    return doc.data()?['inviteCode'] as String?;
  }

  /// 초대 수락 처리 (길드 가입 등 실제 액션 수행)
  Future<void> acceptInvitation(String inviteId) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final inviteDoc = await _firestore.collection('invitations').doc(inviteId).get();
    if (!inviteDoc.exists) throw Exception('초대를 찾을 수 없습니다');

    final data = inviteDoc.data()!;
    final type = data['type'] as String? ?? 'guild';
    final targetId = data['targetId'] as String?;

    // Update invitation status
    await _firestore.collection('invitations').doc(inviteId).update({
      'status': 'accepted',
    });

    // Perform the actual join action based on type
    if (type == 'guild' && targetId != null && targetId.isNotEmpty) {
      await joinGuild(targetId);
    } else if (type == 'room' && targetId != null && targetId.isNotEmpty) {
      await joinStudyRoom(targetId);
    }

    // Create notification for the sender
    final senderId = data['senderId'] as String?;
    if (senderId != null) {
      final userDoc = await _firestore.collection('users').doc(_uid).get();
      final userName = userDoc.data()?['displayName'] ?? 'Unknown';
      await createNotification(
        targetUserId: senderId,
        type: 'invitation',
        title: 'Invitation Accepted',
        message: '$userName accepted your $type invitation',
      );
    }
  }

  /// 초대 거절 처리
  Future<void> declineInvitation(String inviteId) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');
    await _firestore.collection('invitations').doc(inviteId).update({
      'status': 'declined',
    });
  }

  /// 초대 보내기
  Future<void> sendInvitation({
    required String type,
    required String receiverId,
    required String receiverEmail,
    String? targetId,
    String message = '',
  }) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final userDoc = await _firestore.collection('users').doc(_uid).get();
    final userData = userDoc.data() ?? {};

    await _firestore.collection('invitations').add({
      'type': type,
      'senderId': _uid,
      'senderName': userData['displayName'] ?? 'Unknown',
      'senderLevel': (userData['level'] as num?)?.toInt() ?? 1,
      'receiverId': receiverId,
      'receiverEmail': receiverEmail,
      'targetId': targetId ?? '',
      'message': message,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });

    // Create notification for recipient
    await createNotification(
      targetUserId: receiverId,
      type: 'invitation',
      title: 'New Invitation',
      message: '${userData['displayName'] ?? 'Someone'} sent you a $type invitation',
    );
  }

  /// 유저 검색 (이메일 또는 displayName)
  Future<Map<String, dynamic>?> findUserByEmail(String email) async {
    final snapshot = await _firestore
        .collection('users')
        .where('email', isEqualTo: email)
        .limit(1)
        .get();
    if (snapshot.docs.isEmpty) return null;
    final doc = snapshot.docs.first;
    final data = doc.data();
    data['uid'] = doc.id;
    return data;
  }

  /// 유저 검색 (displayName)
  Future<Map<String, dynamic>?> findUserByDisplayName(String name) async {
    final snapshot = await _firestore
        .collection('users')
        .where('displayName', isEqualTo: name)
        .limit(1)
        .get();
    if (snapshot.docs.isEmpty) return null;
    final doc = snapshot.docs.first;
    final data = doc.data();
    data['uid'] = doc.id;
    return data;
  }

  // ============================================================
  // 챌린지 시스템 (Challenge System)
  // ============================================================

  /// 챌린지 생성 (코인 차감 포함)
  Future<String> createChallenge({
    required String type,
    required String subject,
    required String duration,
    required String goalType,
    required int goalValue,
    required double stakeAmount,
    required String opponentName,
  }) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final userDoc = await _firestore.collection('users').doc(_uid).get();
    final userData = userDoc.data() ?? {};
    final currentCoins = (userData['coins'] as num?)?.toInt() ?? 0;

    if (currentCoins < stakeAmount.toInt()) {
      throw Exception('코인이 부족합니다');
    }

    // Look up opponent by display name
    String? opponentId;
    final opponentResult = await findUserByDisplayName(opponentName);
    if (opponentResult != null) {
      opponentId = opponentResult['uid'] as String?;
    }

    // Parse duration to hours
    int durationHours = 24;
    if (duration == '3D') durationHours = 72;
    if (duration == '7D') durationHours = 168;
    final endsAt = DateTime.now().add(Duration(hours: durationHours));

    // Create challenge document
    final docRef = await _firestore.collection('challenges').add({
      'type': type,
      'subject': subject,
      'duration': duration,
      'goalType': goalType,
      'goalValue': goalValue,
      'stakeAmount': stakeAmount,
      'creatorId': _uid,
      'creatorName': userData['displayName'] ?? 'Unknown',
      'opponentId': opponentId ?? '',
      'opponentName': opponentName,
      'status': 'PENDING',
      'creatorProgress': 0.0,
      'opponentProgress': 0.0,
      'createdAt': FieldValue.serverTimestamp(),
      'endsAt': Timestamp.fromDate(endsAt),
    });

    // Deduct coins from creator (stake locked)
    await _firestore.collection('users').doc(_uid).update({
      'coins': FieldValue.increment(-stakeAmount.toInt()),
    });

    // Send notification to opponent if found
    if (opponentId != null && opponentId.isNotEmpty) {
      await createNotification(
        targetUserId: opponentId,
        type: 'challenge',
        title: 'New Duel Challenge!',
        message: '${userData['displayName'] ?? 'Someone'} challenged you to a $subject duel! Stake: ${stakeAmount.toInt()} coins',
      );
    }

    return docRef.id;
  }

  /// 챌린지 수락
  Future<void> acceptChallenge(String challengeId) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final challengeDoc = _firestore.collection('challenges').doc(challengeId);
    final snapshot = await challengeDoc.get();
    if (!snapshot.exists) throw Exception('챌린지를 찾을 수 없습니다');

    final data = snapshot.data()!;
    final stakeAmount = (data['stakeAmount'] as num?)?.toDouble() ?? 0;

    // Check if opponent has enough coins
    final userDoc = await _firestore.collection('users').doc(_uid).get();
    final currentCoins = (userDoc.data()?['coins'] as num?)?.toInt() ?? 0;

    if (currentCoins < stakeAmount.toInt()) {
      throw Exception('코인이 부족합니다');
    }

    // Deduct coins from opponent
    await _firestore.collection('users').doc(_uid).update({
      'coins': FieldValue.increment(-stakeAmount.toInt()),
    });

    // Update challenge status
    await challengeDoc.update({
      'opponentId': _uid,
      'status': 'IN_PROGRESS',
    });

    // Notify creator
    final creatorId = data['creatorId'] as String?;
    if (creatorId != null) {
      final userName = userDoc.data()?['displayName'] ?? 'Unknown';
      await createNotification(
        targetUserId: creatorId,
        type: 'challenge',
        title: 'Duel Accepted!',
        message: '$userName accepted your challenge!',
      );
    }
  }

  /// 챌린지 거절
  Future<void> declineChallenge(String challengeId) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final challengeDoc = _firestore.collection('challenges').doc(challengeId);
    final snapshot = await challengeDoc.get();
    if (!snapshot.exists) throw Exception('챌린지를 찾을 수 없습니다');

    final data = snapshot.data()!;
    final stakeAmount = (data['stakeAmount'] as num?)?.toDouble() ?? 0;
    final creatorId = data['creatorId'] as String?;

    // Refund creator's staked coins
    if (creatorId != null) {
      await _firestore.collection('users').doc(creatorId).update({
        'coins': FieldValue.increment(stakeAmount.toInt()),
      });
    }

    // Update challenge status
    await challengeDoc.update({
      'status': 'DECLINED',
    });

    // Notify creator
    if (creatorId != null) {
      final userDoc = await _firestore.collection('users').doc(_uid).get();
      final userName = userDoc.data()?['displayName'] ?? 'Unknown';
      await createNotification(
        targetUserId: creatorId,
        type: 'challenge',
        title: 'Duel Declined',
        message: '$userName declined your challenge.',
      );
    }
  }

  /// 챌린지 진행률 업데이트 (세션 종료 시 호출)
  Future<void> updateChallengeProgress({
    required String subject,
    required int sessionMinutes,
  }) async {
    if (_uid == null) return;

    // Find active challenges for this user
    final snapshot = await _firestore
        .collection('challenges')
        .where('status', isEqualTo: 'IN_PROGRESS')
        .get();

    for (final doc in snapshot.docs) {
      final data = doc.data();
      final creatorId = data['creatorId'] as String?;
      final opponentId = data['opponentId'] as String?;
      final goalType = data['goalType'] as String? ?? 'Study Minutes';
      final goalValue = (data['goalValue'] as num?)?.toInt() ?? 120;
      final challengeSubject = data['subject'] as String? ?? '';

      // Check if user is part of this challenge
      final isCreator = creatorId == _uid;
      final isOpponent = opponentId == _uid;
      if (!isCreator && !isOpponent) {
        continue;
      }

      // Check if subject matches (case-insensitive)
      if (challengeSubject.toLowerCase() != subject.toLowerCase() &&
          challengeSubject.toLowerCase() != 'all') {
        continue;
      }

      // Calculate progress increment
      double progressIncrement = 0;
      if (goalType == 'Study Minutes') {
        progressIncrement = (sessionMinutes / goalValue) * 100;
      } else if (goalType == 'Sessions') {
        progressIncrement = (1 / goalValue) * 100;
      }

      // Update the correct field
      final progressField = isCreator ? 'creatorProgress' : 'opponentProgress';
      final currentProgress = (data[progressField] as num?)?.toDouble() ?? 0;
      final newProgress = (currentProgress + progressIncrement).clamp(0.0, 100.0);

      await doc.reference.update({progressField: newProgress});

      // Check if challenge should be completed
      final otherField = isCreator ? 'opponentProgress' : 'creatorProgress';
      final otherProgress = (data[otherField] as num?)?.toDouble() ?? 0;
      if (newProgress >= 100.0 || otherProgress >= 100.0) {
        await _settleChallenge(doc.id);
      }
    }
  }

  /// 챌린지 정산 (승자 결정 및 코인 배분)
  Future<void> _settleChallenge(String challengeId) async {
    final challengeDoc = _firestore.collection('challenges').doc(challengeId);
    final snapshot = await challengeDoc.get();
    if (!snapshot.exists) return;

    final data = snapshot.data()!;
    if (data['status'] != 'IN_PROGRESS') return;

    final creatorId = data['creatorId'] as String?;
    final opponentId = data['opponentId'] as String?;
    final creatorProgress = (data['creatorProgress'] as num?)?.toDouble() ?? 0;
    final opponentProgress = (data['opponentProgress'] as num?)?.toDouble() ?? 0;
    final stakeAmount = (data['stakeAmount'] as num?)?.toDouble() ?? 0;
    final totalPrize = (stakeAmount * 2).toInt();

    String winnerId;
    String winnerName;
    String loserId;

    if (creatorProgress >= opponentProgress) {
      winnerId = creatorId ?? '';
      winnerName = data['creatorName'] ?? 'Player 1';
      loserId = opponentId ?? '';
    } else {
      winnerId = opponentId ?? '';
      winnerName = data['opponentName'] ?? 'Player 2';
      loserId = creatorId ?? '';
    }

    // If it's a tie, return stakes to both
    if (creatorProgress == opponentProgress) {
      if (creatorId != null) {
        await _firestore.collection('users').doc(creatorId).update({
          'coins': FieldValue.increment(stakeAmount.toInt()),
        });
      }
      if (opponentId != null) {
        await _firestore.collection('users').doc(opponentId).update({
          'coins': FieldValue.increment(stakeAmount.toInt()),
        });
      }
      await challengeDoc.update({
        'status': 'COMPLETED',
        'result': 'DRAW',
      });

      // Notify both
      for (final uid in [creatorId, opponentId]) {
        if (uid != null && uid.isNotEmpty) {
          await createNotification(
            targetUserId: uid,
            type: 'challenge',
            title: 'Duel Draw!',
            message: 'The duel ended in a draw. Your ${stakeAmount.toInt()} coins have been returned.',
          );
        }
      }
      return;
    }

    // Award winner with total prize
    if (winnerId.isNotEmpty) {
      await _firestore.collection('users').doc(winnerId).update({
        'coins': FieldValue.increment(totalPrize),
      });
    }

    await challengeDoc.update({
      'status': 'COMPLETED',
      'result': 'WIN',
      'winnerId': winnerId,
    });

    // Notify winner
    if (winnerId.isNotEmpty) {
      await createNotification(
        targetUserId: winnerId,
        type: 'challenge',
        title: 'Duel Victory!',
        message: 'You won the duel and earned $totalPrize coins!',
      );
    }

    // Notify loser
    if (loserId.isNotEmpty) {
      await createNotification(
        targetUserId: loserId,
        type: 'challenge',
        title: 'Duel Defeat',
        message: '$winnerName won the duel. You lost ${stakeAmount.toInt()} coins.',
      );
    }
  }

  /// 길드 XP 누적 (스터디 세션 종료 시 호출)
  Future<void> addGuildXp({required int xpAmount}) async {
    if (_uid == null) return;
    final userDoc = await _firestore.collection('users').doc(_uid).get();
    final guildId = userDoc.data()?['guildId'] as String?;
    if (guildId == null || guildId.isEmpty) return;

    final guildDoc = _firestore.collection('guilds').doc(guildId);
    final guildSnap = await guildDoc.get();
    if (!guildSnap.exists) return;

    final currentXp = (guildSnap.data()?['xp'] as num?)?.toInt() ?? 0;
    final guildXpGain = (xpAmount * 0.3).round(); // 개인 XP의 30%가 길드에 기여
    final newGuildXp = currentXp + guildXpGain;
    final newGuildLevel = (newGuildXp / 500).floor() + 1; // 500 XP per level

    await guildDoc.update({
      'xp': newGuildXp,
      'level': newGuildLevel,
    });
  }

  /// 만료된 챌린지 자동 정산
  Future<void> settleExpiredChallenges() async {
    final now = DateTime.now();
    final snapshot = await _firestore
        .collection('challenges')
        .where('status', isEqualTo: 'IN_PROGRESS')
        .get();

    for (final doc in snapshot.docs) {
      final endsAt = (doc.data()['endsAt'] as Timestamp?)?.toDate();
      if (endsAt != null && endsAt.isBefore(now)) {
        await _settleChallenge(doc.id);
      }
    }
  }

  // ============================================================
  // 알림 시스템 (Notification System)
  // ============================================================

  /// 알림 생성 (유저 알림 설정 체크 후)
  Future<void> createNotification({
    required String targetUserId,
    required String type,
    required String title,
    required String message,
    String? guildId,
  }) async {
    // 유저 알림 설정 체크
    try {
      final userDoc = await _firestore.collection('users').doc(targetUserId).get();
      final prefs = userDoc.data()?['notificationPrefs'] as Map<String, dynamic>?;
      if (prefs != null) {
        if (type == 'guild' && prefs['guildNotifications'] == false) return;
        if (type == 'achievement' && prefs['achievementAlerts'] == false) return;
        if (type == 'streak' && prefs['studyReminders'] == false) return;
      }
    } catch (_) {}

    final notifData = <String, dynamic>{
      'userId': targetUserId,
      'type': type,
      'title': title,
      'message': message,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    };
    if (guildId != null) notifData['guildId'] = guildId;

    await _firestore.collection('notifications').add(notifData);
  }

  /// 업적 달성 알림 생성
  Future<void> createAchievementNotification(String achievementId) async {
    if (_uid == null) return;
    final label = await achievementLabel(achievementId);
    await createNotification(
      targetUserId: _uid!,
      type: 'achievement',
      title: 'Achievement Unlocked!',
      message: '$label 업적을 달성했습니다!',
    );
  }

  /// 길드 초대 코드 생성/저장
  Future<String> generateGuildInviteCode(String guildId) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final guildDoc = await _firestore.collection('guilds').doc(guildId).get();
    if (!guildDoc.exists) throw Exception('길드를 찾을 수 없습니다');

    final existingCode = guildDoc.data()?['inviteCode'] as String?;
    if (existingCode != null && existingCode.isNotEmpty) return existingCode;

    // Generate unique 6-char code
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    String code = '';
    final random = DateTime.now().microsecondsSinceEpoch;
    for (int i = 0; i < 6; i++) {
      code += chars[(random ~/ (i + 1) + i * 13) % chars.length];
    }

    await _firestore.collection('guilds').doc(guildId).update({
      'inviteCode': code,
    });

    return code;
  }

  // ============================================================
  // 테마 설정 (Theme Preferences)
  // ============================================================

  // ============================================================
  // 프로필 수정 / 계정 삭제
  // ============================================================

  /// 유저 프로필 업데이트 (displayName, photoURL)
  Future<void> updateUserProfile({
    String? displayName,
    String? photoURL,
  }) async {
    if (_uid == null) throw Exception('로그인이 필요합니다');

    final updates = <String, dynamic>{};
    if (displayName != null) updates['displayName'] = displayName;
    if (photoURL != null) updates['photoURL'] = photoURL;

    if (updates.isNotEmpty) {
      await _firestore.collection('users').doc(_uid).update(updates);
    }

    // Firebase Auth 프로필도 동기화
    final user = _auth.currentUser;
    if (user != null) {
      if (displayName != null) await user.updateDisplayName(displayName);
      if (photoURL != null) await user.updatePhotoURL(photoURL);
    }
  }

  /// 유저 계정 삭제 (Firestore 문서 삭제)
  Future<void> deleteUserAccount() async {
    if (_uid == null) throw Exception('로그인이 필요합니다');
    await _firestore.collection('users').doc(_uid).delete();
  }

  /// 테마 설정 저장
  Future<void> saveThemePreference(String mode) async {
    if (_uid == null) return;
    await _firestore.collection('users').doc(_uid).update({
      'themeMode': mode,
    });
  }

  /// 테마 설정 로드
  Future<String> getThemePreference() async {
    if (_uid == null) return 'light';
    final doc = await _firestore.collection('users').doc(_uid).get();
    if (!doc.exists) return 'light';
    return (doc.data()?['themeMode'] as String?) ?? 'light';
  }

  // ============================================================
  // 피드백 (Feedback)
  // ============================================================

  /// 피드백 제출
  Future<void> submitFeedback({
    required String category,
    required String message,
    String? contactEmail,
  }) async {
    if (_uid == null) return;

    final user = _auth.currentUser;

    await _firestore.collection('feedbacks').add({
      'uid': _uid,
      'displayName': user?.displayName ?? '',
      'email': user?.email ?? '',
      'contactEmail': contactEmail,
      'category': category,
      'message': message,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'deviceInfo': {
        'platform': 'flutter',
      },
    });
  }

  /// 내 피드백 목록 조회
  Stream<List<Map<String, dynamic>>> getMyFeedbacks() {
    if (_uid == null) return Stream.value([]);
    return _firestore
        .collection('feedbacks')
        .where('uid', isEqualTo: _uid)
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => {'id': doc.id, ...doc.data()})
            .toList());
  }
}
