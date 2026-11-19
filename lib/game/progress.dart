import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'achievements.dart';
import 'daily.dart';
import 'skins.dart';
import 'stats.dart';

/// ============================================================================
/// ПРОГРЕСС ИГРОКА — чтение для экранов-меню (главный, карта уровней)
/// ============================================================================
///
/// ПИШЕТ прогресс сама игра (TapAwayGame при победе), здесь — только чтение и
/// полный сброс. Ключи SharedPreferences вынесены сюда, чтобы игра и меню
/// гарантированно смотрели в одни и те же данные.
class Progress {
  Progress._();

  /// Следующий открытый уровень (все до него — пройдены).
  static const String kLevelKey = 'cube_level';

  /// Незавершённая партия (доска целиком), см. TapAwayGame.
  static const String kSaveKey = 'cube_save';

  /// Лучшие звёзды по уровням: JSON-словарь `{ "уровень": звёзды }`.
  static const String kStarsKey = 'cube_stars';

  /// Текущий (следующий непройденный) уровень. Ошибки чтения не критичны —
  /// показываем 1-й, как на первом запуске.
  static Future<int> currentLevel() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(kLevelKey) ?? 1;
    } catch (_) {
      return 1;
    }
  }

  /// Лучшие звёзды по уровням: `{уровень: 1..3}`. Пустая карта — ничего не
  /// пройдено (или данные битые — тогда просто не показываем звёзды).
  static Future<Map<int, int>> starsByLevel() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kStarsKey);
      if (raw == null) return {};
      return {
        for (final e in (json.decode(raw) as Map<String, dynamic>).entries)
          int.parse(e.key): e.value as int,
      };
    } catch (_) {
      return {};
    }
  }

  /// Полный сброс прогресса: уровни, звёзды, сохранённая партия, уровень дня
  /// с серией, статистика, достижения и выбор скинов (без звёзд они снова
  /// закрыты — возвращаем базовые). Зовут и главный экран, и живая игра (TapAwayGame.resetProgress,
  /// после чего она перезапускается сама) — ключи сбрасываются в одном месте.
  static Future<void> reset() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(kLevelKey);
      await prefs.remove(kSaveKey);
      await prefs.remove(kStarsKey);
      for (final k in [
        ...Daily.keys,
        ...Stats.keys,
        Achievements.kUnlockedKey,
        ...Skins.keys,
      ]) {
        await prefs.remove(k);
      }
    } catch (_) {}
    Skins.resetSelection();
  }
}
