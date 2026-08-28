// КОНТРОЛЬНЫЙ ЛИСТ УРОВНЕЙ: рендерит фигуры подряд идущих уровней плиткой в один
// PNG — чтобы РАЗНООБРАЗИЕ было видно глазами, а не только по числам. Рендер тем
// же пайплайном, что игра (меши с запечённым AO, атласы палитры главы, туман),
// но без панорамы неба: фон — плоский градиент темы, так силуэт читается лучше.
//
// Запуск:  flutter test tool/preview_levels.dart
// (лежит в tool/, а не test/ — инструмент, на обычном flutter test не гоняется)
//
// Диапазон уровней задаётся через --dart-define, напр.:
//   flutter test tool/preview_levels.dart --dart-define=FROM=1 --dart-define=TO=30
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cube/game/chapters.dart';
import 'package:cube/game/cube_visuals.dart';
import 'package:cube/game/directions.dart';
import 'package:cube/game/level_generator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiny3d/build/material.dart';
import 'package:tiny3d/camera3d.dart';
import 'package:tiny3d/math/transform3d.dart';
import 'package:tiny3d/render/renderer3d.dart';
import 'package:tiny3d/settings/graphics_settings.dart' show TextureFilter;
import 'package:tiny3d/world/game_object.dart';
import 'package:vector_math/vector_math_64.dart';

const int _kFrom = int.fromEnvironment('FROM', defaultValue: 1);
const int _kTo = int.fromEnvironment('TO', defaultValue: 30);

const int _kTileH = 300; // высота плитки, px
const double _kAspect = 0.72; // плитка чуть выше, чем шире
const int _kCols = 6;
const double _kFovY = 42 * math.pi / 180;
const double _kGapH = 26; // белая полоска между рядами плиток

// Копия TapAwayGame._aoLevels (приватна в игре).
const List<double> _aoLevels = [1.0, 0.85, 0.72, 0.60];

dynamic _aoMesh(GridPos pos, Dir6 dir, Set<GridPos> occSet) {
  bool occ(GridPos p) => occSet.contains(p);
  final (px, py, pz) = pos;
  return buildCubeMesh(
    dir: dir,
    ao: (corner, normal) {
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
      final n = side1 && side2
          ? 3
          : (side1 ? 1 : 0) + (side2 ? 1 : 0) + (diag ? 1 : 0);
      return _aoLevels[n];
    },
  );
}

