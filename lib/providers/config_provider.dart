import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/game_config.dart';
import '../services/config_service.dart';

/// ConfigService 싱글톤 provider
final configServiceProvider = Provider<ConfigService>((ref) => ConfigService());

/// 퀘스트 정의 (일일 + 주간)
final questDefinitionsProvider = FutureProvider<List<QuestDefinition>>((ref) async {
  return ref.watch(configServiceProvider).getQuests();
});

/// 일일 퀘스트만
final dailyQuestDefinitionsProvider = FutureProvider<List<QuestDefinition>>((ref) async {
  return ref.watch(configServiceProvider).getDailyQuests();
});

/// 주간 퀘스트만
final weeklyQuestDefinitionsProvider = FutureProvider<List<QuestDefinition>>((ref) async {
  return ref.watch(configServiceProvider).getWeeklyQuests();
});

/// 스토어 아이템
final storeItemsProvider = FutureProvider<List<StoreItem>>((ref) async {
  return ref.watch(configServiceProvider).getStoreItems();
});

/// 스킬 정의
final skillDefinitionsProvider = FutureProvider<List<SkillDefinition>>((ref) async {
  return ref.watch(configServiceProvider).getSkills();
});

/// 업적 정의
final achievementDefinitionsProvider = FutureProvider<List<AchievementDefinition>>((ref) async {
  return ref.watch(configServiceProvider).getAchievements();
});

/// 도전 설정
final challengeConfigProvider = FutureProvider<ChallengeConfig>((ref) async {
  return ref.watch(configServiceProvider).getChallengeConfig();
});

/// 레벨/랭크 설정
final levelConfigProvider = FutureProvider<LevelConfig>((ref) async {
  return ref.watch(configServiceProvider).getLevelConfig();
});

/// 포뮬러 설정
final formulaConfigProvider = FutureProvider<FormulaConfig>((ref) async {
  return ref.watch(configServiceProvider).getFormulaConfig();
});

/// 길드 설정
final guildConfigProvider = FutureProvider<GuildConfig>((ref) async {
  return ref.watch(configServiceProvider).getGuildConfig();
});

/// 유저 기본값 설정
final userDefaultsConfigProvider = FutureProvider<UserDefaultsConfig>((ref) async {
  return ref.watch(configServiceProvider).getUserDefaults();
});
