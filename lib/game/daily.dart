import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import 'chapters.dart';
import 'new_year.dart';

/// ============================================================================
/// УРОВЕНЬ ДНЯ — номер дня, тема, серия дней подряд
/// ============================================================================
///
/// Каждый день — одна головоломка, одинаковая у всех игроков (её строит
/// LevelGenerator.daily по номеру дня). Номерную дорожку она не трогает: свой
/// слот сохранёнки, звёзды и прогресс уровней не пишет. Награда — СЕРИЯ: сколько
/// дней подряд уровень дня пройден. Пропущенный день обнуляет серию.
///
/// День считается по МЕСТНОМУ календарю игрока: «сегодня» — это его сегодня,
/// а не UTC (иначе в Ташкенте новый уровень приходил бы в 5 утра).
class Daily {
  Daily._();

  /// Незавершённая партия дня (доска целиком, как у номерных — см. TapAwayGame).
  static const String kSaveKey = 'daily_save';

  /// Номер последнего пройденного дня.
  static const String kLastKey = 'daily_last';

  /// Серия на момент [kLastKey] (жива, пока [kLastKey] — сегодня или вчера).
  static const String kStreakKey = 'daily_streak';

  /// Рекорд серии.
  static const String kBestKey = 'daily_best';

  /// Лучшие звёзды за день [kLastKey].
  static const String kStarsKey = 'daily_stars';

  /// Все ключи — для полного сброса прогресса (Progress.reset).
  static const List<String> keys = [
    kSaveKey,
    kLastKey,
    kStreakKey,
    kBestKey,
    kStarsKey,
    NewYear.kSolvedKey,
  ];

  /// Уровень дня открывается после обучения: первые три уровня — маленькие
  /// боксы с подсказкой, а фигура дня сразу крупная и без неё.
  static const int kUnlockLevel = 4;

  /// Номер дня [t]: сколько суток прошло с 1970-01-01 по календарю [t].
  /// Через UTC-дату, а не разницу моментов: переход на летнее время не должен
  /// превращать сутки в 23 часа и сбивать номер.
  static int dayOf(DateTime t) =>
      DateTime.utc(t.year, t.month, t.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  /// Сегодняшний день по часам устройства.
  static int today() {
    if (debugToday != null) return debugToday!;
    if (_kTodayDefine.isNotEmpty) return dayOf(DateTime.parse(_kTodayDefine));
    return dayOf(DateTime.now());
  }

  /// Подмена «сегодня» для тестов и съёмки превью (номер дня).
  static int? debugToday;

  /// Подмена «сегодня» для ручной проверки на устройстве:
  /// `flutter run --dart-define=CUBEWAY_TODAY=2026-12-25`. Без флага пусто.
  static const String _kTodayDefine = String.fromEnvironment('CUBEWAY_TODAY');

  /// Календарная дата дня [day] (полночь UTC — поля year/month/day ровно те).
  static DateTime dateOf(int day) => DateTime.utc(1970).add(Duration(days: day));

  /// Тема дня: миры глав по кругу. Новичок заглядывает в поздние главы —
  /// уровень дня заодно витрина того, что ждёт дальше. В новогоднее событие —
  /// зимний мир.
  static CubeTheme themeOf(int day) => NewYear.isEventDay(day)
      ? kThemeWinter
      : kChapters[day % kChapters.length].theme;

  /// Состояние на сегодня ([today] — для тестов). Ошибки чтения не критичны:
  /// показываем «не пройден, серии нет».
  static Future<DailyStatus> status({int? today}) async {
    final day = today ?? Daily.today();
    try {
      final p = await SharedPreferences.getInstance();
      return _statusFrom(p, day);
    } catch (_) {
      return DailyStatus(today: day, done: false, streak: 0, best: 0, stars: 0);
    }
  }

  static DailyStatus _statusFrom(SharedPreferences p, int today) {
    final last = p.getInt(kLastKey);
    // Серия жива, пока последний пройденный день — сегодня или вчера. Дата
    // из будущего (часы переводили назад) серию не держит.
    final alive = last != null && (last == today || last == today - 1);
    return DailyStatus(
      today: today,
      done: last == today,
      streak: alive ? p.getInt(kStreakKey) ?? 0 : 0,
      best: p.getInt(kBestKey) ?? 0,
      stars: last == today ? p.getInt(kStarsKey) ?? 0 : 0,
    );
  }

  /// Отметить головоломку дня [day] пройденной на [stars] звёзд.
  ///
  /// [day] — день САМОЙ головоломки, а не момента победы: начатая в 23:58 и
  /// решённая после полуночи засчитывается за свой день, и серия не рвётся.
  /// Повторное прохождение того же дня серию не растит — только звёзды.
  /// [today] — для тестов.
  static Future<DailyStatus> complete(int day, int stars, {int? today}) async {
    final now = today ?? Daily.today();
    try {
      final p = await SharedPreferences.getInstance();
      final last = p.getInt(kLastKey);
      if (last == day) {
        final prev = p.getInt(kStarsKey) ?? 0;
        if (stars > prev) await p.setInt(kStarsKey, stars);
      } else if (last == null || day > last) {
        final streak = last == day - 1 ? (p.getInt(kStreakKey) ?? 0) + 1 : 1;
        await p.setInt(kLastKey, day);
        await p.setInt(kStreakKey, streak);
        await p.setInt(kStarsKey, stars);
        await p.setInt(kBestKey, math.max(streak, p.getInt(kBestKey) ?? 0));
        // Первое прохождение новогоднего дня — в копилку скина события.
        if (NewYear.isEventDay(day)) {
          await p.setInt(NewYear.kSolvedKey, (p.getInt(NewYear.kSolvedKey) ?? 0) + 1);
        }
      }
      // day < last: головоломка старше уже засчитанной — серию не трогаем.
      return _statusFrom(p, now);
    } catch (_) {
      return DailyStatus(today: now, done: false, streak: 0, best: 0, stars: 0);
    }
  }
}

/// Сводка уровня дня для интерфейса.
class DailyStatus {
  const DailyStatus({
    required this.today,
    required this.done,
    required this.streak,
    required this.best,
    required this.stars,
  });

  /// Номер сегодняшнего дня (см. [Daily.dayOf]).
  final int today;

  /// Сегодняшний уровень уже пройден.
  final bool done;

  /// Текущая серия дней подряд (0 — нет или прервалась).
  final int streak;

  /// Рекорд серии.
  final int best;

  /// Лучшие звёзды за сегодня (0 — не пройден).
  final int stars;
}
