import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:tiny3d/build/material.dart';
import 'package:tiny3d/render/cpu_texture.dart';
import 'package:tiny3d/render/mesh.dart';
import 'package:vector_math/vector_math_64.dart';

import 'directions.dart';

/// «Конфетная» палитра кубиков. Индекс цвета приходит из генератора уровня.
const List<Color> kCubePalette = [
  Color(0xFFFF5A5F), // красный
  Color(0xFFFF9F2E), // оранжевый
  Color(0xFFFFD34E), // жёлтый
  Color(0xFF57CE6B), // зелёный
  Color(0xFF3BB4F6), // голубой
  Color(0xFF7A6CF0), // фиолетовый
  Color(0xFFF067C2), // розовый
  Color(0xFF2FD6C3), // бирюзовый
];

/// ============================================================================
/// ВИЗУАЛ КУБИКА: процедурный атлас текстур + канонический меш
/// ============================================================================
///
/// Атлас 256×256 из четырёх ячеек 128×128 (размер — степень двойки, как требует
/// CpuTexture):
///
///   ┌─────────┬─────────┐
///   │ стрелка │  точка  │   стрелка — боковые грани (указывает «вверх» ячейки);
///   ├─────────┼─────────┤   точка (⊙) — грань, СКВОЗЬ которую кубик вылетает;
///   │  крест  │ пустая  │   крест (⊗) — противоположная, «хвостовая» грань.
///   └─────────┴─────────┘
///
/// Ячейка рисует скруглённую «подушку» с фаской — так плоский бокс читается как
/// скруглённый кубик без лишней геометрии. На каждый цвет палитры — свой атлас
/// (софт-рендер читает цвет попиксельно из текстуры).

/// Материалы кубиков по палитре (по одному на цвет). Вызывается при загрузке
/// движка и на границе глав: у каждой главы своя палитра (chapters.dart),
/// атлас перепекается под её цвета. [palette] по умолчанию — базовая.
Future<List<Material>> buildCubeMaterials({
  List<Color> palette = kCubePalette,
}) async {
  return [for (final color in palette) Material.textured(await _buildAtlas(color))];
}

/// Во сколько раз растеризуем атлас плотнее базовой сетки 256×256. Рисунок
/// векторный (пути/градиенты), поэтому масштаб даёт чистую детализацию: при 2×
/// атлас 512×512 (ячейки 256px) — стрелки/декали заметно чётче на крупных
/// гранях. Размер обязан быть степенью двойки (см. CpuTexture).
const int _kAtlasScale = 2;

Future<CpuTexture> _buildAtlas(Color base) async {
  const cell = 128.0;
  const size = 256 * _kAtlasScale;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()))
    // Рисуем в координатах базовой сетки 256, растеризуем в size×size.
    ..scale(_kAtlasScale.toDouble());

  _paintFace(canvas, const Offset(0, 0), base, _Decal.arrow);
  _paintFace(canvas, const Offset(cell, 0), base, _Decal.dot);
  _paintFace(canvas, const Offset(0, cell), base, _Decal.cross);
  _paintFace(canvas, const Offset(cell, cell), base, _Decal.none);

  final image = await recorder.endRecording().toImage(size, size);
  final texture = await CpuTexture.fromImage(image);
  image.dispose();
  return texture;
}

enum _Decal { arrow, dot, cross, none }

Color _lighten(Color c, double k) => Color.lerp(c, const Color(0xFFFFFFFF), k)!;
Color _darken(Color c, double k) => Color.lerp(c, const Color(0xFF000000), k)!;

