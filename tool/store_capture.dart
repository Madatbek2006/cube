// ОБЩИЙ ЗАХВАТ НАСТОЯЩИХ ЭКРАНОВ ИГРЫ для ассетов магазина
// (render_store_screenshots.dart, render_store_promo.dart): устройства съёмки,
// обёртка приложения, шрифты, своя модель доски для «честных» ходов, тап
// «пальцем» и ручные шаги движка. Библиотека без main(): сама по себе не
// запускается.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cube/game/cube_visuals.dart' show kCubePalette;
import 'package:cube/game/directions.dart';
import 'package:cube/game/level_generator.dart';
import 'package:cube/game/sky_environment.dart';
import 'package:cube/game/tap_away_game.dart';
import 'package:cube/l10n/l10n.dart';
import 'package:cube/ui/game_screen.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiny3d/engine/engine_view.dart';
import 'package:tiny3d/math/ray3d.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

/// Устройство съёмки: логический экран и плотность (их произведение — размер
/// кадра), зона экрана для тапов (вне HUD) и нужна ли подсказка-обучение.
class StoreDevice {
  const StoreDevice({
    required this.logical,
    required this.pixelRatio,
    required this.tapZone,
    required this.tutorial,
  });

  final Size logical;
  final double pixelRatio;
  final Rect tapZone;
  final bool tutorial;

  int get frameWidth => (logical.width * pixelRatio).round();
  int get frameHeight => (logical.height * pixelRatio).round();
}

/// Телефон: 432×768 × 2.5 = 1080×1920.
const kPhone = StoreDevice(
  logical: Size(432, 768),
  pixelRatio: 2.5,
  tapZone: Rect.fromLTRB(30, 150, 402, 600),
  tutorial: true,
);

/// Google Play Games на ПК: окно 16:9 с плотностью планшета, 1280×720 × 1.5 =
/// 1920×1080. Подсказка-обучение там про палец — на компьютере ни к чему.
const kPc = StoreDevice(
  logical: Size(1280, 720),
  pixelRatio: 1.5,
  tapZone: Rect.fromLTRB(110, 90, 1170, 640),
  tutorial: false,
);

/// Приложение как CubeTapApp (lib/main.dart), корень — RepaintBoundary [key]
/// для снимков. [tickers] — включать/гасить тикеры всего дерева (скриншоты
/// шагают игру вручную); null — тикеры работают как обычно. [locale] — язык
/// интерфейса на снимках (ru/en/uz).
Widget storeApp(
  GlobalKey key,
  Widget home, {
  ValueListenable<bool>? tickers,
  Locale locale = const Locale('ru'),
}) =>
    MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Roboto — системный шрифт Android.
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3BB4F6)),
      ),
      home: RepaintBoundary(
        key: key,
        child: tickers == null
            ? home
            : ValueListenableBuilder<bool>(
                valueListenable: tickers,
                builder: (_, on, child) => TickerMode(enabled: on, child: child!),
                child: home,
              ),
      ),
    );

/// Roboto всех начертаний и Material Icons из кэша Flutter SDK (иначе
/// flutter test рисует текст и иконки квадратами).
Future<void> loadAppFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ??
      '/Users/madatbeknematjonov/development/flutter_3.38.10';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  // Все начертания под одним семейством — вес подбирается как на устройстве.
  final roboto = FontLoader('Roboto');
  for (final f in const [
    'Roboto-Light.ttf',
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
    'Roboto-Black.ttf',
  ]) {
    roboto.addFont(Future.value(ByteData.sublistView(File('$dir/$f').readAsBytesSync())));
  }
  await roboto.load();
  await (FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(
            File('$dir/MaterialIcons-Regular.otf').readAsBytesSync()))))
      .load();
}

/// Своя модель доски — чтобы тапать только кубики, которые вылетят (тап по
/// запертому кубику двигает доску). Генератор уровня детерминирован (игра
/// строит ту же фигуру); центрирование и проверка пути — как в
/// TapAwayGame._build/_pathClear.
class Board {
  Board(int level)
      : this.fromData(
            LevelGenerator.generate(level, paletteSize: kCubePalette.length));

  /// Доска уровня дня [day] — та же фигура, что строит TapAwayGame.daily.
  Board.daily(int day)
      : this.fromData(
            LevelGenerator.daily(day, paletteSize: kCubePalette.length));

  Board.fromData(LevelData data) {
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
      _cells[c.pos] = c.dir;
    }
    _center = Vector3((minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2);
  }

  final Map<GridPos, Dir6> _cells = {};
  late final Vector3 _center;

  Vector3 _world(GridPos p) =>
      Vector3(p.$1.toDouble(), p.$2.toDouble(), p.$3.toDouble()) - _center;

  bool _free(GridPos p) {
    final (dx, dy, dz) = _cells[p]!.step;
    var (x, y, z) = p;
    for (var i = 0; i < 64; i++) {
      x += dx;
      y += dy;
      z += dz;
      if (_cells.containsKey((x, y, z))) return false;
    }
    return true;
  }

