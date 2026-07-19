import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/cube_visuals.dart' show kCubePalette;
import '../game/progress.dart';
import 'game_screen.dart';
import 'style.dart';

/// ============================================================================
/// КАРТА УРОВНЕЙ — извилистая «дорожка» с кружками-уровнями
/// ============================================================================
///
/// Вертикальная прокрутка: 1-й уровень внизу, дальше дорожка уходит вверх
/// (ListView reverse). Дорожка — белые точки по синусоиде, на ней кружки:
///   • пройденные — белые с номером и ЗВЁЗДАМИ под кружком (лучший результат);
///   • текущий — зелёный, крупнее, с него продолжается игра;
///   • дальше — замочки (заблокированы).
/// Уровни генерируются процедурно и бесконечны, поэтому карта просто показывает
/// текущий + запас вперёд. Тап по открытому уровню запускает его; по возврате
/// прогресс перечитывается и карта доезжает до нового текущего уровня.
class LevelMapScreen extends StatefulWidget {
  const LevelMapScreen({super.key});

  @override
  State<LevelMapScreen> createState() => _LevelMapScreenState();
}

/// Высота «ячейки» одного уровня на дорожке.
const double _tileH = 150;

/// Сколько заблокированных уровней показываем выше текущего.
const int _lookahead = 30;

