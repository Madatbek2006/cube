// ОБЩИЙ «БРЕНД-КИТ» генераторов ассетов магазина (render_store_banner.dart,
// render_pc_card.dart). Один источник стиля — баннер телефона и карточка ПК
// всегда выглядят одинаково:
//   • фигуры уровней и одиночные кубики рендерит tiny3d тем же пайплайном,
//     что игра (LevelGenerator, AO-меши, атласы buildCubeMaterials);
//     прозрачность — двойной рендер на чёрном и белом фоне;
//   • шлейфы «вылетевших» кубиков, надпись CUBEWAY-«наклейка» (обводка,
//     объём, тень), небо игры, запись PNG.
// Библиотека без main(): сама по себе не запускается.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cube/game/cube_visuals.dart';
import 'package:cube/game/directions.dart';
import 'package:cube/game/level_generator.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:image/image.dart' as img;
import 'package:tiny3d/build/material.dart';
import 'package:tiny3d/camera3d.dart';
import 'package:tiny3d/math/transform3d.dart';
import 'package:tiny3d/render/renderer3d.dart';
import 'package:tiny3d/settings/graphics_settings.dart' show TextureFilter;
import 'package:tiny3d/world/game_object.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;

const double _kYaw = 0.65, _kPitch = 0.42; // стартовый ракурс игры (как иконка)
const double _kFovY = 42 * math.pi / 180;

// Копия TapAwayGame._aoLevels (приватна в игре).
const List<double> _aoLevels = [1.0, 0.85, 0.72, 0.60];

dynamic _aoMesh(GridPos pos, Dir6 dir, Set<GridPos> occSet) {
  bool occ(GridPos p) => occSet.contains(p);
  final (px, py, pz) = pos;
  return buildCubeMesh(dir: dir, ao: (corner, normal) {
    final nx = normal.x.round(), ny = normal.y.round(), nz = normal.z.round();
    final lx = px + nx, ly = py + ny, lz = pz + nz;
    final sxv = corner.x > 0 ? 1 : -1;
    final syv = corner.y > 0 ? 1 : -1;
    final szv = corner.z > 0 ? 1 : -1;
    int s1x = 0, s1y = 0, s1z = 0, s2x = 0, s2y = 0, s2z = 0;
    if (nx != 0) {
      s1y = syv;
      s2z = szv;
    } else if (ny != 0) {
      s1x = sxv;
      s2z = szv;
    } else {
      s1x = sxv;
      s2y = syv;
    }
    final side1 = occ((lx + s1x, ly + s1y, lz + s1z));
    final side2 = occ((lx + s2x, ly + s2y, lz + s2z));
    final diag = occ((lx + s1x + s2x, ly + s1y + s2y, lz + s1z + s2z));
    final n =
        side1 && side2 ? 3 : (side1 ? 1 : 0) + (side2 ? 1 : 0) + (diag ? 1 : 0);
    return _aoLevels[n];
  });
}

// ── 3D: сцены и прозрачный рендер ───────────────────────────────────────────

/// Сцена для рендера: объекты, центрированные в нуле, + радиус описанной сферы.
typedef Scene = (List<GameObject3D>, double);

/// Фигура уровня [level] — центрирование и габарит как в TapAwayGame._build.
Scene levelScene(int level, List<Material> materials) {
  final data = LevelGenerator.generate(level, paletteSize: materials.length);
  var minX = 1 << 30, minY = 1 << 30, minZ = 1 << 30;
  var maxX = -(1 << 30), maxY = -(1 << 30), maxZ = -(1 << 30);
  for (final c in data.cubes) {
    final (x, y, z) = c.pos;
    minX = math.min(minX, x);
    minY = math.min(minY, y);
    minZ = math.min(minZ, z);
    maxX = math.max(maxX, x);
    maxY = math.max(maxY, y);
    maxZ = math.max(maxZ, z);
  }
  final cx = (minX + maxX) / 2, cy = (minY + maxY) / 2, cz = (minZ + maxZ) / 2;
  var radius = 1.0;
  for (final c in data.cubes) {
    final (x, y, z) = c.pos;
    radius = math.max(radius, Vector3(x - cx, y - cy, z - cz).length + 0.87);
  }
  final occSet = <GridPos>{for (final c in data.cubes) c.pos};
  return (
    [
      for (final c in data.cubes)
        GameObject3D(
          mesh: _aoMesh(c.pos, c.dir, occSet),
          material: materials[c.colorIndex],
          transform: Transform3D(
              position: Vector3(c.pos.$1 - cx, c.pos.$2 - cy, c.pos.$3 - cz)),
          isStatic: false,
        )..updateWorldBounds(),
    ],
    radius,
  );
}

