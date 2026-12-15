// ГЕНЕРАТОР 360°-ПАНОРАМ НЕБА: рисует equirectangular-панорамы (X — долгота,
// Y — широта) под темы ГЛАВ игры (lib/game/chapters.dart) и пишет их в
// assets/sky/. В игре панорама становится окружением (Environment.panorama →
// кубмапа Skybox): небо честно вращается вместе с орбитой камеры на все 360°.
//
// Художественная задача: фон ПРИЯТНЫЙ, но не спорящий с кубиками за внимание.
// Поэтому всё мягкое: перьевые края облаков (skybox сэмплится nearest — жёсткая
// кромка показала бы «пиксели» кубмапы), широкий тёплый ореол светила, а ниже
// горизонта — светлое «облачное море» вместо обычной тёмной земли: камера
// смотрит на фигуру чуть сверху, и нижняя полусфера видна почти всегда.
//
// Согласование с игрой:
//   • светило стоит там, КУДА реально светит свет сцены (−sunDirection из
//     TapAwayGame._puzzleGraphics) — освещение кубиков «сходится» с небом;
//   • у ночных тем — звёзды и луна (то же место, светит она);
//   • цвета каждой темы — семья uiTop/uiBottom её главы (chapters.dart).
//
// Запуск:  dart run tool/gen_sky.dart   (перегенерация детерминирована;
//          одна панорама: dart run tool/gen_sky.dart sky_winter.jpg)
import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

const int _w = 2048, _h = 1024;

// Куда светит солнце сцены (TapAwayGame): Vector3(-0.45, -1.0, -0.55).
// Светило на небе — противоположное направление, нормированное.
final _V _sunDir = _V(0.45, 1.0, 0.55).norm();

/// Все параметры «художника» одной темы. Цвета — семья uiTop/uiBottom главы.
class _SkyTheme {
  const _SkyTheme({
    required this.file,
    required this.stops, // базовый градиент по высоте: (h, цвет), h ∈ [−1, 1]
    required this.cloudShadow, // облака: тень и…
    required this.cloudLit, // …подсвеченная сторона
    required this.cloudWarm, // тёплая тонировка у светила
    required this.seaShadow, // «облачное море» ниже горизонта: тень и…
    required this.seaLit, // …свет
    required this.haze, // дымка у горизонта
    required this.sunCore, // ядро светила
    required this.sunHalo, // ближний ореол
    required this.sunGlow, // широкое сияние на квадрант
    required this.glow, // сила широкого сияния (0..1)
    this.stars = 0, // доля пикселей-звёзд над горизонтом (0 — днём)
    this.aurora = false, // рисовать сполохи северного сияния
    this.cloudCover = 1.0, // множитель покрытия облаков (<1 — их меньше)
  });

  final String file;
  final List<(double, _C)> stops;
  final _C cloudShadow, cloudLit, cloudWarm;
  final _C seaShadow, seaLit;
  final _C haze;
  final _C sunCore, sunHalo, sunGlow;
  final double glow;
  final double stars;
  final bool aurora;
  final double cloudCover;
}

