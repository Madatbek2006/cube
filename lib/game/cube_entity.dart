import 'dart:math' as math;

import 'package:tiny3d/build/material.dart';
import 'package:tiny3d/math/transform3d.dart';
import 'package:tiny3d/render/mesh.dart';
import 'package:tiny3d/world/game_object.dart';
import 'package:vector_math/vector_math_64.dart';

import 'directions.dart';
import 'level_generator.dart';

/// Жизненный цикл кубика.
enum CubeState {
  /// Стоит на месте, ждёт тапа.
  idle,

  /// Едет вдоль стрелки к преграде и встаёт вплотную к ней (новая клетка).
  sliding,

  /// Толчок: коротко подаётся вперёд вдоль направления толчка и возвращается
  /// (без перемещения). Импульс от тапнутого кубика передаётся всему ряду
  /// соприкасающихся впереди — они дёргаются вместе.
  nudging,

  /// Вылетает из кластера (место в сетке уже освобождено).
  flying,

  /// Улетел достаточно далеко — можно убрать из мира.
  dead,
}

/// Один кубик уровня: клетка сетки + направление стрелки + 3D-объект движка.
/// Меш у каждого кубика СВОЙ: ориентация стрелки и ambient occlusion от соседей
/// запечены в вершины (см. buildCubeMesh), поэтому трансформация объекта — без
/// поворота, анимации двигают только позицию (кувырок вылета крутит transform).
class CubeEntity {
  CubeEntity({
    required this.gridPos,
    required this.dir,
    required this.colorIndex,
    required this.basePos,
    required Mesh mesh,
    required Material material,
  })  : _dirVec = dir.vector,
        _slideStart = basePos.clone(),
        obj = GameObject3D(
          mesh: mesh,
          material: material,
          transform: Transform3D(position: basePos.clone()),
          isStatic: false,
        );

  /// Клетка сетки. Меняется, когда кубик доезжает до преграды (см. [slideTo]).
  GridPos gridPos;
  final Dir6 dir;

  /// Индекс цвета палитры — нужен для сохранения/восстановления доски.
  final int colorIndex;

  /// Мировая позиция покоя кубика (центр клетки). Меняется при доезде к преграде.
  Vector3 basePos;

  final GameObject3D obj;
  final Vector3 _dirVec;

  CubeState state = CubeState.idle;
  double _t = 0;

  // Доезд к преграде: откуда стартовали и на сколько клеток едем вдоль стрелки.
  final Vector3 _slideStart;
  double _slideDist = 0;
  double _slideDuration = 0.2;

  // Толчок: кубик коротко подаётся вперёд вдоль направления толчка и возвращается.
  // Двигаем ВЕСЬ ряд соприкасающихся кубиков синхронно на одну и ту же величину —
  // так их взаимные зазоры сохраняются, и взаимопроникновения («коррозии») нет
  // (передний кубик ряда подаётся в свободную клетку впереди — место всегда есть).
  final Vector3 _nudgeDir = Vector3.zero();
  static const double _nudgeDuration = 0.16;
  static const double _nudgeAmp = 0.18; // на какую долю клетки подаётся вперёд

  // Направление и режим полёта. Обычный вылет — вдоль стрелки; удар молотком —
  // строго вверх, с ужиманием и вращением («разбили»).
  final Vector3 _flyDir = Vector3.zero();
  bool _smash = false;
  double _spinStart = 1.3; // с какой дистанции полёта начинать кувырок

  static const double _flyKillDistance = 30;
  static const double _smashKillTime = 0.55;

  // Сжатие от нажатия (onTapDown): кубик коротко «продавливается» и упруго
  // возвращается — палец чувствует отклик ещё ДО результата хода. Анимация
  // накладывается поверх состояния (масштаб, не позиция) и живёт только в
  // idle: любое настоящее движение снимает её (см. _clearPress).
  double _pressT = -1; // <0 — нажатия нет
  static const double _pressDuration = 0.20;
  static const double _pressDepth = 0.085; // насколько «продавливается»

  bool get alive => state != CubeState.dead;

  /// Можно ли по нему тапнуть (едущий/вылетающий/мёртвый — нельзя).
  bool get tappable => state == CubeState.idle;

  /// Нажатие пальцем (onTapDown): запустить сжатие. Только для стоящего кубика.
  void startPress() {
    if (state == CubeState.idle) _pressT = 0;
  }

  /// Снять анимацию нажатия и вернуть масштаб: настоящее движение (вылет,
  /// доезд, смэш) не должно наследовать полупродавленный масштаб.
  void _clearPress() {
    if (_pressT >= 0) {
      _pressT = -1;
      obj.transform.scale.setValues(1, 1, 1);
    }
  }

  /// Обычный вылет вдоль стрелки (путь свободен). [clearance] — дистанция
  /// (в клетках), после которой кубик гарантированно вышел из кластера и может
  /// кувыркаться, не задевая углами стенки «шахты» (считает игра по доске).
  void startFly({double clearance = 1.3}) {
    _clearPress();
    state = CubeState.flying;
    _t = 0;
    _smash = false;
    _spinStart = clearance;
    _flyDir.setFrom(_dirVec);
  }

