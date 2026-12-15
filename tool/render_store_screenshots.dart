// СКРИНШОТЫ МАГАЗИНА — НАСТОЯЩИЕ экраны игры, снятые в widget-тесте, без
// эмулятора: GameScreen, LevelMapScreen и страницы меню рисуют себя тем же
// кодом, что в приложении; 3D — движок tiny3d в полном разрешении кадра.
// Два набора на каждый язык страницы магазина (ru/en/uz):
//   • телефон — store/screenshots/<язык>/, 1080×1920;
//   • Google Play Games на ПК — store/screenshots_pc/<язык>/, 1920×1080:
//     горизонтальная раскладка игры, рельсы HUD по бокам.
// Кадры (Google Play берёт до 8 на тип устройства):
//   01 — уровень 1: на телефоне с подсказкой-обучением, на ПК — после
//        «толчка» (подсказка там про палец, куб остаётся целым);
//   02 — карта уровней: дорожка, звёзды пройденных, текущий уровень;
//   03, 05, 07 — по уровню из главы-мира (своё небо-360 и палитра):
//        несколько кубиков уже выбиты, последний ещё в полёте;
//   04 — уровень дня (его фигура и мир меняются каждый день);
//   06 — достижения со статистикой, 08 — коллекция скинов: «середина игры».
// Устройства, модель доски и тапы «пальцем» — store_capture.dart.
// PNG — 24-битный RGB без альфы, как требует Google Play.
//
// Запуск: python3 tool/build_store_screenshots.py — временно снимает конфликт
// имён TapAwayGame.theme / Engine3D.theme (tiny3d_compat.py) и
// восстанавливает исходники игры после рендера. Только часть языков:
//   STORE_LOCALES=en,uz python3 tool/build_store_screenshots.py
import 'dart:convert';
import 'dart:io';

import 'package:cube/game/daily.dart';
import 'package:cube/game/progress.dart';
import 'package:cube/game/settings.dart';
import 'package:cube/game/sfx.dart';
import 'package:cube/game/skins.dart';
import 'package:cube/game/stats.dart';
import 'package:cube/game/tap_away_game.dart';
import 'package:cube/ui/achievements_screen.dart';
import 'package:cube/ui/collection_screen.dart';
import 'package:cube/ui/level_map_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'store_art.dart' show writePng;
import 'store_capture.dart';

/// Наборы: устройство и корневая папка (язык — подпапка).
const _kSets = [
  (kPhone, 'store/screenshots'),
  (kPc, 'store/screenshots_pc'),
];

/// Кадр игры: (имя файла, уровень, сколько кубиков выбить, поворот камеры —
/// сдвиг «пальца» в пикселях за кадр, кадров поворота).
const _kGameShots = [
  ('03_mint_level19', 19, 5, -9.0, 10),
  ('05_night_level63', 63, 6, 0.0, 0),
  ('07_aurora_level90', 90, 5, 9.0, 8),
];

/// День уровня дня на снимке — 2027-01-16: мир «закат» (day % 6 == 2), фигура
/// — октаэдр (силуэт-ромб узнаётся сразу, в остальных кадрах таких нет).
/// Закатного уровня среди [_kGameShots] нет — так в наборе разные миры.
const int _kDailyDay = 20834;

/// Уровень главы «закат» — прогреть её небо до открытия уровня дня.
const int _kDailySkyLevel = 33;

/// Кадров полёта последнего кубика до снимка; с тремя кадрами [_present] это
/// ~0.3 с, по закону полёта CubeEntity (6t + 24t²) — около 4 клеток пути
/// (столько и проверяет Board.pick с keepInView).
const int _kFlightFrames = 6;

/// Тикеры всего дерева: выключены, пока игру шагаем вручную, и включаются
/// перед снимком — догнать анимации интерфейса.
final ValueNotifier<bool> _tickers = ValueNotifier(false);

/// Показать текущий кадр движка: CPU-кадр уходит в ui.Image на реальном
/// event loop, затем перерисовываем вид.
Future<void> _present(WidgetTester tester, TapAwayGame game) async {
  for (var i = 0; i < 3; i++) {
    game.update(1 / 30);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    markEngineDirty();
    await tester.pump(const Duration(milliseconds: 33));
  }
}

Future<void> _capture(GlobalKey key, StoreDevice device, String dir, String name) async {
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: device.pixelRatio);
  await writePng(image, '$dir/$name.png', opaque: true);
  image.dispose();
}

/// Тикеры на два кадра: первый запускает анимации интерфейса (полоса
/// прогресса, угасание подсказки), второй доводит их до конца. Пока тикеры
/// включены, движок шагает и сам — поэтому зовём это ДО последнего хода.
Future<void> _catchUpHud(WidgetTester tester) async {
  _tickers.value = true;
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  _tickers.value = false;
  await tester.pump();
}

/// Съёмка одного языка: ключ корня, язык и обёртка приложения.
class _Shooter {
  _Shooter(this.tester, this.locale);

  final WidgetTester tester;
  final Locale locale;
  final GlobalKey key = GlobalKey();

  Widget app(Widget home) => storeApp(key, home, tickers: _tickers, locale: locale);

