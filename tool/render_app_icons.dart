// ГЕНЕРАТОР ИКОНОК ПРИЛОЖЕНИЯ: рендерит фигуру УРОВНЯ 1 (куб 2×2×2) движком
// игры и пишет в assets/icon/ три файла 1024×1024:
//   • icon.png       — куб на «небе» игры, фигура 74% стороны (iOS/web/легаси);
//   • foreground.png — куб на прозрачном, фигура 60% стороны — безопасная зона
//                      adaptive-иконок Android (66/108 ≈ 0.61): круглая маска
//                      лаунчера ничего не срезает;
//   • background.png — градиент неба (подложка adaptive).
//
// Ракурс — дефолтный вид игры (yaw 0.65, pitch 0.42). Пайплайн 1-в-1 с игрой:
// генератор уровня, AO-меши, атласы, свет из _puzzleGraphics(). Прозрачность —
// двойной рендер (чёрный/белый фон): совпавшие пиксели = кубики (свет от фона
// не зависит), различающиеся = фон. Мастер 4096 → area-даунсемпл до 1024
// (премультиплай) — гладкие края без внешних утилит.
//
// Запуск:  flutter test tool/render_app_icons.dart
// Затем:   dart run flutter_launcher_icons
// (лежит в tool/, а не test/ — чтобы НЕ выполняться на обычном flutter test:
// инструмент перезаписывает ассеты).
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cube/game/cube_visuals.dart';
import 'package:cube/game/directions.dart';
import 'package:cube/game/level_generator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiny3d/camera3d.dart';
import 'package:tiny3d/math/transform3d.dart';
import 'package:tiny3d/render/renderer3d.dart';
import 'package:tiny3d/settings/graphics_settings.dart' show TextureFilter;
import 'package:tiny3d/world/game_object.dart';
import 'package:vector_math/vector_math_64.dart';

const int _kLevel = 1;
const double _kYaw = 0.65; // ракурс игры («поворот A» галереи выбора)
const double _kPitch = 0.42;
const int _kMaster = 4096; // разрешение мастер-рендера
const int _kOut = 1024; // размер файлов иконок

// Небо игры (фон меню): верх/низ вертикального градиента.
const int _skyTop = 0xFF6CB8FF, _skyBottom = 0xFFDDEFFF;

// Копия TapAwayGame._aoLevels (приватна в игре).
const List<double> _aoLevels = [1.0, 0.85, 0.72, 0.60];

/// AO-меш кубика — копия TapAwayGame._aoMeshFor с занятостью из набора клеток.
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

Uint32List _render(List<GameObject3D> objects, ui.Color bg) {
  final cp = math.cos(_kPitch), sp = math.sin(_kPitch);
  final sy = math.sin(_kYaw), cyw = math.cos(_kYaw);
  final fovY = 42 * math.pi / 180;
  final radius = Vector3(0.5, 0.5, 0.5).length + 0.87; // сфера кластера 2×2×2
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
    resolutionHeight: _kMaster,
    ambient: 0.56,
    sunWeight: 0.46,
    backgroundTop: bg,
    backgroundBottom: bg, // плоский фон — чистая маска без глоу/виньетки
    textureFilter: TextureFilter.bilinear,
  );
  r.renderFrame(
    1.0,
    cam,
    objects,
    shadingMode: ShadingMode.flat,
    sunDirection: Vector3(-0.45, -1.0, -0.55),
  );
  final copy = Uint32List.fromList(r.debugFrameColor);
  r.dispose();
  return copy;
}

/// Area-даунсемпл RGBA [src] (сторона [s]) в квадрат [d] с премультиплаем:
/// цвет усредняется с весом альфы — края без тёмных ореолов.
Uint8List _downsample(Uint8List src, int s, int d) {
  final out = Uint8List(d * d * 4);
  final scale = s / d;
  for (var dy = 0; dy < d; dy++) {
    final fy0 = dy * scale, fy1 = fy0 + scale;
    for (var dx = 0; dx < d; dx++) {
      final fx0 = dx * scale, fx1 = fx0 + scale;
      var accR = 0.0, accG = 0.0, accB = 0.0, accA = 0.0, wTot = 0.0;
      for (var sy = fy0.floor(); sy < fy1.ceil(); sy++) {
        final wy = math.min(fy1, sy + 1.0) - math.max(fy0, sy.toDouble());
        if (wy <= 0) continue;
        for (var sx = fx0.floor(); sx < fx1.ceil(); sx++) {
          final wx = math.min(fx1, sx + 1.0) - math.max(fx0, sx.toDouble());
          if (wx <= 0) continue;
          final w = wx * wy;
          final o = (sy * s + sx) * 4;
          final a = src[o + 3] / 255.0;
          accR += src[o] * a * w;
          accG += src[o + 1] * a * w;
          accB += src[o + 2] * a * w;
          accA += a * w;
          wTot += w;
        }
      }
      final o = (dy * d + dx) * 4;
      if (accA > 0) {
        out[o] = (accR / accA).round().clamp(0, 255);
        out[o + 1] = (accG / accA).round().clamp(0, 255);
        out[o + 2] = (accB / accA).round().clamp(0, 255);
      }
      out[o + 3] = (accA / wTot * 255).round().clamp(0, 255);
    }
  }
  return out;
}