class _LevelMapScreenState extends State<LevelMapScreen> {
  int? _current; // null — прогресс ещё грузится
  Map<int, int> _stars = const {};
  ScrollController? _scroll;
  bool _navigating = false; // защита от двойного push при быстрых тапах

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final level = await Progress.currentLevel();
    final stars = await Progress.starsByLevel();
    if (!mounted) return;
    final moved = _current != null && _current != level;
    setState(() {
      _current = level;
      _stars = stars;
    });
    // Уровень пройден и текущий сдвинулся — плавно доезжаем до него.
    if (moved && _scroll != null && _scroll!.hasClients) {
      _scroll!.animateTo(
        _offsetFor(level, _scroll!.position.viewportDimension),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
      );
    }
  }

  /// Смещение прокрутки, центрирующее уровень [level] (reverse-список: offset
  /// меряется от низа, уровень n занимает [(n-1)..n]*_tileH).
  double _offsetFor(int level, double viewport) {
    final center = (level - 1) * _tileH + _tileH / 2;
    return math.max(0, center - viewport / 2);
  }

  Future<void> _openLevel(int level) async {
    // Два быстрых тапа (по одному или разным кружкам) не должны пушить два
    // GameScreen: каждый — свой TapAwayGame с 3D-движком, это дорого.
    if (_navigating) return;
    _navigating = true;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => GameScreen(initialLevel: level)),
    );
    _navigating = false;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    return AnnotatedRegion(
      value: kSystemUiStyle,
      child: Scaffold(
        body: Container(
          decoration: menuBackground(),
          child: SafeArea(
            child: current == null
                ? const SizedBox.shrink() // prefs читаются мгновенно — без спиннера
                : Stack(
                    children: [
                      LayoutBuilder(
                        builder: (context, box) {
                          // Контроллер создаётся один раз, когда известна высота
                          // вьюпорта — сразу с центровкой на текущем уровне.
                          _scroll ??= ScrollController(
                            initialScrollOffset: _offsetFor(
                              current,
                              box.maxHeight,
                            ),
                          );
                          return ListView.builder(
                            controller: _scroll,
                            reverse: true,
                            itemExtent: _tileH,
                            itemCount: current + _lookahead,
                            itemBuilder: (_, i) {
                              final level = i + 1;
                              return _LevelTile(
                                level: level,
                                current: current,
                                stars: _stars[level] ?? 0,
                                width: box.maxWidth,
                                onTap: level <= current
                                    ? () => _openLevel(level)
                                    : null,
                              );
                            },
                          );
                        },
                      ),
                      // Шапка поверх дорожки: назад + сумма звёзд.
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            RoundButton(
                              icon: Icons.arrow_back_rounded,
                              onTap: () => Navigator.maybePop(context),
                            ),
                            const Spacer(),
                            Pill(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    size: 22,
                                    color: kStarGold,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${_stars.values.fold(0, (a, b) => a + b)}',
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: kInk,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

// ── Ячейка уровня: сегмент дорожки + кружок + звёзды ─────────────────────────

/// Горизонталь дорожки в точке [t] (t — «дробный номер уровня»). Синусоида
/// между полями; одна формула у всех ячеек — сегменты стыкуются бесшовно.
/// Амплитуда ограничена: на широких экранах (ландшафт/планшет) дорожка без
/// капа уезжала к самым краям — под шапку и далеко от центра взгляда.
double _pathX(double t, double width) {
  final amplitude = math.min(width / 2 - 76, 150.0);
  return width / 2 + math.sin(t * 0.9) * amplitude;
}

class _LevelTile extends StatelessWidget {
  const _LevelTile({
    required this.level,
    required this.current,
    required this.stars,
    required this.width,
    required this.onTap,
  });

  final int level;
  final int current;
  final int stars; // лучший результат (0 — не пройден/не играл)
  final double width;
  final VoidCallback? onTap; // null — уровень заблокирован

  @override
  Widget build(BuildContext context) {
    final isCurrent = level == current;
    final locked = level > current;
    final d = isCurrent ? 68.0 : 58.0; // текущий кружок крупнее
    final x = _pathX(level.toDouble(), width);
    // Кружок чуть выше центра ячейки — под ним остаётся место для звёзд.
    const nodeCenterY = 64.0;

    return RepaintBoundary(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _PathSegmentPainter(level, width)),
          ),
          Positioned(
            left: x - 45,
            top: nodeCenterY - d / 2,
            width: 90,
            child: Column(
              children: [
                Material(
                  color: locked
                      ? Colors.white.withValues(alpha: 0.45)
                      : (isCurrent
                            ? kAccentGreen
                            : Colors.white.withValues(alpha: 0.92)),
                  shape: const CircleBorder(),
                  elevation: locked ? 0 : (isCurrent ? 8 : 4),
                  shadowColor: isCurrent
                      ? kAccentGreen.withValues(alpha: 0.6)
                      : kSoftShadow,
                  child: InkWell(
                    onTap: onTap,
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: d,
                      height: d,
                      child: Center(
                        child: locked
                            ? Icon(
                                Icons.lock_rounded,
                                size: 24,
                                color: kInk.withValues(alpha: 0.4),
                              )
                            : Text(
                                '$level',
                                style: TextStyle(
                                  fontSize: isCurrent ? 26 : 22,
                                  fontWeight: FontWeight.w900,
                                  color: isCurrent ? Colors.white : kInk,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
                // Звёзды — только под сыгранными уровнями (включая переигранный
                // текущий): лучший результат, «сколько звёзд получал».
                if (!locked && (stars > 0 || level < current))
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: StarsRow(count: stars, size: 15, spacing: 0.5),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Сегмент дорожки одной ячейки: белые точки по синусоиде [_pathX] на участке
/// t ∈ [level−0.5, level+0.5) + пара декоративных кубиков палитры по полям.
class _PathSegmentPainter extends CustomPainter {
  _PathSegmentPainter(this.level, this.width);

  final int level;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = Colors.white.withValues(alpha: 0.85);
    // 6 точек на ячейку (шаг 1/6 «уровня»), сетка глобальная — стыкуется с
    // соседними ячейками. Точки под кружком (|t−level| < 0.3) пропускаем.
    for (var k = 0; k < 6; k++) {
      final t = level - 0.5 + k / 6;
      if ((t - level).abs() < 0.3) continue;
      final y = (level + 0.5 - t) * _tileH;
      canvas.drawCircle(Offset(_pathX(t, width), y), 4.5, dot);
    }

    // Декоративные кубики по полям — повёрнутые квадратики цветов игры.
    // Random сеется номером уровня: карта стабильна между перерисовками.
    final rng = math.Random(level * 31 + 7);
    final deco = Paint();
    for (var i = 0; i < 2; i++) {
      final side = rng.nextBool(); // слева или справа от дорожки
      final cx = side
          ? 16 + rng.nextDouble() * 26
          : width - 42 + rng.nextDouble() * 26;
      final cy = 20 + rng.nextDouble() * (_tileH - 40);
      final s = 8 + rng.nextDouble() * 8;
      deco.color = kCubePalette[rng.nextInt(kCubePalette.length)].withValues(
        alpha: 0.35,
      );
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(rng.nextDouble() * math.pi / 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: s, height: s),
          const Radius.circular(3),
        ),
        deco,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PathSegmentPainter old) =>
      old.level != level || old.width != width;
}
