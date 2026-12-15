import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../game/time_of_day.dart';
import 'style.dart';

/// ============================================================================
/// НЕБО МЕНЮ ПО ВРЕМЕНИ СУТОК — градиент часа, ночью звёзды и луна (из snake)
/// ============================================================================
///
/// Фон главного экрана, карты, коллекции, достижений и заставки: днём
/// голубое, на рассвете сиреневое, на закате розово-оранжевое, ночью
/// тёмно-синее со звёздами и луной (lib/game/time_of_day.dart). Меню и игра
/// живут в одном часе. За часами следит само — раз в полминуты (смена
/// плавная, шаг незаметен).
///
/// Подписи прямо на небе (заголовок CUBEWAY) берут цвет из [MenuSky.of]:
/// на тёмном небе они светлые. Значки статус-бара — тоже ([skyUiStyle]).
class MenuSky extends StatefulWidget {
  const MenuSky({super.key, required this.child});

  final Widget child;

  /// Небо меню над [context]; вне MenuSky — небо этого часа.
  static UiSky of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SkyScope>()?.sky ??
      DayLook.current().uiSky;

  /// Цвет подписи прямо на небе: тёмно-синий днём, белый в сумерки и ночью.
  static Color inkOn(UiSky sky) => sky.isDark ? Colors.white : kInk;

  @override
  State<MenuSky> createState() => _MenuSkyState();
}

class _MenuSkyState extends State<MenuSky> {
  UiSky _sky = DayLook.current().uiSky;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  void _refresh() {
    final s = DayLook.current().uiSky;
    if (mounted && s != _sky) setState(() => _sky = s);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sky = _sky;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: skyUiStyle(sky),
      child: _SkyScope(
        sky: sky,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 600),
          decoration: menuBackground(sky),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (sky.stars > 0.02)
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(painter: _StarsPainter(sky.stars)),
                    ),
                  ),
                ),
              widget.child,
            ],
          ),
        ),
      ),
    );
  }
}

class _SkyScope extends InheritedWidget {
  const _SkyScope({required this.sky, required super.child});

  final UiSky sky;

  @override
  bool updateShouldNotify(_SkyScope old) => old.sky != sky;
}

/// Звёзды (в верхних двух третях, ярче к зениту) и луна с ореолом — из snake.
class _StarsPainter extends CustomPainter {
  const _StarsPainter(this.night);

  final double night;

  @override
  void paint(Canvas canvas, Size size) {
    final a = night.clamp(0.0, 1.0);
    final rnd = math.Random(7 * 31 + 5);
    final n = (size.width * size.height / 2600).round().clamp(60, 420);
    final star = Paint();
    for (var i = 0; i < n; i++) {
      final y = math.pow(rnd.nextDouble(), 1.6) * size.height * 0.7;
      final x = rnd.nextDouble() * size.width;
      final r = 0.6 + rnd.nextDouble() * rnd.nextDouble() * 1.8;
      final k = (0.35 + rnd.nextDouble() * 0.65) * (1 - y / size.height) * a;
      star.color = const Color(0xFFF2F5FF).withValues(alpha: k.clamp(0.0, 1.0));
      canvas.drawCircle(Offset(x, y), r, star);
    }
    // Луна — когда ночь вошла в силу.
    final m = ((a - 0.4) / 0.6).clamp(0.0, 1.0);
    if (m <= 0) return;
    final c = Offset(size.width * 0.8, size.height * 0.16);
    final rad = math.min(size.width, size.height) * 0.055;
    canvas.drawCircle(
      c,
      rad * 4,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFB8C8FF).withValues(alpha: 0.35 * m),
            const Color(0x00B8C8FF),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: rad * 4)),
    );
    canvas.drawCircle(
      c,
      rad,
      Paint()..color = const Color(0xFFF1F4FF).withValues(alpha: m),
    );
    // Пара «морей» — луна, а не фонарь.
    final sea = Paint()..color = const Color(0xFFC9D2EE).withValues(alpha: m);
    canvas.drawCircle(c + Offset(-rad * 0.3, -rad * 0.2), rad * 0.28, sea);
    canvas.drawCircle(c + Offset(rad * 0.25, rad * 0.3), rad * 0.2, sea);
  }

  @override
  bool shouldRepaint(_StarsPainter old) => old.night != night;
}

/// Заголовок CUBEWAY прямо на небе меню: днём тёмно-синий со светлой
/// «выдавленной» кромкой, в сумерки и ночью — белый с тенью.
Widget skyTitle(UiSky sky) {
  final dark = sky.isDark;
  return Text(
    'CUBEWAY',
    style: TextStyle(
      fontSize: 42,
      fontWeight: FontWeight.w900,
      color: MenuSky.inkOn(sky),
      letterSpacing: 4,
      shadows: [
        Shadow(
          color: dark ? Colors.black38 : Colors.white54,
          offset: const Offset(0, 2),
        ),
      ],
    ),
  );
}
