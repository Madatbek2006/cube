// ГЕНЕРАТОР БАННЕРА для магазина (feature graphic Google Play, 1024×500):
// НИКАКОЙ генерации картинок — только готовые компоненты:
//   • кубы рендерит движок tiny3d тем же пайплайном, что и игра/иконки
//     (LevelGenerator, buildCubeMesh + AO, атласы buildCubeMaterials);
//   • прозрачность — двойной рендер (чёрный/белый фон), см. render_app_icons;
//   • фон/тексты собирает Flutter Canvas + TextPainter (Roboto из кэша SDK —
//     в flutter test без загрузки шрифта текст рисуется квадратами).
//
// Выход: store/feature_graphic_1024x500.png
// Запуск: flutter test tool/render_store_banner.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cube/game/cube_visuals.dart';
import 'package:cube/game/directions.dart';
import 'package:cube/game/level_generator.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:tiny3d/camera3d.dart';
import 'package:tiny3d/math/transform3d.dart';
import 'package:tiny3d/render/renderer3d.dart';
import 'package:tiny3d/settings/graphics_settings.dart' show TextureFilter;
import 'package:tiny3d/world/game_object.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;

const int _kW = 1024, _kH = 500;
const double _kYaw = 0.65, _kPitch = 0.42; // ракурс игры (как иконка)

const List<double> _aoLevels = [1.0, 0.85, 0.72, 0.60];

dynamic _aoMesh(GridPos pos, Dir6 dir, Set<GridPos> occSet) {
  bool occ(GridPos p) => occSet.contains(p);
  final (px, py, pz) = pos;
  return buildCubeMesh(dir: dir, ao: (corner, normal) {
    final nx = normal.x.round(), ny = normal.y.round(), nz = normal.z.round();
    final lx = px + nx, ly = py + ny, lz = pz + nz;
    final sxv = corner.x > 0 ? 1 : -1;
    final syv = corner.y > 0 ? 1 : -1;
    final szv = corner.z > 0 ? 1 : -1;
    int s1x = 0, s1y = 0, s1z = 0, s2x = 0, s2y = 0, s2z = 0;
    if (nx != 0) {
      s1y = syv;
      s2z = szv;
    } else if (ny != 0) {
      s1x = sxv;
      s2z = szv;
    } else {
      s1x = sxv;
      s2y = syv;
    }
    final side1 = occ((lx + s1x, ly + s1y, lz + s1z));
    final side2 = occ((lx + s2x, ly + s2y, lz + s2z));
    final diag = occ((lx + s1x + s2x, ly + s1y + s2y, lz + s1z + s2z));
    final n =
        side1 && side2 ? 3 : (side1 ? 1 : 0) + (side2 ? 1 : 0) + (diag ? 1 : 0);
    return _aoLevels[n];
  });
}

Uint32List _render(List<GameObject3D> objects, ui.Color bg, int res,
    {double boundRadius = 0}) {
  final cp = math.cos(_kPitch), sp = math.sin(_kPitch);
  final sy = math.sin(_kYaw), cyw = math.cos(_kYaw);
  final fovY = 42 * math.pi / 180;
  final radius = boundRadius > 0 ? boundRadius : Vector3(0.5, 0.5, 0.5).length + 0.87;
  final dist = math.max(5.0, radius / math.tan(fovY / 2) * 1.24);
  final cam = Camera3D.free(
    eye: Vector3(dist * cp * sy, dist * sp, dist * cp * cyw),
    lookAt: Vector3.zero(),
    fovY: fovY,
    near: 0.1,
    far: 400,
  );
  cam.up.setValues(-sp * sy, cp, -sp * cyw);
  final r = Renderer3D(
    resolutionHeight: res,
    ambient: 0.56,
    sunWeight: 0.46,
    backgroundTop: bg,
    backgroundBottom: bg,
    textureFilter: TextureFilter.bilinear,
  );
  r.renderFrame(1.0, cam, objects,
      shadingMode: ShadingMode.flat, sunDirection: Vector3(-0.45, -1.0, -0.55));
  final copy = Uint32List.fromList(r.debugFrameColor);
  r.dispose();
  return copy;
}