  /// Толчок вдоль [dir]: кубик коротко подаётся вперёд и возвращается. Вызывается
  /// и для тапнутого кубика, и для каждого стоящего впереди вплотную — так толчок
  /// «передаётся» по ряду. [delay] — задержка старта (для «волны» по ряду: чем
  /// дальше кубик, тем позже дёргается). Ничего не перемещает (клетка не меняется).
  void startNudge(Vector3 dir, [double delay = 0]) {
    if (state != CubeState.idle) return;
    _clearPress();
    _nudgeDir.setFrom(dir);
    _t = -delay; // отрицательное время — ждём своей очереди в волне
    state = CubeState.nudging;
  }

  /// Удар молотком: кубик разбивается — улетает вверх, ужимаясь и вращаясь,
  /// независимо от своей стрелки.
  void startSmash() {
    _clearPress();
    state = CubeState.flying;
    _t = 0;
    _smash = true;
    _flyDir.setValues(0, 1, 0);
  }

  /// Тапнули, но впереди по стрелке кто-то стоит: кубик доезжает [cells] клеток
  /// вперёд и встаёт вплотную к преграде. Клетка сетки уже обновлена вызывающим
  /// на [newGrid] (и переставлена в _occupied); здесь двигаем точку покоя и
  /// запускаем анимацию доезда.
  void slideTo(GridPos newGrid, double cells) {
    _clearPress();
    gridPos = newGrid;
    _slideStart.setFrom(basePos);
    basePos.addScaled(_dirVec, cells); // новая точка покоя — впритык к преграде
    _slideDist = cells;
    // Чуть дольше на длинных доездах, но с потолком (не тянуть на весь кластер).
    _slideDuration = math.min(0.32, 0.10 + 0.045 * cells);
    _t = 0;
    state = CubeState.sliding;
  }

  /// Продвигает анимацию кубика. Возвращает true, если в этом кадре трансформация
  /// менялась — движку это сигнал, что кадр «грязный» и его надо перерисовать.
  /// Покоящийся кубик возвращает false (можно пропустить растеризацию).
  bool update(double dt) {
    switch (state) {
      case CubeState.idle:
        // Сжатие от нажатия: вниз и упруго обратно (sin-дуга), затем масштаб 1.
        if (_pressT < 0) return false;
        _pressT += dt;
        final k = (_pressT / _pressDuration).clamp(0.0, 1.0);
        final s = 1 - _pressDepth * math.sin(math.pi * k);
        obj.transform.scale.setValues(s, s, s);
        if (_pressT >= _pressDuration) _clearPress();
        return true;
      case CubeState.dead:
        return false;
      case CubeState.sliding:
        _t += dt;
        final k = (_t / _slideDuration).clamp(0.0, 1.0);
        final e = 1 - (1 - k) * (1 - k); // ease-out: мягкое торможение у преграды
        obj.transform.position
          ..setFrom(_slideStart)
          ..addScaled(_dirVec, _slideDist * e);
        if (_t >= _slideDuration) {
          state = CubeState.idle;
          obj.transform.position.setFrom(basePos);
        }
        return true;
      case CubeState.nudging:
        _t += dt;
        if (_t <= 0) {
          // Ещё ждём своей фазы в волне — стоим на месте.
          obj.transform.position.setFrom(basePos);
          return true;
        }
        final k = (_t / _nudgeDuration).clamp(0.0, 1.0);
        final f = _nudgeAmp * math.sin(math.pi * k); // вперёд и обратно (0→amp→0)
        obj.transform.position
          ..setFrom(basePos)
          ..addScaled(_nudgeDir, f);
        if (_t >= _nudgeDuration) {
          state = CubeState.idle;
          obj.transform.position.setFrom(basePos);
        }
        return true;
      case CubeState.flying:
        _t += dt;
        // Стартовый импульс + разгон, как будто кубик «выстрелили».
        final dist = 6 * _t + 24 * _t * _t;
        obj.transform.position
          ..setFrom(basePos)
          ..addScaled(_flyDir, dist);
        if (_smash) {
          // Разбитый кубик крутится и ужимается в точку.
          obj.transform
            ..yaw = _t * 11
            ..pitch = _t * 8;
          final s = math.max(0.0, 1 - _t / _smashKillTime);
          obj.transform.scale.setValues(s, s, s);
          if (_t >= _smashKillTime) state = CubeState.dead;
        } else {
          // Кувырок: пока кубик идёт сквозь «тоннель» в кластере, он летит ровно
          // (иначе углы цепляли бы соседей), а вырвавшись — вращается пропорцио-
          // нально пройденному пути (как будто «катится» по воздуху). Порог
          // выхода из кластера считает игра (см. startFly).
          final spin = math.max(0.0, dist - _spinStart) * 0.42;
          obj.transform
            ..yaw = spin * 1.35
            ..pitch = spin;
          if (dist > _flyKillDistance) state = CubeState.dead;
        }
        return true;
    }
  }
}
