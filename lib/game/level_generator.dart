import 'dart:math' as math;

import 'directions.dart';

/// Позиция кубика в целочисленной сетке уровня.
typedef GridPos = (int, int, int);

/// Описание одного кубика уровня: где стоит, куда смотрит стрелка, каким
/// цветом палитры покрашен.
class LevelCube {
  const LevelCube(this.pos, this.dir, this.colorIndex);

  final GridPos pos;
  final Dir6 dir;
  final int colorIndex;
}

/// Сгенерированный уровень.
class LevelData {
  const LevelData(this.level, this.cubes);

  final int level;
  final List<LevelCube> cubes;
}

/// ============================================================================
/// ГЕНЕРАТОР УРОВНЕЙ
/// ============================================================================
///
/// Два шага:
///   1. ФОРМА — набор ячеек сетки (куб, пирамида, крест, шар, башня…), растущая
///      с номером уровня.
///   2. СТРЕЛКИ — назначаются «разборкой»: пока фигура не пуста, ищем кубик, у
///      которого есть направление без соседей ВПЕРЕДИ (среди ещё не разобранных),
///      назначаем ему случайное из свободных направлений и убираем из фигуры.
///
/// Такой кубик существует всегда (например, крайний по любой оси — его луч
/// наружу свободен), поэтому цикл гарантированно завершается. Порядок разборки —
/// готовое решение головоломки, а так как снятие кубика может только ОСВОБОДИТЬ
/// чужие пути (но не закрыть), игрок не способен загнать себя в тупик: любой
/// снимаемый кубик безопасно снимать в любой момент.
///
/// Random сеется номером уровня — уровень N у всех игроков (и после рестарта)
/// выглядит одинаково.
class LevelGenerator {
  LevelGenerator._();

  /// Максимальная длина луча при проверке «свободен ли путь» (запас больше
  /// любого габарита фигуры).
  static const int _maxRay = 64;

  static LevelData generate(int level, {required int paletteSize}) {
    final rng = math.Random(0x5EED + level * 7919);
    final cells = _shape(level, rng);
    final dirs = _assignSolvable(cells, rng);
    final cubes = [
      for (final cell in cells)
        LevelCube(cell, dirs[cell]!, rng.nextInt(paletteSize)),
    ];
    return LevelData(level, cubes);
  }

  // ── Формы ──────────────────────────────────────────────────────────────────

  static List<GridPos> _shape(int level, math.Random rng) {
    // Первые уровни — обучающие, маленькие боксы.
    if (level == 1) return _box(2, 2, 2);
    if (level == 2) return _box(3, 2, 3);
    if (level == 3) return _box(3, 3, 3);

    // Дальше — цикл форм с растущим размером. base: 3 → 6 к ~25 уровню.
    final base = 3 + math.min<int>((level - 4) ~/ 5, 3);
    switch ((level - 4) % 5) {
      case 0:
        return _box(base + 1, base, base + rng.nextInt(2));
      case 1:
        return _pyramid(base + 2);
      case 2:
        return _plus(base + 1);
      case 3:
        return _sphere(base * 0.62 + 1.1);
      default:
        return _box(base, base + 2 + rng.nextInt(2), base);
    }
  }

  /// Бокс w×h×d от (0,0,0).
  static List<GridPos> _box(int w, int h, int d) => [
        for (var x = 0; x < w; x++)
          for (var y = 0; y < h; y++)
            for (var z = 0; z < d; z++) (x, y, z),
      ];

  /// Ступенчатая пирамида: нижний слой [layers]×[layers], кверху сужается.
  static List<GridPos> _pyramid(int layers) {
    final cells = <GridPos>[];
    for (var y = 0; y < layers; y++) {
      final side = layers - y;
      final off = y ~/ 2; // центрируем слой над нижним
      for (var x = 0; x < side; x++) {
        for (var z = 0; z < side; z++) {
          cells.add((x + off, y, z + off));
        }
      }
    }
    return cells;
  }

  /// Объёмный «плюс»: три бруса толщиной 2, пересекающиеся в центре.
  static List<GridPos> _plus(int halfArm) {
    final cells = <GridPos>{};
    for (var a = -halfArm; a <= halfArm; a++) {
      for (var u = 0; u <= 1; u++) {
        for (var v = 0; v <= 1; v++) {
          cells.add((a, u, v)); // брус вдоль X
          cells.add((u, a, v)); // вдоль Y
          cells.add((u, v, a)); // вдоль Z
        }
      }
    }
    return cells.toList();
  }

  /// Дискретный шар радиуса [r] (в ячейках).
  static List<GridPos> _sphere(double r) {
    final n = r.ceil();
    return [
      for (var x = -n; x <= n; x++)
        for (var y = -n; y <= n; y++)
          for (var z = -n; z <= n; z++)
            if (x * x + y * y + z * z <= r * r + 0.26) (x, y, z),
    ];
  }

  // ── Назначение стрелок с гарантией решаемости ─────────────────────────────

  static Map<GridPos, Dir6> _assignSolvable(
      List<GridPos> cells, math.Random rng) {
    final remaining = cells.toSet();
    final result = <GridPos, Dir6>{};
    final free = <Dir6>[];

    while (remaining.isNotEmpty) {
      final order = remaining.toList()..shuffle(rng);
      GridPos? picked;
      Dir6? pickedDir;
      for (final cell in order) {
        free.clear();
        for (final d in Dir6.values) {
          if (_rayClear(cell, d, remaining)) free.add(d);
        }
        if (free.isNotEmpty) {
          picked = cell;
          pickedDir = free[rng.nextInt(free.length)];
          break;
        }
      }
      // Кубик со свободным лучом существует всегда (см. комментарий класса);
      // assert — страховка от регрессий в _rayClear.
      assert(picked != null, 'разборка застряла — ошибка в _rayClear');
      if (picked == null) break;
      result[picked] = pickedDir!;
      remaining.remove(picked);
    }
    return result;
  }

  /// Свободен ли луч из [cell] вдоль [d] среди ячеек [occupied] (сама ячейка
  /// не считается).
  static bool _rayClear(GridPos cell, Dir6 d, Set<GridPos> occupied) {
    final (dx, dy, dz) = d.step;
    var (x, y, z) = cell;
    for (var i = 0; i < _maxRay; i++) {
      x += dx;
      y += dy;
      z += dz;
      if (occupied.contains((x, y, z))) return false;
    }
    return true;
  }
}
