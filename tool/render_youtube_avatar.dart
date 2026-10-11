// ЛОГОТИП YouTube-КАНАЛА — аватар 800×800 (рекомендация YouTube). Канал
// показывает его КРУГОМ и мелко: 98 px на странице канала, ~40 px у
// комментариев. Поэтому:
//   • герой — куб уровня 1, как иконка приложения: узнаётся с первого взгляда
//     и не теряется в 40 px (надпись в таком размере не читается — название
//     канала YouTube и так пишет рядом);
//   • всё важное — внутри вписанного круга, углы квадрата обрежутся;
//   • небо из палитры иконки, но на тон глубже: светлый низ иконки на белой
//     странице YouTube слился бы с фоном.
// Вылетающий кубик со шлейфом — механика игры, как на баннере и карточке ПК
// (общий стиль — store_art.dart). Один и в пустом углу силуэта куба: второй
// в 40 px был бы просто соринкой, а куб пришлось бы уменьшить.
//
// Выход: store/youtube/avatar_800.png; превью в кругах реальных размеров на
// светлой и тёмной теме — build/store_preview/youtube_avatar_preview.png.
// Запуск: flutter test tool/render_youtube_avatar.dart
import 'dart:ui' as ui;

import 'package:cube/game/cube_visuals.dart';
import 'package:cube/game/directions.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'store_art.dart';

const double _kSize = 800;

Future<ui.Image> _buildAvatar({
  required ui.Image hero,
  required ui.Image flyer,
}) async {
  const s = _kSize, c = Offset(s / 2, s / 2);
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec, const Rect.fromLTWH(0, 0, s, s));

  canvas.drawRect(
    const Rect.fromLTWH(0, 0, s, s),
    Paint()
      ..shader = ui.Gradient.linear(const Offset(0, 0), const Offset(0, s),
          [const Color(0xFF4C9BEF), const Color(0xFF8CC6FF)]),
  );
  // Сияние за кубом — объём и фокус в центр круга.
  canvas.drawCircle(
    c,
    s * 0.46,
    Paint()
      ..shader = ui.Gradient.radial(c, s * 0.46,
          [const Color(0x8CFFFFFF), const Color(0x00FFFFFF)]),
  );

  // Герой чуть вверх-вправо: под левой гранью куба освобождается угол для
  // вылетающего кубика. Габарит героя (62% стороны) целиком внутри круга.
  const heroAt = Offset(s / 2 + 12, s / 2 - 8), flyerAt = Offset(205, 600);
  const flyerSize = 84.0;
  flyerTrail(canvas, flyerAt, flyerSize, -45); // шлейф — назад, к герою
  drawCentered(canvas, hero, heroAt.dx, heroAt.dy, s * 0.62);
  drawCentered(canvas, flyer, flyerAt.dx, flyerAt.dy, flyerSize, -12);
  return rec.endRecording().toImage(s.toInt(), s.toInt());
}

/// Аватар в кругах реальных размеров YouTube на светлой и тёмной теме.
Future<ui.Image> _buildPreview(ui.Image avatar) async {
  const sizes = [320.0, 160.0, 98.0, 48.0];
  const gap = 40.0, w = 320 + 160 + 98 + 48 + gap * 5, h = 320 + gap * 2;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h * 2));
  final hq = Paint()..filterQuality = FilterQuality.high;
  for (final (row, bg) in const [(0, Color(0xFFFFFFFF)), (1, Color(0xFF0F0F0F))]) {
    c.drawRect(Rect.fromLTWH(0, row * h, w, h), Paint()..color = bg);
    var x = gap;
    for (final d in sizes) {
      final r = Rect.fromLTWH(x, row * h + (h - d) / 2, d, d);
      c.save();
      c.clipPath(Path()..addOval(r));
      c.drawImageRect(avatar, const Rect.fromLTWH(0, 0, _kSize, _kSize), r, hq);
      c.restore();
      x += d + gap;
    }
  }
  return rec.endRecording().toImage(w.toInt(), (h * 2).toInt());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('аватар YouTube 800×800 → store/youtube/', () async {
    final materials = await buildCubeMaterials();
    final avatar = await _buildAvatar(
      hero: await matte(levelScene(1, materials), 1600),
      flyer: await matte(singleScene(materials[4], Dir6.yPlus), 400), // голубой
    );
    await writePng(avatar, 'store/youtube/avatar_800.png', opaque: true);
    await writePng(await _buildPreview(avatar),
        'build/store_preview/youtube_avatar_preview.png');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
