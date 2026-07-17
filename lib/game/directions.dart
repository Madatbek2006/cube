import 'dart:math' as math;

import 'package:vector_math/vector_math_64.dart';

/// Шесть осевых направлений, в которые может «смотреть» стрелка кубика.
/// Кубик вылетает из кластера строго вдоль своего направления.
enum Dir6 { xPlus, xMinus, yPlus, yMinus, zPlus, zMinus }

extension Dir6Geometry on Dir6 {
  /// Шаг по целочисленной сетке уровня (dx, dy, dz).
  (int, int, int) get step => switch (this) {
        Dir6.xPlus => (1, 0, 0),
        Dir6.xMinus => (-1, 0, 0),
        Dir6.yPlus => (0, 1, 0),
        Dir6.yMinus => (0, -1, 0),
        Dir6.zPlus => (0, 0, 1),
        Dir6.zMinus => (0, 0, -1),
      };

  /// Мировой единичный вектор направления (новый экземпляр).
  Vector3 get vector {
    final (dx, dy, dz) = step;
    return Vector3(dx.toDouble(), dy.toDouble(), dz.toDouble());
  }

  /// Ориентация канонического меша кубика (его стрелки указывают в +Z):
  /// пара (yaw, pitch) для Transform3D, разворачивающая +Z в это направление.
  /// Повороты кратны 90°, поэтому куб остаётся выровненным по осям (AABB не
  /// меняется — пикинг по коробке остаётся точным).
  (double, double) get orientation => switch (this) {
        Dir6.zPlus => (0, 0),
        Dir6.zMinus => (math.pi, 0),
        Dir6.xPlus => (math.pi / 2, 0),
        Dir6.xMinus => (-math.pi / 2, 0),
        Dir6.yPlus => (0, -math.pi / 2),
        Dir6.yMinus => (0, math.pi / 2),
      };
}