/// Кадр рендерера → ui.Image (для склейки в лист).
Future<ui.Image> _toImage(Uint32List frame, int w, int h) async {
  final bytes = frame.buffer.asUint8List(frame.offsetInBytes, w * h * 4);
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final descriptor = ui.ImageDescriptor.raw(
    buffer,
    width: w,
    height: h,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final codec = await descriptor.instantiateCodec();
  final img = (await codec.getNextFrame()).image;
  codec.dispose();
  descriptor.dispose();
  buffer.dispose();
  return img;
}

/// Кадр одного уровня в палитре и свете его главы.
Future<ui.Image> _renderLevel(int level, List<Material> materials) async {
  final theme = themeForLevel(level);
  final data = LevelGenerator.generate(
    level,
    paletteSize: theme.palette.length,
  );

  // Центрируем кластер и считаем габарит — как TapAwayGame._build.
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
  var radius = 1.0;
  for (final c in data.cubes) {
    final (x, y, z) = c.pos;
    radius = math.max(radius, Vector3(x - cx, y - cy, z - cz).length + 0.87);
  }

  final occSet = <GridPos>{for (final c in data.cubes) c.pos};
  final objects = <GameObject3D>[
    for (final c in data.cubes)
      GameObject3D(
        mesh: _aoMesh(c.pos, c.dir, occSet),
        material: materials[c.colorIndex],
        transform: Transform3D(
          position: Vector3(c.pos.$1 - cx, c.pos.$2 - cy, c.pos.$3 - cz),
        ),
        isStatic: false,
      )..updateWorldBounds(),
  ];

  final tan = math.min(math.tan(_kFovY / 2), math.tan(_kFovY / 2) * _kAspect);
  final dist = math.max(5.0, radius / tan * 1.24);
  final r = Renderer3D(
    resolutionHeight: _kTileH,
    ambient: theme.ambient,
    sunWeight: theme.sun,
    backgroundTop: theme.uiTop,
    backgroundBottom: theme.uiBottom,
    textureFilter: TextureFilter.bilinear,
    fogStart: dist + radius * 0.35,
    fogEnd: dist + radius * 4.0,
    fogColor: theme.fogColor,
  );

  const yaw = 0.65, pitch = 0.42; // стартовый ракурс игры
  final cp = math.cos(pitch), sp = math.sin(pitch);
  final sy = math.sin(yaw), cyw = math.cos(yaw);
  final cam = Camera3D.free(
    eye: Vector3(dist * cp * sy, dist * sp, dist * cp * cyw),
    lookAt: Vector3.zero(),
    fovY: _kFovY,
    near: 0.1,
    far: 400,
  );
  cam.up.setValues(-sp * sy, cp, -sp * cyw);
  r.renderFrame(
    _kAspect,
    cam,
    objects,
    shadingMode: ShadingMode.flat,
    sunDirection: Vector3(-0.45, -1.0, -0.55),
  );
  final w = (_kTileH * _kAspect).round();
  final img = await _toImage(
    Uint32List.fromList(r.debugFrameColor),
    w,
    _kTileH,
  );
  r.dispose();
  return img;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'превью: контрольный лист уровней → build/level_preview/',
    () async {
      Directory('build/level_preview').createSync(recursive: true);
      final tileW = (_kTileH * _kAspect).round();
      final levels = [for (var l = _kFrom; l <= _kTo; l++) l];
      final rows = (levels.length / _kCols).ceil();

      // Атласы палитры дороги (растеризация 8 текстур), а тем всего шесть —
      // кэшируем по id темы, иначе лист на 30 уровней печёт их 30 раз.
      final materialsByTheme = <String, List<Material>>{};

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final sheetW = (tileW * _kCols).toDouble();
      final sheetH = ((_kTileH + _kGapH) * rows).toDouble();
      canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, sheetW, sheetH),
        ui.Paint()..color = const ui.Color(0xFFFFFFFF),
      );

      for (var i = 0; i < levels.length; i++) {
        final level = levels[i];
        final theme = themeForLevel(level);
        final materials = materialsByTheme[theme.id] ??=
            await buildCubeMaterials(palette: theme.palette);
        final img = await _renderLevel(level, materials);
        final col = i % _kCols, row = i ~/ _kCols;
        final x = (col * tileW).toDouble();
        final y = (row * (_kTileH + _kGapH)).toDouble();
        canvas.drawImage(img, ui.Offset(x, y), ui.Paint());
        img.dispose();
      }

      final picture = recorder.endRecording();
      final sheet = await picture.toImage(sheetW.round(), sheetH.round());
      final png = await sheet.toByteData(format: ui.ImageByteFormat.png);
      final path = 'build/level_preview/levels_${_kFrom}_$_kTo.png';
      File(path).writeAsBytesSync(png!.buffer.asUint8List());
      picture.dispose();
      sheet.dispose();
      // Подписи на лист не рисуем: в тестовой среде системного шрифта нет, и текст
      // выходит «тофу»-квадратами. Раскладку печатаем — плитки идут построчно.
      final buf = StringBuffer('контрольный лист: $path\n');
      for (var row = 0; row < rows; row++) {
        final line = <String>[];
        for (var col = 0; col < _kCols; col++) {
          final i = row * _kCols + col;
          if (i >= levels.length) break;
          final level = levels[i];
          final size = LevelGenerator.generate(
            level,
            paletteSize: themeForLevel(level).palette.length,
          ).cubes.length;
          line.add('$level ($size)');
        }
        buf.writeln('  строка ${row + 1}: ${line.join(' | ')}');
      }
      // ignore: avoid_print
      print(buf.toString());
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
