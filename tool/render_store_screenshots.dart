// СКРИНШОТЫ МАГАЗИНА — НАСТОЯЩИЕ экраны игры, снятые в widget-тесте, без
// эмулятора: GameScreen и LevelMapScreen рисуют себя тем же кодом, что в
// приложении; 3D — движок tiny3d в полном разрешении кадра. Два набора:
//   • телефон — store/screenshots/, 1080×1920;
//   • Google Play Games на ПК — store/screenshots_pc/, 1920×1080:
//     горизонтальная раскладка игры, рельсы HUD по бокам.
// Кадры в обоих наборах:
//   01        — уровень 1: на телефоне с подсказкой-обучением, на ПК — после
//               «толчка» (подсказка там про палец, куб остаётся целым);
//   02        — карта уровней: дорожка, звёзды пройденных, текущий уровень;
//   03 и далее — по уровню из каждой главы-мира (своё небо-360 и палитра):
//               несколько кубиков уже выбиты, последний ещё в полёте.
// Устройства, модель доски и тапы «пальцем» — store_capture.dart.
// PNG — 24-битный RGB без альфы, как требует Google Play.
//
// Запуск: python3 tool/build_store_screenshots.py — временно снимает конфликт
// имён TapAwayGame.theme / Engine3D.theme (tiny3d_compat.py) и
// восстанавливает исходники игры после рендера.
import 'dart:convert';

import 'package:cube/game/progress.dart';
import 'package:cube/game/settings.dart';
import 'package:cube/game/sfx.dart';
import 'package:cube/game/tap_away_game.dart';
import 'package:cube/ui/level_map_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'store_art.dart' show writePng;
import 'store_capture.dart';

/// Наборы: устройство и папка.
const _kSets = [
  (kPhone, 'store/screenshots'),
  (kPc, 'store/screenshots_pc'),
];

/// Кадр игры: (имя файла, уровень, сколько кубиков выбить, поворот камеры —
/// сдвиг «пальца» в пикселях за кадр, кадров поворота).
const _kGameShots = [
  ('03_mint_level19', 19, 5, -9.0, 10),
  ('04_sunset_level33', 33, 3, 8.0, 8), // каркас тонкий — не ломать силуэт
  ('05_dusk_level48', 48, 5, -8.0, 8),
  ('06_night_level63', 63, 6, 0.0, 0),
  ('07_aurora_level90', 90, 5, 9.0, 8),
];

/// Кадров полёта последнего кубика до снимка; с тремя кадрами [_present] это
/// ~0.3 с, по закону полёта CubeEntity (6t + 24t²) — около 4 клеток пути
/// (столько и проверяет Board.pick с keepInView).
const int _kFlightFrames = 6;

/// Тикеры всего дерева: выключены, пока игру шагаем вручную, и включаются
/// перед снимком — догнать анимации интерфейса.
final ValueNotifier<bool> _tickers = ValueNotifier(false);

Widget _app(GlobalKey key, Widget home) => storeApp(key, home, tickers: _tickers);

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

/// Снимок игры: при желании повернуть фигуру, «толкнуть» запертый кубик
/// ([bump] — гасит подсказку-обучение, доска цела), выбить [knock] кубиков
/// (последний оставить в полёте) и снять.
Future<void> _gameShot(WidgetTester tester, GlobalKey key, StoreDevice device,
    String dir, String name, int level,
    {int knock = 0, bool bump = false, double lookX = 0, int lookFrames = 0}) async {
  _tickers.value = false;
  final game = await openGame(tester, level, (screen) => _app(key, screen));
  game.renderer3d.setTargetHeight(480); // ходы считаем на дешёвом кадре
  advance(game, 2);
  for (var i = 0; i < lookFrames; i++) {
    game.input.addLook(lookX, 0);
    game.update(1 / 30);
  }
  advance(game, 30); // инерция поворота гаснет

  final board = Board(level);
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

/// Карта уровней: игрок на [current], пройденные — со звёздами.
Future<void> _mapShot(WidgetTester tester, GlobalKey key, StoreDevice device,
    String dir, String name, int current) async {
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({
    Progress.kLevelKey: current,
    Progress.kStarsKey: jsonEncode({
      for (var l = 1; l < current; l++) '$l': l % 4 == 2 ? 2 : 3,
    }),
  });
  _tickers.value = false;
  await tester.pumpWidget(_app(key, const LevelMapScreen()));
  for (var i = 0; i < 3; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await _capture(key, device, dir, name);
}

void main() {
  testWidgets('скриншоты магазина: телефон и ПК', (tester) async {
    // Физический размер = логический (плотность 1): детализацию даёт
    // pixelRatio снимка, а 3D рендерится сразу в высоту файла.
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Тихий захват: звук не играет, предзагрузку плееров снимает
    // tiny3d_compat.py (у плееров в тесте нет платформы).
    Sfx.muted = true;
    Settings.sound.value = false;
    Settings.haptics.value = false;
    await loadAppFonts();

    await tester.runAsync(() async {
      final key = GlobalKey();
      for (final (device, dir) in _kSets) {
        tester.view.physicalSize = device.logical;
        // Подсказка-обучение видна, пока не было ни одного тапа.
        await _gameShot(tester, key, device, dir, '01_level1', 1,
            bump: !device.tutorial);
        await _mapShot(tester, key, device, dir, '02_level_map', 18);
        for (final (name, level, knock, lookX, lookFrames) in _kGameShots) {
          await _gameShot(tester, key, device, dir, name, level,
              knock: knock, lookX: lookX, lookFrames: lookFrames);
        }
      }
      await tester.pumpWidget(const SizedBox());
    });
  }, timeout: const Timeout(Duration(minutes: 20)));
}
