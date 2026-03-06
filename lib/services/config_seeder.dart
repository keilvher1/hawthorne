import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore config 컬렉션에 초기 데이터를 시딩하는 유틸리티.
/// 앱 최초 실행 시 또는 관리자 호출로 실행.
class ConfigSeeder {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// 모든 config가 존재하는지 확인하고 없으면 시딩
  Future<void> seedIfNeeded() async {
    final configRef = _firestore.collection('config');

    // 이미 시딩되었는지 확인
    final marker = await configRef.doc('_seeded').get();
    if (marker.exists) return;

    // 병렬 시딩
    await Future.wait([
      _seedQuests(configRef),
      _seedStore(configRef),
      _seedSkills(configRef),
      _seedAchievements(configRef),
      _seedChallenges(configRef),
      _seedLevels(configRef),
      _seedFormulas(configRef),
      _seedGuilds(configRef),
      _seedUserDefaults(configRef),
    ]);

    // 시딩 완료 마커
    await configRef.doc('_seeded').set({
      'seededAt': FieldValue.serverTimestamp(),
      'version': 1,
    });
  }

  Future<void> _seedQuests(CollectionReference configRef) async {
    final questsRef = configRef.doc('quests').collection('items');
    final batch = _firestore.batch();

    // ── 일일 퀘스트 ──
    batch.set(questsRef.doc('daily_study_60'), {
      'type': 'daily',
      'titleKey': 'totalStudyMinutes',
      'title': 'DAILY STUDY',
      'description': '오늘 60분 이상 공부하기',
      'targetValue': 60,
      'xpReward': 200,
      'coinReward': 50,
      'difficulty': 2,
      'badge': null,
      'isActive': true,
      'sortOrder': 0,
    });

    batch.set(questsRef.doc('daily_sessions_3'), {
      'type': 'daily',
      'titleKey': 'sessionCount',
      'title': 'SESSION WARRIOR',
      'description': '오늘 3회 이상 세션 완료하기',
      'targetValue': 3,
      'xpReward': 150,
      'coinReward': 50,
      'difficulty': 1,
      'badge': null,
      'isActive': true,
      'sortOrder': 1,
    });

    batch.set(questsRef.doc('daily_focus_80'), {
      'type': 'daily',
      'titleKey': 'avgFocusScore',
      'title': 'DEEP FOCUS',
      'description': '평균 집중도 80% 이상 달성',
      'targetValue': 80,
      'xpReward': 300,
      'coinReward': 50,
      'difficulty': 3,
      'badge': 'RARE',
      'isActive': true,
      'sortOrder': 2,
    });

    // ── 주간 퀘스트 ──
    batch.set(questsRef.doc('weekly_study_300'), {
      'type': 'weekly',
      'titleKey': 'totalStudyMinutes',
      'title': 'WEEKLY MARATHON',
      'description': '이번 주 300분 이상 공부하기',
      'targetValue': 300,
      'xpReward': 1000,
      'coinReward': 200,
      'difficulty': 3,
      'badge': null,
      'isActive': true,
      'sortOrder': 0,
    });

    batch.set(questsRef.doc('weekly_streak_5'), {
      'type': 'weekly',
      'titleKey': 'streakDays',
      'title': 'STREAK MASTER',
      'description': '5일 연속 출석 달성',
      'targetValue': 5,
      'xpReward': 800,
      'coinReward': 200,
      'difficulty': 3,
      'badge': 'EPIC',
      'isActive': true,
      'sortOrder': 1,
    });

    await batch.commit();
  }