/// Одиночный кубик со стрелкой [dir] — декор «вылетевших».
Scene singleScene(Material material, Dir6 dir) => (
      [
        GameObject3D(
          mesh: buildCubeMesh(dir: dir),
          material: material,
          transform: Transform3D(),
          isStatic: false,
        )..updateWorldBounds(),
      ],
      Vector3(0.5, 0.5, 0.5).length + 0.4,
    );

Uint32List _render(Scene scene, ui.Color bg, int res) {
  final (objects, radius) = scene;
  final cp = math.cos(_kPitch), sp = math.sin(_kPitch);
  final sy = math.sin(_kYaw), cyw = math.cos(_kYaw);
  final dist = math.max(5.0, radius / math.tan(_kFovY / 2) * 1.24);
  final cam = Camera3D.free(
    eye: Vector3(dist * cp * sy, dist * sp, dist * cp * cyw),
    lookAt: Vector3.zero(),
    fovY: _kFovY,
    near: 0.1,
    far: 400,
  );
  cam.up.setValues(-sp * sy, cp, -sp * cyw);
  final r = Renderer3D(
    resolutionHeight: res,
    ambient: 0.56,
    sunWeight: 0.46,
    backgroundTop: bg,
    backgroundBottom: bg,
    textureFilter: TextureFilter.bilinear,
  );
  r.renderFrame(1.0, cam, objects,
      shadingMode: ShadingMode.flat, sunDirection: Vector3(-0.45, -1.0, -0.55));
  final copy = Uint32List.fromList(r.debugFrameColor);
  r.dispose();
  return copy;
}

/// Прозрачный ui.Image сцены: двойной рендер (чёрный/белый фон) — совпавшие
/// пиксели = кубики, различающиеся = фон; кроп по фактическому боксу.
Future<ui.Image> matte(Scene scene, int res) async {
  final onBlack = _render(scene, const ui.Color(0xFF000000), res);
  final onWhite = _render(scene, const ui.Color(0xFFFFFFFF), res);
  var bx0 = res, by0 = res, bx1 = -1, by1 = -1;
  for (var i = 0; i < onBlack.length; i++) {
    if (onBlack[i] == onWhite[i]) {
      final x = i % res, y = i ~/ res;
      if (x < bx0) bx0 = x;
      if (x > bx1) bx1 = x;
      if (y < by0) by0 = y;
      if (y > by1) by1 = y;
    }
  }
  final cw = bx1 - bx0 + 1, ch = by1 - by0 + 1;
  final rgba = Uint8List(cw * ch * 4);
  for (var y = by0; y <= by1; y++) {
    for (var x = bx0; x <= bx1; x++) {
      final i = y * res + x;
      if (onBlack[i] != onWhite[i]) continue;
      final v = onBlack[i]; // RGBA LE: 0xAABBGGRR
      final o = ((y - by0) * cw + (x - bx0)) * 4;
      rgba[o] = v & 0xFF;
      rgba[o + 1] = (v >> 8) & 0xFF;
      rgba[o + 2] = (v >> 16) & 0xFF;
      rgba[o + 3] = 0xFF;
    }
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(rgba);
  final descriptor = ui.ImageDescriptor.raw(buffer,
      width: cw, height: ch, pixelFormat: ui.PixelFormat.rgba8888);
  final codec = await descriptor.instantiateCodec();
  return (await codec.getNextFrame()).image;
}

// ── 2D: раскладка ───────────────────────────────────────────────────────────

/// [image] по центру (cx, cy) высотой [h] с поворотом [deg]°.
void drawCentered(Canvas c, ui.Image image, double cx, double cy, double h,
    [double deg = 0]) {
  final w = image.width * h / image.height;
  c.save();
  c.translate(cx, cy);
  c.rotate(deg * math.pi / 180);
  c.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    Rect.fromCenter(center: Offset.zero, width: w, height: h),
    Paint()..filterQuality = FilterQuality.high,
  );
  c.restore();
}

