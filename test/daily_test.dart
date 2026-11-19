import 'package:cube/game/daily.dart';
import 'package:cube/game/progress.dart';
import 'package:cube/game/settings.dart';
import 'package:cube/game/sfx.dart';
import 'package:cube/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 2026-11-19 — день 20776 (сутки с 1970-01-01).
const int _d = 20776;

void _prefs([Map<String, Object> values = const {}]) =>
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues(values);

void main() {
  group('номер дня', () {
    test('по местной дате, время суток не важно', () {
      expect(Daily.dayOf(DateTime(2026, 11, 19)), _d);
      expect(Daily.dayOf(DateTime(2026, 11, 19, 23, 59)), _d);
      expect(Daily.dayOf(DateTime(2026, 11, 20, 0, 1)), _d + 1);
      expect(Daily.dayOf(DateTime(1970)), 0);
    });

    test('dateOf — обратное к dayOf', () {
      final date = Daily.dateOf(_d);
      expect((date.year, date.month, date.day), (2026, 11, 19));
      expect(Daily.dayOf(date), _d);
    });
  });

  group('серия', () {
    setUp(_prefs);

    test('дни подряд растят серию, рекорд помнится', () async {
      expect((await Daily.complete(_d, 2, today: _d)).streak, 1);
      expect((await Daily.complete(_d + 1, 3, today: _d + 1)).streak, 2);
      final s = await Daily.complete(_d + 2, 1, today: _d + 2);
      expect(s.streak, 3);
      expect(s.best, 3);
      expect(s.done, isTrue);
      expect(s.stars, 1);
    });

    test('пропуск дня обнуляет серию, рекорд остаётся', () async {
      await Daily.complete(_d, 3, today: _d);
      await Daily.complete(_d + 1, 3, today: _d + 1);
      // День _d + 2 пропущен: вчерашней победы нет — серия не горит.
      final before = await Daily.status(today: _d + 3);
      expect(before.streak, 0);
      expect(before.done, isFalse);
      final s = await Daily.complete(_d + 3, 3, today: _d + 3);
      expect(s.streak, 1);
      expect(s.best, 2);
    });

    test('вчерашняя победа держит серию до конца сегодняшнего дня', () async {
      await Daily.complete(_d, 3, today: _d);
      final s = await Daily.status(today: _d + 1);
      expect(s.streak, 1);
      expect(s.done, isFalse);
    });

    test('переигровка дня не растит серию, но улучшает звёзды', () async {
      await Daily.complete(_d, 1, today: _d);
      final s = await Daily.complete(_d, 3, today: _d);
      expect(s.streak, 1);
      expect(s.stars, 3);
      expect((await Daily.complete(_d, 2, today: _d)).stars, 3);
    });

    test('начатый до полуночи засчитывается за свой день', () async {
      await Daily.complete(_d - 1, 3, today: _d - 1);
      // Фигура дня _d, решённая уже в _d + 1.
      final s = await Daily.complete(_d, 3, today: _d + 1);
      expect(s.streak, 2);
      expect(s.done, isFalse, reason: 'сегодняшняя (_d + 1) ещё не решена');
    });

    test('старая фигура после засчитанной серию не трогает', () async {
      await Daily.complete(_d, 3, today: _d);
      final s = await Daily.complete(_d - 5, 3, today: _d);
      expect(s.streak, 1);
      expect(s.done, isTrue);
    });

    test('полный сброс прогресса стирает и серию', () async {
      await Daily.complete(_d, 3, today: _d);
      await Progress.reset();
      final s = await Daily.status(today: _d);
      expect((s.streak, s.best, s.done), (0, 0, false));
    });
  });

  group('главный экран', () {
    setUp(() {
      Sfx.muted = true;
      Settings.haptics.value = false;
      Settings.language.value = 'ru';
    });
    tearDown(() => Settings.language.value = null);

    testWidgets('кнопки дня нет, пока не пройдено обучение', (tester) async {
      _prefs({Progress.kLevelKey: Daily.kUnlockLevel - 1});
      await tester.pumpWidget(const CubeTapApp());
      await tester.pumpAndSettle();
      expect(find.text('ИГРАТЬ'), findsOneWidget);
      expect(find.text('УРОВЕНЬ ДНЯ'), findsNothing);
    });

    testWidgets('после обучения — кнопка с датой; пройден — отметка и серия',
        (tester) async {
      _prefs({Progress.kLevelKey: Daily.kUnlockLevel});
      await tester.pumpWidget(const CubeTapApp());
      await tester.pumpAndSettle();
      expect(find.text('УРОВЕНЬ ДНЯ'), findsOneWidget);
      expect(find.byIcon(Icons.calendar_today_rounded), findsOneWidget);
      expect(find.byIcon(Icons.local_fire_department_rounded), findsNothing);

      final today = Daily.today();
      _prefs({
        Progress.kLevelKey: 9,
        Daily.kLastKey: today,
        Daily.kStreakKey: 4,
        Daily.kStarsKey: 3,
      });
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(const CubeTapApp());
      await tester.pumpAndSettle();
      expect(find.text('Пройден · новый завтра'), findsOneWidget);
      expect(find.byIcon(Icons.event_available_rounded), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
    });
  });
}
