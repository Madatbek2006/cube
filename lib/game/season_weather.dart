import 'dart:math' as math;
import 'dart:typed_data';

import 'package:tiny3d/build/material.dart';
import 'package:tiny3d/math/aabb3d.dart';
import 'package:tiny3d/math/transform3d.dart';
import 'package:tiny3d/render/cpu_texture.dart';
import 'package:tiny3d/render/mesh.dart';
import 'package:tiny3d/world/game_object.dart';
import 'package:vector_math/vector_math_64.dart';

import 'weather.dart';

/// ============================================================================
/// ПОГОДА В 3D-СЦЕНЕ — снег, листопад, лепестки, летний пух (из snake)
/// ============================================================================
///
/// Все хлопья — ОДИН меш, пересобираемый каждый кадр (один вызов отрисовки):
/// сотни снежинок отдельными объектами стоили бы сотни вызовов. Вырез по
/// альфе вместо смешивания — сортировать хлопья не нужно, и процессорный путь
/// рисует их так же дёшево.
///
/// Отличие от snake — камера: там она висит над островом, здесь кружит по
/// орбите вокруг фигуры. Поэтому хлопья живут в коробке вокруг ФИГУРЫ, и вся
/// коробка (размер, скорости, сами хлопья) масштабируется дистанцией камеры
/// ([update], `scale`): на маленьком уровне и на огромном, при любом зуме
/// погода на экране выглядит одинаково. Хлопья ближе 40% дистанции к глазу
/// не рисуются: на объектив они не налетают пятнами.
class SeasonWeather {
  SeasonWeather(this.weather, {int seed = 5}) : _rnd = math.Random(seed) {
    final kind = _kinds[weather]!;
    _kind = kind;
    for (var i = 0; i < kind.count; i++) {
      _flakes.add(
        _Flake(
          x: (_rnd.nextDouble() * 2 - 1) * _r,
          y: (_rnd.nextDouble() * 2 - 1) * _r,
          z: (_rnd.nextDouble() * 2 - 1) * _r,
          size:
              kind.size.$1 + _rnd.nextDouble() * (kind.size.$2 - kind.size.$1),
          fall:
              kind.fall.$1 + _rnd.nextDouble() * (kind.fall.$2 - kind.fall.$1),
          sprite: kind.sprites[_rnd.nextInt(kind.sprites.length)],
          phase: _rnd.nextDouble() * 100,
          spin: (_rnd.nextDouble() * 2 - 1) * 2.2,
        ),
      );
    }
    _data = Float32List(kind.count * 6 * Mesh.floatsPerVertex);
    _mesh = Mesh.flat(Float32List(6 * Mesh.floatsPerVertex));
    object = GameObject3D(
      mesh: _mesh,
      material: Material(
        albedo: _atlas,
        unlit: true,
        doubleSided: true,
        alphaCutoff: 0.5,
        // Снежинка тенью фигуру не пятнает.
        castShadow: false,
      ),
      transform: Transform3D(),
      isStatic: false,
    );
  }

  final Weather weather;
  final math.Random _rnd;
  late final _Kind _kind;
  final List<_Flake> _flakes = [];
  late final Float32List _data;
  late final Mesh _mesh;
  late final GameObject3D object;
  final AABB3D _bounds = AABB3D(Vector3.zero(), Vector3.zero());
  double _t = 0;

  /// Полуразмер коробки вокруг фигуры при `scale` = 1 (камера на дистанции
  /// [kBaseDistance]): половина дистанции — коробка чуть шире кадра у фигуры,
  /// хлопья не тратятся на то, чего камера не видит ни под каким углом.
  static const double _r = 6;

  /// Дистанция камеры, под которую подобраны размеры и скорости ([_kinds] —
  /// числа snake, там коробка того же порядка).
  static const double kBaseDistance = 12;

  static final Map<Weather, _Kind> _kinds = {
    // Снег: густо, мелко, падает ровно и чуть покачивается.
    Weather.snow: const _Kind(
      count: 360,
      size: (0.09, 0.16),
      fall: (0.7, 1.3),
      sway: 0.25,
      sprites: [0],
      billboard: true,
    ),
    // Листопад: крупные листья кружатся и качаются из стороны в сторону.
    Weather.leaves: const _Kind(
      count: 140,
      // Камера на орбите дальше, чем в snake, — листья крупнее.
      size: (0.32, 0.46),
      fall: (0.45, 0.8),
      sway: 0.7,
      sprites: [1, 2, 3, 4],
      billboard: false,
    ),
    // Лепестки сакуры: мелкие, медленные, летят далеко вбок.
    Weather.petals: const _Kind(
      count: 180,
      size: (0.14, 0.21),
      fall: (0.3, 0.55),
      sway: 0.9,
      sprites: [5, 6],
      billboard: false,
    ),
    // Летний пух: редкий, плывёт почти на месте.
    Weather.fluff: const _Kind(
      count: 70,
      size: (0.12, 0.18),
      fall: (0.05, 0.15),
      sway: 0.6,
      sprites: [7],
      billboard: true,
    ),
  };

