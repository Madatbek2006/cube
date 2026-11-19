import 'package:shared_preferences/shared_preferences.dart';

import 'chapters.dart';
import 'daily.dart';
import 'progress.dart';

/// ============================================================================
/// СТАТИСТИКА ИГРОКА — счётчики побед и сводка для экрана достижений
/// ============================================================================
///
/// Пишет игра при победе ([recordWin]); остальное (пройденные уровни, звёзды,
/// 3★, серия дня) не дублируем, а ВЫВОДИМ из уже хранимого прогресса — так
/// сводка не может разойтись с картой уровней.
///
/// «Кубиков выбито» считается по пройденным партиям (весь уровень целиком):
/// писать prefs на каждый тап — лишняя работа ради брошенных на полпути досок.
class Stats {
  Stats._();

  static const String kCubesKey = 'stat_cubes';
  static const String kWinsKey = 'stat_wins';
  static const String kNoHammerKey = 'stat_no_hammer';
  static const String kDailyWinsKey = 'stat_daily_wins';

  /// Все ключи — для полного сброса прогресса (Progress.reset).
  static const List<String> keys = [
    kCubesKey,
    kWinsKey,
    kNoHammerKey,
    kDailyWinsKey,
  ];

  /// Записать победу: [cubes] — размер уровня (все его кубики выбиты),
  /// [usedHammer] — бил ли игрок молотком, [daily] — уровень дня.
  static Future<void> recordWin({
    required int cubes,
    required bool usedHammer,
    required bool daily,
  }) async {
    try {
      final p = await SharedPreferences.getInstance();
      Future<void> add(String key, int n) =>
          p.setInt(key, (p.getInt(key) ?? 0) + n);
      await add(kCubesKey, cubes);
      await add(kWinsKey, 1);
      if (!usedHammer) await add(kNoHammerKey, 1);
      if (daily) await add(kDailyWinsKey, 1);
    } catch (_) {}
  }

  /// Сводка на сейчас. Ошибки чтения не критичны — нули.
  static Future<StatsSnapshot> snapshot() async {
    final stars = await Progress.starsByLevel();
    final daily = await Daily.status();
    var cubes = 0, wins = 0, noHammer = 0, dailyWins = 0;
    try {
      final p = await SharedPreferences.getInstance();
      cubes = p.getInt(kCubesKey) ?? 0;
      wins = p.getInt(kWinsKey) ?? 0;
      noHammer = p.getInt(kNoHammerKey) ?? 0;
      dailyWins = p.getInt(kDailyWinsKey) ?? 0;
    } catch (_) {}
    return StatsSnapshot.from(
      starsByLevel: stars,
      cubes: cubes,
      wins: wins,
      noHammerWins: noHammer,
      dailyWins: dailyWins,
      bestStreak: daily.best,
    );
  }
}

/// Сводка статистики — то, что видит экран достижений и по чему они
/// открываются.
class StatsSnapshot {
  const StatsSnapshot({
    required this.levelsPassed,
    required this.totalStars,
    required this.perfectLevels,
    required this.perfectChapters,
    required this.cubes,
    required this.wins,
    required this.noHammerWins,
    required this.dailyWins,
    required this.bestStreak,
  });

  /// Сводка из лучших звёзд по уровням и счётчиков побед.
  factory StatsSnapshot.from({
    required Map<int, int> starsByLevel,
    int cubes = 0,
    int wins = 0,
    int noHammerWins = 0,
    int dailyWins = 0,
    int bestStreak = 0,
  }) {
    final perfect = {
      for (final e in starsByLevel.entries)
        if (e.value >= 3) e.key,
    };
    // Безупречная глава — все её уровни на 3★. Проверяем главы, где есть хоть
    // один такой уровень (их немного), а не бесконечную дорожку.
    final chapters = {for (final l in perfect) chapterForLevel(l).index};
    var perfectChapters = 0;
    for (final c in chapters) {
      final first = c * kLevelsPerChapter + 1;
      if (List.generate(kLevelsPerChapter, (i) => first + i)
          .every(perfect.contains)) {
        perfectChapters++;
      }
    }
    return StatsSnapshot(
      levelsPassed: starsByLevel.length,
      totalStars: starsByLevel.values.fold(0, (a, b) => a + b),
      perfectLevels: perfect.length,
      perfectChapters: perfectChapters,
      cubes: cubes,
      wins: wins,
      noHammerWins: noHammerWins,
      dailyWins: dailyWins,
      bestStreak: bestStreak,
    );
  }

  /// Разных уровней пройдено (у каждого есть лучшие звёзды).
  final int levelsPassed;
  final int totalStars;

  /// Уровней с лучшим результатом 3★.
  final int perfectLevels;

  /// Глав, пройденных целиком на 3★.
  final int perfectChapters;

  /// Кубиков выбито (по пройденным партиям, включая переигровки и день).
  final int cubes;

  /// Побед всего (с переигровками и уровнями дня).
  final int wins;

  /// Побед без единого удара молотком.
  final int noHammerWins;

  /// Пройдено уровней дня.
  final int dailyWins;

  /// Рекорд серии дней подряд.
  final int bestStreak;

  /// Доля уровней на 3★ среди пройденных (0..1).
  double get perfectShare =>
      levelsPassed == 0 ? 0 : perfectLevels / levelsPassed;
}
