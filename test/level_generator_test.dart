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
      expect(
        set.length,
        data.cubes.length,
        reason: 'дубликаты клеток на уровне $level',
      );
    }
  });

  test('сложность растёт: дальние уровни крупнее ранних', () {
    final early = LevelGenerator.generate(1, paletteSize: 8).cubes.length;
    final late_ = LevelGenerator.generate(30, paletteSize: 8).cubes.length;
    expect(late_, greaterThan(early));
  });

  // ── Разнообразие ──────────────────────────────────────────────────────────
  //
  // Это регрессия, а не украшение. Прежний генератор брал форму по модулю, а
  // размер упирался в потолок на 19-м уровне: на 120 уровней приходилось 27
  // неповторяющихся наборов клеток, а после 45-го НОВЫХ фигур не появлялось
  // вовсе — игра шла по кругу из семи. Тесты ниже держат ту границу, ниже
  // которой скатываться нельзя.

  /// Отпечаток фигуры: отсортированный набор клеток. Цвета и стрелки не берём —
  /// сравниваем именно геометрию.
  String signature(LevelData data) =>
      (data.cubes.map((c) => '${c.pos.$1},${c.pos.$2},${c.pos.$3}').toList()
            ..sort())
          .join(';');

  test('фигуры не кончаются: новые появляются и за сотым уровнем', () {
    final firstSeen = <String, int>{};
    for (var level = 1; level <= 240; level++) {
      firstSeen.putIfAbsent(
        signature(LevelGenerator.generate(level, paletteSize: 8)),
        () => level,
      );
    }
    // Уникальных фигур на 240 уровней (замер на текущем каталоге — 195).
    expect(firstSeen.length, greaterThanOrEqualTo(170));
    // Главное: за 120-м уровнем игра продолжает показывать НОВОЕ (замер — 83).
    final newLate = firstSeen.values.where((l) => l > 120).length;
    expect(
      newLate,
      greaterThanOrEqualTo(50),
      reason: 'после 120-го уровня фигуры перестали обновляться',
    );
  });

  test('соседние уровни не повторяют друг друга', () {
    var prev = signature(LevelGenerator.generate(1, paletteSize: 8));
    for (var level = 2; level <= 240; level++) {
      final sig = signature(LevelGenerator.generate(level, paletteSize: 8));
      expect(
        sig,
        isNot(prev),
        reason: 'уровни ${level - 1} и $level одинаковы',
      );
      prev = sig;
    }
  });

  test('бюджет кубиков соблюдается на всём диапазоне', () {
    for (var level = 1; level <= 240; level++) {
      final n = LevelGenerator.generate(level, paletteSize: 8).cubes.length;
      // Верх — по построению (подбор размера под бюджет), низ — чтобы уровень
      // не выродился в пару кубиков из-за неудачных параметров формы.
      expect(n, lessThanOrEqualTo(400), reason: 'уровень $level раздут: $n');
      expect(n, greaterThanOrEqualTo(8), reason: 'уровень $level пуст: $n');
    }
  });
}
