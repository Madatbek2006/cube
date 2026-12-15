import 'package:cube/game/time_of_day.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('восход и закат по дате: зимой день короче, летом длиннее', () {
    final (wRise, wSet) = sunTimes(DateTime.utc(2026, 12, 21));
    final (sRise, sSet) = sunTimes(DateTime.utc(2027, 6, 21));
    expect(wRise, closeTo(7 * 60 + 50, 20));
    expect(wSet, closeTo(16 * 60 + 50, 20));
    expect(sRise, closeTo(4 * 60 + 50, 20));
    expect(sSet, closeTo(19 * 60 + 50, 20));
  });

  test('часы: полдень — день, полночь — ночь, вечер — закат', () {
    final date = DateTime.utc(2027, 4, 1);
    expect(DayLook.at(13 * 60, date).skyA, 'day');
    expect(DayLook.at(13 * 60, date).skyMix, 0);
    expect(DayLook.at(0, date).skyA, 'night');
    expect(DayLook.at(0, date).night, 1);
    final (_, set) = sunTimes(date);
    expect(DayLook.at(set + 5, date).skyA, 'sunset');
  });

  test('день не тонирует кубики, ночь — синит и прячет за звёздами', () {
    final date = DateTime.utc(2027, 7, 1); // лето: без тона сезона
    final day = DayLook.at(13 * 60, date);
    expect(day.tint.toARGB32(), 0xFFFFFFFF);
    expect(day.uiSky.isDark, isFalse);
    final night = DayLook.at(1 * 60, date);
    expect(night.tint.b, greaterThan(night.tint.r));
    expect(night.uiSky.isDark, isTrue);
    expect(night.uiSky.stars, 1);
  });

  test('смена часа плавная: соседние минуты почти одинаковы', () {
    final date = DateTime.utc(2027, 4, 1);
    for (var m = 0.0; m < 1440; m += 1) {
      final a = DayLook.at(m, date), b = DayLook.at(m + 1, date);
      expect((a.ambient - b.ambient).abs(), lessThan(0.02), reason: '$m');
      expect((a.night - b.night).abs(), lessThan(0.05), reason: '$m');
    }
  });
}
