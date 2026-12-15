import 'dart:async';

import 'package:cube/game/daily.dart';
import 'package:cube/ui/weather_layer.dart';

/// Общая настройка тестов: «сегодня» — фиксированный обычный день
/// (2026-11-19, не новогоднее событие). Иначе тесты зависели бы от календаря:
/// в декабре на главном экране пошёл бы снег (вечный тикер — pumpAndSettle
/// не дождался бы конца анимаций), а уровень дня стал бы праздничным.
/// Тесты события ставят свой день через Daily.debugToday.
///
/// Погода (lib/ui/weather_layer.dart) идёт круглый год — в тестах она скрыта
/// по той же причине: вечный тикер.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Daily.debugToday = 20776;
  SeasonalWeather.debugHidden = true;
  await testMain();
}
