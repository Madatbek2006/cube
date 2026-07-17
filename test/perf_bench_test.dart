@Tags(['bench'])
library;

import 'dart:math' as math;

import 'package:cube/game/cube_visuals.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiny3d/camera3d.dart';
import 'package:tiny3d/math/transform3d.dart';
import 'package:tiny3d/render/renderer3d.dart';
import 'package:tiny3d/world/game_object.dart';
import 'package:vector_math/vector_math_64.dart';

/// Микробенчмарк худшего пути: ЧИСТЫЙ Dart-растеризатор (без нативной C-либы),
/// плотный кластер 6×6×6 (216 кубиков), портретный буфер 332×720, flat-шейдинг —
/// как в игре. Запуск: flutter test --tags bench test/perf_bench_test.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('кадр Dart-растеризатора: плотный кластер 216 кубиков', () async {
    final materials = await buildCubeMaterials();
    final mesh = buildCubeMesh(ao: (_, _) => 0.8);
    final objects = <GameObject3D>[];
    for (var x = 0; x < 6; x++) {
      for (var y = 0; y < 6; y++) {
        for (var z = 0; z < 6; z++) {
          objects.add(GameObject3D(
            mesh: mesh,
            material: materials[(x + y + z) % materials.length],
            transform: Transform3D(
                position: Vector3(x - 2.5, y - 2.5, z - 2.5)),
            isStatic: false,
          ));
        }
      }
    }
    for (final o in objects) {
      o.updateWorldBounds();
    }
    final cam = Camera3D.free(
      eye: Vector3(9, 7, 12),
      lookAt: Vector3.zero(),
      fovY: 42 * math.pi / 180,
      near: 0.1,
      far: 400,
    );
    final r = Renderer3D(
      resolutionHeight: 720,
      backgroundGlow: 0.3,
      backgroundVignette: 0.16,
    )..debugForceDartRaster = true;
    const aspect = 332 / 720;

    // Прогрев (JIT + кэш фона), затем замер.
    for (var i = 0; i < 5; i++) {
      r.renderFrame(aspect, cam, objects, shadingMode: ShadingMode.flat);
    }
    const frames = 30;
    final sw = Stopwatch()..start();
    for (var i = 0; i < frames; i++) {
      r.renderFrame(aspect, cam, objects, shadingMode: ShadingMode.flat);
    }
    sw.stop();
    final ms = sw.elapsedMicroseconds / 1000 / frames;
    // ignore: avoid_print
    print('Dart-растеризатор: ${ms.toStringAsFixed(2)} мс/кадр '
        '(${(1000 / ms).toStringAsFixed(0)} FPS эквивалент, 216 кубиков, 332×720)');
    expect(ms, lessThan(1000 / 30),
        reason: 'даже Dart-путь должен держать 30+ FPS на плотной сцене');
  }, tags: ['bench']);
}
