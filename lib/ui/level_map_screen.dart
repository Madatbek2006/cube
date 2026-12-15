import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/chapters.dart';
import '../game/cube_visuals.dart' show kCubePalette;
import '../game/progress.dart';
import 'game_screen.dart';
import 'menu_sky.dart';
import 'style.dart';
import 'weather_layer.dart';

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

/// Высота облачной «шапки» (конца ленты) — выше обычной ячейки, чтобы сплошной
/// облачный «потолок» накрывал весь верх экрана, а дорога уходила в него.
const double _capH = 340;

/// Сколько заблокированных уровней показываем выше текущего.
const int _lookahead = 30;

class _LevelMapScreenState extends State<LevelMapScreen> {
  int? _current; // null — прогресс ещё грузится
  Map<int, int> _stars = const {};

  /// Всего накоплено звёзд — «валюта» звёздных ворот (не тратится, только растёт).
  int get _totalStars => _stars.values.fold(0, (a, b) => a + b);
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
        _offsetFor(
          level,
          _scroll!.position.viewportDimension,
          MediaQuery.paddingOf(context).top,
        ),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
      );
    }
  }

  /// Смещение прокрутки, центрирующее уровень [level] (reverse-список: offset
  /// меряется от низа, уровень n занимает [(n-1)..n]*_tileH).
  ///
  /// [topInset] — высота статус-бара. Лента идёт ПОД него (см. [build]), значит
  /// верхняя полоса вьюпорта наполовину скрыта системной панелью и шапкой:
  /// центруем по ВИДИМОЙ части, иначе кружок «ты здесь» уезжал бы вверх, под
  /// кнопку «назад».
  double _offsetFor(int level, double viewport, double topInset) {
    final center = (level - 1) * _tileH + _tileH / 2;
    return math.max(0, center - (viewport - topInset) / 2);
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
        body: MenuSky(
          child: current == null
              // Кадр до резолва prefs (он мгновенный — спиннер не нужен), но
              // растянуть его надо: shrink схлопнул бы Container в 0×0, и вместо
              // градиента на кадр мелькнул бы белый фон темы.
              ? const SizedBox.expand()
              : Stack(
                  children: [
                    // Лента идёт до самых краёв экрана, кроме низа.
                    //
                    // Обернуть её в SafeArea целиком нельзя: ListView клипует
                    // рисование по вьюпорту, а вьюпорт, обрезанный инсетом, до
                    // края экрана не доставал — вдоль него оставалась полоса
                    // фонового градиента. Над белым облачным «концом ленты» это
                    // и есть тот самый шов. По бокам он ровно такой же, просто
                    // повёрнутый: в ландшафте вырез камеры даёт padding.left/
                    // right, и полоса встала бы вертикально. Теперь вьюпорт
                    // доходит до края, а у облачной ячейки верхние 60% высоты
                    // (_CloudCapPainter.baseY = 204) — сплошное белое: с запасом
                    // на любой статус-бар.
                    //
                    // Плата: кружки уровней проезжают ПОД статус-баром, где
                    // Android забирает тапы себе. Терпимо — карта прокручивается,
                    // кружок всегда можно подвинуть ниже. Лечить это паддингом
                    // ленты НЕЛЬЗЯ: паддинг вернёт полосу фона, то есть шов.
                    //
                    // Низ — исключение: под нижней панелью навигации (Android,
                    // 3 кнопки) тап по кружку не дойдёт совсем, а «прокрутить
                    // ниже низа» нельзя. Боковые инсеты кружкам не нужны:
                    // амплитуда дорожки ограничена (_pathX), она держится
                    // центра и до вырезов не дотягивается.
                    SafeArea(
                      top: false,
                      left: false,
                      right: false,
                      child: LayoutBuilder(
                        builder: (context, box) {
                          // Контроллер создаётся один раз, когда известна высота
                          // вьюпорта — сразу с центровкой на текущем уровне.
                          _scroll ??= ScrollController(
                            initialScrollOffset: _offsetFor(
                              current,
                              box.maxHeight,
                              MediaQuery.paddingOf(context).top,
                            ),
                          );
                          return ListView.builder(
                            controller: _scroll,
                            reverse: true,
                            // Обычные ячейки — _tileH; облачная шапка сверху выше.
                            itemExtentBuilder: (i, _) =>
                                i == current + _lookahead ? _capH : _tileH,
                            // +1 — облачный «конец ленты» над последним уровнем.
                            itemCount: current + _lookahead + 1,
                            itemBuilder: (_, i) {
                              // Самый верхний элемент — гряда облаков с замком:
                              // «горизонт», куда уходит дорога. Держится на
                              // _lookahead впереди, поэтому с прогрессом список
                              // растёт и лента продолжается за облака.
                              if (i == current + _lookahead) {
                                return _CloudCap(
                                  level: current + _lookahead + 1,
                                  width: box.maxWidth,
                                );
                              }
                              final level = i + 1;
                              // Уровень открыт, только если до него дошли И
                              // «звёздные ворота» его главы уже пройдены —
                              // иначе с карты можно было бы зайти в закрытую
                              // главу в обход порога (правило одно на игру,
                              // см. isLevelUnlockedByStars).
                              final gated = !isLevelUnlockedByStars(
                                level,
                                _totalStars,
                              );
                              return _LevelTile(
                                level: level,
                                current: current,
                                stars: _stars[level] ?? 0,
                                // Порог показываем на ПЕРВОМ уровне закрытой
                                // главы: там дорога упирается в ворота, и
                                // игроку нужно число, а не голый замок.
                                starsRequired:
                                    gated &&
                                        level ==
                                            chapterForLevel(level).firstLevel
                                    ? chapterForLevel(level).starsRequired
                                    : null,
                                width: box.maxWidth,
                                onTap: level <= current && !gated
                                    ? () => _openLevel(level)
                                    : null,
                              );
                            },
                          );
                        },
                      ),
                    ),
                    // Погода по времени года — над дорожкой, под шапкой.
                    const Positioned.fill(child: SeasonalWeather()),
                    // Шапка поверх дорожки: назад + сумма звёзд. Единственное,
                    // что обязано остаться под системными панелями, — поэтому
                    // SafeArea теперь только здесь, а не вокруг всего экрана.
                    SafeArea(
                      bottom: false,
                      child: Padding(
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
                                    '$_totalStars',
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
                    ),
                  ],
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
    this.starsRequired,
  });

  final int level;
  final int current;
  final int stars; // лучший результат (0 — не пройден/не играл)

  /// Порог «звёздных ворот» под кружком — только у первого уровня закрытой
  /// главы. null — ворот здесь нет (или они уже пройдены).
  final int? starsRequired;
  final double width;
  final VoidCallback? onTap; // null — уровень заблокирован

  @override
  Widget build(BuildContext context) {
    // Заперт и «ещё не дошёл», и «дошёл, но ворота главы закрыты» — оба случая
    // приходят как onTap == null, и выглядеть должны одинаково (замок).
    final locked = onTap == null;
    final isCurrent = level == current && !locked;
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
          // Мягкий ореол за текущим кружком — «ты здесь».
          if (isCurrent)
            Positioned(
              left: x - 54,
              top: nodeCenterY - 54,
              width: 108,
              height: 108,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [Color(0x5957CE6B), Color(0x0057CE6B)],
                      stops: [0.42, 1.0],
                    ),
                  ),
                ),
              ),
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
                  // Текущий уровень — с белым кольцом-обводкой, чтобы выделялся.
                  shape: isCurrent
                      ? const CircleBorder(
                          side: BorderSide(color: Colors.white, width: 3),
                        )
                      : const CircleBorder(),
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
                // Ворота главы: сколько ВСЕГО звёзд надо накопить, чтобы сюда
                // пустили. Без числа замок не объясняет, что делать дальше.
                if (starsRequired != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 14,
                              color: kStarGold,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '$starsRequired',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: kInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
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
    // «Конфетти» по краям дорожки — рисуем ПЕРВЫМ (под точками), чтобы дорога
    // оставалась чистой. Разноцветные фигурки разных форм и размеров:
    // квадратики, кружки, полоски, треугольнички. Random сеется номером уровня —
    // карта стабильна между перерисовками.
    final rng = math.Random(level * 31 + 7);
    final deco = Paint();
    for (var i = 0; i < 5; i++) {
      final side = rng.nextBool(); // левое или правое поле
      final cx = side
          ? 10 + rng.nextDouble() * 52
          : width - 62 + rng.nextDouble() * 52;
      final cy = 12 + rng.nextDouble() * (_tileH - 24);
      final s = 12 + rng.nextDouble() * 16; // 12..28 — крупнее прежних
      deco.color = kCubePalette[rng.nextInt(kCubePalette.length)].withValues(
        alpha: 0.30 + rng.nextDouble() * 0.22,
      );
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(rng.nextDouble() * math.pi);
      switch (rng.nextInt(4)) {
        case 0: // скруглённый квадрат
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: s, height: s),
              Radius.circular(s * 0.28),
            ),
            deco,
          );
        case 1: // кружок
          canvas.drawCircle(Offset.zero, s * 0.5, deco);
        case 2: // полоска-конфетти
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: s * 1.5,
                height: s * 0.5,
              ),
              Radius.circular(s * 0.25),
            ),
            deco,
          );
        default: // треугольник
          final h = s * 0.95;
          final tri = Path()
            ..moveTo(0, -h * 0.6)
            ..lineTo(h * 0.55, h * 0.4)
            ..lineTo(-h * 0.55, h * 0.4)
            ..close();
          canvas.drawPath(tri, deco);
      }
      canvas.restore();
    }

    // Дорожка — цепочка круглых белых точек по синусоиде. Глобальная сетка
    // t = level−0.5 + k/6 стыкуется у соседних ячеек (одинаковый шаг). Под
    // кружком точки пропускаем (|t−level| < 0.3). Каждая точка с мягкой тенью.
    final dotShadow = Paint()
      ..color = kInk.withValues(alpha: 0.14)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    final dot = Paint()..color = Colors.white;
    for (var k = 0; k < 6; k++) {
      final t = level - 0.5 + k / 6;
      if ((t - level).abs() < 0.3) continue;
      final c = Offset(_pathX(t, width), (level + 0.5 - t) * _tileH);
      canvas.drawCircle(c.translate(0, 2), 7, dotShadow);
      canvas.drawCircle(c, 6.5, dot);
    }
  }

  @override
  bool shouldRepaint(_PathSegmentPainter old) =>
      old.level != level || old.width != width;
}

