/// ============================================================================
/// НОВОГОДНЕЕ СОБЫТИЕ — с 20 декабря по 10 января, каждый год
/// ============================================================================
///
/// В дни события уровень дня (lib/game/daily.dart) переезжает в зимний мир
/// (kThemeWinter: своё небо, палитра, музыка), а фигуры дня — праздничные
/// (ёлка, подарок, снеговик… — LevelGenerator.daily). На главном экране и в
/// новогодней партии идёт снег. За пройденные новогодние дни открывается скин
/// «Иней» (lib/game/skins.dart) — он остаётся и после праздников.
///
/// Всё считается по НОМЕРУ ДНЯ (сутки с 1970-01-01 по местному календарю, как у
/// Daily): у всех игроков в один день одна фигура, и функции чистые — их
/// проверяют тесты без часов.
class NewYear {
  NewYear._();

  /// Сколько РАЗНЫХ новогодних дней пройдено (за все сезоны) — счётчик для
  /// скина события. Пишет Daily.complete только за первое прохождение дня.
  static const String kSolvedKey = 'ny_solved';

  /// Начало и конец события (включительно): 20 декабря — 10 января.
  static const int kStartMonth = 12, kStartDay = 20;
  static const int kEndMonth = 1, kEndDay = 10;

  /// Календарная дата дня [day] (как Daily.dateOf, без зависимости от него).
  static DateTime _date(int day) => DateTime.utc(1970).add(Duration(days: day));

  /// Идёт ли событие в день [day].
  static bool isEventDay(int day) {
    final d = _date(day);
    return (d.month == kStartMonth && d.day >= kStartDay) ||
        (d.month == kEndMonth && d.day <= kEndDay);
  }

  /// Номер дня внутри сезона: 0 — 20 декабря, 11 — 31 декабря, 12 — 1 января.
  /// Только для дней события ([isEventDay]).
  static int indexInSeason(int day) {
    final d = _date(day);
    final year = d.month == kStartMonth ? d.year : d.year - 1;
    final start = DateTime.utc(year, kStartMonth, kStartDay);
    return d.difference(start).inDays;
  }
}
