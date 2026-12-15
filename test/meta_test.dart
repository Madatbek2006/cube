// Мета-прогрессия: статистика, достижения, коллекция скинов, просьба об
// оценке и полный сброс — плюс экраны достижений и коллекции.
import 'package:cube/game/achievements.dart';
import 'package:cube/game/daily.dart';
import 'package:cube/game/music.dart';
import 'package:cube/game/progress.dart';
import 'package:cube/game/review.dart';
import 'package:cube/game/settings.dart';
import 'package:cube/game/sfx.dart';
import 'package:cube/game/skins.dart';
import 'package:cube/game/stats.dart';
import 'package:cube/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _prefs([Map<String, Object> values = const {}]) =>
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues(values);

/// JSON лучших звёзд по уровням, как его пишет игра.
String _stars(Map<int, int> m) =>
    '{${m.entries.map((e) => '"${e.key}":${e.value}').join(',')}}';

void main() {
  group('статистика', () {
    test('сводка выводится из звёзд: 3★, доля, безупречная глава', () {
      final chapter1 = {for (var l = 1; l <= 15; l++) l: 3};
      final s = StatsSnapshot.from(starsByLevel: {...chapter1, 16: 2, 17: 1});
      expect(s.levelsPassed, 17);
      expect(s.totalStars, 45 + 3);
      expect(s.perfectLevels, 15);
      expect(s.perfectChapters, 1);
      expect(s.perfectShare, closeTo(15 / 17, 1e-9));

      final holey = StatsSnapshot.from(starsByLevel: {...chapter1, 7: 2});
      expect(holey.perfectChapters, 0, reason: 'один уровень на 2★ — не безупречно');
      expect(StatsSnapshot.from(starsByLevel: {}).perfectShare, 0);
    });

    test('победы копятся в счётчиках', () async {
      _prefs();
      await Stats.recordWin(cubes: 40, usedHammer: false, daily: false);
      await Stats.recordWin(cubes: 60, usedHammer: true, daily: true);
      final s = await Stats.snapshot();
      expect((s.cubes, s.wins, s.noHammerWins, s.dailyWins), (100, 2, 1, 1));
    });
  });

  group('достижения', () {
    test('открываются по статистике и сообщаются один раз', () async {
      _prefs({Progress.kStarsKey: _stars({for (var l = 1; l <= 12; l++) l: 3})});
      final first = await Achievements.check();
      expect(
        first.map((a) => a.id),
        containsAll(['first_win', 'levels_10', 'perfect_10']),
      );
      expect(first.map((a) => a.id), isNot(contains('levels_30')));
      expect(await Achievements.check(), isEmpty, reason: 'второй раз — не новое');
    });

    test('серия дня берётся из рекорда, а не текущей', () async {
      _prefs({Daily.kBestKey: 7, Daily.kStreakKey: 1});
      final ids = (await Achievements.check()).map((a) => a.id);
      expect(ids, containsAll(['streak_3', 'streak_7']));
      expect(ids, isNot(contains('streak_30')));
    });

    test('у каждого достижения уникальный id и положительная цель', () {
      expect(kAchievements.map((a) => a.id).toSet().length, kAchievements.length);
      expect(kAchievements.every((a) => a.target > 0), isTrue);
    });
  });

  group('коллекция', () {
    setUp(() {
      _prefs();
      Skins.resetSelection();
    });

    test('скины открываются по сумме звёзд, базовые — сразу', () {
      expect(unlockedSkinCount(0), 3);
      expect(unlockedSkinCount(10), 4);
      // Скин события звёздами не открывается — только новогодними днями.
      expect(unlockedSkinCount(10000), kSkins.length - 1);
      expect(unlockedSkinCount(10000, festiveSolved: 3), kSkins.length);
      for (final c in SkinCategory.values) {
        final first = kSkins.firstWhere((s) => s.category == c);
        expect(first.stars, 0, reason: 'в $c базовый скин бесплатный');
      }
    });

    test('выбор сохраняется и читается при старте', () async {
      await Skins.select(const SkinItem(SkinCategory.cube, 2, 110));
      await Skins.select(const SkinItem(SkinCategory.shards, 3, 180));
      Skins.resetSelection();
      await Skins.load();
      expect(Skins.cube.value, CubeStyle.neon);
      expect(Skins.shards.value, ShardStyle.confetti);
      expect(Skins.arrow.value, ArrowStyle.classic);
    });
  });

  test('полный сброс стирает статистику, достижения и скины', () async {
    _prefs({Progress.kStarsKey: _stars({1: 3})});
    await Stats.recordWin(cubes: 8, usedHammer: false, daily: false);
    await Achievements.check();
    await Skins.select(const SkinItem(SkinCategory.arrow, 1, 10));
    await Progress.reset();
    final s = await Stats.snapshot();
    expect((s.levelsPassed, s.cubes, s.wins), (0, 0, 0));
    expect(Skins.arrow.value, ArrowStyle.classic);
    final p = await SharedPreferences.getInstance();
    expect(p.getStringList(Achievements.kUnlockedKey), isNull);
    expect(p.getInt(Skins.kArrowKey), isNull);
  });

  test('оценку просим только после 3★ с 10-го уровня', () {
    expect(ReviewPrompt.isGoodMoment(level: 9, stars: 3), isFalse);
    expect(ReviewPrompt.isGoodMoment(level: 10, stars: 2), isFalse);
    expect(ReviewPrompt.isGoodMoment(level: 10, stars: 3), isTrue);
  });

  test('музыка до init — пустые вызовы', () {
    expect(() => Music.play('night'), returnsNormally);
  });

  group('экраны', () {
    setUp(() {
      Sfx.muted = true;
      Settings.haptics.value = false;
      Settings.language.value = 'ru';
      Skins.resetSelection();
    });
    tearDown(() => Settings.language.value = null);

    testWidgets('достижения: сводка и список с прогрессом', (tester) async {
      _prefs({
        Progress.kLevelKey: 13,
        Progress.kStarsKey: _stars({for (var l = 1; l <= 12; l++) l: 3}),
        Stats.kCubesKey: 1234,
      });
      await tester.pumpWidget(const CubeTapApp());
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.emoji_events_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Статистика'), findsOneWidget);
      expect(find.text('Первый шаг'), findsOneWidget);
      expect(find.text('уровней пройдено'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget); // все 12 — на 3★
      // Закрытое достижение показывает прогресс к цели.
      await tester.scrollUntilVisible(find.text('Кубопад'), 300);
      // Разряды в русском формате — неразрывным пробелом.
      expect(find.text('1\u00a0234 / 10\u00a0000'), findsOneWidget);
    });

    testWidgets('коллекция: точка «новое», выбор открытого, замок на закрытом',
        (tester) async {
      _prefs({Progress.kLevelKey: 13, Progress.kStarsKey: _stars({1: 3, 2: 3, 3: 3, 4: 3})});
      await tester.pumpWidget(const CubeTapApp());
      await tester.pumpAndSettle();
      // 12★ — открыты «Галочки» (10★), в коллекции ещё не были: точка горит.
      final dot = find.descendant(
        of: find.ancestor(of: find.byIcon(Icons.palette_rounded), matching: find.byType(Stack)),
        matching: find.byWidgetPredicate(
          (w) => w is Container && w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).shape == BoxShape.circle,
        ),
      );
      expect(dot, findsOneWidget);

      await tester.tap(find.byIcon(Icons.palette_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Коллекция'), findsOneWidget);
      await tester.tap(find.text('Галочки'));
      await tester.pumpAndSettle();
      expect(Skins.arrow.value, ArrowStyle.chevron);
      await tester.tap(find.text('Неон'));
      await tester.pumpAndSettle();
      expect(Skins.cube.value, CubeStyle.classic, reason: 'неон закрыт (110★)');

      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(dot, findsNothing, reason: 'новинки увидены');
    });
  });
}
