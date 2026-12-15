/// ============================================================================
/// ПОГОДА ПО ВРЕМЕНИ ГОДА — как в snake: снег, листопад, лепестки, пух
/// ============================================================================
///
/// Время года — по месяцу (северное полушарие, как у метеорологов): зима —
/// декабрь–февраль, весна — март–май, лето — июнь–август, осень —
/// сентябрь–ноябрь. Новогоднее событие (20 декабря – 10 января) целиком
/// зимнее — в нём всегда снег.
///
/// В игре погода — частицы в самой 3D-сцене (lib/game/season_weather.dart):
/// хлопья летят вокруг фигуры и при повороте камеры видны с другой стороны.
/// В меню — плоский слой (lib/ui/weather_layer.dart); летнему пуху там места
/// нет — меню летом без погоды. Всё выключается в настройках («Погода»).
///
/// Сезон — чистая функция НОМЕРА ДНЯ (как Daily): тесты проверяют его без
/// часов, а `--dart-define=CUBEWAY_TODAY=…` меняет его вместе с датой.
enum Season { winter, spring, summer, autumn }

/// Что падает: зимой снег, весной лепестки сакуры, летом пух, осенью листья.
enum Weather { snow, petals, fluff, leaves }

class Weathers {
  Weathers._();

  /// Подмена времени года для ручной проверки, не трогая дату (уровень дня
  /// остаётся сегодняшним): `--dart-define=CUBEWAY_SEASON=autumn`.
  static const String _kSeason = String.fromEnvironment('CUBEWAY_SEASON');

  /// Календарная дата дня [day] (как Daily.dateOf, без зависимости от него).
  static DateTime _date(int day) => DateTime.utc(1970).add(Duration(days: day));

  static Season seasonOf(int day) {
    for (final s in Season.values) {
      if (s.name == _kSeason) return s;
    }
    return switch (_date(day).month) {
      12 || 1 || 2 => Season.winter,
      3 || 4 || 5 => Season.spring,
      6 || 7 || 8 => Season.summer,
      _ => Season.autumn,
    };
  }

  /// Погода дня [day].
  static Weather of(int day) => switch (seasonOf(day)) {
    Season.winter => Weather.snow,
    Season.spring => Weather.petals,
    Season.summer => Weather.fluff,
    Season.autumn => Weather.leaves,
  };
}
