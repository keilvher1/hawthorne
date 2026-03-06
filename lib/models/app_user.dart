import 'package:cloud_firestore/cloud_firestore.dart';
import 'game_config.dart' show SkillDefinition, RankThreshold, ClassThreshold;

class AppUser {
  final String uid;
  final String email;
  final String displayName;
  final String photoURL;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;

  // ── 기본 스탯 ──
  final int totalStudyTime; // 분 단위
  final int currentStreak; // 연속 공부 일수
  final int longestStreak; // 최장 연속 일수
  final int totalSessions; // 총 세션 수

  // ── 게이미피케이션 ──
  final int xp; // 경험치
  final int level; // 레벨
  final int coins; // 코인
  final String rank; // S, A, B, C, D
  final String playerClass; // SCHOLAR, WARRIOR, MAGE 등

  // ── 스킬 ──
  final Map<String, double> skills; // 'math': 0.85, 'code': 0.90 등 (0.0~1.0)
  final Map<String, int> skillLevels; // 'math': 15, 'code': 18 등

  // ── 길드 ──
  final String? guildId;
  final String? guildName;

  // ── 퀘스트 진행 ──
  final int dailyStudyGoalMinutes; // 일일 공부 목표 (분)
  final int dailySessionGoal; // 일일 세션 목표
  final int weeklyStudyGoalMinutes; // 주간 공부 목표 (분)
  final int questDaysCompleted; // 연속 일일 퀘스트 완료 일수

  // ── 업적 ──
  final List<String> achievements; // 획득한 업적 ID 목록

  // ── 인벤토리 ──
  final List<String> inventory; // 보유 아이템 ID 목록
  final List<String> claimedQuests; // 수령한 퀘스트 보상 키 목록

  // ── 장착 아이템 ──
  final String? equippedTheme; // 장착된 HUD 테마 아이템 ID
  final String? equippedAvatar; // 장착된 아바타 스킨 아이템 ID
  final String? equippedEffect; // 장착된 타이머 이펙트 아이템 ID

  // ── 오늘 통계 (클라이언트 계산용) ──
  final int todayStudyMinutes;
  final int todaySessions;
  final double avgFocusScore;

  AppUser({
    required this.uid,
    required this.email,
    required this.displayName,
    this.photoURL = '',
    this.createdAt,
    this.lastLoginAt,
    this.totalStudyTime = 0,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.totalSessions = 0,
    this.xp = 0,
    this.level = 1,
    this.coins = 0,
    this.rank = 'D',
    this.playerClass = 'NOVICE',
    this.skills = const {},
    this.skillLevels = const {},
    this.guildId,
    this.guildName,
    this.dailyStudyGoalMinutes = 120,
    this.dailySessionGoal = 3,
    this.weeklyStudyGoalMinutes = 600,
    this.questDaysCompleted = 0,
    this.achievements = const [],
    this.inventory = const [],
    this.claimedQuests = const [],
    this.equippedTheme,
    this.equippedAvatar,
    this.equippedEffect,
    this.todayStudyMinutes = 0,
    this.todaySessions = 0,
    this.avgFocusScore = 0.0,
  });

  factory AppUser.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return AppUser(
      uid: doc.id,
      email: data['email'] ?? '',
      displayName: data['displayName'] ?? '',
      photoURL: data['photoURL'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      lastLoginAt: (data['lastLoginAt'] as Timestamp?)?.toDate(),
      totalStudyTime: (data['totalStudyTime'] as num?)?.toInt() ?? 0,
      currentStreak: (data['currentStreak'] as num?)?.toInt() ?? 0,
      longestStreak: (data['longestStreak'] as num?)?.toInt() ?? 0,
      totalSessions: (data['totalSessions'] as num?)?.toInt() ?? 0,
      xp: (data['xp'] as num?)?.toInt() ?? 0,
      level: (data['level'] as num?)?.toInt() ?? 1,
      coins: (data['coins'] as num?)?.toInt() ?? 0,
      rank: data['rank'] ?? 'D',
      playerClass: data['playerClass'] ?? 'NOVICE',
      skills: _parseSkills(data['skills']),
      skillLevels: _parseSkillLevels(data['skillLevels']),
      guildId: data['guildId'],
      guildName: data['guildName'],
      dailyStudyGoalMinutes: (data['dailyStudyGoalMinutes'] as num?)?.toInt() ?? 120,
      dailySessionGoal: (data['dailySessionGoal'] as num?)?.toInt() ?? 3,
      weeklyStudyGoalMinutes: (data['weeklyStudyGoalMinutes'] as num?)?.toInt() ?? 600,
      questDaysCompleted: (data['questDaysCompleted'] as num?)?.toInt() ?? 0,
      achievements: List<String>.from(data['achievements'] ?? []),
      inventory: List<String>.from(data['inventory'] ?? []),
      claimedQuests: List<String>.from(data['claimedQuests'] ?? []),
      equippedTheme: data['equippedTheme'] as String?,
      equippedAvatar: data['equippedAvatar'] as String?,
      equippedEffect: data['equippedEffect'] as String?,
      todayStudyMinutes: (data['todayStudyMinutes'] as num?)?.toInt() ?? 0,
      todaySessions: (data['todaySessions'] as num?)?.toInt() ?? 0,
      avgFocusScore: (data['avgFocusScore'] as num?)?.toDouble() ?? 0.0,
    );
  }