const List<_SkyTheme> _themes = [
  // ── День (глава «Небеса») — прежнее небо игры ──────────────────────────────
  _SkyTheme(
    file: 'sky.jpg',
    stops: [
      (-1.00, _C(143, 185, 228)),
      (-0.45, _C(169, 205, 239)),
      (-0.12, _C(216, 234, 250)),
      (0.00, _C(234, 245, 255)),
      (0.10, _C(200, 226, 249)),
      (0.30, _C(127, 184, 244)),
      (0.55, _C(89, 162, 240)),
      (1.00, _C(63, 132, 223)),
    ],
    cloudShadow: _C(196, 216, 238),
    cloudLit: _C(255, 255, 255),
    cloudWarm: _C(255, 240, 214),
    seaShadow: _C(186, 210, 236),
    seaLit: _C(247, 251, 255),
    haze: _C(233, 244, 254),
    sunCore: _C(255, 251, 238),
    sunHalo: _C(255, 239, 194),
    sunGlow: _C(255, 233, 200),
    glow: 0.20,
  ),
  // ── Мятное утро — свежее бирюзовое небо ────────────────────────────────────
  _SkyTheme(
    file: 'sky_mint.jpg',
    stops: [
      (-1.00, _C(146, 205, 190)),
      (-0.45, _C(173, 220, 206)),
      (-0.12, _C(216, 242, 233)),
      (0.00, _C(236, 251, 245)),
      (0.10, _C(198, 239, 226)),
      (0.30, _C(120, 210, 187)),
      (0.55, _C(74, 190, 168)),
      (1.00, _C(47, 160, 148)),
    ],
    cloudShadow: _C(190, 222, 212),
    cloudLit: _C(255, 255, 253),
    cloudWarm: _C(255, 248, 219),
    seaShadow: _C(181, 216, 205),
    seaLit: _C(245, 253, 250),
    haze: _C(230, 249, 241),
    sunCore: _C(255, 253, 240),
    sunHalo: _C(255, 245, 200),
    sunGlow: _C(250, 240, 200),
    glow: 0.18,
  ),
  // ── Закат — тёплый персиково-оранжевый ─────────────────────────────────────
  _SkyTheme(
    file: 'sky_sunset.jpg',
    stops: [
      (-1.00, _C(214, 160, 138)),
      (-0.45, _C(233, 184, 156)),
      (-0.12, _C(252, 216, 180)),
      (0.00, _C(255, 233, 200)),
      (0.10, _C(255, 210, 168)),
      (0.30, _C(250, 168, 120)),
      (0.55, _C(226, 128, 102)),
      (1.00, _C(158, 100, 128)),
    ],
    cloudShadow: _C(216, 156, 148),
    cloudLit: _C(255, 240, 222),
    cloudWarm: _C(255, 224, 170),
    seaShadow: _C(224, 172, 148),
    seaLit: _C(255, 240, 220),
    haze: _C(255, 232, 202),
    sunCore: _C(255, 248, 224),
    sunHalo: _C(255, 214, 150),
    sunGlow: _C(255, 190, 130),
    glow: 0.34,
  ),
  // ── Сумерки — фиолетово-розовый час ────────────────────────────────────────
  _SkyTheme(
    file: 'sky_dusk.jpg',
    stops: [
      (-1.00, _C(148, 138, 190)),
      (-0.45, _C(172, 160, 210)),
      (-0.12, _C(214, 198, 236)),
      (0.00, _C(238, 222, 244)),
      (0.10, _C(216, 186, 232)),
      (0.30, _C(172, 138, 216)),
      (0.55, _C(132, 106, 196)),
      (1.00, _C(84, 72, 152)),
    ],
    cloudShadow: _C(168, 148, 200),
    cloudLit: _C(248, 236, 250),
    cloudWarm: _C(255, 214, 214),
    seaShadow: _C(170, 152, 206),
    seaLit: _C(240, 228, 248),
    haze: _C(236, 220, 244),
    sunCore: _C(255, 240, 230),
    sunHalo: _C(255, 200, 190),
    sunGlow: _C(240, 170, 190),
    glow: 0.28,
    stars: 0.0006,
  ),
  // ── Звёздная ночь — глубокая синева, луна и звёзды ────────────────────────
  _SkyTheme(
    file: 'sky_night.jpg',
    stops: [
      (-1.00, _C(52, 68, 110)),
      (-0.45, _C(62, 82, 128)),
      (-0.12, _C(88, 110, 158)),
      (0.00, _C(112, 134, 178)),
      (0.10, _C(84, 106, 156)),
      (0.30, _C(52, 74, 128)),
      (0.55, _C(35, 54, 104)),
      (1.00, _C(20, 32, 72)),
    ],
    cloudShadow: _C(58, 76, 118),
    cloudLit: _C(142, 162, 204),
    cloudWarm: _C(196, 206, 232),
    seaShadow: _C(58, 76, 120),
    seaLit: _C(122, 142, 186),
    haze: _C(104, 126, 172),
    sunCore: _C(250, 250, 244), // луна
    sunHalo: _C(214, 224, 244),
    sunGlow: _C(170, 190, 228),
    glow: 0.22,
    stars: 0.0035,
    cloudCover: 0.7,
  ),
  // ── Аврора — тёмная бирюза и сполохи сияния ────────────────────────────────
  _SkyTheme(
    file: 'sky_aurora.jpg',
    stops: [
      (-1.00, _C(44, 84, 84)),
      (-0.45, _C(54, 98, 96)),
      (-0.12, _C(80, 126, 122)),
      (0.00, _C(104, 148, 142)),
      (0.10, _C(76, 122, 118)),
      (0.30, _C(46, 92, 92)),
      (0.55, _C(30, 70, 74)),
      (1.00, _C(16, 44, 52)),
    ],
    cloudShadow: _C(52, 88, 88),
    cloudLit: _C(130, 168, 162),
    cloudWarm: _C(180, 214, 200),
    seaShadow: _C(50, 88, 88),
    seaLit: _C(116, 156, 150),
    haze: _C(96, 138, 132),
    sunCore: _C(246, 250, 246), // луна
    sunHalo: _C(206, 232, 224),
    sunGlow: _C(150, 210, 194),
    glow: 0.18,
    stars: 0.003,
    aurora: true,
    cloudCover: 0.55,
  ),
  // ── Зимний вечер (новогоднее событие) — синева с розовым светом у горизонта,
  // редкие звёзды, светлые снежные облака ───────────────────────────────────
  _SkyTheme(
    file: 'sky_winter.jpg',
    stops: [
      (-1.00, _C(150, 166, 212)),
      (-0.45, _C(178, 192, 232)),
      (-0.12, _C(222, 228, 248)),
      (0.00, _C(248, 236, 246)),
      (0.10, _C(218, 212, 242)),
      (0.30, _C(156, 164, 224)),
      (0.55, _C(104, 120, 198)),
      (1.00, _C(58, 74, 152)),
    ],
    cloudShadow: _C(172, 182, 224),
    cloudLit: _C(252, 250, 255),
    cloudWarm: _C(255, 226, 238),
    seaShadow: _C(178, 192, 230),
    seaLit: _C(246, 248, 255),
    haze: _C(242, 236, 250),
    sunCore: _C(255, 252, 246),
    sunHalo: _C(255, 226, 234),
    sunGlow: _C(236, 196, 226),
    glow: 0.24,
    stars: 0.0012,
    cloudCover: 0.85,
  ),
];