Future<void> _savePng(Uint8List rgba, int side, String path) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(rgba);
  final descriptor = ui.ImageDescriptor.raw(buffer,
      width: side, height: side, pixelFormat: ui.PixelFormat.rgba8888);
  final codec = await descriptor.instantiateCodec();
  final frame = await codec.getNextFrame();
  final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
  frame.image.dispose();
  codec.dispose();
  descriptor.dispose();
  buffer.dispose();
}

/// (r,g,b) градиента неба в точке 0..1 по вертикали.
(int, int, int) _sky(double t) => (
      (((_skyTop >> 16) & 0xFF) +
              (((_skyBottom >> 16) & 0xFF) - ((_skyTop >> 16) & 0xFF)) * t)
          .round(),
      (((_skyTop >> 8) & 0xFF) +
              (((_skyBottom >> 8) & 0xFF) - ((_skyTop >> 8) & 0xFF)) * t)
          .round(),
      ((_skyTop & 0xFF) + ((_skyBottom & 0xFF) - (_skyTop & 0xFF)) * t).round(),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('иконки приложения: рендер уровня 1 → assets/icon/', () async {
    final materials = await buildCubeMaterials();

    final data =
        LevelGenerator.generate(_kLevel, paletteSize: kCubePalette.length);
    var minX = 1 << 30, minY = 1 << 30, minZ = 1 << 30;
    var maxX = -(1 << 30), maxY = -(1 << 30), maxZ = -(1 << 30);
    for (final c in data.cubes) {
      final (x, y, z) = c.pos;
      minX = math.min(minX, x);
      minY = math.min(minY, y);
      minZ = math.min(minZ, z);
      maxX = math.max(maxX, x);
      maxY = math.max(maxY, y);
      maxZ = math.max(maxZ, z);
    }
    final cx = (minX + maxX) / 2, cy = (minY + maxY) / 2, cz = (minZ + maxZ) / 2;
    final occSet = <GridPos>{for (final c in data.cubes) c.pos};
    final objects = <GameObject3D>[
      for (final c in data.cubes)
        GameObject3D(
          mesh: _aoMesh(c.pos, c.dir, occSet),
          material: materials[c.colorIndex],
          transform: Transform3D(
              position: Vector3(c.pos.$1 - cx, c.pos.$2 - cy, c.pos.$3 - cz)),
          isStatic: false,
        )..updateWorldBounds(),
    ];

    // Двойной рендер → маска фигуры и её бокс в кадре мастера.
    final onBlack = _render(objects, const ui.Color(0xFF000000));
    final onWhite = _render(objects, const ui.Color(0xFFFFFFFF));
    const m = _kMaster;
    var bx0 = m, by0 = m, bx1 = -1, by1 = -1;
    final isObj = Uint8List(m * m);
    for (var i = 0; i < onBlack.length; i++) {
      if (onBlack[i] == onWhite[i]) {
        isObj[i] = 1;
        final x = i % m, y = i ~/ m;
        if (x < bx0) bx0 = x;
        if (x > bx1) bx1 = x;
        if (y < by0) by0 = y;
        if (y > by1) by1 = y;
      }
    }
    expect(bx1, greaterThan(bx0), reason: 'фигура не найдена в кадре');
    final cw = bx1 - bx0 + 1, ch = by1 - by0 + 1;

    // Полноразмерный холст варианта: фигура (большая сторона) = fill стороны,
    // по центру; фон — прозрачный или небо. Затем даунсемпл до 1024.
    Future<void> writeVariant(
        String path, double fill, bool skyBg) async {
      final side = (math.max(cw, ch) / fill).round();
      final ox = ((side - cw) / 2).round() - bx0;
      final oy = ((side - ch) / 2).round() - by0;
      final canvas = Uint8List(side * side * 4);
      if (skyBg) {
        for (var y = 0; y < side; y++) {
          final (r, g, b) = _sky(y / (side - 1));
          for (var x = 0; x < side; x++) {
            final o = (y * side + x) * 4;
            canvas[o] = r;
            canvas[o + 1] = g;
            canvas[o + 2] = b;
            canvas[o + 3] = 0xFF;
          }
        }
      }
      for (var y = by0; y <= by1; y++) {
        for (var x = bx0; x <= bx1; x++) {
          final i = y * m + x;
          if (isObj[i] == 0) continue;
          final v = onBlack[i]; // буфер кадра RGBA LE: 0xAABBGGRR
          final o = ((y + oy) * side + (x + ox)) * 4;
          canvas[o] = v & 0xFF;
          canvas[o + 1] = (v >> 8) & 0xFF;
          canvas[o + 2] = (v >> 16) & 0xFF;
          canvas[o + 3] = 0xFF;
        }
      }
      await _savePng(_downsample(canvas, side, _kOut), _kOut, path);
    }

    await writeVariant('assets/icon/icon.png', 0.74, true);
    await writeVariant('assets/icon/foreground.png', 0.60, false);

    // background.png — чистый градиент неба (подложка adaptive-иконки).
    final bg = Uint8List(_kOut * _kOut * 4);
    for (var y = 0; y < _kOut; y++) {
      final (r, g, b) = _sky(y / (_kOut - 1));
      for (var x = 0; x < _kOut; x++) {
        final o = (y * _kOut + x) * 4;
        bg[o] = r;
        bg[o + 1] = g;
        bg[o + 2] = b;
        bg[o + 3] = 0xFF;
      }
    }
    await _savePng(bg, _kOut, 'assets/icon/background.png');
    // ignore: avoid_print
    print('иконки записаны: icon.png, foreground.png, background.png (1024²)');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