/// Прозрачный ui.Image объектов: двойной рендер + кроп по фактическому боксу.
Future<ui.Image> _matteImage(List<GameObject3D> objects, int res,
    {double boundRadius = 0}) async {
  final onBlack =
      _render(objects, const ui.Color(0xFF000000), res, boundRadius: boundRadius);
  final onWhite =
      _render(objects, const ui.Color(0xFFFFFFFF), res, boundRadius: boundRadius);
  var bx0 = res, by0 = res, bx1 = -1, by1 = -1;
  for (var i = 0; i < onBlack.length; i++) {
    if (onBlack[i] == onWhite[i]) {
      final x = i % res, y = i ~/ res;
      if (x < bx0) bx0 = x;
      if (x > bx1) bx1 = x;
      if (y < by0) by0 = y;
      if (y > by1) by1 = y;
    }
  }
  final cw = bx1 - bx0 + 1, ch = by1 - by0 + 1;
  final rgba = Uint8List(cw * ch * 4);
  for (var y = by0; y <= by1; y++) {
    for (var x = bx0; x <= bx1; x++) {
      final i = y * res + x;
      if (onBlack[i] != onWhite[i]) continue;
      final v = onBlack[i]; // RGBA LE: 0xAABBGGRR
      final o = ((y - by0) * cw + (x - bx0)) * 4;
      rgba[o] = v & 0xFF;
      rgba[o + 1] = (v >> 8) & 0xFF;
      rgba[o + 2] = (v >> 16) & 0xFF;
      rgba[o + 3] = 0xFF;
    }
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(rgba);
  final descriptor = ui.ImageDescriptor.raw(buffer,
      width: cw, height: ch, pixelFormat: ui.PixelFormat.rgba8888);
  final codec = await descriptor.instantiateCodec();
  final frame = await codec.getNextFrame();
  return frame.image;
}

/// Нарисовать [img] по центру (cx,cy) с высотой [h] и поворотом [deg]°.
void _drawCube(Canvas c, ui.Image img, double cx, double cy, double h,
    double deg) {
  final scale = h / img.height;
  final w = img.width * scale;
  c.save();
  c.translate(cx, cy);
  c.rotate(deg * math.pi / 180);
  c.drawImageRect(
    img,
    Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
    Rect.fromCenter(center: Offset.zero, width: w, height: h),
    Paint()..filterQuality = FilterQuality.high,
  );
  c.restore();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('баннер магазина 1024×500 → store/', () async {
    // Roboto из кэша Flutter SDK (иначе flutter test рисует текст квадратами).
    final fontsDir =
        '${Platform.environment['FLUTTER_ROOT'] ?? '/Users/madatbeknematjonov/development/flutter_3.38.10'}/bin/cache/artifacts/material_fonts';
    Future<void> loadFont(String family, String file) async {
      final bytes = File('$fontsDir/$file').readAsBytesSync();
      final loader = FontLoader(family)
        ..addFont(Future.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }

    await loadFont('RobotoBlack', 'Roboto-Black.ttf');
    await loadFont('RobotoMedium', 'Roboto-Medium.ttf');

    final materials = await buildCubeMaterials();

    // Герой — фигура уровня 1 (как иконка приложения).
    final data = LevelGenerator.generate(1, paletteSize: kCubePalette.length);
    final occSet = <GridPos>{for (final c in data.cubes) c.pos};
    final hero = await _matteImage([
      for (final c in data.cubes)
        GameObject3D(
          mesh: _aoMesh(c.pos, c.dir, occSet),
          material: materials[c.colorIndex],
          transform: Transform3D(
              position: Vector3(
                  c.pos.$1 - 0.5, c.pos.$2 - 0.5, c.pos.$3 - 0.5)),
          isStatic: false,
        )..updateWorldBounds(),
    ], 1600);

    // Два одиночных «вылетевших» кубика — декор (голубой и розовый).
    Future<ui.Image> single(int colorIndex, Dir6 dir) => _matteImage([
          GameObject3D(
            mesh: buildCubeMesh(dir: dir),
            material: materials[colorIndex],
            transform: Transform3D(),
            isStatic: false,
          )..updateWorldBounds(),
        ], 512, boundRadius: Vector3(0.5, 0.5, 0.5).length + 0.4);
    final cubeBlue = await single(4, Dir6.yPlus);
    final cubePink = await single(6, Dir6.xPlus);

    // ── Композиция ──────────────────────────────────────────────────────────
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, const Rect.fromLTWH(0, 0, 1024, 500));

    // Небо игры + мягкое сияние за заголовком (как backgroundGlow в меню).
    c.drawRect(
      const Rect.fromLTWH(0, 0, 1024, 500),
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, 0), const Offset(0, 500),
            [const Color(0xFF6CB8FF), const Color(0xFFDDEFFF)]),
    );
    c.drawCircle(
      const Offset(300, 140),
      420,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(300, 140), 420,
            [const Color(0x52FFFFFF), const Color(0x00FFFFFF)]),
    );

    // Кубы: герой справа (с полем от краёв), два маленьких «вылетают» рядом.
    _drawCube(c, hero, 792, 248, 404, 0);
    _drawCube(c, cubeBlue, 512, 66, 88, 18);
    _drawCube(c, cubePink, 235, 425, 108, -14);

    // Заголовок и слоган.
    void text(String s, double x, double y, String family, double size,
        Color color, {double? shadowY, List<ui.Shadow>? shadows}) {
      final tp = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontFamily: family,
            fontSize: size,
            color: color,
            height: 1.0,
            shadows: shadows,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset(x, y));
    }

    text('Cubeway', 84, 128, 'RobotoBlack', 118, const Color(0xFFFFFFFF),
        shadows: [
          const ui.Shadow(
              color: Color(0x591E3A5F), offset: Offset(0, 7), blurRadius: 18),
        ]);
    // Слоган в две строки — целиком в левой зоне, не наезжает на куб.
    text('Тапай по стрелкам —', 92, 284, 'RobotoMedium', 36,
        const Color(0xFF17456E));
    text('выбей все кубики!', 92, 332, 'RobotoMedium', 36,
        const Color(0xFF17456E));

    final img = await rec.endRecording().toImage(_kW, _kH);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('store').createSync(recursive: true);
    File('store/feature_graphic_1024x500.png')
        .writeAsBytesSync(png!.buffer.asUint8List());
    // ignore: avoid_print
    print('store/feature_graphic_1024x500.png записан ($_kW×$_kH)');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
