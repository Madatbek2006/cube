// ГЕНЕРАТОР КАРТОЧКИ Google Play Games на ПК. Консоль принимает два ассета
// только ВМЕСТЕ (Grow > Store presence > Main store listing):
//   • store/pc_logo_600x400.png — логотип: куб уровня 1 (как иконка) над
//     надписью CUBEWAY, прозрачный фон, ровно 600×400. Google кладёт его ПО
//     ЦЕНТРУ поверх фона карточки, поэтому надпись — «наклейка» с тёмной
//     обводкой и объёмом: читается на любом фоне;
//   • store/pc_feature_graphic_1920x1080.png — фон карточки 16:9 БЕЗ текста
//     (требование Google): небо игры, фигуры уровней по краям, вылетающие
//     кубики. Центр оставлен спокойным — туда ляжет логотип.
// Плюс build/store_preview/pc_card_preview.png — карточка в сборе, только для
// проверки глазами (в консоль не загружать).
//
// Общий стиль (рендер кубов, шлейфы, надпись, небо) — в store_art.dart, тот же
// у баннера телефона (render_store_banner.dart).
//
// Запуск: flutter test tool/render_pc_card.dart
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cube/game/cube_visuals.dart';
import 'package:cube/game/directions.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'store_art.dart';

/// Логотип 600×400: куб над надписью, лок-ап по центру, фон прозрачный.
/// Поля такие, что даже хвост тени не касается краёв: обрезанная тень на
/// карточке читалась бы как прямой срез.
Future<ui.Image> _buildLogo(ui.Image cube) async {
  const w = 600.0, h = 400.0, pad = 8.0;
  // Хвост тени за силуэтом: сбоку ~0.02 + 3σ кегля, снизу ещё сдвиг 0.05.
  const sideTail = 0.02 + 3 * kShadowBlur, bottomTail = 0.07 + 3 * kShadowBlur;
  final size = (w - 2 * pad) / (wordWidthPerSize() + 2 * sideTail);
  final wordH = size * kWordHeightPerSize;
  final shadow = size * bottomTail;
  final overlap = size * 0.2; // нижняя вершина куба уходит за буквы
  final cubeH = math.min(wordH * 2.3, h - 2 * pad - wordH - shadow + overlap);
  final total = cubeH - overlap + wordH + shadow;
  final top = (h - total) / 2;
  final wordTop = top + cubeH - overlap;

  final rec = ui.PictureRecorder();
  final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
  drawCentered(c, cube, w / 2, top + cubeH / 2, cubeH);
  paintWordmark(c, size, Offset(pad + size * sideTail, wordTop));
  return rec.endRecording().toImage(w.toInt(), h.toInt());
}

/// Фон карточки 1920×1080 без текста: небо игры, фигуры по краям, кубики
/// «вылетают» наружу; центр спокойный — под логотип.
Future<ui.Image> _buildCover({
  required ui.Image sky,
  required ui.Image left,
  required ui.Image right,
  required List<ui.Image> singles,
}) async {
  const w = 1920.0, h = 1080.0;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));

  // Панорама неба игры (2048×1024): полоса над облачным морем, 16:9.
  c.drawImageRect(
    sky,
    const Rect.fromLTWH(180, 70, 1280, 720),
    const Rect.fromLTWH(0, 0, w, h),
    Paint()..filterQuality = FilterQuality.high,
  );
  // Мягкое сияние в центре — подложка логотипа.
  c.drawCircle(
    const Offset(w / 2, h * 0.47),
    780,
    Paint()
      ..shader = ui.Gradient.radial(const Offset(w / 2, h * 0.47), 780,
          [const Color(0x66FFFFFF), const Color(0x00FFFFFF)]),
  );

  // Вылетевшие кубики: (индекс картинки, центр, высота, поворот, курс шлейфа).
  const flyers = [
    (0, Offset(612, 168), 132.0, -12.0, 140.0),
    (1, Offset(318, 92), 84.0, 15.0, 125.0),
    (2, Offset(1318, 150), 118.0, 14.0, 60.0),
    (3, Offset(1556, 960), 104.0, -10.0, -120.0),
    (4, Offset(778, 968), 96.0, 18.0, -60.0),
    (5, Offset(1196, 1000), 78.0, -16.0, -100.0),
    (6, Offset(1820, 120), 74.0, 10.0, 145.0),
  ];
  for (final (_, at, size, _, course) in flyers) {
    flyerTrail(c, at, size, course);
  }

  // Фигуры уровней по краям (частично за кадром — динамичнее).
  drawCentered(c, left, 236, 700, 640);
  drawCentered(c, right, 1712, 560, 600);
  for (final (i, at, size, deg, _) in flyers) {
    drawCentered(c, singles[i], at.dx, at.dy, size, deg);
  }

  // Лёгкая виньетка — глубина и фокус к центру.
  c.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()
      ..shader = ui.Gradient.radial(const Offset(w / 2, h / 2), 1150,
          [const Color(0x00102A47), const Color(0x38102A47)], [0.55, 1.0]),
  );
  return rec.endRecording().toImage(w.toInt(), h.toInt());
}