void _paintFace(Canvas canvas, Offset origin, Color base, _Decal decal) {
  const s = 128.0;
  final rect = Rect.fromLTWH(origin.dx, origin.dy, s, s);

  // 1) Вся ячейка — тёмная кромка (это «рёбра» кубика на стыках граней).
  //    Лёгкий градиент кромки: сверху чуть светлее — рёбра «ловят свет».
  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        [_darken(base, 0.38), _darken(base, 0.52)],
      ),
  );

  // 2) Скруглённая «подушка» грани с вертикальной фаской-градиентом:
  //    яркая верхняя кромка, сочная середина, тёплое затемнение снизу.
  final pillow = RRect.fromRectAndRadius(rect.deflate(7), const Radius.circular(24));
  canvas.drawRRect(
    pillow,
    Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        [_lighten(base, 0.38), _lighten(base, 0.12), base, _darken(base, 0.18)],
        [0.0, 0.30, 0.62, 1.0],
      ),
  );

  // 3) Глянцевый отсвет — мягкое светлое пятно в верхней части «подушки»
  //    (радиальный градиент, как блик на леденце).
  canvas.drawRRect(
    RRect.fromRectAndRadius(rect.deflate(10), const Radius.circular(22)),
    Paint()
      ..shader = ui.Gradient.radial(
        Offset(rect.left + s * 0.34, rect.top + s * 0.24),
        s * 0.52,
        [const Color(0x59FFFFFF), const Color(0x00FFFFFF)],
      ),
  );

  // 4) Внутренняя тень снизу — грань выглядит выпуклой, а не наклеенной.
  canvas.drawRRect(
    RRect.fromRectAndRadius(rect.deflate(9), const Radius.circular(22)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..shader = ui.Gradient.linear(
        rect.bottomCenter,
        rect.center,
        [_darken(base, 0.22).withValues(alpha: 0.55), const Color(0x00000000)],
      ),
  );

  // 5) Блик сверху — тонкая светлая дуга по кромке.
  canvas.drawRRect(
    RRect.fromRectAndRadius(rect.deflate(12), const Radius.circular(20)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.centerLeft + Offset(0, s * 0.1),
        [const Color(0x80FFFFFF), const Color(0x00FFFFFF)],
      ),
  );

  if (decal == _Decal.none) return;

  // 6) Декаль: сначала мягкая тень, затем белый рисунок.
  final center = rect.center;
  void drawDecal(Color color, Offset shift) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    switch (decal) {
      case _Decal.arrow:
        // Стрелка вверх: остриё + прямоугольное древко со скруглением.
        final path = Path()
          ..moveTo(center.dx + shift.dx, rect.top + 26 + shift.dy)
          ..lineTo(center.dx + 30 + shift.dx, rect.top + 60 + shift.dy)
          ..lineTo(center.dx + 12 + shift.dx, rect.top + 60 + shift.dy)
          ..lineTo(center.dx + 12 + shift.dx, rect.bottom - 28 + shift.dy)
          ..lineTo(center.dx - 12 + shift.dx, rect.bottom - 28 + shift.dy)
          ..lineTo(center.dx - 12 + shift.dx, rect.top + 60 + shift.dy)
          ..lineTo(center.dx - 30 + shift.dx, rect.top + 60 + shift.dy)
          ..close();
        canvas.drawPath(path, paint);
      case _Decal.dot:
        // «Остриё на нас»: кольцо + точка в центре.
        final c = center + shift;
        canvas.drawCircle(
          c,
          30,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 9,
        );
        canvas.drawCircle(c, 11, paint);
      case _Decal.cross:
        // «Оперение от нас»: кольцо с крестом.
        final c = center + shift;
        final ring = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round;
        canvas.drawCircle(c, 30, ring);
        const a = 15.0;
        canvas.drawLine(c + const Offset(-a, -a), c + const Offset(a, a), ring);
        canvas.drawLine(c + const Offset(-a, a), c + const Offset(a, -a), ring);
      case _Decal.none:
        break;
    }
  }

  drawDecal(const Color(0x33000000), const Offset(0, 4));
  drawDecal(const Color(0xF2FFFFFF), Offset.zero);
}

// ── Канонический меш ─────────────────────────────────────────────────────────

/// Меш кубика размера [size] с центром в (0,0,0). Стрелки боковых граней
/// указывают в +Z, грань +Z — «точка» (выход), грань −Z — «крест» (хвост).
/// Видимый размер кубика в клетке сетки (клетка = 1.0). 1.0 — кубики смыкаются
/// вплотную, без зазоров. Соприкасающиеся внутренние грани соседей отсекаются
/// backface-culling'ом (материал односторонний), поэтому z-файтинга на стыках
/// нет. Анимаций, вдвигающих кубик в соседа (тряска/отскок), больше нет — блок-
/// ированный кубик доезжает до преграды и встаёт вплотную (CubeEntity.slideTo),
/// так что взаимопроникновения («коррозии») кубиков не возникает.
const double kCubeSize = 1.0;

