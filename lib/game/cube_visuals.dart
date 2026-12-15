import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:tiny3d/build/material.dart';
import 'package:tiny3d/render/cpu_texture.dart';
import 'package:tiny3d/render/mesh.dart';
import 'package:vector_math/vector_math_64.dart';

import 'directions.dart';
import 'skins.dart';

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
/// [style] и [arrow] — скины из коллекции (lib/game/skins.dart).
Future<List<Material>> buildCubeMaterials({
  List<Color> palette = kCubePalette,
  CubeStyle style = CubeStyle.classic,
  ArrowStyle arrow = ArrowStyle.classic,
}) async {
  return [
    for (final color in palette)
      Material.textured(await _buildAtlas(color, style, arrow)),
  ];
}

/// Нарисовать грань кубика в [rect] — тем же кодом, что и атлас: превью
/// скинов в коллекции показывает ровно то, что окажется на кубиках.
/// [arrowFace] — боковая грань со стрелкой; иначе — торец «точка».
void paintCubeFace(
  Canvas canvas,
  Rect rect,
  Color base, {
  CubeStyle style = CubeStyle.classic,
  ArrowStyle arrow = ArrowStyle.classic,
  bool arrowFace = true,
}) {
  canvas.save();
  canvas.translate(rect.left, rect.top);
  canvas.scale(rect.width / 128, rect.height / 128);
  _paintFace(canvas, Offset.zero, base, arrowFace ? _Decal.arrow : _Decal.dot, style, arrow);
  canvas.restore();
}

/// Во сколько раз растеризуем атлас плотнее базовой сетки 256×256. Рисунок
/// векторный (пути/градиенты), поэтому масштаб даёт чистую детализацию: при 2×
/// атлас 512×512 (ячейки 256px) — стрелки/декали заметно чётче на крупных
/// гранях. Размер обязан быть степенью двойки (см. CpuTexture).
const int _kAtlasScale = 2;

Future<CpuTexture> _buildAtlas(Color base, CubeStyle style, ArrowStyle arrow) async {
  const cell = 128.0;
  const size = 256 * _kAtlasScale;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()))
    // Рисуем в координатах базовой сетки 256, растеризуем в size×size.
    ..scale(_kAtlasScale.toDouble());

  _paintFace(canvas, const Offset(0, 0), base, _Decal.arrow, style, arrow);
  _paintFace(canvas, const Offset(cell, 0), base, _Decal.dot, style, arrow);
  _paintFace(canvas, const Offset(0, cell), base, _Decal.cross, style, arrow);
  _paintFace(canvas, const Offset(cell, cell), base, _Decal.none, style, arrow);

  final image = await recorder.endRecording().toImage(size, size);
  final texture = await CpuTexture.fromImage(image);
  image.dispose();
  return texture;
}

enum _Decal { arrow, dot, cross, none }

Color _lighten(Color c, double k) => Color.lerp(c, const Color(0xFFFFFFFF), k)!;
Color _darken(Color c, double k) => Color.lerp(c, const Color(0xFF000000), k)!;