  static Map<String, double> _parseSkills(dynamic raw) {
    if (raw == null || raw is! Map) return _defaultSkills;
    return Map<String, double>.from(
      raw.map((k, v) => MapEntry(k.toString(), (v as num).toDouble())),
    );
  }

  static Map<String, int> _parseSkillLevels(dynamic raw) {
    if (raw == null || raw is! Map) return _defaultSkillLevels;
    return Map<String, int>.from(
      raw.map((k, v) => MapEntry(k.toString(), (v as num).toInt())),
    );
  }

  static const Map<String, double> _defaultSkills = {
    'math': 0.0,
    'code': 0.0,
    'language': 0.0,
    'science': 0.0,
    'arts': 0.0,
    'social': 0.0,
  };

  static const Map<String, int> _defaultSkillLevels = {
    'math': 1,
    'code': 1,
    'language': 1,
    'science': 1,
    'arts': 1,
    'social': 1,
  };

  /// XP → 레벨 계산 (레벨당 필요 XP는 level * 200)
  static int calculateLevel(int xp) {
    int lvl = 1;
    int requiredXp = 200;
    int accumulated = 0;
    while (accumulated + requiredXp <= xp) {
      accumulated += requiredXp;
      lvl++;
      requiredXp = lvl * 200;
    }
    return lvl;
  }

  /// 현재 레벨에서의 XP 진행률 (0.0 ~ 1.0)
  double get xpProgress {
    int accumulated = 0;
    for (int l = 1; l < level; l++) {
      accumulated += l * 200;
    }
    final currentLevelXp = xp - accumulated;
    final requiredXp = level * 200;
    return (currentLevelXp / requiredXp).clamp(0.0, 1.0);
  }

  /// 현재 레벨에서 필요한 총 XP
  int get xpForNextLevel => level * 200;

  /// 주어진 레벨에 필요한 XP 계산 (설정 가능한 배수)
  int xpForLevel(int lvl, {int multiplier = 200}) => lvl * multiplier;

  /// 현재 레벨에서 획득한 XP
  int get currentLevelXp {
    int accumulated = 0;
    for (int l = 1; l < level; l++) {
      accumulated += l * 200;
    }
    return xp - accumulated;
  }

  /// 레벨 → 랭크 계산
  static String calculateRank(int level) {
    if (level >= 50) return 'S';
    if (level >= 40) return 'A';
    if (level >= 30) return 'B';
    if (level >= 20) return 'C';
    return 'D';
  }

  /// 설정된 랭크 임계값으로부터 랭크 계산
  String rankFromConfig(List<RankThreshold> thresholds) {
    for (final t in thresholds) {
      if (level >= t.minLevel) return t.rank;
    }
    return 'D';
  }

  /// 레벨 → 클래스 계산
  static String calculateClass(int level) {
    if (level >= 50) return 'LEGENDARY SCHOLAR';
    if (level >= 40) return 'ELITE SCHOLAR';
    if (level >= 30) return 'MASTER SCHOLAR';
    if (level >= 20) return 'ADVANCED SCHOLAR';
    if (level >= 10) return 'SCHOLAR';
    return 'NOVICE';
  }

  /// 설정된 클래스 임계값으로부터 클래스 계산
  String classFromConfig(List<ClassThreshold> thresholds) {
    for (final t in thresholds) {
      if (level >= t.minLevel) return t.className;
    }
    return 'NOVICE';
  }

  /// 총 공부 시간을 포맷 — "Xh Ym" 형태
  String get formattedStudyTime {
    final hours = totalStudyTime ~/ 60;
    final minutes = totalStudyTime % 60;
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }

  /// 오늘 공부 시간 포맷
  String get formattedTodayTime {
    final hours = todayStudyMinutes ~/ 60;
    final minutes = todayStudyMinutes % 60;
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }

  /// 스킬 값 목록 (레이더 차트용)
  List<double> get skillValues => [
    skills['language'] ?? 0.0,
    skills['math'] ?? 0.0,
    skills['code'] ?? 0.0,
    skills['science'] ?? 0.0,
    skills['arts'] ?? 0.0,
    skills['social'] ?? 0.0,
  ];

  static const List<String> skillLabels = [
    'Language', 'Math', 'Code', 'Science', 'Arts', 'Social',
  ];

  /// 설정된 스킬 정의로부터 스킬 라벨 생성
  List<String> skillLabelsFromConfig(List<SkillDefinition> skills) {
    return skills.map((s) => s.label).toList();
  }

  /// 과목명 → 스킬 키 매핑
  static String subjectToSkillKey(String subject) {
    switch (subject.toLowerCase()) {
      case 'math':
      case 'mathematics':
        return 'math';
      case 'english':
      case 'language':
        return 'language';
      case 'coding':
      case 'code':
      case 'programming':
        return 'code';
      case 'physics':
      case 'science':
        return 'science';
      case 'art':
      case 'arts':
        return 'arts';
      default:
        return 'social';
    }
  }
}