// ── Облачный «конец ленты»: дорога уходит в облака, сверху замок ─────────────

/// Верхушка карты: дорога уходит в СПЛОШНОЙ облачный «потолок», накрывающий весь
/// верх экрана; на нём — замок: «дальше закрыто, откроется по мере прохождения».
/// Это не стена: [_lookahead] держит облака на запас впереди, поэтому с каждым
/// пройденным уровнем список удлиняется и дорога продолжается за облака.
class _CloudCap extends StatelessWidget {
  const _CloudCap({required this.level, required this.width});

  /// «Виртуальный» номер облачной ячейки (current + _lookahead + 1) — чтобы
  /// синусоида [_pathX] бесшовно стыковалась с сегментом уровня под облаками.
  final int level;
  final double width;

  @override
  Widget build(BuildContext context) {
    // Замок висит на дороге у самой кромки облаков — чуть ниже, на фоне неба,
    // чтобы белый кружок читался: «дорога упирается в закрытые ворота».
    final lockY = _capH * 0.6 + 40;
    final lockX = _pathX((level - 0.5) + (_capH - lockY) / _tileH, width);
    return RepaintBoundary(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _CloudCapPainter(level, width)),
          ),
          // Замок у входа в облака — «откроется, когда дойдёшь».
          Positioned(
            left: lockX - 31,
            top: lockY - 31,
            width: 62,
            height: 62,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(
                  color: kInk.withValues(alpha: 0.08),
                  width: 1,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: kSoftShadow,
                    blurRadius: 14,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Center(
                child: Icon(
                  Icons.lock_rounded,
                  size: 30,
                  color: kInk.withValues(alpha: 0.7),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Рисует хвост дорожки, ныряющий в сплошной облачный «потолок» на всю ширину.
class _CloudCapPainter extends CustomPainter {
  _CloudCapPainter(this.level, this.width);

  final int level;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final capH = size.height; // = _capH
    // Нижняя кромка облачного потолка: всё выше — сплошные облака.
    final baseY = capH * 0.6;
    // Точка входа дороги в облака (t = level + 0.5) и её X.
    final vanishX = _pathX(level + 0.5, width);

    // 1) Хвост дороги — те же точки, что на уровнях: поднимаются снизу (стык
    //    с уровнем под облаками, y = capH) вверх и ныряют под облачный потолок.
    final dotShadow = Paint()
      ..color = kInk.withValues(alpha: 0.14)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    final dot = Paint()..color = Colors.white;
    for (var t = level - 0.5; ; t += 1 / 6) {
      final y = capH - (t - (level - 0.5)) * _tileH;
      if (y < baseY - 30) break; // ушли под облака
      final c = Offset(_pathX(t, width), y);
      canvas.drawCircle(c.translate(0, 2), 7, dotShadow);
      canvas.drawCircle(c, 6.5, dot);
    }

    // 2) Сплошной облачный потолок: верх залит прямоугольником (уходит за край
    //    экрана), низ — пышная бугристая кромка облаков на всю ширину.
    // Мягкая тень под кромкой — отделяет облака от неба.
    _ceiling(
      canvas,
      baseY,
      vanishX,
      Paint()
        ..color = kInk.withValues(alpha: 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      dy: 9,
    );
    // Плотное тело: заливка сверху + бугры по нижней кромке. Заливка уходит
    // далеко ВВЕРХ за пределы ячейки — чтобы при оверскролле (bounce на iOS/
    // macOS) над потолком не открывался синий фон; рисуем поверх границ бокса.
    final white = Paint()..color = Colors.white;
    canvas.drawRect(Rect.fromLTWH(-4, -2000, width + 8, baseY + 2000), white);
    _ceiling(canvas, baseY, vanishX, white, dy: 0);
    // Лёгкое перо по самой кромке — чтобы край не был «вырезан».
    _ceiling(
      canvas,
      baseY,
      vanishX,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      dy: 1,
    );
  }

  /// Бугристая нижняя кромка потолка: сплошной ряд перекрывающихся кругов на всю
  /// ширину + крупный «портал» у входа дороги [vx] (под замком). [dy] — сдвиг
  /// вниз (для тени). Круги непрозрачны — перекрытия не дают швов.
  void _ceiling(Canvas c, double baseY, double vx, Paint p, {double dy = 0}) {
    // Шаг подобран так, чтобы соседние круги гарантированно перекрывались.
    final cols = math.max(7, (width / 62).round());
    for (var i = 0; i <= cols; i++) {
      final cx = width * i / cols;
      final r = 40 + 9 * math.sin(i * 1.3);
      final cy = baseY - 6 + 7 * math.cos(i * 2.1) + dy;
      c.drawCircle(Offset(cx, cy), r, p);
    }
    // «Портал» — крупное облако там, где дорога уходит вверх.
    c.drawCircle(Offset(vx, baseY - 30 + dy), 56, p);
    c.drawCircle(Offset(vx - 46, baseY - 4 + dy), 42, p);
    c.drawCircle(Offset(vx + 48, baseY - 6 + dy), 44, p);
  }

  @override
  bool shouldRepaint(_CloudCapPainter old) =>
      old.level != level || old.width != width;
}
