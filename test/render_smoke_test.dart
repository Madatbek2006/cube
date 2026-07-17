import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:cube/game/cube_visuals.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiny3d/build/material.dart';
import 'package:tiny3d/camera3d.dart';
import 'package:tiny3d/math/transform3d.dart';
import 'package:tiny3d/render/renderer3d.dart';
import 'package:tiny3d/world/game_object.dart';
import 'package:vector_math/vector_math_64.dart';

/// Диагностика: кадр с одним кубиком должен содержать пиксели, отличные от
/// фонового градиента. Проверяем отдельно сплошной материал (меш) и
/// атлас-текстуру (визуал).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  int countForeground(Renderer3D r, GameObject3D obj, Camera3D cam) {
    obj.updateWorldBounds();
    r.debugForceDartRaster = true;
    r.renderFrame(1.0, cam, [obj]);
    final bg = Renderer3D(resolutionHeight: 100)..debugForceDartRaster = true;
    bg.renderFrame(1.0, cam, <GameObject3D>[]);
    final frame = r.debugFrameColor;
    final empty = bg.debugFrameColor;
    var diff = 0;
    for (var i = 0; i < frame.length; i++) {
      if (frame[i] != empty[i]) diff++;
    }
    return diff;
  }

  Camera3D camera() => Camera3D.free(
        eye: Vector3(3.3, 2.45, 4.35),
        lookAt: Vector3.zero(),
        fovY: 42 * math.pi / 180,
        near: 0.1,
        far: 400,
      );

  test('меш кубика виден со сплошным цветом', () {
    final renderer = Renderer3D(resolutionHeight: 100);
    final obj = GameObject3D(
      mesh: buildCubeMesh(),
      material: Material.color(const Color(0xFFFF0000)),
      transform: Transform3D(),
      isStatic: false,
    );
    final diff = countForeground(renderer, obj, camera());
    expect(diff, greaterThan(100), reason: 'кубик не оставил пикселей в кадре');
  });

  test('меш кубика виден с атлас-текстурой', () async {
    final materials = await buildCubeMaterials();
    final renderer = Renderer3D(resolutionHeight: 100);
    final obj = GameObject3D(
      mesh: buildCubeMesh(),
      material: materials.first,
      transform: Transform3D(),
      isStatic: false,
    );
    final diff = countForeground(renderer, obj, camera());
    expect(diff, greaterThan(100), reason: 'текстурный кубик не виден');
  });
}
