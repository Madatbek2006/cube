// ПРЕВЬЮ НОВОГОДНЕГО СОБЫТИЯ — настоящие экраны в дни события: главный экран
// со снегом и праздничной кнопкой дня, шесть праздничных фигур дня в зимнем
// мире, карточка победы с кнопкой «Напомнить завтра», настройки с
// переключателем напоминаний, коллекция со скином «Иней» (закрыт и открыт) и
// кубики в этом скине. Плюс обычный день — проверить, что вне события всё как
// было. Отдельные PNG и лист build/new_year_preview[/<язык>]/sheet.png.
//
// Запуск: python3 tool/run_capture.py tool/preview_new_year.dart
// Другой язык: UI_LOCALE=en python3 tool/run_capture.py tool/preview_new_year.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cube/game/chapters.dart';
import 'package:cube/game/daily.dart';
import 'package:cube/game/new_year.dart';
import 'package:cube/game/progress.dart';
import 'package:cube/game/settings.dart';
import 'package:cube/game/sfx.dart';
import 'package:cube/game/skins.dart';
import 'package:cube/game/sky_environment.dart';
import 'package:cube/l10n/l10n.dart';
import 'package:cube/ui/collection_screen.dart';
import 'package:cube/ui/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'store_art.dart' show writePng;
import 'store_capture.dart';

const double _kRatio = 1.5; // снимки 648×1152

int _day(int m, int d) => Daily.dayOf(DateTime(m == 1 ? 2027 : 2026, m, d));

Future<void> _settle(WidgetTester tester, [int frames = 24]) async {
  for (var i = 0; i < frames; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _gameFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 30));
    markEngineDirty();
    await tester.pump(const Duration(milliseconds: 33));
  }
}

void _prefs(Map<String, Object> values) =>
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues(values);

void main() {
  final lang = Platform.environment['UI_LOCALE'] ?? 'ru';
  final locale = Locale(lang);
  final s = lookupAppLocalizations(locale);
  final out = lang == 'ru' ? 'build/new_year_preview' : 'build/new_year_preview/$lang';
  testWidgets('превью новогоднего события → $out/', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = kPhone.logical;
    addTearDown(tester.view.reset);
    Sfx.muted = true;
    Settings.sound.value = true;
    Settings.haptics.value = false;
    Settings.reminders.value = null; // ещё не выбирали — на победе есть кнопка
    await loadAppFonts();

    final screen = GlobalKey(), inner = GlobalKey();
    Widget app(Widget home) =>
        RepaintBoundary(key: screen, child: storeApp(inner, home, locale: locale));
    final shots = <(String, ui.Image)>[];
    Future<void> shot(String name) async {
      final boundary = screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      shots.add((name, await boundary.toImage(pixelRatio: _kRatio)));
    }

    final christmas = _day(12, 25);
    await tester.runAsync(() async {
      await SkyEnvironment.load(kThemeWinter.skyAsset);

      // 1) Главный экран 25 декабря: снег, красная кнопка дня, серия 4 со вчера.
      Daily.debugToday = christmas;
      _prefs({
        Progress.kLevelKey: 12,
        Daily.kLastKey: christmas - 1,
        Daily.kStreakKey: 4,
      });
      await tester.pumpWidget(app(const HomeScreen(key: ValueKey('home'))));
      await _settle(tester);
      await shot('01_home_event');

      // 2) Настройки с переключателем напоминаний.
      await tester.tap(find.byIcon(Icons.settings_rounded));
      await _settle(tester);
      await shot('02_settings');
      await tester.tap(find.byIcon(Icons.close_rounded).first);
      await _settle(tester);

      // 3) Шесть праздничных фигур — по дню на каждую.
      for (final (name, m, d) in const [
        ('03_tree', 12, 25),
        ('04_gift', 12, 20),
        ('05_snowman', 12, 21),
        ('06_bauble', 12, 22),
        ('07_snowflake', 12, 23),
        ('08_candy', 12, 24),
      ]) {
        final day = _day(m, d);
        Daily.debugToday = day;
        await openGame(tester, 1, app, dailyDay: day);
        await _gameFrames(tester, 8);
        await shot(name);
      }

      // 4) Победа новогоднего дня: серия растёт до 5, кнопка «Напомнить завтра».
      Daily.debugToday = christmas;
      final win = await openGame(tester, 1, app, dailyDay: christmas);
      _prefs({Daily.kLastKey: christmas - 1, Daily.kStreakKey: 4});
      final board = Board.daily(christmas);
      for (var i = 0; i < 1500 && !win.won.value; i++) {
        win.input.addLook(-0.8, 0);
        if (i % 6 == 0) board.knockOut(win, kPhone.tapZone, keepInView: false);
        win.update(1 / 30);
      }
      expect(win.won.value, isTrue);
      await _gameFrames(tester, 40);
      expect(find.text(s.remindTomorrow), findsOneWidget);
      await shot('09_daily_win');

      // 5) Коллекция в событие: «Иней» закрыт (1 из 3), потом открыт и выбран.
      _prefs({Progress.kLevelKey: 30, NewYear.kSolvedKey: 1});
      await tester.pumpWidget(app(const CollectionScreen(key: ValueKey('c1'))));
      await _settle(tester);
      await shot('10_collection_locked');
      _prefs({Progress.kLevelKey: 30, NewYear.kSolvedKey: 3});
      Skins.cube.value = CubeStyle.frost;
      await tester.pumpWidget(app(const CollectionScreen(key: ValueKey('c2'))));
      await _settle(tester);
      // Пятая карточка кубиков — третий ряд: прокрутить, чтобы он встал в кадр.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await _settle(tester, 6);
      await shot('11_collection_frost');

      // 6) Кубики в «Инее» — обычный уровень и новогодняя фигура.
      Daily.debugToday = _day(11, 19);
      await openGame(tester, 19, app);
      await _gameFrames(tester, 6);
      await shot('12_frost_level19');
      Daily.debugToday = christmas;
      await openGame(tester, 1, app, dailyDay: _day(12, 21));
      await _gameFrames(tester, 6);
      await shot('13_frost_snowman');
      Skins.resetSelection();

      // 7) Обычный день: снега нет, кнопка дня оранжевая.
      Daily.debugToday = _day(11, 19);
      _prefs({Progress.kLevelKey: 12});
      await tester.pumpWidget(app(const HomeScreen(key: ValueKey('plain'))));
      await _settle(tester);
      await shot('14_home_plain');

      // Лист 5×3 (треть размера снимка) + отдельные PNG.
      const cw = 216.0, ch = 384.0, gap = 12.0, cols = 5;
      final rows = (shots.length + cols - 1) ~/ cols;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      final w = gap + cols * (cw + gap), h = gap + rows * (ch + gap);
      c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF202124));
      for (var i = 0; i < shots.length; i++) {
        final (name, img) = shots[i];
        await writePng(img, '$out/$name.png', opaque: true);
        c.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          Rect.fromLTWH(gap + (i % cols) * (cw + gap), gap + (i ~/ cols) * (ch + gap), cw, ch),
          Paint()..filterQuality = FilterQuality.high,
        );
      }
      final sheet = await rec.endRecording().toImage(w.toInt(), h.toInt());
      await writePng(sheet, '$out/sheet.png');
      await tester.pumpWidget(const SizedBox());
      Daily.debugToday = null;
    });
  }, timeout: const Timeout(Duration(minutes: 10)));
}
