// ПРЕВЬЮ ИНТЕРФЕЙСА — настоящие экраны, кнопки нажимаются по-настоящему:
// главный экран → шторка настроек → диалог сброса прогресса → HUD игры →
// включённый молоток → карточка победы. Всё в одном листе
// build/ui_preview/ui_sheet.png (+ отдельные PNG) — проверить глазами правки
// стиля (style.dart, dialogs.dart) без эмулятора.
//
// Запуск: python3 tool/run_capture.py tool/preview_ui.dart
// Другой язык интерфейса (ru по умолчанию) — в build/ui_preview/<язык>/:
//   UI_LOCALE=uz python3 tool/run_capture.py tool/preview_ui.dart
import 'dart:convert' show json;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cube/game/daily.dart';
import 'package:cube/game/skins.dart';
import 'package:cube/game/stats.dart';
import 'package:cube/game/progress.dart';
import 'package:cube/game/settings.dart';
import 'package:cube/game/sfx.dart';
import 'package:cube/game/tap_away_game.dart';
import 'package:cube/l10n/l10n.dart';
import 'package:cube/ui/achievements_screen.dart';
import 'package:cube/ui/collection_screen.dart';
import 'package:cube/ui/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'store_art.dart' show writePng;
import 'store_capture.dart';

const double _kRatio = 1.5; // снимки 648×1152

/// Кадры интерфейса с реальными паузами: prefs, анимации шторки/диалога.
Future<void> _settle(WidgetTester tester, [int frames = 24]) async {
  for (var i = 0; i < frames; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Кадры игры: движок шагает своим тикером, его CPU-кадр доезжает до вида.
Future<void> _gameFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 30));
    markEngineDirty();
    await tester.pump(const Duration(milliseconds: 33));
  }
}

