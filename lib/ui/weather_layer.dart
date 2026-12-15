import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;

import '../game/daily.dart';
import '../game/settings.dart';
import '../game/weather.dart';

/// ============================================================================
/// ПОГОДА В МЕНЮ — плоский слой: снег, листопад, лепестки (как в snake)
/// ============================================================================
///
/// Какая погода сегодня — решает lib/game/weather.dart (по времени года). В
/// игре она объёмная — частицы в 3D-сцене (lib/game/season_weather.dart); в
/// меню 3D нет, здесь — этот слой. Летнего пуха в меню нет, как в snake.
/// Слой не ловит касаний и перерисовывается сам по себе
/// (RepaintBoundary): под ним ни меню, ни 3D-кадр игры не пересобираются.
/// Набор частиц фиксирован (свой seed), положение — чистая функция времени:
/// ни аллокаций частиц за кадр, ни состояния, которое надо сбрасывать.
///
/// Тикер слушает TickerMode: на скрытом маршруте и при съёмке погода стоит.

/// Погода сегодняшнего дня над меню с учётом настройки «Погода» и
/// системного «убрать анимации».
class SeasonalWeather extends StatelessWidget {
  const SeasonalWeather({super.key});

  /// Скрыть погоду совсем — для виджет-тестов (test/flutter_test_config.dart):
  /// вечная анимация не дала бы pumpAndSettle дождаться тишины.
  static bool debugHidden = false;

  @override
  Widget build(BuildContext context) {
    if (debugHidden || MediaQuery.disableAnimationsOf(context)) {
      return const SizedBox.shrink();
    }
    final weather = Weathers.of(Daily.today());
    if (weather == Weather.fluff) return const SizedBox.shrink();
    return ValueListenableBuilder<bool>(
      valueListenable: Settings.weather,
      builder: (context, on, _) =>
          on ? WeatherLayer(weather: weather) : const SizedBox.shrink(),
    );
  }
}

/// Значок погоды — для плитки «Погода» в настройках.
IconData weatherIcon(Weather w) => switch (w) {
  Weather.snow => Icons.ac_unit_rounded,
  Weather.petals => Icons.local_florist_rounded,
  Weather.fluff => Icons.wb_sunny_rounded,
  Weather.leaves => Icons.eco_rounded,
};

/// Анимированный слой погоды [weather] на весь доступный размер.
class WeatherLayer extends StatefulWidget {
  const WeatherLayer({super.key, required this.weather, this.density = 1});

  final Weather weather;
  final double density;

  @override
  State<WeatherLayer> createState() => _WeatherLayerState();
}

class _WeatherLayerState extends State<WeatherLayer>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _time = ValueNotifier(0);
  late final Ticker _ticker;
  late List<WeatherParticle> _particles;

  @override
  void initState() {
    super.initState();
    _particles = WeatherParticle.forWeather(widget.weather, widget.density);
    _ticker = createTicker((e) => _time.value = e.inMicroseconds / 1e6)
      ..start();
  }

  @override
  void didUpdateWidget(WeatherLayer old) {
    super.didUpdateWidget(old);
    if (old.weather != widget.weather || old.density != widget.density) {
      _particles = WeatherParticle.forWeather(widget.weather, widget.density);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: WeatherPainter(_time, widget.weather, _particles),
        ),
      ),
    );
  }
}

/// Одна частица погоды: снежинка, капля, лист, лепесток или пылинка в лучах.
/// Все поля — случайные константы; где частица сейчас, считает художник по
/// времени.
class WeatherParticle {
  WeatherParticle._random(math.Random rng)
    : depth = rng.nextDouble(),
      x0 = rng.nextDouble(),
      y0 = rng.nextDouble(),
      sway = 0.6 + rng.nextDouble() * 0.9,
      phase = rng.nextDouble() * math.pi * 2,
      spin = (rng.nextBool() ? 1 : -1) * (0.4 + rng.nextDouble() * 0.9),
      tone = rng.nextDouble();

  /// Набор частиц под погоду: свой seed у каждой — картина стабильна.
  static List<WeatherParticle> forWeather(Weather w, double density) {
    final base = switch (w) {
      Weather.snow => 64,
      Weather.leaves => 24,
      Weather.petals => 30,
      Weather.fluff => 0, // летом меню без погоды (как в snake)
    };
    final rng = math.Random(0x5A0 + w.index);
    final n = (base * density).round();
    return [for (var i = 0; i < n; i++) WeatherParticle._random(rng)];
  }

  /// 0 — дальняя (мелкая, медленная, бледная), 1 — ближняя (параллакс).
  final double depth;

  /// Стартовая точка в долях экрана.
  final double x0, y0;

  /// Частота покачивания (рад/с) и сдвиг фазы.
  final double sway, phase;

  /// Скорость вращения (рад/с, со знаком) — листья и лепестки.
  final double spin;

  /// 0..1 — выбор оттенка из палитры погоды.
  final double tone;
}

/// Художник погоды. Публичный — его же рисует превью tool/preview_weather.dart.
class WeatherPainter extends CustomPainter {
  WeatherPainter(this.time, this.weather, this.particles)
    : super(repaint: time);