/// Без аргументов — все панорамы; иначе только названные файлы:
///   dart run tool/gen_sky.dart sky_winter.jpg
void main(List<String> args) {
  final sw = Stopwatch()..start();
  Directory('assets/sky').createSync(recursive: true);
  for (final theme in _themes) {
    if (args.isNotEmpty && !args.contains(theme.file)) continue;
    final image = img.Image(width: _w, height: _h, numChannels: 3);
    for (var py = 0; py < _h; py++) {
      // Широта: v=0 — зенит (+π/2), v=1 — надир (−π/2).
      final v = (py + 0.5) / _h;
      final lat = (0.5 - v) * math.pi;
      final y = math.sin(lat), r = math.cos(lat);
      for (var px = 0; px < _w; px++) {
        // Долгота: u=0.5 — центр панорамы (−Z), как в equirectToSkybox движка.
        final u = (px + 0.5) / _w;
        final lon = (u - 0.5) * 2 * math.pi;
        final d = _V(math.sin(lon) * r, y, -math.cos(lon) * r);
        final c = _shade(theme, d, px, py);
        image.setPixelRgb(px, py, c.r, c.g, c.b);
      }
    }
    final out = 'assets/sky/${theme.file}';
    File(out).writeAsBytesSync(img.encodeJpg(image, quality: 88));
    final kb = File(out).lengthSync() ~/ 1024;
    stdout.writeln('готово: $out (${_w}x$_h, $kb КиБ)');
  }
  stdout.writeln('всего: ${sw.elapsed}');
}