  Future<void> _seedStore(CollectionReference configRef) async {
    final storeRef = configRef.doc('store').collection('items');
    final batch = _firestore.batch();

    // ── HUD 테마 ──
    final hudThemes = [
      {'id': 'crimson_knight', 'name': 'Crimson Knight', 'price': 500, 'iconName': 'shield', 'sortOrder': 0},
      {'id': 'ocean_blue', 'name': 'Ocean Blue', 'price': 450, 'iconName': 'water_drop', 'sortOrder': 1},
      {'id': 'forest', 'name': 'Forest', 'price': 400, 'iconName': 'park', 'sortOrder': 2},
      {'id': 'royal_gold', 'name': 'Royal Gold', 'price': 800, 'iconName': 'stars', 'sortOrder': 3},
    ];
    for (final t in hudThemes) {
      batch.set(storeRef.doc(t['id'] as String), {
        ...t,
        'category': 'hud_theme',
        'isActive': true,
      }..remove('id'));
    }

    // ── 아바타 스킨 ──
    final avatarSkins = [
      {'id': 'warrior', 'name': 'Warrior', 'price': 300, 'iconName': 'person', 'sortOrder': 4},
      {'id': 'mage', 'name': 'Mage', 'price': 350, 'iconName': 'auto_fix_high', 'sortOrder': 5},
      {'id': 'scholar', 'name': 'Scholar', 'price': 250, 'iconName': 'school', 'sortOrder': 6},
      {'id': 'shadow', 'name': 'Shadow', 'price': 600, 'iconName': 'visibility_off', 'sortOrder': 7},
    ];
    for (final s in avatarSkins) {
      batch.set(storeRef.doc(s['id'] as String), {
        ...s,
        'category': 'avatar_skin',
        'isActive': true,
      }..remove('id'));
    }

    // ── 타이머 이펙트 ──
    final timerEffects = [
      {'id': 'particle', 'name': 'Particle', 'price': 200, 'iconName': 'blur_on', 'sortOrder': 8},
      {'id': 'flame', 'name': 'Flame', 'price': 350, 'iconName': 'local_fire_department', 'sortOrder': 9},
      {'id': 'matrix', 'name': 'Matrix', 'price': 300, 'iconName': 'grid_on', 'sortOrder': 10},
      {'id': 'aurora', 'name': 'Aurora', 'price': 500, 'iconName': 'gradient', 'sortOrder': 11},
    ];
    for (final e in timerEffects) {
      batch.set(storeRef.doc(e['id'] as String), {
        ...e,
        'category': 'timer_effect',
        'isActive': true,
      }..remove('id'));
    }

    await batch.commit();
  }

  Future<void> _seedSkills(CollectionReference configRef) async {
    final skillsRef = configRef.doc('skills').collection('items');
    final batch = _firestore.batch();

    final skills = [
      {
        'id': 'math',
        'name': 'Mathematics',
        'label': 'Math',
        'subjects': ['math', 'mathematics', '수학', 'calculus', 'algebra', 'geometry', 'statistics'],
        'maxLevel': 20,
        'sortOrder': 0,
      },
      {
        'id': 'code',
        'name': 'Programming',
        'label': 'Code',
        'subjects': ['code', 'coding', 'programming', '프로그래밍', '코딩', 'computer', 'software', 'algorithm', 'CS'],
        'maxLevel': 20,
        'sortOrder': 1,
      },
      {
        'id': 'language',
        'name': 'Language',
        'label': 'Language',
        'subjects': ['english', 'korean', 'japanese', 'language', '영어', '한국어', '일본어', '언어', 'writing', 'reading', 'literature'],
        'maxLevel': 20,
        'sortOrder': 2,
      },
      {
        'id': 'science',
        'name': 'Science',
        'label': 'Science',
        'subjects': ['science', 'physics', 'chemistry', 'biology', '과학', '물리', '화학', '생물'],
        'maxLevel': 20,
        'sortOrder': 3,
      },
      {
        'id': 'arts',
        'name': 'Arts',
        'label': 'Arts',
        'subjects': ['art', 'music', 'design', 'drawing', '미술', '음악', '디자인', 'creative'],
        'maxLevel': 20,
        'sortOrder': 4,
      },
      {
        'id': 'social',
        'name': 'Social Studies',
        'label': 'Social',
        'subjects': ['social', 'history', 'geography', 'economics', '사회', '역사', '지리', '경제', 'politics'],
        'maxLevel': 20,
        'sortOrder': 5,
      },
    ];

    for (final s in skills) {
      batch.set(skillsRef.doc(s['id'] as String), {
        ...s,
        'isActive': true,
      }..remove('id'));
    }

    await batch.commit();
  }