void main() {
  final lang = Platform.environment['UI_LOCALE'] ?? 'ru';
  final locale = Locale(lang);
  final s = lookupAppLocalizations(locale);
  // Русский — в корень, как раньше; остальные языки — в подпапку.
  final out = lang == 'ru' ? 'build/ui_preview' : 'build/ui_preview/$lang';
  testWidgets('превью интерфейса → $out/', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = kPhone.logical;
    addTearDown(tester.view.reset);
    Sfx.muted = true;
    // Звук вкл., вибрация выкл. — в шторке видны оба состояния переключателя.
    Settings.sound.value = true;
    Settings.haptics.value = false;
    await loadAppFonts();

    // Снимаем ВЕСЬ экран — шторки и диалоги живут в оверлее навигатора, выше
    // корня экрана (storeApp кладёт свой ключ только на home).
    final screen = GlobalKey(), inner = GlobalKey();
    Widget app(Widget home) =>
        RepaintBoundary(key: screen, child: storeApp(inner, home, locale: locale));
    final shots = <(String, ui.Image)>[];
    Future<void> shot(String name) async {
      final boundary = screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      shots.add((name, await boundary.toImage(pixelRatio: _kRatio)));
    }

    await tester.runAsync(() async {
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({Progress.kLevelKey: 12});
      await tester.pumpWidget(app(const HomeScreen()));
      await _settle(tester);
      await shot('1_home');
      await tester.tap(find.byIcon(Icons.settings_rounded));
      await _settle(tester);
      await shot('2_settings');
      await tester.tap(find.text(s.resetProgress));
      await _settle(tester);
      await shot('3_reset_dialog');
      // Закрыть диалог и шторку их же кнопками (навигатор приложения живёт
      // дальше — иначе они остались бы поверх игры).
      await tester.tap(find.text(s.cancel));
      await _settle(tester);
      // Первый крестик — кнопка в шапке шторки (второй — на выключенном
      // переключателе вибрации).
      await tester.tap(find.byIcon(Icons.close_rounded).first);
      await _settle(tester);
      expect(find.text(s.settingsTitle), findsNothing);

      final TapAwayGame game = await openGame(tester, 19, app);
      await _gameFrames(tester, 6);
      await shot('4_game_hud');
      await tester.tap(find.byIcon(Icons.gavel_rounded));
      await _gameFrames(tester, 6);
      await shot('5_hammer_armed');

      final win = await openGame(tester, 1, app);
      final board = Board(1);
      for (var i = 0; i < 400 && !win.won.value; i++) {
        win.input.addLook(-0.8, 0);
        if (i % 6 == 0) board.knockOut(win, kPhone.tapZone, keepInView: false);
        win.update(1 / 30);
      }
      expect(win.won.value, isTrue);
      await _gameFrames(tester, 40); // карточка «пружиной», звёзды по очереди
      await shot('6_win');
      expect(game.hammerArmed.value, isTrue);

      // Уровень дня: HUD и карточка победы с серией (вчера пройден → 2 подряд).
      // Свой SharedPreferences: openGame обнуляет их, а серии нужен «вчера».
      final day = Daily.today();
      final daily = await openGame(tester, 1, app, dailyDay: day);
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({Daily.kLastKey: day - 1, Daily.kStreakKey: 1});
      await _gameFrames(tester, 6);
      await shot('10_daily_hud');
      final dailyBoard = Board.daily(day);
      for (var i = 0; i < 1200 && !daily.won.value; i++) {
        daily.input.addLook(-0.8, 0);
        if (i % 6 == 0) dailyBoard.knockOut(daily, kPhone.tapZone, keepInView: false);
        daily.update(1 / 30);
      }
      expect(daily.won.value, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 50)); // серия — из prefs
      await _gameFrames(tester, 40);
      await shot('11_daily_win');

      // HUD на других экранах: маленький телефон и ландшафт. Переполнение
      // раскладки в тесте — ошибка, так что это и проверка, а не только кадр.
      for (final (name, size) in const [
        ('7_small_phone', Size(360, 640)),
        ('8_landscape', Size(1280, 720)),
        ('9_small_landscape', Size(640, 360)),
      ]) {
        tester.view.physicalSize = size;
        await openGame(tester, 19, app);
        await _gameFrames(tester, 4);
        await shot(name);
      }

      // Главный экран с кнопкой дня (пройден, серия 5) на тесных экранах:
      // столбик стал выше — не налезает ли на шапку и не вылезает ли вниз.
      for (final (name, size) in const [
        ('12_home_small_phone', Size(360, 640)),
        ('13_home_small_landscape', Size(640, 360)),
      ]) {
        tester.view.physicalSize = size;
        // ignore: invalid_use_of_visible_for_testing_member
        SharedPreferences.setMockInitialValues({
          Progress.kLevelKey: 12,
          Daily.kLastKey: Daily.today(),
          Daily.kStreakKey: 5,
        });
        await tester.pumpWidget(app(HomeScreen(key: ValueKey(name))));
        await _settle(tester);
        await shot(name);
      }

      // Достижения и коллекция на «середине игры»: 40 уровней, часть на 2★,
      // ~95★ (открыта половина скинов), серия дней 5.
      tester.view.physicalSize = kPhone.logical;
      final midStars = {for (var l = 1; l <= 40; l++) '$l': l % 3 == 0 ? 2 : 3};
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({
        Progress.kLevelKey: 41,
        Progress.kStarsKey: json.encode(midStars),
        Stats.kCubesKey: 6420,
        Stats.kWinsKey: 52,
        Stats.kNoHammerKey: 31,
        Stats.kDailyWinsKey: 9,
        Daily.kBestKey: 5,
      });
      await tester.pumpWidget(app(const AchievementsScreen(key: ValueKey('ach'))));
      await _settle(tester);
      await shot('14_achievements');
      await tester.pumpWidget(app(const CollectionScreen(key: ValueKey('col'))));
      await _settle(tester);
      await shot('15_collection');

      // Скины в игре: атлас печётся при сборке темы — выбор до openGame.
      for (final (name, cube, arrow, level) in const [
        ('16_skin_neon', CubeStyle.neon, ArrowStyle.feather, 19),
        ('17_skin_pastel', CubeStyle.pastel, ArrowStyle.chevron, 33),
        ('18_skin_jelly', CubeStyle.jelly, ArrowStyle.triangle, 63),
      ]) {
        Skins.cube.value = cube;
        Skins.arrow.value = arrow;
        await openGame(tester, level, app);
        await _gameFrames(tester, 6);
        await shot(name);
      }
      Skins.resetSelection();

      // Лист 3×2 из первых шести (половина размера снимка) + отдельные PNG.
      const cw = 324.0, ch = 576.0, gap = 16.0;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawRect(const Rect.fromLTWH(0, 0, gap + 3 * (cw + gap), gap + 2 * (ch + gap)),
          Paint()..color = const Color(0xFF202124));
      for (var i = 0; i < shots.length; i++) {
        final (name, img) = shots[i];
        await writePng(img, '$out/$name.png', opaque: true);
        if (i >= 6) continue;
        c.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          Rect.fromLTWH(gap + (i % 3) * (cw + gap), gap + (i ~/ 3) * (ch + gap), cw, ch),
          Paint()..filterQuality = FilterQuality.high,
        );
      }
      final sheet = await rec.endRecording().toImage(
          (gap + 3 * (cw + gap)).toInt(), (gap + 2 * (ch + gap)).toInt());
      Directory(out).createSync(recursive: true);
      await writePng(sheet, '$out/ui_sheet.png');
      await tester.pumpWidget(const SizedBox());
    });
  }, timeout: const Timeout(Duration(minutes: 10)));
}
