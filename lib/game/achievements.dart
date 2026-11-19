import 'package:shared_preferences/shared_preferences.dart';

import 'stats.dart';

/// ============================================================================
/// ДОСТИЖЕНИЯ — цели поверх статистики
/// ============================================================================
///
/// Достижение — счётчик из [StatsSnapshot] и порог. Открытые запоминаются
/// (чтобы сказать «новое!» ровно один раз — на карточке победы), но условие
/// всегда считается заново из статистики: экран достижений показывает честный
/// прогресс, даже если запись об открытии потерялась.
///
/// Тексты и значки — в интерфейсе (lib/ui/achievements_screen.dart): здесь
/// только данные, как в chapters.dart.

/// Что считает достижение.
enum AchievementKind {
  levels,
  cubes,
  perfect,
  perfectChapter,
  noHammer,
  streak,
  stars,
}

class Achievement {
  const Achievement(this.id, this.kind, this.target);

  /// Стабильный идентификатор (хранится в prefs — не переименовывать).
  final String id;
  final AchievementKind kind;
  final int target;

  /// Текущее значение счётчика достижения.
  int valueOf(StatsSnapshot s) => switch (kind) {
    AchievementKind.levels => s.levelsPassed,
    AchievementKind.cubes => s.cubes,
    AchievementKind.perfect => s.perfectLevels,
    AchievementKind.perfectChapter => s.perfectChapters,
    AchievementKind.noHammer => s.noHammerWins,
    AchievementKind.streak => s.bestStreak,
    AchievementKind.stars => s.totalStars,
  };

  bool isDone(StatsSnapshot s) => valueOf(s) >= target;
}

/// Все достижения в порядке показа: от первых шагов к долгим целям внутри
/// каждой линейки.
const List<Achievement> kAchievements = [
  Achievement('first_win', AchievementKind.levels, 1),
  Achievement('levels_10', AchievementKind.levels, 10),
  Achievement('levels_30', AchievementKind.levels, 30),
  Achievement('levels_75', AchievementKind.levels, 75),
  Achievement('levels_150', AchievementKind.levels, 150),
  Achievement('stars_100', AchievementKind.stars, 100),
  Achievement('stars_300', AchievementKind.stars, 300),
  Achievement('perfect_10', AchievementKind.perfect, 10),
  Achievement('perfect_50', AchievementKind.perfect, 50),
  Achievement('perfect_chapter', AchievementKind.perfectChapter, 1),
  Achievement('cubes_1000', AchievementKind.cubes, 1000),
  Achievement('cubes_10000', AchievementKind.cubes, 10000),
  Achievement('no_hammer_25', AchievementKind.noHammer, 25),
  Achievement('streak_3', AchievementKind.streak, 3),
  Achievement('streak_7', AchievementKind.streak, 7),
  Achievement('streak_30', AchievementKind.streak, 30),
];

class Achievements {
  Achievements._();

  /// Открытые достижения: список id.
  static const String kUnlockedKey = 'ach_unlocked';

  /// Проверить достижения по свежей статистике и запомнить новые. Возвращает
  /// только что открытые (для «новое достижение!» на карточке победы).
  ///
  /// После обновления игры у опытного игрока откроется сразу несколько — это
  /// честно: условия уже выполнены.
  static Future<List<Achievement>> check() async {
    try {
      final snap = await Stats.snapshot();
      final p = await SharedPreferences.getInstance();
      final have = (p.getStringList(kUnlockedKey) ?? const []).toSet();
      final fresh = [
        for (final a in kAchievements)
          if (!have.contains(a.id) && a.isDone(snap)) a,
      ];
      if (fresh.isNotEmpty) {
        await p.setStringList(kUnlockedKey, [
          ...have,
          for (final a in fresh) a.id,
        ]);
      }
      return fresh;
    } catch (_) {
      return const [];
    }
  }
}