/// Карточки в сборе на тёмной странице (как в клиенте Play Games на ПК).
/// Масштаб логотипа на карточке Google не публикует — показываем два крайних
/// разумных: 40% и 55% ширины карточки.
Future<ui.Image> _buildPreview(ui.Image cover, ui.Image logo) async {
  const cw = 960.0, ch = 540.0, gap = 40.0;
  const pw = gap * 3 + cw * 2, ph = gap * 2 + ch;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, const Rect.fromLTWH(0, 0, pw, ph));
  c.drawRect(const Rect.fromLTWH(0, 0, pw, ph),
      Paint()..color = const Color(0xFF202124));
  final hq = Paint()..filterQuality = FilterQuality.high;
  for (final (i, share) in const [(0, 0.40), (1, 0.55)]) {
    final card = Rect.fromLTWH(gap + i * (cw + gap), gap, cw, ch);
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(card, const Radius.circular(18)));
    c.drawImageRect(cover,
        Rect.fromLTWH(0, 0, cover.width.toDouble(), cover.height.toDouble()),
        card, hq);
    final lw = card.width * share, lh = lw * logo.height / logo.width;
    c.drawImageRect(logo,
        Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble()),
        Rect.fromCenter(center: card.center, width: lw, height: lh), hq);
    c.restore();
  }
  return rec.endRecording().toImage(pw.toInt(), ph.toInt());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('карточка Google Play Games на ПК → store/', () async {
    await loadStoreFonts();
    final materials = await buildCubeMaterials();

    // Логотип: герой — фигура уровня 1, как иконка приложения.
    final logo = await _buildLogo(await matte(levelScene(1, materials), 1600));

    // Фон: пирамида (уровень 24) и объёмный крест (уровень 19) — силуэты,
    // узнаваемые даже в маленькой карточке, + семь одиночных кубиков.
    final singles = [
      for (final (color, dir) in const [
        (6, Dir6.xPlus), // розовый
        (2, Dir6.yPlus), // жёлтый
        (4, Dir6.yPlus), // голубой
        (1, Dir6.zPlus), // оранжевый
        (3, Dir6.xPlus), // зелёный
        (5, Dir6.zPlus), // фиолетовый
        (7, Dir6.yPlus), // бирюзовый
      ])
        await matte(singleScene(materials[color], dir), 400),
    ];
    final cover = await _buildCover(
      sky: await loadSky(),
      left: await matte(levelScene(24, materials), 1400),
      right: await matte(levelScene(19, materials), 1400),
      singles: singles,
    );

    await writePng(logo, 'store/pc_logo_600x400.png');
    await writePng(cover, 'store/pc_feature_graphic_1920x1080.png', opaque: true);
    await writePng(await _buildPreview(cover, logo),
        'build/store_preview/pc_card_preview.png');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