  Future<void> _seedAchievements(CollectionReference configRef) async {
    final achRef = configRef.doc('achievements').collection('items');
    final batch = _firestore.batch();

    final achievements = [
      {'id': '7_day_streak', 'label': '7일 연속 출석', 'description': '7일 연속 공부 달성', 'iconName': 'local_fire_department', 'colorHex': 'FF9F43', 'condition': 'streak >= 7', 'sortOrder': 0},
      {'id': '30_day_streak', 'label': '30일 연속 출석', 'description': '30일 연속 공부 달성', 'iconName': 'whatshot', 'colorHex': 'FF4757', 'condition': 'streak >= 30', 'sortOrder': 1},
      {'id': '100_hours', 'label': '100시간 학습', 'description': '누적 학습 100시간 달성', 'iconName': 'timer', 'colorHex': '00BFFF', 'condition': 'totalHours >= 100', 'sortOrder': 2},
      {'id': '1000_hours', 'label': '1000시간 학습', 'description': '누적 학습 1000시간 달성', 'iconName': 'hourglass_top', 'colorHex': 'BB86FC', 'condition': 'totalHours >= 1000', 'sortOrder': 3},
      {'id': 'level_10', 'label': 'LEVEL 10 달성', 'description': '레벨 10 달성', 'iconName': 'military_tech', 'colorHex': '00FFB4', 'condition': 'level >= 10', 'sortOrder': 4},
      {'id': 'level_30', 'label': 'LEVEL 30 달성', 'description': '레벨 30 달성', 'iconName': 'emoji_events', 'colorHex': 'FFD700', 'condition': 'level >= 30', 'sortOrder': 5},
    ];

    for (final a in achievements) {
      batch.set(achRef.doc(a['id'] as String), {
        ...a,
        'isActive': true,
      }..remove('id'));
    }

    await batch.commit();
  }

  Future<void> _seedChallenges(CollectionReference configRef) async {
    await configRef.doc('challenges').set({
      'types': ['1v1', 'TEAM'],
      'durations': ['1D', '3D', '7D'],
      'goalTypes': [
        {'name': 'Study Minutes', 'defaultValue': '120'},
        {'name': 'Sessions', 'defaultValue': '5'},
      ],
      'minStake': 10,
      'maxStake': 500,
      'stakeDivisions': 49,
    });
  }

  Future<void> _seedLevels(CollectionReference configRef) async {
    await configRef.doc('levels').set({
      'xpPerLevelMultiplier': 200,
      'ranks': [
        {'minLevel': 50, 'rank': 'S', 'colorHex': 'FFD700'},
        {'minLevel': 40, 'rank': 'A', 'colorHex': 'BB86FC'},
        {'minLevel': 30, 'rank': 'B', 'colorHex': '00BFFF'},
        {'minLevel': 20, 'rank': 'C', 'colorHex': '00FFB4'},
        {'minLevel': 0, 'rank': 'D', 'colorHex': '9E9E9E'},
      ],
      'classes': [
        {'minLevel': 50, 'className': 'LEGENDARY SCHOLAR'},
        {'minLevel': 40, 'className': 'MASTER SCHOLAR'},
        {'minLevel': 30, 'className': 'ELITE SCHOLAR'},
        {'minLevel': 20, 'className': 'ADVANCED SCHOLAR'},
        {'minLevel': 10, 'className': 'SCHOLAR'},
        {'minLevel': 0, 'className': 'NOVICE'},
      ],
      'streakGoal': 30,
    });
  }

  Future<void> _seedFormulas(CollectionReference configRef) async {
    await configRef.doc('formulas').set({
      'coinBaseMultiplier': 1.0,
      'coinFocusBonusRate': 0.5,
      'skillIncreaseBase': 0.02,
      'skillLevelMax': 20,
      'skillLevelDivisor': 20.0,
    });
  }

  Future<void> _seedGuilds(CollectionReference configRef) async {
    await configRef.doc('guilds').set({
      'maxMembers': 50,
    });
  }

  Future<void> _seedUserDefaults(CollectionReference configRef) async {
    await configRef.doc('userDefaults').set({
      'dailyStudyGoalMinutes': 120,
      'dailySessionGoal': 3,
      'weeklyStudyGoalMinutes': 600,
    });
  }
}