void _paintFace(
  Canvas canvas,
  Offset origin,
  Color base,
  _Decal decal,
  CubeStyle style,
  ArrowStyle arrow,
) {
  const s = 128.0;
  final rect = Rect.fromLTWH(origin.dx, origin.dy, s, s);
  switch (style) {
    case CubeStyle.classic:
      _paintClassicBody(canvas, rect, base);
    case CubeStyle.pastel:
      _paintPastelBody(canvas, rect, base);
    case CubeStyle.neon:
      _paintNeonBody(canvas, rect, base);
    case CubeStyle.jelly:
      _paintJellyBody(canvas, rect, base);
    case CubeStyle.frost:
      _paintFrostBody(canvas, rect, base);
  }
  if (decal == _Decal.none) return;

  // Декаль: сначала тень (или свечение), затем сам рисунок — цвета по скину.
  // Сдвиг тени — координатами (сдвинутой ячейкой), а не canvas.translate:
  // поверх масштаба атласа translate даёт чуть иное сглаживание краёв.
  void layer(Color color, Offset shift, [MaskFilter? blur]) =>
      _drawDecal(canvas, rect.shift(shift), decal, arrow, color, blur);

  // Белый рисунок на почти белом кубике («снег» зимней палитры) не виден —
  // на таких гранях он тёмный, со светлой «выдавленной» кромкой. Порог выше
  // самых светлых цветов глав (лимонные ≈ 0.75): их атласы не меняются.
  final light = base.computeLuminance() > 0.8;
  if (light && (style == CubeStyle.classic || style == CubeStyle.jelly)) {
    layer(const Color(0x8CFFFFFF), const Offset(0, 3));
    layer(const Color(0xE62F4470), Offset.zero);
    return;
  }

  switch (style) {
    case CubeStyle.classic:
      layer(const Color(0x33000000), const Offset(0, 4));
      layer(const Color(0xF2FFFFFF), Offset.zero);
    case CubeStyle.pastel:
      // Цветной рисунок на светлой матовой грани, «выдавленный» светлой кромкой.
      // На белом кубике («снег») затемнённый цвет кубика — бледно-серый и
      // теряется, там рисунок мягкий тёмно-синий.
      layer(const Color(0x8CFFFFFF), const Offset(0, 3));
      layer(light ? const Color(0xFF4F6489) : _darken(base, 0.24), Offset.zero);
    case CubeStyle.neon:
      // Светящаяся трубка: размытое свечение цвета кубика + яркая сердцевина.
      layer(_lighten(base, 0.1), Offset.zero, const MaskFilter.blur(BlurStyle.normal, 6));
      layer(_lighten(base, 0.62), Offset.zero);
    case CubeStyle.jelly:
      layer(const Color(0x40000000), const Offset(0, 5));
      layer(const Color(0xFAFFFFFF), Offset.zero);
    case CubeStyle.frost:
      // Грань светлая, ледяная — рисунок цвета кубика, «вмёрзший» в лёд.
      layer(const Color(0xB3FFFFFF), const Offset(0, 3));
      layer(_darken(base, light ? 0.55 : 0.18), Offset.zero);
  }
}

/// Классическая «конфетная» грань: тёмная кромка, выпуклая подушка с фаской,
/// глянцевый отсвет и блик.
void _paintClassicBody(Canvas canvas, Rect rect, Color base) {
  const s = 128.0;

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
}

/// Рисунок грани цветом [color] (с размытием [blur] — для свечения неона).
/// Торцы («точка» и «крест») у всех скинов одинаковы — они несут смысл
/// «куда вылетит»; меняется только стрелка боковых граней ([arrow]).
void _drawDecal(
  Canvas canvas,
  Rect rect,
  _Decal decal,
  ArrowStyle arrow,
  Color color,
  MaskFilter? blur,
) {
  // Рисунок из нескольких частей (заливка + обводка, древко + наконечник +
  // оперение) кладём ОДНИМ слоем: части рисуются непрозрачно, а прозрачность
  // цвета применяется к слою целиком. Иначе полупрозрачные части на стыках
  // ложатся друг на друга вдвое плотнее — видны швы и «контур в контуре».
  canvas.saveLayer(
    rect.inflate(24),
    Paint()..color = Color.fromRGBO(0, 0, 0, color.a),
  );
  color = color.withValues(alpha: 1);
  _drawDecalShape(canvas, rect, decal, arrow, color, blur);
  canvas.restore();
}