  /// Экранная точка кубика [p] в зоне [zone] (не под HUD), где он ближайший под
  /// пальцем — иначе тап попал бы в кубик перед ним. Сначала центр; с [faces]
  /// ещё и центры граней: кубик, заслонённый соседом по центру, часто виден
  /// краем, и игрок тапает именно по краю.
  Offset? _tapPoint(TapAwayGame game, GridPos p, Rect zone, {bool faces = false}) {
    final w = game.size.x, h = game.size.y;
    final cam = game.camera3d;
    final center = _world(p);
    final points = [
      center,
      if (faces)
        for (final (dx, dy, dz) in const [
          (0.45, 0.0, 0.0), (-0.45, 0.0, 0.0), (0.0, 0.45, 0.0), //
          (0.0, -0.45, 0.0), (0.0, 0.0, 0.45), (0.0, 0.0, -0.45),
        ])
          center + Vector3(dx, dy, dz),
    ];
    for (final point in points) {
      final at = cam.worldToScreen(point, w, h);
      if (at == null ||
          at.dx < zone.left ||
          at.dx > zone.right ||
          at.dy < zone.top ||
          at.dy > zone.bottom) {
        continue;
      }
      final ray = Ray3D.fromScreen(cam, w / h, at.dx, at.dy, w, h);
      GridPos? hit;
      var nearest = double.infinity;
      for (final q in _cells.keys) {
        final c = _world(q);
        final t = ray.intersectBox(
            c.x - 0.5, c.x + 0.5, c.y - 0.5, c.y + 0.5, c.z - 0.5, c.z + 0.5);
        if (t != null && t < nearest) {
          nearest = t;
          hit = q;
        }
      }
      if (hit == p) return at;
    }
    return null;
  }

  /// Ход «как у игрока»: свободный кубик под пальцем; из таких — тот, чей
  /// вылет на экране заметнее всего. [keepInView] — для кубика, который будет
  /// в кадре в полёте: точка его пути через [flightCells] клеток обязана
  /// остаться на экране, иначе кадр поймает его обрезанным краем. Если по
  /// центрам ни один свободный кубик не виден, второй проход ищет их по
  /// краям граней — без него ролик «висел» бы на двух последних кубиках.
  (GridPos, Offset)? pick(TapAwayGame game, Rect zone,
      {bool keepInView = false, double flightCells = 4}) {
    final w = game.size.x, h = game.size.y;
    final cam = game.camera3d;
    final view = Rect.fromLTWH(0, 0, w, h).deflate(50);
    (GridPos, Offset)? best;
    var bestMove = -1.0;
    for (final faces in const [false, true]) {
      for (final p in _cells.keys) {
        if (!_free(p)) continue;
        final at = _tapPoint(game, p, zone, faces: faces);
        if (at == null) continue;
        final (dx, dy, dz) = _cells[p]!.step;
        final dir = Vector3(dx.toDouble(), dy.toDouble(), dz.toDouble());
        if (keepInView) {
          final end = cam.worldToScreen(_world(p) + dir * flightCells, w, h);
          if (end == null || !view.contains(end)) continue;
        }
        final from = cam.worldToScreen(_world(p), w, h) ?? at;
        final to = cam.worldToScreen(_world(p) + dir * 3.0, w, h);
        final move = to == null ? 0.0 : (to - from).distance;
        if (move > bestMove) {
          bestMove = move;
          best = (p, at);
        }
      }
      if (best != null) break;
    }
    return best;
  }

  /// Кубик под пальцем, упёртый в соседа вплотную: тап по нему — только
  /// «толчок», доска не меняется, но счётчик тапов растёт.
  (GridPos, Offset)? pickBumped(TapAwayGame game, Rect zone) {
    for (final p in _cells.keys) {
      final (dx, dy, dz) = _cells[p]!.step;
      if (!_cells.containsKey((p.$1 + dx, p.$2 + dy, p.$3 + dz))) continue;
      final at = _tapPoint(game, p, zone);
      if (at != null) return (p, at);
    }
    return null;
  }

  void remove(GridPos p) => _cells.remove(p);

  /// Выбить кубик «как игрок» — лучший видимый ход ([pick] с [keepInView],
  /// иначе любой). true, если кубик вылетел.
  bool knockOut(TapAwayGame game, Rect zone, {bool keepInView = true}) {
    final move = (keepInView ? pick(game, zone, keepInView: true) : null) ??
        pick(game, zone);
    if (move == null) return false;
    final (cell, at) = move;
    final before = game.remaining.value;
    tapAt(game, at);
    expect(game.remaining.value, before - 1,
        reason: 'уровень ${game.level.value}: кубик $cell должен был вылететь');
    remove(cell);
    return true;
  }
}

/// Тап «пальцем»: те же onTapDown/onTapUp, что зовёт Engine3DView.
void tapAt(TapAwayGame game, Offset at) {
  game.onTapDown(TapDownDetails(localPosition: at));
  game.onTapUp(TapUpDetails(kind: ui.PointerDeviceKind.touch, localPosition: at));
}

/// Шаги игры по 1/30 с без перерисовки виджетов (быстро).
void advance(TapAwayGame game, int frames) {
  for (var i = 0; i < frames; i++) {
    game.update(1 / 30);
  }
}

/// Пометить вид движка к перерисовке — после того как его CPU-кадр ушёл в
/// ui.Image (это происходит на реальном event loop).
void markEngineDirty() {
  for (final e in find
      .descendant(of: find.byType(Engine3DView), matching: find.byType(CustomPaint))
      .evaluate()) {
    (e.renderObject! as RenderCustomPaint).markNeedsPaint();
  }
}

/// Открыть GameScreen уровня [level] в приложении [app] и дождаться движка.
/// Прогресс — чистое mock-хранилище, как при первом запуске.
Future<TapAwayGame> openGame(
    WidgetTester tester, int level, Widget Function(Widget screen) app,
    {int? dailyDay}) async {
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({});
  await SkyEnvironment.warmUpFor(level);
  await tester.pumpWidget(app(dailyDay == null
      ? GameScreen(key: ValueKey(level), initialLevel: level)
      : GameScreen.daily(key: ValueKey('daily$dailyDay'), day: dailyDay)));
  final game =
      tester.widget<Engine3DView>(find.byType(Engine3DView)).engine as TapAwayGame;
  await game.ready.timeout(const Duration(seconds: 60));
  await tester.pump();
  return game;
}