  /// Сдвинуть хлопья на [dt] и развернуть к камере [eye]. [scale] —
  /// дистанция камеры / [kBaseDistance]: во столько раз больше коробка.
  /// Дальше [far] от глаза хлопья не рисуются: туман глубины сцены красит
  /// дальнее в цвет неба, и листья за фигурой выходили белыми чёрточками.
  void update(
    double dt,
    Vector3 eye,
    double scale, {
    double far = double.infinity,
  }) {
    _t += dt;
    final k = _kind;
    for (final f in _flakes) {
      f.y -= f.fall * dt;
      // Ветер — общий снос плюс своё покачивание.
      f.x += (0.25 + math.sin(_t * 0.7 + f.phase) * k.sway) * dt;
      f.z += math.cos(_t * 0.9 + f.phase * 1.3) * k.sway * 0.6 * dt;
      if (f.y < -_r) {
        f.y += 2 * _r;
        f.x = (_rnd.nextDouble() * 2 - 1) * _r;
        f.z = (_rnd.nextDouble() * 2 - 1) * _r;
      }
      // Заворот по краям коробки.
      if (f.x < -_r) f.x += 2 * _r;
      if (f.x > _r) f.x -= 2 * _r;
      if (f.z < -_r) f.z += 2 * _r;
      if (f.z > _r) f.z -= 2 * _r;
    }
    _build(eye, scale, far);
  }

  void _build(Vector3 eye, double scale, double far) {
    final d = _data;
    var o = 0;
    var x0 = double.infinity, y0 = double.infinity, z0 = double.infinity;
    var x1 = double.negativeInfinity,
        y1 = double.negativeInfinity,
        z1 = double.negativeInfinity;
    const fw = 1.0 / _sprites;
    // Углы коробки по диагонали дотягиваются до глаза — хлопья ближе 40%
    // дистанции не рисуем: у самого объектива они были бы пятнами в пол-экрана.
    final near2 = math.pow(kBaseDistance * 0.4 * scale, 2);
    final far2 = far * far;
    for (final f in _flakes) {
      final px = f.x * scale, py = f.y * scale, pz = f.z * scale;
      final ex = eye.x - px, ey = eye.y - py, ez = eye.z - pz;
      final dist2 = ex * ex + ey * ey + ez * ez;
      if (dist2 < near2 || dist2 > far2) continue;
      double ax, ay, az, bx, by, bz;
      final h = f.size * 0.5 * scale;
      if (_kind.billboard) {
        // Лицом к камере: «вправо» = верх × на-камеру, «вверх» = на-камеру ×
        // вправо.
        var cx = eye.x - px, cy = eye.y - py, cz = eye.z - pz;
        final cl = math.sqrt(cx * cx + cy * cy + cz * cz);
        if (cl < 1e-6) continue;
        cx /= cl;
        cy /= cl;
        cz /= cl;
        var rx = cz, rz = -cx; // (0,1,0) × c
        final rl = math.sqrt(rx * rx + rz * rz);
        if (rl < 1e-6) {
          rx = 1;
          rz = 0;
        } else {
          rx /= rl;
          rz /= rl;
        }
        ax = rx * h;
        ay = 0;
        az = rz * h;
        // c × r
        bx = (cy * rz) * h;
        by = (cz * rx - cx * rz) * h;
        bz = (-cy * rx) * h;
      } else {
        // Кружение: лист вертится вокруг вертикали и переворачивается.
        final phi = f.phase + _t * f.spin;
        final th = math.sin(_t * 2.1 + f.phase) * 1.2 + f.phase;
        final cp = math.cos(phi), sp = math.sin(phi);
        final ct = math.cos(th), st = math.sin(th);
        ax = cp * h;
        ay = 0;
        az = sp * h;
        // Y = (0,1,0)·cosθ + (−sinφ, 0, cosφ)·sinθ
        bx = -sp * st * h;
        by = ct * h;
        bz = cp * st * h;
      }
      final u0 = f.sprite * fw, u1 = u0 + fw;
      final blx = px - ax - bx, bly = py - ay - by, blz = pz - az - bz;
      final brx = px + ax - bx, bry = py + ay - by, brz = pz + az - bz;
      final trx = px + ax + bx, try_ = py + ay + by, trz = pz + az + bz;
      final tlx = px - ax + bx, tly = py - ay + by, tlz = pz - az + bz;
      // Нормаль — A × B (свет хлопьям не нужен, но формат её просит).
      var nx = ay * bz - az * by,
          ny = az * bx - ax * bz,
          nz = ax * by - ay * bx;
      final nl = math.sqrt(nx * nx + ny * ny + nz * nz);
      if (nl > 1e-12) {
        nx /= nl;
        ny /= nl;
        nz /= nl;
      } else {
        ny = 1;
      }
      o = _vert(d, o, blx, bly, blz, u0, 1, nx, ny, nz, px, py, pz);
      o = _vert(d, o, brx, bry, brz, u1, 1, nx, ny, nz, px, py, pz);
      o = _vert(d, o, trx, try_, trz, u1, 0, nx, ny, nz, px, py, pz);
      o = _vert(d, o, blx, bly, blz, u0, 1, nx, ny, nz, px, py, pz);
      o = _vert(d, o, trx, try_, trz, u1, 0, nx, ny, nz, px, py, pz);
      o = _vert(d, o, tlx, tly, tlz, u0, 0, nx, ny, nz, px, py, pz);
      final s = f.size * scale;
      if (px - s < x0) x0 = px - s;
      if (py - s < y0) y0 = py - s;
      if (pz - s < z0) z0 = pz - s;
      if (px + s > x1) x1 = px + s;
      if (py + s > y1) y1 = py + s;
      if (pz + s > z1) z1 = pz + s;
    }
    if (o == 0) return;
    _bounds.min.setValues(x0, y0, z0);
    _bounds.max.setValues(x1, y1, z1);
    _mesh.setFlat(Float32List.sublistView(d, 0, o), bounds: _bounds);
    object.updateWorldBounds();
  }