void _drawDecalShape(
  Canvas canvas,
  Rect rect,
  _Decal decal,
  ArrowStyle arrow,
  Color color,
  MaskFilter? blur,
) {
  final center = rect.center;
  final fill = Paint()
    ..color = color
    ..style = PaintingStyle.fill
    ..maskFilter = blur;
  Paint stroke(double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..maskFilter = blur;
  final cx = center.dx;
  switch (decal) {
    case _Decal.arrow:
      switch (arrow) {
        case ArrowStyle.classic:
          // Стрелка вверх: остриё + прямоугольное древко со скруглением.
          final path = Path()
            ..moveTo(cx, rect.top + 26)
            ..lineTo(cx + 30, rect.top + 60)
            ..lineTo(cx + 12, rect.top + 60)
            ..lineTo(cx + 12, rect.bottom - 28)
            ..lineTo(cx - 12, rect.bottom - 28)
            ..lineTo(cx - 12, rect.top + 60)
            ..lineTo(cx - 30, rect.top + 60)
            ..close();
          canvas.drawPath(path, fill);
        case ArrowStyle.chevron:
          // Две «галочки» друг над другом — читается как движение вверх.
          final p = stroke(14);
          for (final dy in const [0.0, 36.0]) {
            canvas.drawPath(
              Path()
                ..moveTo(cx - 28, rect.top + 62 + dy)
                ..lineTo(cx, rect.top + 33 + dy)
                ..lineTo(cx + 28, rect.top + 62 + dy),
              p,
            );
          }
        case ArrowStyle.triangle:
          // Треугольник со скруглёнными углами (заливка + обводка тем же
          // цветом скругляет вершины). Сплошной, поэтому меньше прочих
          // стрелок — иначе «тяжелее» их; поднят так, чтобы его «центр
          // тяжести» (он у треугольника ниже середины) не тянул вниз.
          final path = Path()
            ..moveTo(cx, rect.top + 35)
            ..lineTo(cx + 28, rect.top + 85)
            ..lineTo(cx - 28, rect.top + 85)
            ..close();
          canvas.drawPath(path, fill);
          canvas.drawPath(path, stroke(10));
        case ArrowStyle.feather:
          // Стрела: наконечник, древко и два пера оперения на хвосте —
          // скошенные «лопасти» по бокам древка, как у настоящей стрелы.
          // Толщиной как остальные стрелки, но перья короче наконечника и
          // отделены от него голым древком — иначе силуэт читается «ёлкой».
          final t = rect.top;
          final head = Path()
            ..moveTo(cx, t + 24)
            ..lineTo(cx + 24, t + 51)
            ..lineTo(cx - 24, t + 51)
            ..close();
          canvas.drawPath(head, fill);
          canvas.drawPath(head, stroke(9));
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(cx - 8, t + 47, cx + 8, t + 104),
              const Radius.circular(8),
            ),
            fill,
          );
          for (final side in const [-1.0, 1.0]) {
            final vane = Path()
              ..moveTo(cx + side * 7, t + 80)
              ..lineTo(cx + side * 21, t + 90)
              ..lineTo(cx + side * 21, t + 104)
              ..lineTo(cx + side * 7, t + 94)
              ..close();
            canvas.drawPath(vane, fill);
            canvas.drawPath(vane, stroke(6));
          }
      }
    case _Decal.dot:
      // «Остриё на нас»: кольцо + точка в центре.
      canvas.drawCircle(
        center,
        30,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..maskFilter = blur,
      );
      canvas.drawCircle(center, 11, fill);
    case _Decal.cross:
      // «Оперение от нас»: кольцо с крестом.
      final ring = stroke(9);
      canvas.drawCircle(center, 30, ring);
      const a = 15.0;
      canvas.drawLine(center + const Offset(-a, -a), center + const Offset(a, a), ring);
      canvas.drawLine(center + const Offset(-a, a), center + const Offset(a, -a), ring);
    case _Decal.none:
      break;
  }
}

/// Пастель: светлая матовая грань без глянца, мягкая кромка — спокойные
/// «меловые» кубики.
void _paintPastelBody(Canvas canvas, Rect rect, Color base) {
  final p = _lighten(base, 0.45);
  canvas.drawRect(rect, Paint()..color = _darken(p, 0.16));
  final pillow = RRect.fromRectAndRadius(rect.deflate(6), const Radius.circular(26));
  canvas.drawRRect(
    pillow,
    Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        [_lighten(p, 0.3), p, _darken(p, 0.07)],
        [0.0, 0.5, 1.0],
      ),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(rect.deflate(10), const Radius.circular(22)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0x66FFFFFF),
  );
}

/// Неон: почти чёрная грань со светящейся рамкой цвета кубика.
void _paintNeonBody(Canvas canvas, Rect rect, Color base) {
  canvas.drawRect(rect, Paint()..color = _darken(base, 0.9));
  canvas.drawRRect(
    RRect.fromRectAndRadius(rect.deflate(6), const Radius.circular(22)),
    Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        [_darken(base, 0.66), _darken(base, 0.8)],
      ),
  );
  final rim = RRect.fromRectAndRadius(rect.deflate(12), const Radius.circular(18));
  canvas.drawRRect(
    rim,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..color = base
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
  );
  canvas.drawRRect(
    rim,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..color = _lighten(base, 0.45),
  );
}

