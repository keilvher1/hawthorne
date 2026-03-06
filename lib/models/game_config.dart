import 'package:cloud_firestore/cloud_firestore.dart';

/// ───────────────────────────────────────────────
///  퀘스트 정의 (일일/주간)
/// ───────────────────────────────────────────────
class QuestDefinition {
  final String id;
  final String type; // 'daily' | 'weekly'
  final String titleKey; // Firestore 필드 매칭 키 (e.g. 'totalStudyMinutes')
  final String title;
  final String description;
  final int targetValue;
  final int xpReward;
  final int coinReward;
  final int difficulty; // 1~3
  final String? badge; // 'RARE', 'EPIC', etc.
  final bool isActive;
  final int sortOrder;

  const QuestDefinition({
    required this.id,
    required this.type,
    required this.titleKey,
    required this.title,
    required this.description,
    required this.targetValue,
    required this.xpReward,
    required this.coinReward,
    required this.difficulty,
    this.badge,
    this.isActive = true,
    this.sortOrder = 0,
  });

  factory QuestDefinition.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return QuestDefinition(
      id: doc.id,
      type: d['type'] as String? ?? 'daily',
      titleKey: d['titleKey'] as String? ?? '',
      title: d['title'] as String? ?? '',
      description: d['description'] as String? ?? '',
      targetValue: (d['targetValue'] as num?)?.toInt() ?? 0,
      xpReward: (d['xpReward'] as num?)?.toInt() ?? 0,
      coinReward: (d['coinReward'] as num?)?.toInt() ?? 0,
      difficulty: (d['difficulty'] as num?)?.toInt() ?? 1,
      badge: d['badge'] as String?,
      isActive: d['isActive'] as bool? ?? true,
      sortOrder: (d['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
    'type': type,
    'titleKey': titleKey,
    'title': title,
    'description': description,
    'targetValue': targetValue,
    'xpReward': xpReward,
    'coinReward': coinReward,
    'difficulty': difficulty,
    'badge': badge,
    'isActive': isActive,
    'sortOrder': sortOrder,
  };
}

/// ───────────────────────────────────────────────
///  스토어 아이템
/// ───────────────────────────────────────────────
class StoreItem {
  final String id;
  final String name;
  final String category; // 'hud_theme', 'avatar_skin', 'timer_effect'
  final int price;
  final String? iconName; // Material icon name
  final bool isActive;
  final int sortOrder;

  const StoreItem({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    this.iconName,
    this.isActive = true,
    this.sortOrder = 0,
  });

  factory StoreItem.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return StoreItem(
      id: doc.id,
      name: d['name'] as String? ?? '',
      category: d['category'] as String? ?? '',
      price: (d['price'] as num?)?.toInt() ?? 0,
      iconName: d['iconName'] as String?,
      isActive: d['isActive'] as bool? ?? true,
      sortOrder: (d['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'category': category,
    'price': price,
    'iconName': iconName,
    'isActive': isActive,
    'sortOrder': sortOrder,
  };
}

/// ───────────────────────────────────────────────
///  스킬 정의
/// ───────────────────────────────────────────────
class SkillDefinition {
  final String id; // key: 'math', 'code', etc.
  final String name; // display name: 'Mathematics'
  final String label; // radar chart label: 'Math'
  final List<String> subjects; // mapped subjects
  final int maxLevel;
  final int sortOrder;
  final bool isActive;

  const SkillDefinition({
    required this.id,
    required this.name,
    required this.label,
    required this.subjects,
    this.maxLevel = 20,
    this.sortOrder = 0,
    this.isActive = true,
  });

  factory SkillDefinition.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return SkillDefinition(
      id: doc.id,
      name: d['name'] as String? ?? '',
      label: d['label'] as String? ?? '',
      subjects: List<String>.from(d['subjects'] as List? ?? []),
      maxLevel: (d['maxLevel'] as num?)?.toInt() ?? 20,
      sortOrder: (d['sortOrder'] as num?)?.toInt() ?? 0,
      isActive: d['isActive'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'label': label,
    'subjects': subjects,
    'maxLevel': maxLevel,
    'sortOrder': sortOrder,
    'isActive': isActive,
  };
}

/// ───────────────────────────────────────────────
///  업적 정의
/// ───────────────────────────────────────────────
class AchievementDefinition {
  final String id; // '7_day_streak', 'level_10', etc.
  final String label;
  final String description;
  final String iconName; // Material icon name
  final String colorHex; // hex color
  final String condition; // 'streak_days >= 7', etc.
  final int sortOrder;
  final bool isActive;

  const AchievementDefinition({
    required this.id,
    required this.label,
    required this.description,
    required this.iconName,
    required this.colorHex,
    required this.condition,
    this.sortOrder = 0,
    this.isActive = true,
  });

  factory AchievementDefinition.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return AchievementDefinition(
      id: doc.id,
      label: d['label'] as String? ?? '',
      description: d['description'] as String? ?? '',
      iconName: d['iconName'] as String? ?? 'emoji_events',
      colorHex: d['colorHex'] as String? ?? 'FFD700',
      condition: d['condition'] as String? ?? '',
      sortOrder: (d['sortOrder'] as num?)?.toInt() ?? 0,
      isActive: d['isActive'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
    'label': label,
    'description': description,
    'iconName': iconName,
    'colorHex': colorHex,
    'condition': condition,
    'sortOrder': sortOrder,
    'isActive': isActive,
  };
}

/// ───────────────────────────────────────────────
///  도전 설정
/// ───────────────────────────────────────────────
class ChallengeConfig {
  final List<String> types; // ['1v1', 'TEAM']
  final List<String> durations; // ['1D', '3D', '7D']
  final List<ChallengeGoalType> goalTypes;
  final int minStake;
  final int maxStake;
  final int stakeDivisions;

  const ChallengeConfig({
    required this.types,
    required this.durations,
    required this.goalTypes,
    required this.minStake,
    required this.maxStake,
    required this.stakeDivisions,
  });

  factory ChallengeConfig.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    final goalTypesRaw = d['goalTypes'] as List? ?? [];
    return ChallengeConfig(
      types: List<String>.from(d['types'] as List? ?? ['1v1', 'TEAM']),
      durations: List<String>.from(d['durations'] as List? ?? ['1D', '3D', '7D']),
      goalTypes: goalTypesRaw
          .map((g) => ChallengeGoalType.fromMap(g as Map<String, dynamic>))
          .toList(),
      minStake: (d['minStake'] as num?)?.toInt() ?? 10,
      maxStake: (d['maxStake'] as num?)?.toInt() ?? 500,
      stakeDivisions: (d['stakeDivisions'] as num?)?.toInt() ?? 49,
    );
  }

  Map<String, dynamic> toMap() => {
    'types': types,
    'durations': durations,
    'goalTypes': goalTypes.map((g) => g.toMap()).toList(),
    'minStake': minStake,
    'maxStake': maxStake,
    'stakeDivisions': stakeDivisions,
  };
}

class ChallengeGoalType {
  final String name; // 'Study Minutes', 'Sessions'
  final String defaultValue;

  const ChallengeGoalType({required this.name, required this.defaultValue});

  factory ChallengeGoalType.fromMap(Map<String, dynamic> d) => ChallengeGoalType(
    name: d['name'] as String? ?? '',
    defaultValue: d['defaultValue'] as String? ?? '0',
  );

  Map<String, dynamic> toMap() => {'name': name, 'defaultValue': defaultValue};
}

/// ───────────────────────────────────────────────
///  레벨/랭크/클래스 설정
/// ───────────────────────────────────────────────
class LevelConfig {
  final int xpPerLevelMultiplier; // requiredXp = level * multiplier
  final List<RankThreshold> ranks;
  final List<ClassThreshold> classes;
  final int streakGoal; // e.g. 30 days

  const LevelConfig({
    required this.xpPerLevelMultiplier,
    required this.ranks,
    required this.classes,
    required this.streakGoal,
  });

  factory LevelConfig.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return LevelConfig(
      xpPerLevelMultiplier: (d['xpPerLevelMultiplier'] as num?)?.toInt() ?? 200,
      ranks: (d['ranks'] as List? ?? [])
          .map((r) => RankThreshold.fromMap(r as Map<String, dynamic>))
          .toList(),
      classes: (d['classes'] as List? ?? [])
          .map((c) => ClassThreshold.fromMap(c as Map<String, dynamic>))
          .toList(),
      streakGoal: (d['streakGoal'] as num?)?.toInt() ?? 30,
    );
  }

  Map<String, dynamic> toMap() => {
    'xpPerLevelMultiplier': xpPerLevelMultiplier,
    'ranks': ranks.map((r) => r.toMap()).toList(),
    'classes': classes.map((c) => c.toMap()).toList(),
    'streakGoal': streakGoal,
  };
}

class RankThreshold {
  final int minLevel;
  final String rank;
  final String colorHex;

  const RankThreshold({required this.minLevel, required this.rank, required this.colorHex});

  factory RankThreshold.fromMap(Map<String, dynamic> d) => RankThreshold(
    minLevel: (d['minLevel'] as num?)?.toInt() ?? 0,
    rank: d['rank'] as String? ?? 'D',
    colorHex: d['colorHex'] as String? ?? '00BFFF',
  );

  Map<String, dynamic> toMap() => {'minLevel': minLevel, 'rank': rank, 'colorHex': colorHex};
}

class ClassThreshold {
  final int minLevel;
  final String className;

  const ClassThreshold({required this.minLevel, required this.className});

  factory ClassThreshold.fromMap(Map<String, dynamic> d) => ClassThreshold(
    minLevel: (d['minLevel'] as num?)?.toInt() ?? 0,
    className: d['className'] as String? ?? 'NOVICE',
  );

  Map<String, dynamic> toMap() => {'minLevel': minLevel, 'className': className};
}

/// ───────────────────────────────────────────────
///  포뮬러 설정 (XP/코인/스킬 계산)
/// ───────────────────────────────────────────────
class FormulaConfig {
  final double coinBaseMultiplier; // 1.0 = 1 coin per minute
  final double coinFocusBonusRate; // 0.5 = 50% focus bonus
  final double skillIncreaseBase; // 0.02
  final int skillLevelMax; // 20
  final double skillLevelDivisor; // 20.0

  const FormulaConfig({
    required this.coinBaseMultiplier,
    required this.coinFocusBonusRate,
    required this.skillIncreaseBase,
    required this.skillLevelMax,
    required this.skillLevelDivisor,
  });

  factory FormulaConfig.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return FormulaConfig(
      coinBaseMultiplier: (d['coinBaseMultiplier'] as num?)?.toDouble() ?? 1.0,
      coinFocusBonusRate: (d['coinFocusBonusRate'] as num?)?.toDouble() ?? 0.5,
      skillIncreaseBase: (d['skillIncreaseBase'] as num?)?.toDouble() ?? 0.02,
      skillLevelMax: (d['skillLevelMax'] as num?)?.toInt() ?? 20,
      skillLevelDivisor: (d['skillLevelDivisor'] as num?)?.toDouble() ?? 20.0,
    );
  }

  Map<String, dynamic> toMap() => {
    'coinBaseMultiplier': coinBaseMultiplier,
    'coinFocusBonusRate': coinFocusBonusRate,
    'skillIncreaseBase': skillIncreaseBase,
    'skillLevelMax': skillLevelMax,
    'skillLevelDivisor': skillLevelDivisor,
  };
}

/// ───────────────────────────────────────────────
///  길드 설정
/// ───────────────────────────────────────────────
class GuildConfig {
  final int maxMembers;

  const GuildConfig({required this.maxMembers});

  factory GuildConfig.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return GuildConfig(
      maxMembers: (d['maxMembers'] as num?)?.toInt() ?? 50,
    );
  }

  Map<String, dynamic> toMap() => {'maxMembers': maxMembers};
}

/// ───────────────────────────────────────────────
///  유저 기본값 설정
/// ───────────────────────────────────────────────
class UserDefaultsConfig {
  final int dailyStudyGoalMinutes;
  final int dailySessionGoal;
  final int weeklyStudyGoalMinutes;

  const UserDefaultsConfig({
    required this.dailyStudyGoalMinutes,
    required this.dailySessionGoal,
    required this.weeklyStudyGoalMinutes,
  });

  factory UserDefaultsConfig.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return UserDefaultsConfig(
      dailyStudyGoalMinutes: (d['dailyStudyGoalMinutes'] as num?)?.toInt() ?? 120,
      dailySessionGoal: (d['dailySessionGoal'] as num?)?.toInt() ?? 3,
      weeklyStudyGoalMinutes: (d['weeklyStudyGoalMinutes'] as num?)?.toInt() ?? 600,
    );
  }

  Map<String, dynamic> toMap() => {
    'dailyStudyGoalMinutes': dailyStudyGoalMinutes,
    'dailySessionGoal': dailySessionGoal,
    'weeklyStudyGoalMinutes': weeklyStudyGoalMinutes,
  };
}