  static int _vert(
    Float32List d,
    int o,
    double x,
    double y,
    double z,
    double u,
    double v,
    double nx,
    double ny,
    double nz,
    double cx,
    double cy,
    double cz,
  ) {
    d[o] = x;
    d[o + 1] = y;
    d[o + 2] = z;
    d[o + 3] = u;
    d[o + 4] = v;
    d[o + 5] = 1;
    d[o + 6] = nx;
    d[o + 7] = ny;
    d[o + 8] = nz;
    d[o + 9] = cx;
    d[o + 10] = cy;
    d[o + 11] = cz;
    return o + Mesh.floatsPerVertex;
  }

  // ── Атлас хлопьев: 8 картинок 32×32 в строку ─────────────────────────────
  static const int _sprites = 8, _px = 32;

  /// 0 — снежинка, 1–4 — листья (рыжий, красный, жёлтый, бурый), 5–6 —
  /// лепестки (розовый, белый), 7 — пух.
  static final CpuTexture _atlas = _bakeAtlas();

  static CpuTexture _bakeAtlas() {
    const w = _sprites * _px, h = _px;
    final px = Uint32List(w * h);
    void put(int sprite, int x, int y, int rgb) {
      px[y * w + sprite * _px + x] =
          0xFF000000 |
          ((rgb & 0xFF) << 16) |
          (rgb & 0xFF00) |
          ((rgb >> 16) & 0xFF);
    }

    const c = (_px - 1) / 2;
    for (var y = 0; y < _px; y++) {
      for (var x = 0; x < _px; x++) {
        final dx = (x - c) / c, dy = (y - c) / c;
        final r = math.sqrt(dx * dx + dy * dy);
        // Снежинка — круг, к краю чуть голубее.
        if (r < 0.9) put(0, x, y, r < 0.55 ? 0xFFFFFF : 0xE6F0FF);
        // Лист — заострённый овал с прожилкой посередине.
        final leaf = (dx * dx) / 0.16 + math.pow(dy.abs(), 1.6) / 0.9;
        if (leaf < 1) {
          final vein = dx.abs() < 0.07;
          const colors = [0xF27A1A, 0xD8342A, 0xF6C21E, 0xA8642E];
          const veins = [0xC4560E, 0xA8221C, 0xC99412, 0x7C4620];
          for (var k = 0; k < 4; k++) {
            put(1 + k, x, y, vein ? veins[k] : colors[k]);
          }
        }
        // Лепесток — капля: круг, вытянутый к одному концу.
        final pet = dx * dx / (0.5 * (1.15 - dy * 0.45)) + dy * dy / 0.95;
        if (pet < 1) {
          put(5, x, y, r < 0.35 ? 0xFFD2E4 : 0xFFB3CF);
          put(6, x, y, r < 0.35 ? 0xFFFFFF : 0xF6EEF2);
        }
        // Пух — светлое ядро и тонкие лучи.
        final ang = math.atan2(dy, dx);
        final ray = (math.cos(ang * 6).abs() > 0.93) && r < 0.95;
        if (r < 0.3 || ray) put(7, x, y, r < 0.3 ? 0xFFFFF4 : 0xF2F2E8);
      }
    }
    return CpuTexture(w, h, px);
  }
}

class _Kind {
  const _Kind({
    required this.count,
    required this.size,
    required this.fall,
    required this.sway,
    required this.sprites,
    required this.billboard,
  });

  final int count;
  final (double, double) size, fall;
  final double sway;
  final List<int> sprites;

  /// Лицом к камере (снег, пух) или кружится сам (листья, лепестки).
  final bool billboard;
}

class _Flake {
  _Flake({
    required this.x,
    required this.y,
    required this.z,
    required this.size,
    required this.fall,
    required this.sprite,
    required this.phase,
    required this.spin,
  });

  double x, y, z;
  final double size, fall, phase, spin;
  final int sprite;
}
