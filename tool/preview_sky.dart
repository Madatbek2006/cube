// ПРЕВЬЮ ТЕМ ГЛАВ В КАДРЕ ИГРЫ: рендерит фигуру уровня каждой главы с её
// панорамой, палитрой, светом и туманом — тем же пайплайном, что игра (меши с
// AO, атласы, skybox), и пишет PNG-кадры в build/sky_preview/ — быстрая
// проверка «как выглядит глава» без запуска приложения.
//
// Запуск:  flutter test tool/preview_sky.dart
// (лежит в tool/, а не test/ — инструмент, на обычном flutter test не гоняется)
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cube/game/chapters.dart';
import 'package:cube/game/cube_visuals.dart';
import 'package:cube/game/directions.dart';
import 'package:cube/game/level_generator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiny3d/build/image_plane.dart' show decodeImageTexture;
import 'package:tiny3d/camera3d.dart';
import 'package:tiny3d/math/transform3d.dart';
import 'package:tiny3d/render/equirect.dart';
import 'package:tiny3d/render/renderer3d.dart';
import 'package:tiny3d/settings/graphics_settings.dart' show TextureFilter;
import 'package:tiny3d/world/game_object.dart';
import 'package:vector_math/vector_math_64.dart';

const int _kHeight = 1080; // внутренний буфер игры
const double _kAspect = 0.5; // портрет телефона
const double _kFovY = 42 * math.pi / 180;

// Копия TapAwayGame._aoLevels (приватна в игре).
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

Future<void> _savePng(Uint32List frame, int w, int h, String path) async {
  final bytes = frame.buffer.asUint8List(frame.offsetInBytes, w * h * 4);
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final descriptor = ui.ImageDescriptor.raw(buffer,
      width: w, height: h, pixelFormat: ui.PixelFormat.rgba8888);
  final codec = await descriptor.instantiateCodec();
  final img = (await codec.getNextFrame()).image;
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
  img.dispose();
  codec.dispose();
  descriptor.dispose();
  buffer.dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('превью: кадр каждой главы → build/sky_preview/', () async {
    Directory('build/sky_preview').createSync(recursive: true);
    final w = (_kHeight * _kAspect).round();

    for (final chapter in kChapters) {
      final t = chapter.theme;
      // Фигура из середины главы — там уже видны её формы (в т.ч. «воздушные»
      // полый куб и кольцо поздних глав).
      final level = chapter.firstLevel + 5;
      final materials = await buildCubeMaterials(palette: t.palette);
      final data =
          LevelGenerator.generate(level, paletteSize: t.palette.length);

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
      final cx = (minX + maxX) / 2,
          cy = (minY + maxY) / 2,
          cz = (minZ + maxZ) / 2;
      var radius = 1.0;
      for (final c in data.cubes) {
        final (x, y, z) = c.pos;
        radius =
            math.max(radius, Vector3(x - cx, y - cy, z - cz).length + 0.87);
      }
      final occSet = <GridPos>{for (final c in data.cubes) c.pos};
      final objects = <GameObject3D>[
        for (final c in data.cubes)
          GameObject3D(
            mesh: _aoMesh(c.pos, c.dir, occSet),
            material: materials[c.colorIndex],
            transform: Transform3D(
                position:
                    Vector3(c.pos.$1 - cx, c.pos.$2 - cy, c.pos.$3 - cz)),
            isStatic: false,
          )..updateWorldBounds(),
      ];

      // Небо — ровно как в игре: ассет темы → equirect → кубмапа с гранью 512.
      final bytes = File(t.skyAsset).readAsBytesSync();
      final (panorama, _) =
          await decodeImageTexture(bytes, maxSize: 2048, mips: false);
      final skybox = equirectToSkybox(panorama, faceSize: 512);

      final r = Renderer3D(
        resolutionHeight: _kHeight,
        ambient: t.ambient,
        sunWeight: t.sun,
        textureFilter: TextureFilter.bilinear,
      );
      r.skybox = skybox;

      const yaw = 0.65, pitch = 0.42; // стартовый ракурс игры
      final tan =
          math.min(math.tan(_kFovY / 2), math.tan(_kFovY / 2) * _kAspect);
      final dist = math.max(5.0, radius / tan * 1.24);
      // Туман глубины — как в игре (см. TapAwayGame._updateGame).
      r.setFog(
        start: dist + radius * 0.35,
        end: dist + radius * 4.0,
        color: t.fogColor,
      );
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
      await _savePng(Uint32List.fromList(r.debugFrameColor), w, _kHeight,
          'build/sky_preview/theme_${t.id}.png');
      r.dispose();
    }
    // ignore: avoid_print
    print('кадры глав записаны в build/sky_preview/ (${w}x$_kHeight)');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
