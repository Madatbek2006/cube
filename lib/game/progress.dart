import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'achievements.dart';
import 'daily.dart';
import 'new_year.dart';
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

  /// Подарок для ручной проверки на устройстве: `flutter build apk
  /// --dart-define=CUBEWAY_GIFT_LEVEL=91` открывает уровни до 90 на 3★
  /// (все миры и скины за звёзды) и засчитывает 2 новогодних уровня дня из 3
  /// (третий откроет «Иней»). Без флага — ноль, ничего не делает; в магазин
  /// такие сборки не идут.
  static const int _kGiftLevel = int.fromEnvironment('CUBEWAY_GIFT_LEVEL');

  static Future<void> applyTestGift() async {
    if (_kGiftLevel <= 1) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if ((prefs.getInt(kLevelKey) ?? 1) >= _kGiftLevel) return;
      final stars = await starsByLevel();
      for (var l = 1; l < _kGiftLevel; l++) {
        stars[l] = 3;
      }
      await prefs.setString(
        kStarsKey,
        json.encode({for (final e in stars.entries) '${e.key}': e.value}),
      );
      await prefs.setInt(kLevelKey, _kGiftLevel);
      if ((prefs.getInt(NewYear.kSolvedKey) ?? 0) < 2) {
        await prefs.setInt(NewYear.kSolvedKey, 2);
      }
    } catch (_) {}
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
