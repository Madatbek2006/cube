// ГЕНЕРАТОР БАННЕРА для магазина (feature graphic Google Play, 1024×500) — в
// одном стиле с карточкой ПК (render_pc_card.dart), общий стиль в
// store_art.dart:
//   • небо — дневная 360°-панорама игры, полоса над облачным морем;
//   • слева надпись CUBEWAY-«наклейка» и слоган в белой «пилюле», как HUD игры;
//   • справа герой — фигура уровня 1 (как иконка), из неё «вылетают» кубики
//     со шлейфами — механика игры одним кадром.
// Google Play принимает feature graphic только JPEG или 24-битным PNG без
// альфа-канала — пишем RGB.
//
// Выход: store/feature_graphic_1024x500.png
// Запуск: flutter test tool/render_store_banner.dart
import 'dart:ui' as ui;

import 'package:cube/game/cube_visuals.dart';
import 'package:cube/game/directions.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'store_art.dart';

const int _kW = 1024, _kH = 500;

Future<ui.Image> _buildBanner({
  required ui.Image sky,
  required ui.Image hero,
  required List<ui.Image> singles,
}) async {
  const w = 1024.0, h = 500.0;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));

  // Небо игры: панорама 2048×1024 → полоса с облачным морем внизу.
  c.drawImageRect(
    sky,
    const Rect.fromLTWH(120, 110, 1260, 615),
    const Rect.fromLTWH(0, 0, w, h),
    Paint()..filterQuality = FilterQuality.high,
  );
  // Мягкое сияние за надписью.
  c.drawCircle(
    const Offset(300, 230),
    430,
    Paint()
      ..shader = ui.Gradient.radial(const Offset(300, 230), 430,
          [const Color(0x59FFFFFF), const Color(0x00FFFFFF)]),
  );

  // Кубики «вылетают» из героя: шлейф смотрит назад, на героя.
  // (индекс картинки, центр, высота, поворот, курс шлейфа)
  const flyers = [
    (0, Offset(566, 74), 78.0, 16.0, 38.0),
    (1, Offset(536, 434), 84.0, -14.0, -34.0),
    (2, Offset(972, 64), 58.0, 12.0, 136.0),
    (3, Offset(966, 446), 62.0, -10.0, -132.0),
  ];
  for (final (_, at, size, _, course) in flyers) {
    flyerTrail(c, at, size, course);
  }
  drawCentered(c, hero, 800, 252, 392);
  for (final (i, at, size, deg, _) in flyers) {
    drawCentered(c, singles[i], at.dx, at.dy, size, deg);
  }

  // Левая колонка: надпись + слоган, по вертикали — по центру героя.
  const left = 58.0, wordW = 476.0, gap = 30.0;
  final size = wordW / wordWidthPerSize();
  final wordH = size * kWordHeightPerSize;
  const pillH = 30 * 1.2 * 2 + 16 * 2; // две строки слогана + поля
  final top = 252 - (wordH + gap + pillH) / 2;
  paintWordmark(c, size, Offset(left, top));
  TaglinePill('Тапай по стрелкам —\nвыбей все кубики!')
      .paint(c, Offset(left, top + wordH + gap));

  // Лёгкая виньетка — глубина и фокус к центру.
  c.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()
      ..shader = ui.Gradient.radial(const Offset(w / 2, h / 2), 640,
          [const Color(0x00102A47), const Color(0x30102A47)], [0.6, 1.0]),
  );
  return rec.endRecording().toImage(_kW, _kH);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('баннер магазина 1024×500 → store/', () async {
    await loadStoreFonts();
    final materials = await buildCubeMaterials();
    final banner = await _buildBanner(
      sky: await loadSky(),
      // Герой — фигура уровня 1 (как иконка приложения и логотип ПК).
      hero: await matte(levelScene(1, materials), 1600),
      singles: [
        for (final (color, dir) in const [
          (4, Dir6.yPlus), // голубой
          (6, Dir6.xPlus), // розовый
          (2, Dir6.yPlus), // жёлтый
          (3, Dir6.zPlus), // зелёный
        ])
          await matte(singleScene(materials[color], dir), 400),
      ],
    );
    await writePng(banner, 'store/feature_graphic_1024x500.png', opaque: true);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
