import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/game_config.dart';

/// Firestore에서 게임 설정 데이터를 로드하는 서비스
class ConfigService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ── 캐시 (앱 실행 중 한 번만 로드) ──
  List<QuestDefinition>? _quests;
  List<StoreItem>? _storeItems;
  List<SkillDefinition>? _skills;
  List<AchievementDefinition>? _achievements;
  ChallengeConfig? _challengeConfig;
  LevelConfig? _levelConfig;
  FormulaConfig? _formulaConfig;
  GuildConfig? _guildConfig;
  UserDefaultsConfig? _userDefaults;

  // ── 퀘스트 ──
  Future<List<QuestDefinition>> getQuests({bool forceRefresh = false}) async {
    if (_quests != null && !forceRefresh) return _quests!;
    final snap = await _firestore
        .collection('config')
        .doc('quests')
        .collection('items')
        .where('isActive', isEqualTo: true)
        .orderBy('sortOrder')
        .get();
    _quests = snap.docs.map((d) => QuestDefinition.fromFirestore(d)).toList();
    return _quests!;
  }

  Future<List<QuestDefinition>> getDailyQuests() async {
    final all = await getQuests();
    return all.where((q) => q.type == 'daily').toList();
  }

  Future<List<QuestDefinition>> getWeeklyQuests() async {
    final all = await getQuests();
    return all.where((q) => q.type == 'weekly').toList();
  }

  // ── 스토어 아이템 ──
  Future<List<StoreItem>> getStoreItems({bool forceRefresh = false}) async {
    if (_storeItems != null && !forceRefresh) return _storeItems!;
    final snap = await _firestore
        .collection('config')
        .doc('store')
        .collection('items')
        .where('isActive', isEqualTo: true)
        .orderBy('sortOrder')
        .get();
    _storeItems = snap.docs.map((d) => StoreItem.fromFirestore(d)).toList();
    return _storeItems!;
  }

  // ── 스킬 정의 ──
  Future<List<SkillDefinition>> getSkills({bool forceRefresh = false}) async {
    if (_skills != null && !forceRefresh) return _skills!;
    final snap = await _firestore
        .collection('config')
        .doc('skills')
        .collection('items')
        .where('isActive', isEqualTo: true)
        .orderBy('sortOrder')
        .get();
    _skills = snap.docs.map((d) => SkillDefinition.fromFirestore(d)).toList();
    return _skills!;
  }

  /// subject 이름으로 skill key를 찾는다
  Future<String> subjectToSkillKey(String subject) async {
    final skills = await getSkills();
    final lower = subject.toLowerCase();
    for (final skill in skills) {
      for (final s in skill.subjects) {
        if (lower.contains(s.toLowerCase())) return skill.id;
      }
    }
    // 기본값: 첫 번째 스킬
    return skills.isNotEmpty ? skills.first.id : 'general';
  }

  // ── 업적 정의 ──
  Future<List<AchievementDefinition>> getAchievements({bool forceRefresh = false}) async {
    if (_achievements != null && !forceRefresh) return _achievements!;
    final snap = await _firestore
        .collection('config')
        .doc('achievements')
        .collection('items')
        .where('isActive', isEqualTo: true)
        .orderBy('sortOrder')
        .get();
    _achievements = snap.docs.map((d) => AchievementDefinition.fromFirestore(d)).toList();
    return _achievements!;
  }

  // ── 도전 설정 ──
  Future<ChallengeConfig> getChallengeConfig({bool forceRefresh = false}) async {
    if (_challengeConfig != null && !forceRefresh) return _challengeConfig!;
    final doc = await _firestore.collection('config').doc('challenges').get();
    if (doc.exists) {
      _challengeConfig = ChallengeConfig.fromFirestore(doc);
    } else {
      _challengeConfig = const ChallengeConfig(
        types: ['1v1', 'TEAM'],
        durations: ['1D', '3D', '7D'],
        goalTypes: [
          ChallengeGoalType(name: 'Study Minutes', defaultValue: '120'),
          ChallengeGoalType(name: 'Sessions', defaultValue: '5'),
        ],
        minStake: 10,
        maxStake: 500,
        stakeDivisions: 49,
      );
    }
    return _challengeConfig!;
  }

  // ── 레벨/랭크 설정 ──
  Future<LevelConfig> getLevelConfig({bool forceRefresh = false}) async {
    if (_levelConfig != null && !forceRefresh) return _levelConfig!;
    final doc = await _firestore.collection('config').doc('levels').get();
    if (doc.exists) {
      _levelConfig = LevelConfig.fromFirestore(doc);
    } else {
      _levelConfig = const LevelConfig(
        xpPerLevelMultiplier: 200,
        ranks: [
          RankThreshold(minLevel: 50, rank: 'S', colorHex: 'FFD700'),
          RankThreshold(minLevel: 40, rank: 'A', colorHex: 'BB86FC'),
          RankThreshold(minLevel: 30, rank: 'B', colorHex: '00BFFF'),
          RankThreshold(minLevel: 20, rank: 'C', colorHex: '00FFB4'),
          RankThreshold(minLevel: 0, rank: 'D', colorHex: '9E9E9E'),
        ],
        classes: [
          ClassThreshold(minLevel: 50, className: 'LEGENDARY SCHOLAR'),
          ClassThreshold(minLevel: 40, className: 'MASTER SCHOLAR'),
          ClassThreshold(minLevel: 30, className: 'ELITE SCHOLAR'),
          ClassThreshold(minLevel: 20, className: 'ADVANCED SCHOLAR'),
          ClassThreshold(minLevel: 10, className: 'SCHOLAR'),
          ClassThreshold(minLevel: 0, className: 'NOVICE'),
        ],
        streakGoal: 30,
      );
    }
    return _levelConfig!;
  }

  // ── 포뮬러 설정 ──
  Future<FormulaConfig> getFormulaConfig({bool forceRefresh = false}) async {
    if (_formulaConfig != null && !forceRefresh) return _formulaConfig!;
    final doc = await _firestore.collection('config').doc('formulas').get();
    if (doc.exists) {
      _formulaConfig = FormulaConfig.fromFirestore(doc);
    } else {
      _formulaConfig = const FormulaConfig(
        coinBaseMultiplier: 1.0,
        coinFocusBonusRate: 0.5,
        skillIncreaseBase: 0.02,
        skillLevelMax: 20,
        skillLevelDivisor: 20.0,
      );
    }
    return _formulaConfig!;
  }

  // ── 길드 설정 ──
  Future<GuildConfig> getGuildConfig({bool forceRefresh = false}) async {
    if (_guildConfig != null && !forceRefresh) return _guildConfig!;
    final doc = await _firestore.collection('config').doc('guilds').get();
    if (doc.exists) {
      _guildConfig = GuildConfig.fromFirestore(doc);
    } else {
      _guildConfig = const GuildConfig(maxMembers: 50);
    }
    return _guildConfig!;
  }

  // ── 유저 기본값 ──
  Future<UserDefaultsConfig> getUserDefaults({bool forceRefresh = false}) async {
    if (_userDefaults != null && !forceRefresh) return _userDefaults!;
    final doc = await _firestore.collection('config').doc('userDefaults').get();
    if (doc.exists) {
      _userDefaults = UserDefaultsConfig.fromFirestore(doc);
    } else {
      _userDefaults = const UserDefaultsConfig(
        dailyStudyGoalMinutes: 120,
        dailySessionGoal: 3,
        weeklyStudyGoalMinutes: 600,
      );
    }
    return _userDefaults!;
  }

  /// 캐시 초기화
  void clearCache() {
    _quests = null;
    _storeItems = null;
    _skills = null;
    _achievements = null;
    _challengeConfig = null;
    _levelConfig = null;
    _formulaConfig = null;
    _guildConfig = null;
    _userDefaults = null;
  }
}