/// Клин шлейфа: от [from] в сторону [deg]° длиной [len], тает к концу.
void _trail(Canvas c, Offset from, double deg, double len, double width,
    [double alpha = 0.6]) {
  final a = deg * math.pi / 180;
  final dir = Offset(math.cos(a), math.sin(a));
  final side = Offset(-dir.dy, dir.dx) * (width / 2);
  final end = from + dir * len;
  c.drawPath(
    Path()
      ..moveTo(from.dx + side.dx, from.dy + side.dy)
      ..lineTo(end.dx, end.dy)
      ..lineTo(from.dx - side.dx, from.dy - side.dy)
      ..close(),
    Paint()
      ..shader = ui.Gradient.linear(from, end, [
        Color.fromRGBO(255, 255, 255, alpha),
        const Color(0x00FFFFFF),
      ]),
  );
}

/// Шлейф «вылетевшего» кубика высотой [size] с центром в [at]: широкий клин и
/// две тонкие «линии скорости» по бокам, все — в сторону [course]° (откуда
/// кубик прилетел). Рисовать ДО самого кубика.
void flyerTrail(Canvas c, Offset at, double size, double course) {
  final side = Offset.fromDirection((course + 90) * math.pi / 180, size * 0.34);
  _trail(c, at, course, size * 2.6, size * 0.62);
  _trail(c, at + side, course, size * 1.7, size * 0.12, 0.5);
  _trail(c, at - side, course, size * 1.5, size * 0.12, 0.5);
}

// ── Надпись-«наклейка» CUBEWAY ──────────────────────────────────────────────

const String _kTitle = 'CUBEWAY'; // как заголовок главного экрана игры
const Color _kOutline = Color(0xFF173F66); // обводка лица — тёмный kInk
const Color _kExtrude = Color(0xFF0C2944); // «объём» — ещё темнее
const double _kCap = 1456 / 2048; // высота прописных Roboto, в кеглях
const double _kTrack = 0.02, _kStroke = 0.17, _kDepth = 0.08; // в кеглях

/// σ размытия тени надписи, в кеглях. Хвост тени (~3σ) учитывают раскладки,
/// где надпись стоит у края прозрачного холста (логотип ПК).
const double kShadowBlur = 0.05;