  final ValueListenable<double> time;
  final Weather weather;
  final List<WeatherParticle> particles;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = time.value;
    switch (weather) {
      case Weather.snow:
        _snow(canvas, size, t);
      case Weather.leaves:
        _leaves(canvas, size, t);
      case Weather.petals:
        _petals(canvas, size, t);
      case Weather.fluff:
        break;
    }
  }

  /// Падение по кругу с запасом сверху и снизу: частицы не появляются из
  /// ниоткуда и не исчезают на краю. Возвращает y в пикселях.
  static double _fall(WeatherParticle p, double t, double speed, double h) =>
      ((p.y0 + t * speed) % 1.2 - 0.1) * h;

  // ── Снег ───────────────────────────────────────────────────────────────────
  void _snow(Canvas canvas, Size size, double t) {
    final paint = Paint();
    final soft = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6);
    for (final f in particles) {
      final y = _fall(f, t, 0.035 + f.depth * 0.075, size.height);
      final x =
          f.x0 * size.width +
          math.sin(t * f.sway + f.phase) * (6 + f.depth * 14);
      final color = Color.fromRGBO(255, 255, 255, 0.45 + f.depth * 0.5);
      canvas.drawCircle(
        Offset(x, y),
        1.4 + f.depth * 3.2,
        (f.depth > 0.6 ? soft : paint)..color = color,
      );
    }
  }

  // ── Листопад ───────────────────────────────────────────────────────────────
  static const _leafColors = [
    Color(0xFFF2992E), // оранжевый
    Color(0xFFE2573A), // красный
    Color(0xFFF6C641), // жёлтый
    Color(0xFFC9772F), // охра
  ];

  /// Листья кружатся и «переворачиваются» (сжатие по ширине — как поворот в
  /// 3D), ветер медленно несёт их вправо.
  void _leaves(Canvas canvas, Size size, double t) {
    final w = size.width, h = size.height;
    final fill = Paint();
    final vein = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final l in particles) {
      final s = 10 + l.depth * 10; // полудлина листа
      final y = _fall(l, t, 0.05 + l.depth * 0.06, h);
      final x =
          ((l.x0 + t * (0.008 + l.depth * 0.012)) % 1.1 - 0.05) * w +
          math.sin(t * l.sway + l.phase) * (16 + l.depth * 26);
      final angle =
          l.phase + t * l.spin * 0.5 + math.sin(t * l.sway + l.phase) * 0.6;
      final flip = math.cos(t * (0.7 + l.sway * 0.6) + l.phase);
      final color = _leafColors[(l.tone * _leafColors.length).floor()];
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.scale(math.max(0.3, flip.abs()), 1);
      // Округлый лист с острым кончиком (как у липы/осины) и черешком.
      final leaf = Path()
        ..moveTo(0, -s)
        ..cubicTo(s * 0.55, -s * 0.75, s * 0.85, s * 0.2, 0, s * 0.8)
        ..cubicTo(-s * 0.85, s * 0.2, -s * 0.55, -s * 0.75, 0, -s)
        ..close();
      fill.color = color.withValues(alpha: 0.78 + l.depth * 0.2);
      canvas.drawPath(leaf, fill);
      vein
        ..strokeWidth = 0.8 + l.depth * 0.6
        ..color = Color.lerp(
          color,
          const Color(0xFF5A2A10),
          0.45,
        )!.withValues(alpha: 0.55);
      canvas.drawLine(Offset(0, -s * 0.7), Offset(0, s * 1.15), vein);
      canvas.restore();
    }
  }

  // ── Лепестки ───────────────────────────────────────────────────────────────
  static const _petalColors = [
    Color(0xFFFFB3CB),
    Color(0xFFFFD0DF),
    Color(0xFFFFE8F0),
    Color(0xFFF896B6),
  ];

  /// Лепестки цветущих деревьев: мелкие, лёгкие, их сильнее сносит ветром.
  void _petals(Canvas canvas, Size size, double t) {
    final w = size.width, h = size.height;
    final fill = Paint();
    for (final p in particles) {
      final s = 5 + p.depth * 5.5;
      final y = _fall(p, t, 0.04 + p.depth * 0.05, h);
      final x =
          ((p.x0 + t * (0.02 + p.depth * 0.025)) % 1.15 - 0.075) * w +
          math.sin(t * p.sway + p.phase) * (10 + p.depth * 18);
      final flip = math.cos(t * (0.9 + p.sway * 0.7) + p.phase);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.phase + t * p.spin);
      canvas.scale(1, math.max(0.25, flip.abs()));
      // Лепесток вишни: округлый, с выемкой на кончике.
      final petal = Path()
        ..moveTo(0, -s * 0.72)
        ..quadraticBezierTo(s * 0.32, -s * 1.05, s * 0.62, -s * 0.62)
        ..quadraticBezierTo(s * 0.85, s * 0.3, 0, s)
        ..quadraticBezierTo(-s * 0.85, s * 0.3, -s * 0.62, -s * 0.62)
        ..quadraticBezierTo(-s * 0.32, -s * 1.05, 0, -s * 0.72)
        ..close();
      final color = _petalColors[(p.tone * _petalColors.length).floor()];
      fill.color = color.withValues(alpha: 0.8 + p.depth * 0.2);
      canvas.drawPath(petal, fill);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(WeatherPainter old) =>
      old.weather != weather || old.particles != particles;
}
