// Новогоднее событие и напоминания об уровне дня: календарь события, зимний
// мир и праздничные фигуры дня, скин «Иней», план уведомлений.
import 'package:cube/game/chapters.dart';
import 'package:cube/game/daily.dart';
import 'package:cube/game/directions.dart';
import 'package:cube/game/level_generator.dart';
import 'package:cube/game/new_year.dart';
import 'package:cube/game/progress.dart';
import 'package:cube/game/reminders.dart';
import 'package:cube/game/skins.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

int _day(int y, int m, int d) => Daily.dayOf(DateTime(y, m, d));

void _prefs([Map<String, Object> values = const {}]) =>
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues(values);

/// Игрок-«жадина»: снимает любой кубик со свободным путём (как в
/// level_generator_test). Решаемо, если фигура опустела.
bool _solvable(LevelData data) {
  final occupied = {for (final c in data.cubes) c.pos: c.dir};
  bool clear((int, int, int) pos, Dir6 dir) {
    final (dx, dy, dz) = dir.step;
    var (x, y, z) = pos;
    for (var i = 0; i < 64; i++) {
      x += dx;
      y += dy;
      z += dz;
      if (occupied.containsKey((x, y, z))) return false;
    }
    return true;
  }

  var removed = true;
  while (removed) {
    removed = false;
    for (final pos in occupied.keys.toList()) {
      if (clear(pos, occupied[pos]!)) {
        occupied.remove(pos);
        removed = true;
      }
    }
  }
  return occupied.isEmpty;
}

void main() {
  group('календарь события', () {
    test('с 20 декабря по 10 января включительно', () {
      expect(NewYear.isEventDay(_day(2026, 12, 19)), isFalse);
      expect(NewYear.isEventDay(_day(2026, 12, 20)), isTrue);
      expect(NewYear.isEventDay(_day(2026, 12, 31)), isTrue);
      expect(NewYear.isEventDay(_day(2027, 1, 10)), isTrue);
      expect(NewYear.isEventDay(_day(2027, 1, 11)), isFalse);
      expect(NewYear.isEventDay(_day(2026, 11, 19)), isFalse);
    });

    test('номер дня в сезоне идёт через Новый год', () {
      expect(NewYear.indexInSeason(_day(2026, 12, 20)), 0);
      expect(NewYear.indexInSeason(_day(2026, 12, 31)), 11);
      expect(NewYear.indexInSeason(_day(2027, 1, 1)), 12);
      expect(NewYear.indexInSeason(_day(2027, 1, 10)), 21);
    });

    test('в дни события уровень дня — в зимнем мире', () {
      expect(Daily.themeOf(_day(2026, 12, 25)), same(kThemeWinter));
      expect(Daily.themeOf(_day(2026, 11, 19)), isNot(same(kThemeWinter)));
      expect(kThemeWinter.palette, hasLength(8));
    });
  });

  group('праздничные фигуры', () {
    final season = [
      for (var d = _day(2026, 12, 20); d <= _day(2027, 1, 10); d++) d,
    ];

    test('ёлка — 25 и 31 декабря, подарок — 1 января', () {
      expect(LevelGenerator.dailyFamilyOf(_day(2026, 12, 25)), 'tree');
      expect(LevelGenerator.dailyFamilyOf(_day(2026, 12, 31)), 'tree');
      expect(LevelGenerator.dailyFamilyOf(_day(2027, 1, 1)), 'gift');
      expect(
        {for (final d in season) LevelGenerator.dailyFamilyOf(d)},
        LevelGenerator.kFestiveShapes.toSet(),
        reason: 'за сезон выпадают все праздничные фигуры',
      );
    });

    test('каждая решаема, разумного размера и детерминирована', () {
      for (final day in season) {
        final data = LevelGenerator.daily(day, paletteSize: 8);
        final n = data.cubes.length;
        expect(n, inInclusiveRange(60, 200), reason: 'день $day: $n кубиков');
        expect(data.cubes.map((c) => c.pos).toSet(), hasLength(n));
        expect(_solvable(data), isTrue, reason: 'день $day не решается');
        final again = LevelGenerator.daily(day, paletteSize: 8);
        expect(
          [for (final c in again.cubes) (c.pos, c.dir, c.colorIndex)],
          [for (final c in data.cubes) (c.pos, c.dir, c.colorIndex)],
        );
      }
    });

    test('раскраска по ролям: ёлка зелёная со стволом и звездой', () {
      final tree = LevelGenerator.daily(_day(2026, 12, 25), paletteSize: 8);
      final colors = [for (final c in tree.cubes) c.colorIndex];
      int count(int role) => colors.where((c) => c == role).length;
      expect(count(kWinterPine), greaterThan(colors.length ~/ 2));
      expect(count(kWinterBark), greaterThan(0));
      expect(count(kWinterGold), greaterThanOrEqualTo(6), reason: 'звезда');
      final snowman = LevelGenerator.daily(_day(2026, 12, 21), paletteSize: 8);
      final white = snowman.cubes.where((c) => c.colorIndex == kWinterSnow).length;
      expect(white, greaterThan(snowman.cubes.length ~/ 2));
    });
  });

  group('скин «Иней»', () {
    test('копится за первые прохождения новогодних дней', () async {
      _prefs();
      final plain = _day(2026, 12, 19); // накануне события — не в счёт
      await Daily.complete(plain, 3, today: plain);
      final d1 = _day(2026, 12, 20);
      await Daily.complete(d1, 3, today: d1);
      await Daily.complete(d1, 3, today: d1); // переигровка — не в счёт
      await Daily.complete(d1 + 1, 2, today: d1 + 1);
      expect(await Skins.festiveSolved(), 2);
      final frost = kSkins.firstWhere((s) => s.isFestive);
      expect(frost.isUnlocked(10000, festiveSolved: 2), isFalse);
      expect(frost.isUnlocked(0, festiveSolved: 3), isTrue);
    });

    test('полный сброс стирает счётчик', () async {
      _prefs({NewYear.kSolvedKey: 3});
      await Progress.reset();
      expect(await Skins.festiveSolved(), 0);
    });
  });

  group('план напоминаний', () {
    final today = _day(2026, 11, 19);
    DailyStatus status({bool done = false, int streak = 0}) =>
        DailyStatus(today: today, done: done, streak: streak, best: streak, stars: 0);
    final morning = DateTime(2026, 11, 19, 9);
    final night = DateTime(2026, 11, 19, 21);

    test('утром — сегодня в 19:00 и ещё два вечера', () {
      final plan = Reminders.plan(now: morning, status: status());
      expect([for (final r in plan) r.at], [
        DateTime(2026, 11, 19, 19),
        DateTime(2026, 11, 20, 19),
        DateTime(2026, 11, 21, 19),
      ]);
      expect(plan.every((r) => r.streak == 0), isTrue);
    });

    test('после 19:00 сегодняшнее не ставим', () {
      final plan = Reminders.plan(now: night, status: status());
      expect(plan.first.at, DateTime(2026, 11, 20, 19));
      expect(plan, hasLength(3));
    });

    test('серия жива со вчера — сегодня текст про серию, дальше общий', () {
      final plan = Reminders.plan(now: morning, status: status(streak: 4));
      expect([for (final r in plan) r.streak], [4, 0, 0]);
    });

    test('сегодня пройден — завтра про серию, сегодня тихо', () {
      final plan = Reminders.plan(now: morning, status: status(done: true, streak: 5));
      expect(plan.first.day, today + 1);
      expect([for (final r in plan) r.streak], [5, 0, 0]);
    });
  });
}