/// Цвет неба темы [t] по направлению взгляда [d] (единичный вектор).
/// [px]/[py] — пиксель панорамы (для детерминированных звёзд).
_C _shade(_SkyTheme t, _V d, int px, int py) {
  final h = d.y; // −1 (надир) .. 1 (зенит)
  final sunDot = math.max(0.0, d.dot(_sunDir));
  // Тепло к стороне светила (для тонировки облаков и неба).
  final warm = math.pow(sunDot, 3).toDouble();

  var c = _skyBase(t, h);

  // Звёзды — над горизонтом, реже к дымке; рисуем ДО облаков (облако накрывает).
  if (t.stars > 0 && h > 0.05) {
    final s = _hash(px, py, 977);
    if (s > 1 - t.stars * math.min(1.0, h * 3)) {
      final twinkle = 0.55 + 0.45 * _hash(px, py, 1231);
      c = c.mix(const _C(246, 248, 252), twinkle);
    }
  }

  // Северное сияние: две «занавеси», волнующиеся по долготе, выше 8° широты.
  if (t.aurora && h > 0.12) {
    final wave1 =
        0.32 + 0.16 * math.sin(3.0 * math.atan2(d.x, -d.z) + 1.2) +
        0.10 * _fbm(d.x * 2.1 + 31.0, d.y * 2.1, d.z * 2.1);
    final band1 = math.exp(-math.pow((h - wave1) / 0.14, 2).toDouble());
    final wave2 =
        0.58 + 0.12 * math.sin(2.0 * math.atan2(d.x, -d.z) - 0.7) +
        0.08 * _fbm(d.x * 1.7 - 12.0, d.y * 1.7, d.z * 1.7 + 5.0);
    final band2 = math.exp(-math.pow((h - wave2) / 0.18, 2).toDouble());
    // Рябь вдоль занавеси, чтобы сияние «горело», а не было полосой.
    final ripple =
        0.6 + 0.4 * _fbm(d.x * 5.0 + 7.0, d.y * 5.0, d.z * 5.0 - 3.0);
    c = c.mix(const _C(92, 229, 132), (band1 * 0.5 * ripple).clamp(0.0, 0.5));
    c = c.mix(const _C(157, 140, 255), (band2 * 0.34 * ripple).clamp(0.0, 0.34));
  }

  // Широкое сияние вокруг светила — греет весь квадрант ещё до облаков.
  c = c.mix(t.sunGlow, t.glow * math.pow(sunDot, 7).toDouble());

  if (h >= 0) {
    // ── Облака над горизонтом: мягкие «ватные» кучевые ─────────────────────
    // Анизотропный масштаб (Y плотнее) — пухлые, но слегка приплюснутые.
    final p = _V(d.x * 2.3, d.y * 3.4, d.z * 2.3);
    final d0 = _fbm(p.x + 11.7, p.y + 5.2, p.z + 3.9);
    // Покрытие: у горизонта облаков больше (перспективное сгущение), в зените
    // — редкие отдельные «острова».
    final thr = _lerp(0.50, 0.615, math.min(1.0, h * 1.45)) +
        (1 - t.cloudCover) * 0.1;
    final density = _smooth(thr, thr + 0.24, d0);
    if (density > 0) {
      // Дешёвая «объёмность»: второй сэмпл шума, смещённый к светилу, — где
      // плотность в сторону света падает, там подсвеченный край.
      final q = _V(
        p.x + _sunDir.x * 0.30,
        p.y + _sunDir.y * 0.30,
        p.z + _sunDir.z * 0.30,
      );
      final d1 = _fbm(q.x + 11.7, q.y + 5.2, q.z + 3.9);
      final lit = ((0.55 + (d0 - d1) * 2.6)).clamp(0.0, 1.0);
      var cloud = t.cloudShadow.mix(t.cloudLit, lit);
      cloud = cloud.mix(t.cloudWarm, 0.28 * warm); // тёплые края
      c = c.mix(cloud, density * 0.92);
    }
  } else {
    // ── «Облачное море» ниже горизонта: светлая перина вместо земли ────────
    final p = _V(d.x * 1.7, d.y * 2.6, d.z * 1.7);
    final d0 = _fbm(p.x - 7.3, p.y + 21.4, p.z + 9.1);
    final depth = math.min(1.0, -h * 1.6); // 0 у горизонта → 1 к надиру
    final density = _smooth(0.38, 0.66, d0) * _lerp(0.55, 0.95, depth);
    if (density > 0) {
      final q = _V(
        p.x + _sunDir.x * 0.35,
        p.y + _sunDir.y * 0.35,
        p.z + _sunDir.z * 0.35,
      );
      final d1 = _fbm(q.x - 7.3, q.y + 21.4, q.z + 9.1);
      final lit = ((0.55 + (d0 - d1) * 2.2)).clamp(0.0, 1.0);
      var cloud = t.seaShadow.mix(t.seaLit, lit);
      cloud = cloud.mix(t.cloudWarm, 0.18 * warm);
      c = c.mix(cloud, density);
    }
  }

  // Дымка у горизонта: сшивает облака и «море» в одну мягкую полосу.
  final haze = 1.0 - math.min(1.0, h.abs() / 0.14);
  if (haze > 0) c = c.mix(t.haze, haze * 0.55);

  // Светило ПОВЕРХ облаков: ядро с аналитически мягкой кромкой + два ореола.
  c = c.mix(t.sunHalo, 0.85 * math.pow(sunDot, 130).toDouble());
  c = c.mix(t.sunCore, _smooth(0.99955, 0.99993, sunDot));

  return c;
}

