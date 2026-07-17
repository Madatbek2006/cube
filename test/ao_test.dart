import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:cube/game/cube_visuals.dart';
import 'package:cube/game/directions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tiny3d/build/material.dart';
import 'package:tiny3d/camera3d.dart';
import 'package:tiny3d/math/transform3d.dart';
import 'package:tiny3d/render/renderer3d.dart';
import 'package:tiny3d/world/game_object.dart';
import 'package:vector_math/vector_math_64.dart';

/// Проверки запечённой ориентации меша и ambient occlusion:
///   • поворот кратен 90° и «прищёлкнут» — координаты вершин точные ±h;
///   • намотка остаётся наружу для любого направления;
///   • AO реально затемняет кадр (свет вершин домножается в рендере).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('меш с запечённой ориентацией: вершины точные, намотка наружу', () {
    for (final dir in Dir6.values) {
      final mesh = buildCubeMesh(dir: dir);
      expect(mesh.triangles.length, 12, reason: 'куб — всегда 12 треугольников');
      for (final t in mesh.triangles) {
        for (final v in [t.a, t.b, t.c]) {
          for (final c in [v.position.x, v.position.y, v.position.z]) {
            expect(c.abs(), 0.5, reason: '$dir: координата не прищёлкнута: $c');
          }
        }
        // Нормаль из намотки должна смотреть от центра куба (наружу).
        final n = (t.b.position - t.a.position)
            .cross(t.c.position - t.a.position);
        final centroid = (t.a.position + t.b.position + t.c.position) / 3.0;
        expect(n.dot(centroid), greaterThan(0),
            reason: '$dir: треугольник намотан внутрь');
      }
    }
  });

  test('AO-колбэк получает наружные осевые нормали всех шести граней', () {
    final seen = <String>{};
    buildCubeMesh(
      dir: Dir6.yMinus,
      ao: (corner, normal) {
        // Нормаль — единичная осевая (куб осевой, поворот кратен 90°).
        expect(normal.length, closeTo(1, 1e-9));
        seen.add('${normal.x.round()},${normal.y.round()},${normal.z.round()}');
        return 1;
      },
    );
    expect(seen, hasLength(6), reason: 'должны встретиться все 6 нормалей');
  });

  test('AO затемняет кадр', () {
    final cam = Camera3D.free(
      eye: Vector3(3.3, 2.45, 4.35),
      lookAt: Vector3.zero(),
      fovY: 42 * math.pi / 180,
      near: 0.1,
      far: 400,
    );
    int brightness(GameObject3D obj) {
      obj.updateWorldBounds();
      final r = Renderer3D(resolutionHeight: 100)..debugForceDartRaster = true;
      r.renderFrame(1.0, cam, [obj]);
      var sum = 0;
      for (final px in r.debugFrameColor) {
        sum += (px & 0xFF) + ((px >> 8) & 0xFF) + ((px >> 16) & 0xFF);
      }
      return sum;
    }

    final mat = Material.color(const Color(0xFFFFFFFF));
    final plain = GameObject3D(
      mesh: buildCubeMesh(),
      material: mat,
      transform: Transform3D(),
      isStatic: false,
    );
    final shaded = GameObject3D(
      mesh: buildCubeMesh(ao: (_, _) => 0.5),
      material: mat,
      transform: Transform3D(),
      isStatic: false,
    );
    expect(brightness(shaded), lessThan(brightness(plain)),
        reason: 'кадр с AO=0.5 должен быть темнее кадра без AO');
  });
}
