import 'package:cube/game/daily.dart';
import 'package:cube/game/season_weather.dart';
import 'package:cube/game/weather.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

int day(int y, int m, int d) => Daily.dayOf(DateTime(y, m, d));

void main() {
  test('время года — по месяцу', () {
    expect(Weathers.seasonOf(day(2026, 12, 1)), Season.winter);
    expect(Weathers.seasonOf(day(2027, 2, 28)), Season.winter);
    expect(Weathers.seasonOf(day(2027, 3, 1)), Season.spring);
    expect(Weathers.seasonOf(day(2027, 5, 31)), Season.spring);
    expect(Weathers.seasonOf(day(2027, 6, 1)), Season.summer);
    expect(Weathers.seasonOf(day(2027, 8, 31)), Season.summer);
    expect(Weathers.seasonOf(day(2027, 9, 1)), Season.autumn);
    expect(Weathers.seasonOf(day(2027, 11, 30)), Season.autumn);
  });

  test('погода сезона: снег, лепестки, пух, листья', () {
    expect(Weathers.of(day(2027, 1, 15)), Weather.snow);
    expect(Weathers.of(day(2027, 4, 15)), Weather.petals);
    expect(Weathers.of(day(2027, 7, 15)), Weather.fluff);
    expect(Weathers.of(day(2027, 10, 15)), Weather.leaves);
  });

  test('новогоднее событие целиком в снегу', () {
    for (var d = day(2026, 12, 20); d <= day(2027, 1, 10); d++) {
      expect(Weathers.of(d), Weather.snow, reason: '${Daily.dateOf(d)}');
    }
  });

  test('3D-погода: хлопья вокруг фигуры, коробка растёт с дистанцией', () {
    for (final w in Weather.values) {
      final weather = SeasonWeather(w);
      final eye = Vector3(0, 4, 12);
      for (var i = 0; i < 120; i++) {
        weather.update(1 / 60, eye, 1);
      }
      final b = weather.object.worldBounds;
      // Коробка ±6 при дистанции 12 (с запасом на размер хлопка).
      expect(b.min.x, greaterThan(-7), reason: '$w');
      expect(b.max.x, lessThan(7), reason: '$w');
      expect(b.max.y, lessThan(7), reason: '$w');
      final near = b.max.x;
      // Камера вдвое дальше — коробка вдвое шире.
      weather.update(1 / 60, eye * 2, 2);
      expect(weather.object.worldBounds.max.x, greaterThan(near), reason: '$w');
    }
  });
}