/// Меш кубика, СРАЗУ развёрнутый в направление [dir] (поворот запечён в
/// вершины, кратен 90° — координаты остаются осевыми, точными). Трансформация
/// объекта при этом остаётся без поворота, а значит:
///   • локальные координаты меша совпадают с осями сетки уровня — колбэк [ao]
///     может сэмплировать занятость соседних клеток без пересчёта поворотов;
///   • AABB кубика не меняется, пикинг по коробке остаётся точным.
///
/// [ao] — необязательная запечённая ambient occlusion: вызывается для каждой
/// вершины каждой грани с УГЛОМ кубика (координаты ±size/2, в осях сетки) и
/// НАРУЖНОЙ нормалью грани; возвращает множитель яркости 0..1. Кубики в толще
/// кластера затемняются в углах — фигура читается объёмной.
Mesh buildCubeMesh({
  double size = kCubeSize,
  Dir6 dir = Dir6.zPlus,
  double Function(Vector3 corner, Vector3 normal)? ao,
}) {
  final h = size / 2;
  // Отступ внутрь ячейки атласа, чтобы соседние ячейки не «протекали» по краям.
  const pad = 5.0 / 256.0;
  Rect cellUv(int cx, int cy) => Rect.fromLTRB(
        cx * 0.5 + pad,
        cy * 0.5 + pad,
        cx * 0.5 + 0.5 - pad,
        cy * 0.5 + 0.5 - pad,
      );
  final arrow = cellUv(0, 0), dot = cellUv(1, 0), cross = cellUv(0, 1);

  final tris = <MeshTriangle>[];

  // Грань по 4 углам: a-b — «верхний» край текстуры (куда указывает стрелка),
  // d-c — нижний. Намотку (лицом наружу) чинит _outward — куб центрирован.
  void face(Vector3 a, Vector3 b, Vector3 c, Vector3 d, Rect uv) {
    final va = MeshVertex(a, Vector2(uv.left, uv.top));
    final vb = MeshVertex(b, Vector2(uv.right, uv.top));
    final vc = MeshVertex(c, Vector2(uv.right, uv.bottom));
    final vd = MeshVertex(d, Vector2(uv.left, uv.bottom));
    tris.add(_outward(va, vb, vc));
    tris.add(_outward(va, vc, vd));
  }

  // Боковые грани: верх текстуры — край z = +h (стрелка смотрит в +Z).
  face(Vector3(h, h, h), Vector3(h, -h, h), Vector3(h, -h, -h),
      Vector3(h, h, -h), arrow); // +X
  face(Vector3(-h, h, h), Vector3(-h, -h, h), Vector3(-h, -h, -h),
      Vector3(-h, h, -h), arrow); // −X
  face(Vector3(-h, h, h), Vector3(h, h, h), Vector3(h, h, -h),
      Vector3(-h, h, -h), arrow); // +Y
  face(Vector3(-h, -h, h), Vector3(h, -h, h), Vector3(h, -h, -h),
      Vector3(-h, -h, -h), arrow); // −Y
  // Торцы: выход (+Z) и хвост (−Z) — ориентация декали не важна, они круглые.
  face(Vector3(-h, h, h), Vector3(h, h, h), Vector3(h, -h, h),
      Vector3(-h, -h, h), dot); // +Z
  face(Vector3(-h, h, -h), Vector3(h, h, -h), Vector3(h, -h, -h),
      Vector3(-h, -h, -h), cross); // −Z

  // Запекаем поворот в вершины. Углы кратны 90°, поэтому после поворота
  // компоненты снова точные ±h — «прищёлкиваем» их, срезая погрешность
  // синусов/косинусов (иначе AABB и AO-сэмплинг поплыли бы на эпсилонах).
  final (yaw, pitch) = dir.orientation;
  if (yaw != 0 || pitch != 0) {
    final rot = Matrix4.rotationY(yaw)..multiply(Matrix4.rotationX(pitch));
    Vector3 snap(Vector3 v) {
      final r = rot.transformed3(v);
      return Vector3((r.x / h).roundToDouble() * h,
          (r.y / h).roundToDouble() * h, (r.z / h).roundToDouble() * h);
    }

    for (var i = 0; i < tris.length; i++) {
      final t = tris[i];
      tris[i] = MeshTriangle(
        MeshVertex(snap(t.a.position), t.a.uv),
        MeshVertex(snap(t.b.position), t.b.uv),
        MeshVertex(snap(t.c.position), t.c.uv),
      );
    }
  }

  // Запекаем AO: нормаль грани восстанавливаем из намотки (она уже наружу —
  // см. _outward; собственно поворот намотку сохраняет, у него det = +1).
  if (ao != null) {
    for (var i = 0; i < tris.length; i++) {
      final t = tris[i];
      final normal = (t.b.position - t.a.position)
          .cross(t.c.position - t.a.position)
        ..normalize();
      tris[i] = MeshTriangle(
        MeshVertex(t.a.position, t.a.uv, ao: ao(t.a.position, normal)),
        MeshVertex(t.b.position, t.b.uv, ao: ao(t.b.position, normal)),
        MeshVertex(t.c.position, t.c.uv, ao: ao(t.c.position, normal)),
      );
    }
  }

  return Mesh(tris);
}

/// Разворачивает треугольник лицом наружу (нормаль от центра куба) — тот же
/// приём, что в Primitives движка.
MeshTriangle _outward(MeshVertex a, MeshVertex b, MeshVertex c) {
  final n = (b.position - a.position).cross(c.position - a.position);
  final centroid = (a.position + b.position + c.position) / 3.0;
  return n.dot(centroid) >= 0 ? MeshTriangle(a, b, c) : MeshTriangle(a, c, b);
}