  /// Снимок игры: при желании повернуть фигуру, «толкнуть» запертый кубик
  /// ([bump] — гасит подсказку-обучение, доска цела), выбить [knock] кубиков
  /// (последний оставить в полёте) и снять. [dailyDay] — уровень дня.
  Future<void> game(StoreDevice device, String dir, String name, int level,
      {int knock = 0,
      bool bump = false,
      double lookX = 0,
      int lookFrames = 0,
      int? dailyDay}) async {
    _tickers.value = false;
    final game = await openGame(tester, level, app, dailyDay: dailyDay);
    game.renderer3d.setTargetHeight(480); // ходы считаем на дешёвом кадре
    advance(game, 2);
    for (var i = 0; i < lookFrames; i++) {
      game.input.addLook(lookX, 0);
      game.update(1 / 30);
    }
    advance(game, 30); // инерция поворота гаснет

    final board = dailyDay == null ? Board(level) : Board.daily(dailyDay);
    if (bump) {
      final (cell, at) = board.pickBumped(game, device.tapZone)!;
      tapAt(game, at);
      expect(game.taps.value, 1, reason: 'уровень $level: толчок кубика $cell');
      advance(game, 30); // толчок затухает
    }
    for (var k = 0; k < knock; k++) {
      final last = k == knock - 1;
      if (last) await _catchUpHud(tester); // полоса отстанет на один кубик — незаметно
      if (!board.knockOut(game, device.tapZone, keepInView: last)) break;
      if (!last) advance(game, 40); // прежние кубики улетают из кадра
    }
    if (knock == 0) await _catchUpHud(tester);

    game.renderer3d.setTargetHeight(device.frameHeight);
    // Статичную сцену игра не перерисовывает — без этого в кадре остался бы
    // дешёвый кадр 480p, растянутый на весь экран.
    game.keepAlive(1.0);
    advance(game, knock > 0 ? _kFlightFrames : 1);
    await _present(tester, game);
    await _capture(key, device, dir, name);
  }

  /// Экран без 3D ([screen]) поверх сохранения [prefs]: тикеры включены,
  /// пара десятков кадров с реальными паузами — prefs читаются асинхронно.
  Future<void> page(StoreDevice device, String dir, String name, Widget screen,
      Map<String, Object> prefs) async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues(prefs);
    _tickers.value = true;
    await tester.pumpWidget(app(screen));
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await _capture(key, device, dir, name);
    _tickers.value = false;
  }
}

/// Карта уровней: игрок на [current], пройденные — со звёздами.
Map<String, Object> _mapPrefs(int current) => {
      Progress.kLevelKey: current,
      Progress.kStarsKey: jsonEncode({
        for (var l = 1; l < current; l++) '$l': l % 4 == 2 ? 2 : 3,
      }),
    };

/// «Середина игры» для достижений и коллекции: 45 уровней, часть на 2★ —
/// 127★: открыта большая часть скинов, но не все (замки видны), достижения
/// — половина с хвостиком.
final Map<String, Object> _midGame = {
  Progress.kLevelKey: 46,
  Progress.kStarsKey: jsonEncode({
    for (var l = 1; l <= 45; l++) '$l': l % 6 == 4 ? 2 : 3,
  }),
  Stats.kCubesKey: 7385,
  Stats.kWinsKey: 58,
  Stats.kNoHammerKey: 33,
  Stats.kDailyWinsKey: 11,
  Daily.kBestKey: 9,
};

void main() {
  final locales = (Platform.environment['STORE_LOCALES'] ?? 'ru,en,uz')
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty);

  testWidgets('скриншоты магазина: телефон и ПК, языки $locales', (tester) async {
    // Физический размер = логический (плотность 1): детализацию даёт
    // pixelRatio снимка, а 3D рендерится сразу в высоту файла.
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Тихий захват: звук не играет, предзагрузку плееров снимает
    // tiny3d_compat.py (у плееров в тесте нет платформы).
    Sfx.muted = true;
    // Обычный день (не новогоднее событие): в декабре коллекция показала бы
    // скин события и подсказку про него — набор должен быть одинаковым всегда.
    Daily.debugToday = 20776;
    Settings.sound.value = false;
    Settings.haptics.value = false;
    await loadAppFonts();

    await tester.runAsync(() async {
      for (final lang in locales) {
        final shoot = _Shooter(tester, Locale(lang));
        for (final (device, root) in _kSets) {
          final dir = '$root/$lang';
          tester.view.physicalSize = device.logical;
          Skins.resetSelection();
          // Подсказка-обучение видна, пока не было ни одного тапа.
          await shoot.game(device, dir, '01_level1', 1, bump: !device.tutorial);
          await shoot.page(device, dir, '02_level_map', const LevelMapScreen(), _mapPrefs(18));
          final (n3, l3, k3, x3, f3) = _kGameShots[0];
          await shoot.game(device, dir, n3, l3, knock: k3, lookX: x3, lookFrames: f3);
          await shoot.game(device, dir, '04_daily', _kDailySkyLevel,
              knock: 4, lookX: 7, lookFrames: 6, dailyDay: _kDailyDay);
          final (n5, l5, k5, x5, f5) = _kGameShots[1];
          await shoot.game(device, dir, n5, l5, knock: k5, lookX: x5, lookFrames: f5);
          await shoot.page(device, dir, '06_achievements',
              const AchievementsScreen(key: ValueKey('ach')), _midGame);
          final (n7, l7, k7, x7, f7) = _kGameShots[2];
          await shoot.game(device, dir, n7, l7, knock: k7, lookX: x7, lookFrames: f7);
          // Выбранный набор виден рамкой и на превью соседних категорий.
          Skins.cube.value = CubeStyle.neon;
          Skins.arrow.value = ArrowStyle.triangle;
          Skins.shards.value = ShardStyle.sparkle;
          await shoot.page(device, dir, '08_collection',
              const CollectionScreen(key: ValueKey('col')), _midGame);
          Skins.resetSelection();
        }
      }
      await tester.pumpWidget(const SizedBox());
    });
  }, timeout: const Timeout(Duration(minutes: 60)));
}
