import 'package:cube/game/directions.dart';
import 'package:cube/game/level_generator.dart';
import 'package:flutter_test/flutter_test.dart';

/// Симуляция игрока-«жадины»: снимает ЛЮБОЙ кубик со свободным путём, пока
/// есть что снимать. Уровень решаем, если в конце фигура пуста.
bool _solvable(LevelData data) {
  final occupied = {for (final c in data.cubes) c.pos: c.dir};
  bool clear((int, int, int) pos, Dir6 dir) {
    final (dx, dy, dz) = dir.step;
    var (x, y, z) = pos;
    for (var i = 0; i < 64; i++) {
      x += dx;
      y += dy;
      z += dz;
      if (occupied.containsKey((x, y, z))) return false;
    }
    return true;
  }

  var removed = true;
  while (removed) {
    removed = false;
    for (final pos in occupied.keys.toList()) {
      if (clear(pos, occupied[pos]!)) {
        occupied.remove(pos);
        removed = true;
      }
    }
  }
  return occupied.isEmpty;
}

void main() {
  test('первые 40 уровней решаемы и не пусты', () {
    for (var level = 1; level <= 40; level++) {
      final data = LevelGenerator.generate(level, paletteSize: 8);
      expect(data.cubes, isNotEmpty, reason: 'уровень $level пуст');
      expect(_solvable(data), isTrue, reason: 'уровень $level не решается');
    }
  });

  test('генерация детерминирована по номеру уровня', () {
    final a = LevelGenerator.generate(7, paletteSize: 8);
    final b = LevelGenerator.generate(7, paletteSize: 8);
    expect(a.cubes.length, b.cubes.length);
    for (var i = 0; i < a.cubes.length; i++) {
      expect(a.cubes[i].pos, b.cubes[i].pos);
      expect(a.cubes[i].dir, b.cubes[i].dir);
      expect(a.cubes[i].colorIndex, b.cubes[i].colorIndex);
    }
  });

  test('кубики уровня уникальны по клеткам', () {
    for (final level in [1, 5, 9, 14, 23]) {
      final data = LevelGenerator.generate(level, paletteSize: 8);
      final set = {for (final c in data.cubes) c.pos};
      expect(set.length, data.cubes.length,
          reason: 'дубликаты клеток на уровне $level');
    }
  });

  test('сложность растёт: дальние уровни крупнее ранних', () {
    final early = LevelGenerator.generate(1, paletteSize: 8).cubes.length;
    final late_ = LevelGenerator.generate(30, paletteSize: 8).cubes.length;
    expect(late_, greaterThan(early));
  });
}