/// Желе: сочная полупрозрачная на вид грань — светлая середина, свечение
/// снизу (как свет сквозь мармелад) и большой глянцевый блик.
void _paintJellyBody(Canvas canvas, Rect rect, Color base) {
  const s = 128.0;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        [_darken(base, 0.24), _darken(base, 0.38)],
      ),
  );
  final pillow = RRect.fromRectAndRadius(rect.deflate(6), const Radius.circular(28));
  canvas.drawRRect(
    pillow,
    Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        [_lighten(base, 0.5), _lighten(base, 0.18), base, _lighten(base, 0.12)],
        [0.0, 0.35, 0.72, 1.0],
      ),
  );
  canvas.drawRRect(
    pillow,
    Paint()
      ..shader = ui.Gradient.radial(
        Offset(rect.center.dx, rect.top + s * 0.95),
        s * 0.55,
        [_lighten(base, 0.5).withValues(alpha: 0.75), _lighten(base, 0.5).withValues(alpha: 0)],
      ),
  );
  canvas.drawOval(
    Rect.fromLTWH(rect.left + 16, rect.top + 12, s * 0.6, s * 0.28),
    Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter + const Offset(0, 12),
        rect.topCenter + const Offset(0, 12 + s * 0.28),
        [const Color(0xB3FFFFFF), const Color(0x00FFFFFF)],
      ),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(rect.deflate(9), const Radius.circular(25)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0x59FFFFFF),
  );
}

/// Иней (скин новогоднего события): цвет кубика сквозь лёд — светлая холодная
/// грань, голубоватая кромка, морозные узоры-«папоротники» из углов и пара
/// искр.
void _paintFrostBody(Canvas canvas, Rect rect, Color base) {
  const s = 128.0;
  const ice = Color(0xFFDDF1FF);
  final tint = Color.lerp(base, ice, 0.5)!;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        [_darken(tint, 0.18), _darken(tint, 0.3)],
      ),
  );
  final pillow = RRect.fromRectAndRadius(rect.deflate(6), const Radius.circular(24));
  canvas.drawRRect(
    pillow,
    Paint()
      ..shader = ui.Gradient.linear(
        rect.topLeft,
        rect.bottomRight,
        [_lighten(tint, 0.62), _lighten(tint, 0.3), tint, _lighten(tint, 0.18)],
        [0.0, 0.4, 0.75, 1.0],
      ),
  );
  canvas.save();
  canvas.clipRRect(pillow);
  // Иней наползает из углов: белый налёт, гуще у кромки.
  for (final (corner, radius, alpha) in [
    (rect.topLeft, s * 0.78, 0x99),
    (rect.bottomRight, s * 0.6, 0x73),
  ]) {
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          corner,
          radius,
          [Color.fromARGB(alpha, 255, 255, 255), const Color(0x00FFFFFF)],
        ),
    );
  }
  // Морозные «папоротники»: ветка из угла и боковые побеги.
  final frost = Paint()
    ..color = const Color(0xE6FFFFFF)
    ..strokeWidth = 3.6
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  void fern(Offset from, double angle, double len) {
    final dir = Offset.fromDirection(angle, len);
    canvas.drawLine(from, from + dir, frost);
    for (var i = 1; i <= 3; i++) {
      final at = from + dir * (i / 4);
      final twig = len * (0.42 - i * 0.08);
      canvas.drawLine(at, at + Offset.fromDirection(angle - 0.75, twig), frost);
      canvas.drawLine(at, at + Offset.fromDirection(angle + 0.75, twig), frost);
    }
  }

  fern(rect.topLeft + const Offset(6, 6), 0.78, s * 0.42);
  fern(rect.bottomRight - const Offset(6, 6), 0.78 + 3.1416, s * 0.34);
  canvas.restore();
  // Искры — четырёхлучевые звёздочки.
  final spark = Paint()..color = const Color(0xE6FFFFFF);
  for (final (c, r) in [
    (rect.topLeft + const Offset(s * 0.78, s * 0.2), 7.0),
    (rect.topLeft + const Offset(s * 0.2, s * 0.8), 5.0),
  ]) {
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx + r * 0.22, c.dy - r * 0.22)
        ..lineTo(c.dx + r, c.dy)
        ..lineTo(c.dx + r * 0.22, c.dy + r * 0.22)
        ..lineTo(c.dx, c.dy + r)
        ..lineTo(c.dx - r * 0.22, c.dy + r * 0.22)
        ..lineTo(c.dx - r, c.dy)
        ..lineTo(c.dx - r * 0.22, c.dy - r * 0.22)
        ..close(),
      spark,
    );
  }
  canvas.drawRRect(
    RRect.fromRectAndRadius(rect.deflate(9), const Radius.circular(22)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..color = const Color(0xD9FFFFFF),
  );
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