TextPainter _word(double size, Paint fg) => TextPainter(
      text: TextSpan(
        text: _kTitle,
        style: TextStyle(
          fontFamily: 'RobotoBlack',
          fontSize: size,
          height: 1.0,
          letterSpacing: size * _kTrack,
          foreground: fg,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

Paint _stroke(Color color, double width, [double blur = 0]) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeJoin = StrokeJoin.round
  ..color = color
  ..maskFilter = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null;

/// Ширина силуэта надписи (с обводкой) на кегль 1.
double wordWidthPerSize() {
  final probe = _word(100, Paint());
  return (probe.width - 100 * _kTrack) / 100 + _kStroke;
}

/// Высота силуэта надписи (обводка + объём) на кегль 1.
const double kWordHeightPerSize = _kCap + _kStroke + _kDepth;

/// Тень → объём → обводка → заливка с бликом. Левый верхний угол силуэта
/// (с обводкой) — в [topLeft].
void paintWordmark(Canvas c, double size, Offset topLeft) {
  final stroke = size * _kStroke, depth = size * _kDepth;
  final baseline =
      _word(size, Paint()).computeDistanceToActualBaseline(TextBaseline.alphabetic);
  final capTop = baseline - _kCap * size;
  final origin = topLeft + Offset(stroke / 2, stroke / 2 - capTop);

  // Каждый слой рисуем в локальных координатах набора: так шейдер заливки
  // гарантированно привязан к буквам, а не к холсту.
  void layer(Paint p, [Offset d = Offset.zero]) {
    c.save();
    c.translate(origin.dx + d.dx, origin.dy + d.dy);
    _word(size, p).paint(c, Offset.zero);
    c.restore();
  }

  layer(_stroke(const Color(0x80081A2E), stroke + size * 0.04, size * kShadowBlur),
      Offset(0, depth + size * 0.05));
  for (var d = depth; d >= 1; d -= 1) {
    layer(_stroke(_kExtrude, stroke), Offset(0, d));
    layer(Paint()..color = _kExtrude, Offset(0, d));
  }
  layer(_stroke(_kOutline, stroke));
  layer(Paint()
    ..shader = ui.Gradient.linear(
      Offset(0, capTop),
      Offset(0, baseline),
      const [
        Color(0xFFFFFFFF),
        Color(0xFFF3F9FF),
        Color(0xFFD3E9FF),
        Color(0xFFB7DBFF),
      ],
      const [0.0, 0.5, 0.54, 1.0],
    ));
}

// ── Слоган в «пилюле» ───────────────────────────────────────────────────────

// Цвета HUD игры (lib/ui/style.dart): текст kInk, мягкая тень kSoftShadow.
const Color _kInk = Color(0xFF1E4E79);
const Color _kSoftShadow = Color(0x552266AA);

/// Белая «пилюля» со слоганом — как Pill в интерфейсе игры. Размеры по
/// умолчанию — под баннер 1024×500; крупные кадры передают свои.
class TaglinePill {
  TaglinePill(
    String text, {
    double fontSize = 30,
    this.padH = 26,
    this.padV = 16,
    this.radius = 24,
    this.shadowDy = 4,
    this.shadowBlur = 5,
    TextAlign align = TextAlign.start,
  }) : _tp = TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              fontFamily: 'RobotoBold',
              fontSize: fontSize,
              height: 1.2,
              color: _kInk,
            ),
          ),
          textAlign: align,
          textDirection: TextDirection.ltr,
        )..layout();

  final TextPainter _tp;
  final double padH, padV, radius, shadowDy, shadowBlur;

  Size get size => Size(_tp.width + padH * 2, _tp.height + padV * 2);

  /// Нарисовать с левым верхним углом в [topLeft]; вернуть прямоугольник.
  Rect paint(Canvas c, Offset topLeft) {
    final rect = topLeft & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    c.drawRRect(
      rrect.shift(Offset(0, shadowDy)),
      Paint()
        ..color = _kSoftShadow
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadowBlur),
    );
    c.drawRRect(rrect, Paint()..color = const Color(0xEBFFFFFF));
    _tp.paint(c, topLeft + Offset(padH, padV));
    return rect;
  }
}

// ── Ресурсы и запись ────────────────────────────────────────────────────────

/// Roboto из кэша Flutter SDK (иначе flutter test рисует текст квадратами):
/// 'RobotoBlack' — надпись, 'RobotoBold' — слоганы.
Future<void> loadStoreFonts() async {
  final fontsDir =
      '${Platform.environment['FLUTTER_ROOT'] ?? '/Users/madatbeknematjonov/development/flutter_3.38.10'}/bin/cache/artifacts/material_fonts';
  for (final (family, file) in const [
    ('RobotoBlack', 'Roboto-Black.ttf'),
    ('RobotoBold', 'Roboto-Bold.ttf'),
  ]) {
    final bytes = File('$fontsDir/$file').readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.view(bytes.buffer))))
        .load();
  }
}

/// Дневная 360°-панорама неба игры (2048×1024, горизонт — посередине).
Future<ui.Image> loadSky() async {
  final codec = await ui.instantiateImageCodec(
      File('assets/sky/sky.jpg').readAsBytesSync());
  return (await codec.getNextFrame()).image;
}

/// PNG в [path]. [opaque] — 24-битный RGB без альфа-канала: так требует
/// Google Play для feature graphic (Flutter сам пишет только RGBA).
Future<void> writePng(ui.Image image, String path, {bool opaque = false}) async {
  final Uint8List bytes;
  if (opaque) {
    final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    final rgb = img.Image(width: image.width, height: image.height, numChannels: 3);
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        final i = (y * image.width + x) * 4;
        rgb.setPixelRgb(x, y, rgba[i], rgba[i + 1], rgba[i + 2]);
      }
    }
    bytes = img.encodePng(rgb);
  } else {
    bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
  }
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(bytes);
  // ignore: avoid_print
  print('$path — ${image.width}×${image.height}, '
      '${(bytes.length / 1024).toStringAsFixed(0)} КБ${opaque ? ', RGB' : ''}');
}