/// Базовый вертикальный градиент неба темы по высоте [h] ∈ [−1, 1].
_C _skyBase(_SkyTheme t, double h) {
  final stops = t.stops;
  for (var i = 1; i < stops.length; i++) {
    if (h <= stops[i].$1) {
      final (h0, c0) = stops[i - 1];
      final (h1, c1) = stops[i];
      return c0.mix(c1, _smooth(h0, h1, h));
    }
  }
  return stops.last.$2;
}

// ── Шум: детерминированный 3D value-noise + fbm ─────────────────────────────
// Никакого Random: панорамы обязаны быть одинаковыми в каждом прогоне.

double _hash(int x, int y, int z) {
  var n = x * 374761393 + y * 668265263 + z * 1440662683;
  n = (n ^ (n >> 13)) * 1274126177;
  n ^= n >> 16;
  return (n & 0x7fffffff) / 0x7fffffff;
}

double _noise(double x, double y, double z) {
  final xi = x.floor(), yi = y.floor(), zi = z.floor();
  final fx = _smoothF(x - xi), fy = _smoothF(y - yi), fz = _smoothF(z - zi);
  final c000 = _hash(xi, yi, zi), c100 = _hash(xi + 1, yi, zi);
  final c010 = _hash(xi, yi + 1, zi), c110 = _hash(xi + 1, yi + 1, zi);
  final c001 = _hash(xi, yi, zi + 1), c101 = _hash(xi + 1, yi, zi + 1);
  final c011 = _hash(xi, yi + 1, zi + 1), c111 = _hash(xi + 1, yi + 1, zi + 1);
  final x00 = _lerp(c000, c100, fx), x10 = _lerp(c010, c110, fx);
  final x01 = _lerp(c001, c101, fx), x11 = _lerp(c011, c111, fx);
  return _lerp(_lerp(x00, x10, fy), _lerp(x01, x11, fy), fz);
}

/// 5 октав, нормировано в [0, 1].
double _fbm(double x, double y, double z) {
  var sum = 0.0, amp = 0.5, f = 1.0, norm = 0.0;
  for (var i = 0; i < 5; i++) {
    sum += amp * _noise(x * f, y * f, z * f);
    norm += amp;
    amp *= 0.5;
    f *= 2.0;
  }
  return sum / norm;
}

double _lerp(double a, double b, double t) => a + (b - a) * t;
double _smoothF(double t) => t * t * (3 - 2 * t);
double _smooth(double e0, double e1, double x) {
  final t = ((x - e0) / (e1 - e0)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

class _V {
  const _V(this.x, this.y, this.z);
  final double x, y, z;
  double dot(_V o) => x * o.x + y * o.y + z * o.z;
  _V norm() {
    final l = math.sqrt(x * x + y * y + z * z);
    return _V(x / l, y / l, z / l);
  }
}

class _C {
  const _C(this.r, this.g, this.b);
  final int r, g, b;
  _C mix(_C o, double t) => _C(
    (r + (o.r - r) * t).round().clamp(0, 255),
    (g + (o.g - g) * t).round().clamp(0, 255),
    (b + (o.b - b) * t).round().clamp(0, 255),
  );
}
