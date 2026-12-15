// ignore_for_file: deprecated_member_use
import 'dart:async' show unawaited;
import 'dart:convert' show json;
import 'dart:math' as math;
import 'dart:ui' show AppLifecycleState, Color, FilterQuality, Offset;

import 'package:flutter/foundation.dart' show ValueNotifier, debugPrint;
import 'package:flutter/gestures.dart' show TapDownDetails, TapUpDetails;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiny3d/build/material.dart';
import 'package:tiny3d/build/primitives.dart';
import 'package:tiny3d/build/scene_builder.dart' show World;
import 'package:tiny3d/camera3d.dart';
import 'package:tiny3d/engine3d.dart';
import 'package:tiny3d/math/ray3d.dart';
import 'package:tiny3d/math/transform3d.dart';
import 'package:tiny3d/render/mesh.dart';
import 'package:tiny3d/render/renderer3d.dart' show ShadingMode;
import 'package:tiny3d/settings/graphics_settings.dart';
import 'package:tiny3d/world/game_object.dart';
import 'package:vector_math/vector_math_64.dart' hide Vector2;

import 'achievements.dart';
import 'chapters.dart';
import 'cube_entity.dart';
import 'cube_visuals.dart';
import 'daily.dart';
import 'directions.dart';
import 'level_generator.dart';
import 'music.dart';
import 'progress.dart';
import 'reminders.dart';
import 'season_weather.dart';
import 'settings.dart';
import 'sfx.dart';
import 'skins.dart';
import 'stats.dart';
import 'time_of_day.dart';
import 'time_sky.dart';
import 'weather.dart';

/// ============================================================================
/// TAP AWAY — головоломка «выбей все кубики» поверх движка tiny3d
/// ============================================================================
///
/// Правила: у каждого кубика стрелка. Тап выбивает кубик из кластера вдоль
/// стрелки, если на пути нет других кубиков; иначе кубик «бодается» и остаётся.
/// Уровень пройден, когда кластер пуст. Затупить невозможно: снятие кубика
/// только освобождает чужие пути (см. LevelGenerator).
///
/// Движку игра отдаёт кубики через [transientObjects] (мир статики пуст),
/// камера — свободная, орбитой вокруг центра кластера (drag уже ловит
/// PanDetector движка, дельты приходят через [input]).
class TapAwayGame extends Engine3D {
  // Небо и свет — по времени суток (lib/game/time_of_day.dart) уже в
  // super-вызове: стартовый фон-градиент обязан быть цветов ЭТОГО часа, иначе
  // ночью игра на долю секунды вспыхивала бы голубым (движок рисует фон до
  // первой сборки сцены).
  TapAwayGame({this.initialLevel = 1})
    : dailyDay = null,
      super(graphics: _puzzleGraphics(DayLook.current()));

  /// Уровень дня [day] (см. lib/game/daily.dart): фигура и тема — от дня, а не
  /// от номера; номер уровня — 0. Прогресс дорожки (уровень, звёзды, её
  /// сохранёнку) такая партия не трогает: у неё свой слот сохранения, а победа
  /// пишет только серию дней (Daily.complete).
  TapAwayGame.daily(int day)
    : initialLevel = 0,
      dailyDay = day,
      super(graphics: _puzzleGraphics(DayLook.current()));

  /// Яркая «конфетная» картинка: мягкий дневной свет, голубое небо-градиент.
  ///
  /// [resolutionHeight] — высота внутреннего буфера рендера (ширина = высота
  /// × aspect). Это ГЛАВНЫЙ рычаг чёткости: в портрете при 420 ширина была ~195px
  /// и картинка «пикселила». 1080 даёт ~600px по ширине — картинка резко чётче.
  /// Стоимость квадратична по пикселям, но на GPU-бэкенде fill почти бесплатен
  /// (сцена ~0.3 мс), а на CPU-фолбэке горячий цикл в C держит бюджет с запасом
  /// (замер на эмуляторе API36, 4 ядра: сцена ~4 мс из 16.6 при 1080, 2 потока),
  /// так что 60 FPS держатся на обоих путях.
  static GraphicsSettings _puzzleGraphics(DayLook look) => GraphicsSettings(
    resolutionHeight: 1080,
    filterQuality: FilterQuality.high,
    // Плоское затенение вместо Гуро: грани куба плоские (одна нормаль на все
    // 3 вершины), а точечных ламп в сцене нет — значит свет одинаков во всех
    // вершинах грани, и Гуро даёт ТУ ЖЕ картинку, но считает свет втрое чаще.
    // Flat — идентичный результат дешевле.
    shadingMode: ShadingMode.flat,
    fovY: 42 * math.pi / 180,
    near: 0.1,
    far: 400,
    // Свет и фон — от времени суток (дальше ими рулит _applyLook на лету).
    // Фон — те же цвета, что у неба меню этого часа: переход меню↔игра не
    // «мигает» сменой фона.
    ambient: look.ambientLevel,
    sunWeight: look.sunLevel,
    sunDirection: look.sunDirection,
    backgroundTop: look.uiSky.top,
    backgroundBottom: look.uiSky.low,
    // Сияние в верхней трети и лёгкая виньетка: фон перестаёт быть плоской
    // «заливкой», взгляд собирается к фигуре. Считается один раз (фон
    // предвычислен), на стоимость кадра не влияет.
    backgroundGlow: 0.30,
    backgroundVignette: 0.16,
    // Билинейная фильтрация: грани кубиков перестают «пикселить» на
    // скруглениях и стрелках (мипы атласу не включаем: глубокие уровни
    // смешивали бы соседние ячейки, а кубики и так всегда близко к камере).
    textureFilter: TextureFilter.bilinear,
    // GPU-бэкенд (flutter_gpu/Impeller): кадр рисуется аппаратно, минуя
    // CPU-растеризатор. Требует флагов в манифестах платформ
    // (macOS/iOS Info.plist FLTEnableImpeller+FLTEnableFlutterGPU,
    // Android EnableFlutterGPU). Где GPU недоступен (web, нет флагов,
    // старое устройство) — движок сам тихо откатывается на CPU-путь.
    renderBackend: RenderBackend.gpu,
    // Сглаживание граней кубиков (только GPU-путь): при resolutionHeight 1080
    // рёбра всё ещё «лесенкой», 4 сэмпла на пиксель убирают её почти даром —
    // fill сцены на GPU дешёвый. Где MSAA не умеют — движок сам откатится.
    msaa: MsaaMode.x4,
  );

  final int initialLevel;

  /// День головоломки в режиме «уровень дня»; null — обычный номерной уровень.
  final int? dailyDay;

  bool get isDaily => dailyDay != null;

  /// Серия дней подряд после победы в уровне дня (0 — ещё не посчитана или
  /// это номерной уровень). Пишется в [_handleWin] асинхронно.
  final ValueNotifier<int> dailyStreak = ValueNotifier(0);

  /// Достижения, открытые этой победой (карточка победы говорит «новое!»).
  /// Пишется в [_handleWin] асинхронно — после статистики и звёзд.
  final ValueNotifier<List<Achievement>> newAchievements = ValueNotifier(
    const [],
  );

  /// Тема уровня [n] — главы или дня.
  CubeTheme _themeFor(int n) =>
      isDaily ? Daily.themeOf(dailyDay!) : themeForLevel(n);

  /// Фигура уровня [n] — номерного или дня. Обе детерминированы: рестарт и
  /// отмена пересобирают ту же самую.
  LevelData _generate(int n) => isDaily
      ? LevelGenerator.daily(dailyDay!, paletteSize: kCubePalette.length)
      : LevelGenerator.generate(n, paletteSize: kCubePalette.length);

  // ── Состояние уровня ───────────────────────────────────────────────────────
  final List<CubeEntity> _cubes = [];
  final Map<GridPos, CubeEntity> _occupied = {};

  /// НЕ `late final`: [buildScene] зовётся движком МНОГО раз (reloadScene и
  /// каждый hot reload), а повторное присваивание `late final` бросило бы
  /// LateInitializationError — и оно бы утонуло в catch ниже, оставив игру без
  /// уровня. Пересоздаём атласы заново: правка cube_visuals.dart подхватывается.
  late List<Material> _materials;

  // ── Тема главы (см. chapters.dart) ────────────────────────────────────────
  /// Применённая тема: её палитрой запечены атласы [_materials], её небо стоит
  /// в environment, её свет — в риге. null — тема ещё не применялась (свежий
  /// движок или принудительная перепечка в buildScene).
  CubeTheme? _appliedTheme;

  /// Текущая тема главы — для тумана, осколков и интерфейса (конфетти,
  /// карточки). Не `theme`: это имя занял Engine3D.theme (WorldSpec движка).
  CubeTheme get cubeTheme => _appliedTheme ?? _themeFor(initialLevel);

  /// Палитра текущей темы — интерфейс красит конфетти/декор в цвета главы.
  List<Color> get palette => cubeTheme.palette;

  /// «Чистые» меши без AO по направлениям — для вылетающих кубиков (у них соседи
  /// уже не «зажимают» углы, и один меш на направление разделяют все).
  /// Тоже без `final` — см. [_materials].
  late Map<Dir6, Mesh> _plainMeshes;

  /// Собирался ли уровень хотя бы раз. Первый вызов [buildScene] восстанавливает
  /// сохранённую партию, повторные (hot reload / reloadScene) пересобирают
  /// ТЕКУЩУЮ доску новым кодом — иначе каждая правка выбрасывала бы игрока на
  /// [initialLevel] и рассинхронизировала бы стек undo с доской.
  bool _sceneBuilt = false;

  /// Кубики, чьи запечённые AO-меши устарели (сосед появился/ушёл). Перезапе-
  /// каются пачкой в ближайшем кадре (см. [_rebuildDirtyMeshes]) — тап трогает
  /// максимум 26 соседей, а перезапекание одного меша — это 12 треугольников.
  final Set<CubeEntity> _aoDirty = {};

  /// Ключ SharedPreferences под сохранённую незавершённую партию (доску).
  /// Единый источник ключей — Progress и Daily (их же читают экраны-меню).
  /// У уровня дня слот свой: заглянув в него, игрок не теряет партию дорожки.
  String get _saveKey => isDaily ? Daily.kSaveKey : Progress.kSaveKey;

  // ── Орбитальная камера ────────────────────────────────────────────────────
  // «Вертикальная» орбита (как в 3D-редакторах): горизонталь — рыскание вокруг
  // мирового верха, вертикаль — наклон. Фигура НЕ заваливается (нет крена/каши) и
  // управление не зеркалится. Наклон ограничен у самого полюса (±_maxPitch), но
  // это ~87° — можно смотреть почти отвесно, прежней «стены» нет.
  static const double _sensitivity = 0.0072; // рад на пиксель драга
  static const double _fitMargin =
      1.24; // запас, чтобы кластер не упирался в края
  static const double _minDist = 5; // ближе не подъезжаем даже к мелким уровням
  static const double _maxPitch = 1.52; // ≈87°, вплотную к полюсу
  double _orbitYaw = 0.65;
  double _orbitPitch = 0.42;
  double _orbitDist = 10;
  double _yawVel = 0;
  double _pitchVel = 0;

  // ── Зум ──────────────────────────────────────────────────────────────────
  // Множитель поверх автоподгонки дистанции: 1.0 — вся фигура в кадре (дефолт),
  // <1 — ближе (крупнее, удобно на больших уровнях), >1 — чуть дальше.
  static const double _minZoom = 0.5; // максимально приблизить (вдвое ближе)
  static const double _maxZoom = 1.3; // немного отдалить
  double _zoom = 1.0; // текущее (анимируемое) значение — его читает камера
  double _zoomTarget = 1.0; // цель зума; ввод пишет сюда, _zoom её догоняет
  // Скорость догоняния: 1-exp(-rate*dt), тот же приём, что у инерции орбиты, но
  // резче (у орбиты — 5), чтобы щипок «шёл за пальцем», оставаясь плавным.
  static const double _zoomRate = 16.0;
  static const double _zoomEps = 1e-3; // ближе — считаем, что доехали, и встаём

  // ── Dirty-рендер ───────────────────────────────────────────────────────────
  // Сцена статична бОльшую часть времени (игрок думает). Растеризуем кадр только
  // когда что-то изменилось; иначе движок показывает последний готовый кадр.
  bool _needsRender = true; // вычисляется в _updateGame
  bool _forceRender =
      true; // разовая принудительная перерисовка (старт/уровень)

  // ── Погода времени года ────────────────────────────────────────────────────
  // Хлопья в самой сцене (lib/game/season_weather.dart): снег, листья,
  // лепестки, пух — вокруг фигуры, с параллаксом при повороте камеры. У
  // уровня дня — сезон ЕГО дня. Пока погода включена, кадр живой: хлопья
  // летят и без касаний.
  late final SeasonWeather _weather = SeasonWeather(
    Weathers.of(dailyDay ?? Daily.today()),
  );
  bool _weatherShown = false;

  /// Радиус описанной сферы кластера — из него каждый кадр считаем дистанцию
  /// орбиты так, чтобы вся фигура влезала по МЕНЬШЕЙ стороне вьюпорта.
  double _boundRadius = 3;

  // Стартовое количество молотков на каждый уровень.
  static const int _hammersPerLevel = 3;

  // ── Наблюдаемое состояние для Flutter-интерфейса ──────────────────────────
  /// Сразу открываемый уровень, а не 1: пока сцена грузится, HUD иначе
  /// показывал «УРОВЕНЬ 1» и мигал подсказкой-обучением на любом уровне.
  late final ValueNotifier<int> level = ValueNotifier(initialLevel);
  final ValueNotifier<int> total = ValueNotifier(1);
  final ValueNotifier<int> remaining = ValueNotifier(1);
  final ValueNotifier<int> taps = ValueNotifier(0);
  final ValueNotifier<bool> won = ValueNotifier(false);

  /// Следующий уровень за «звёздными воротами» новой главы, а звёзд не хватает:
  /// кнопка «ДАЛЬШЕ» на экране победы становится «К ВОРОТАМ» (ведёт на карту).
  /// Считается в [_handleWin] после сохранения звёзд и перепроверяется в
  /// [nextLevel] в момент нажатия.
  final ValueNotifier<bool> nextGated = ValueNotifier(false);

  /// Звёзды за пройденный уровень (0..3), считаются в [_handleWin] по числу тапов.
  final ValueNotifier<int> stars = ValueNotifier(0);

  /// Бустер «молоток»: сколько осталось и включён ли режим удара.
  final ValueNotifier<int> hammers = ValueNotifier(_hammersPerLevel);
  final ValueNotifier<bool> hammerArmed = ValueNotifier(false);

  // ── Undo (отмена хода) ──────────────────────────────────────────────────────
  //
  // Бустер, как молоток: [_undosPerLevel] отмен на уровень, и каждая возвращает
  // ровно НА ОДИН ход назад. Снимок поэтому хранится один: новый ход затирает
  // прошлый, «перемотать» уровень к началу нельзя. Раньше стек держал 40 ходов
  // и отмены были бесплатны — уровень отматывался целиком, и цена ошибки (а с
  // ней и смысл считать звёзды за тапы) исчезала.
  static const int _undosPerLevel = 3;

  /// Сколько отмен осталось на этом уровне.
  final ValueNotifier<int> undos = ValueNotifier(_undosPerLevel);

  /// Можно ли отменить прямо сейчас: есть снимок И остался заряд.
  final ValueNotifier<bool> canUndo = ValueNotifier(false);

  /// Снимок доски ПЕРЕД последним ходом (null — отменять нечего).
  ({List<LevelCube> board, int taps, int hammers})? _undoSnapshot;

  // ── Сок: тряска камеры (на удар молотком) ───────────────────────────────────
  final math.Random _rng = math.Random();
  double _shakeT = 0; // сколько ещё трясём (сек)
  static const double _shakeDur = 0.32;

  // ── Окно анимаций поверх dirty-рендера ─────────────────────────────────────
  // Сцена перерисовывается, только когда «что-то менялось» (камера/кубики).
  // Эффекты, не двигающие ни то, ни другое (осколки, призрак пути, любые
  // будущие твины), обязаны продлить окно сами — иначе доиграются в
  // замороженном кадре. keepAlive — фундамент всего «сока».
  double _animTime = 0; // монотонные часы игры (сек)
  double _animUntil = 0; // до какого момента кадры считаются «грязными»

  /// Держать кадры «грязными» ещё [duration] секунд от текущего момента.
  void keepAlive(double duration) {
    final until = _animTime + duration;
    if (until > _animUntil) _animUntil = until;
  }

  // ── Осколки: 3D-кубики, разлетающиеся из точки события ────────────────────
  // Замена прежних экранных 2D-искр: осколки живут В МИРЕ — разлетаются из
  // самого кубика, крутятся, падают под гравитацией и ужимаются в конце жизни.
  static final Mesh _shardMesh = Mesh(Primitives.box(0.17, 0.17, 0.17));
  static final Material _dustMaterial =
      Material.color(const Color(0xFFF4F8FF));

  // Осколки скинов коллекции (см. ShardStyle): золото с искрами, светящиеся
  // искры и плоское конфетти.
  static final Material _goldMaterial = Material.color(const Color(0xFFFFC93C));
  static final Material _sparkMaterial =
      Material.color(const Color(0xFFFFFFFF), unlit: true);
  static final Material _sparkWarmMaterial =
      Material.color(const Color(0xFFFFF0B3), unlit: true);
  static final Mesh _confettiMesh = Mesh(Primitives.box(0.26, 0.05, 0.18));
  List<Material> _shardMaterials = const []; // по палитре темы (см. _ensureTheme)
  final List<_Shard> _shards = [];

  // ── «Призрак пути» (на нажатие): куда и докуда уедет кубик ─────────────────
  // Полупрозрачный луч от кубика вдоль стрелки до препятствия (или до выхода
  // из кластера). Палец ещё не отпущен, а игрок уже видит, ЧТО произойдёт —
  // и почему заблокированный кубик «бодается», а не летит.
  static final Mesh _ghostMesh = Mesh(Primitives.box(1, 1, 1));
  static final Material _ghostMaterial =
      Material.translucent(const Color(0xFFFFFFFF), 0.30, unlit: true);
  GameObject3D? _ghost;
  double _ghostT = 0;
  static const double _ghostLife = 0.30;

  @override
  Future<World> buildScene() async {
    // Инициализация обёрнута в try/catch: если создание текстур/сцены упадёт на
    // холодном рестарте (пересозданный GPU-контекст и т.п.), onLoad НЕ должен
    // повиснуть с отклонённым future — иначе Flutter не нарисует первый кадр,
    // окно-сплэш не снимется и получится вечный чёрный экран. В худшем случае
    // отдаём валидный пустой мир: фон рисуется, интерфейс жив.
    try {
      // Принудительная перепечка темы: атласы собираются заново — hot reload
      // подхватывает правки cube_visuals/chapters.
      _appliedTheme = null;
      await _ensureTheme(_sceneBuilt ? level.value : initialLevel);
      _plainMeshes = {for (final d in Dir6.values) d: buildCubeMesh(dir: d)};
      unawaited(Sfx.preload()); // идемпотентно: пулы поднимаются один раз
      if (_sceneBuilt) {
        _rebuildCurrentBoard(); // повторная сборка: уровень и ходы сохраняем
      } else {
        // Первая сборка: продолжить сохранённую партию или начать уровень.
        await _restoreOrLoad();
        _sceneBuilt = true;
      }
    } catch (e, st) {
      debugPrint('TapAwayGame.buildScene failed: $e\n$st');
    }
    // Мир пуст: все кубики — динамика, отдаём их через transientObjects.
    return World(
      statics: const [],
      obstacles: const [],
      spawn: Vector3.zero(),
      halfExtent: 60,
      securityCameras: const [],
    );
  }

  @override
  Camera3D createCamera(World scene) => Camera3D.free(
    eye: Vector3(0, 4, 10),
    lookAt: Vector3.zero(),
    fovY: graphics.fovY,
    near: graphics.near,
    far: graphics.far,
  );

  /// Применить тему уровня [forLevel]: перепечь атласы под палитру главы,
  /// поставить свет, окружение-заглушку и запустить загрузку неба. На границе
  /// глав это ~50-100 мс растеризации атласов — вызывающий обязан await'ить ДО
  /// сборки доски (кубики берут материалы из [_materials]). Внутри главы —
  /// мгновенный выход.
  Future<void> _ensureTheme(int forLevel) async {
    final t = _themeFor(forLevel);
    Music.play(t.id); // мелодия мира; тот же мир — продолжается без рывка
    if (identical(t, _appliedTheme)) return;
    // Скины из коллекции читаются при сборке темы: выбор делается в меню, а
    // каждая партия — новый движок, так что атлас всегда в свежем скине.
    // Кубики берут только часть тона суток (DayLook.kCubeTint): ночью
    // фигура синеет вместе с миром, но цвета и стрелки читаются.
    _materials = [
      for (final m in await buildCubeMaterials(
        palette: t.palette,
        style: Skins.cube.value,
        arrow: Skins.arrow.value,
      ))
        m.copyWith(sceneTintAmount: DayLook.kCubeTint),
    ];
    _shardMaterials = [for (final c in t.palette) Material.color(c)];
    _appliedTheme = t;
    // Небо, свет и туман — по времени суток, а не по главе: у миров остаются
    // палитры кубиков и музыка. Пока панорама часа собирается (декод +
    // кубмапа в изоляте), фон — дешёвый градиент цветов неба меню этого часа
    // (грань 64 — копейки), панорама подменит его сама.
    final look = DayLook.current();
    _applyLook(look);
    if (_skyKey == null) {
      final sky = look.uiSky;
      environment = Environment.gradient(
        top: sky.top,
        horizon: sky.low,
        bottom: look.fog,
        faceSize: 64,
      );
    }
    _forceRender = true;
    unawaited(_applySky());
  }

  // ── Время суток ────────────────────────────────────────────────────────────
  // Логика snake (lib/game/time_of_day.dart): раз в секунду — свежий вид по
  // часам; небо пересобирается, только когда заметно сменилось (смесь шагами
  // по 2%), и не чаще одной сборки разом.
  DayLook? _look;
  String? _skyKey;
  bool _skyBusy = false;
  double _lookClock = 0;

  /// Свет и тон сцены — на вид [l]. Туман берёт его цвет каждый кадр.
  ///
  /// Цвет света — наполовину к белому от snake: там лунный синий снизу
  /// красиво красит остров, а здесь кубики — сама головоломка, и ночью их
  /// грани уходили почти в черноту. Небо и тон часа — как в snake.
  void _applyLook(DayLook l) {
    _look = l;
    Color soft(Color c) => Color.lerp(const Color(0xFFFFFFFF), c, 0.5)!;
    lighting.set(
      Lighting(
        ambient: l.ambientLevel,
        sun: l.sunLevel,
        sunDirection: l.sunDirection,
        ambientSky: soft(l.ambientSky),
        ambientGround: soft(l.ambientGround),
        sunColor: soft(l.sunColor),
        sceneTint: l.tint,
        sceneShadowTint: l.shadowTint,
        sceneSaturation: l.saturation,
      ),
    );
  }

  void _tickTimeOfDay(double dt) {
    _lookClock += dt;
    if (_lookClock < 1.0) return;
    _lookClock = 0;
    final l = DayLook.current();
    final changed = l.skyKey != _look?.skyKey;
    _applyLook(l);
    if (changed) {
      _forceRender = true; // свет сменился — показать и без касаний
      unawaited(_applySky());
    }
  }

  /// Небо-360 часа (lib/game/time_sky.dart): одна панорама или смесь двух
  /// соседних. Небо вращается вместе с орбитой камеры, светило на панораме
  /// стоит там, откуда падает свет. До готовности — градиент (см.
  /// [_ensureTheme]), подмена глазу почти не заметна.
  Future<void> _applySky() async {
    final look = _look;
    if (look == null || _skyBusy || look.skyKey == _skyKey) return;
    _skyBusy = true;
    final key = look.skyKey;
    var ok = false;
    try {
      final env = await TimeSky.forLook(look);
      if (env != null) {
        environment = env;
        _skyKey = key;
        ok = true;
        _forceRender = true; // dirty-рендер: показать небо без ввода игрока
      }
    } finally {
      _skyBusy = false;
    }
    // Пока собиралось, час мог уйти дальше — догнать. После неудачи — нет:
    // следующая попытка придёт со сменой часа (иначе крутились бы впустую).
    if (ok && _look?.skyKey != _skyKey) unawaited(_applySky());
  }

  /// Построить уровень [n] с нуля (обнуляет прогресс уровня; используется и для
  /// рестарта — генератор детерминирован по номеру, уровень будет тем же).
  /// Стирает сохранённую партию: свежий уровень восстанавливать не нужно.
  /// Асинхронность внутри: на границе глав сначала перепекается тема (атласы
  /// под палитру, свет, небо), затем собирается доска; внутри главы — сразу.
  /// Загрузка уже идёт — повторный вызов игнорируем: на границе глав _loadLevel
  /// висит на перепечке атласов, карточка победы ещё на экране и кнопка
  /// «ДАЛЬШЕ» активна — без гарда второй тап запускал бы вторую перепечку и
  /// вторую сборку доски поверх первой.
  Future<void>? _loadJob;

  void loadLevel(int n) {
    if (_loadJob != null) return;
    _loadJob = _loadLevel(n).whenComplete(() => _loadJob = null);
  }

  Future<void> _loadLevel(int n) async {
    await _ensureTheme(n);
    _undoSnapshot = null; // отменять на свежем уровне нечего
    stars.value = 0;
    _build(n);
    unawaited(_clearSave());
  }

  /// Ядро загрузки. Центрирование/габарит/ракурс считаем по ПОЛНОЙ фигуре уровня
  /// (генератор детерминирован по номеру), чтобы кадр был стабилен. Реально ставим
  /// кубики из [board]; если он null — ставим всю сгенерированную фигуру (свежий
  /// уровень). При восстановлении [board] — сохранённая доска (кубики могли
  /// сдвинуться к преградам), поэтому храним её целиком, а не «снятые клетки».
  void _build(
    int n, {
    List<LevelCube>? board,
    int? savedTaps,
    int? savedHammers,
    int? savedUndos,
    bool resetView = true,
  }) {
    final data = _generate(n);
    final cubes = board ?? data.cubes;
    _cubes.clear();
    _occupied.clear();
    _aoDirty.clear(); // ссылки на кубики прошлой доски больше не нужны

    // Центрируем кластер вокруг (0,0,0): орбита и свет всегда «вокруг центра».
    // Габарит — по ПОЛНОЙ фигуре, чтобы масштаб не «прыгал» при восстановлении.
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
    final cx = (minX + maxX) / 2,
        cy = (minY + maxY) / 2,
        cz = (minZ + maxZ) / 2;

    var radius = 1.0;
    for (final c in data.cubes) {
      final (x, y, z) = c.pos;
      radius = math.max(
        radius,
        Vector3(x - cx, y - cy, z - cz).length + 0.87,
      ); // +полудиаг.
    }

    // Занятость собираем ДО создания сущностей: AO каждого кубика зависит от
    // всех его соседей, а не только от уже поставленных.
    final occSet = <GridPos>{for (final c in cubes) c.pos};
    for (final c in cubes) {
      final (x, y, z) = c.pos;
      _cubes.add(
        CubeEntity(
          gridPos: c.pos,
          dir: c.dir,
          colorIndex: c.colorIndex,
          basePos: Vector3(x - cx, y - cy, z - cz),
          mesh: _aoMeshFor(c.pos, c.dir, occupied: occSet.contains),
          material: _materials[c.colorIndex],
        ),
      );
      _occupied[c.pos] = _cubes.last;
    }

    // Дистанцию орбиты считаем каждый кадр (см. [_fitCameraDistance]) — она
    // зависит от текущих пропорций экрана, которых на этом этапе может ещё не
    // быть. Здесь лишь запоминаем габарит и сбрасываем ракурс.
    _boundRadius = radius;
    if (resetView) {
      // Свежий уровень/восстановление — сбрасываем ракурс. При undo вид НЕ трогаем.
      _orbitYaw = 0.65;
      _orbitPitch = 0.42;
      _yawVel = 0;
      _pitchVel = 0;
      _zoom = 1.0; // новый уровень показываем целиком
      _zoomTarget = 1.0; // и цель — чтобы не анимировать зум с прошлого уровня
    }
    _forceRender = true; // новая фигура — обязательно перерисовать кадр

    level.value = n;
    total.value = data.cubes.length; // полный размер уровня (для прогресс-бара)
    newAchievements.value = const [];
    remaining.value = _cubes.length; // осталось на доске
    taps.value = savedTaps ?? 0;
    won.value = false;
    nextGated.value = false;
    hammers.value = savedHammers ?? _hammersPerLevel;
    hammerArmed.value = false;
    undos.value = savedUndos ?? _undosPerLevel;
    _refreshCanUndo(); // заряды/снимок могли смениться — пересчитать доступность
    _shards.clear(); // осколки прошлой доски в новую не переносим
    _ghost = null;
  }

  /// Следующий уровень. «Звёздные ворота» проверяются ЗАНОВО в момент нажатия:
  /// [nextGated] считается асинхронно после победы, и на первых кадрах карточки
  /// он ещё false — доверять снимку нельзя (обход ворот быстрым тапом). Чтение
  /// идёт из Dart-кэша prefs — свежая звезда этого уровня уже видна.
  void nextLevel() {
    if (isDaily) return; // у уровня дня «следующего» нет — завтра будет новый
    unawaited(_nextLevelIfOpen());
  }

  Future<void> _nextLevelIfOpen() async {
    await _updateNextGate(); // авторитетная проверка на момент нажатия
    if (nextGated.value) return; // кнопка сама перерисуется в «К ВОРОТАМ»
    loadLevel(level.value + 1);
  }

  void restartLevel() => loadLevel(level.value);

  /// Пересобрать ТЕКУЩУЮ доску — для ПОВТОРНЫХ вызовов [buildScene] (hot reload,
  /// [reloadScene]). Меши/материалы уже созданы заново выше, здесь лишь ставим
  /// те же кубики в те же клетки: игрок остаётся на своём уровне со своими
  /// ходами, стек undo продолжает относиться к той же доске, ракурс не дёргается.
  /// Доска пуста (уровень пройден или ещё не собран) — показываем уровень целиком.
  void _rebuildCurrentBoard() {
    final board = [
      for (final c in _cubes)
        if (c.state == CubeState.idle ||
            c.state == CubeState.sliding ||
            c.state == CubeState.nudging)
          LevelCube(c.gridPos, c.dir, c.colorIndex),
    ];
    if (board.isEmpty) {
      _build(level.value);
      return;
    }
    _build(
      level.value,
      board: board,
      savedTaps: taps.value,
      savedHammers: hammers.value,
      savedUndos: undos.value,
      resetView: false,
    );
  }

  // ── Сохранение / восстановление незавершённой партии ─────────────────────────
  //
  // Android спокойно убивает фоновый процесс даже за короткое сворачивание
  // (особенно агрессивные OEM-оболочки). Без сохранения возврат из Recents =
  // холодный рестарт с потерей текущей доски — игрока «выбрасывает» в начало
  // уровня. Кубики теперь могут не только вылетать, но и СДВИГАТЬСЯ к преградам,
  // поэтому сохраняем доску целиком: номер уровня + список оставшихся кубиков
  // (текущая клетка + направление + цвет) + счётчики.

  /// Восстановить сохранённую партию; если её нет/битая — начать [initialLevel].
  Future<void> _restoreOrLoad() async {
    if (!await _tryRestore()) _build(initialLevel);
  }

  Future<bool> _tryRestore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_saveKey);
      if (raw == null) return false;
      final map = json.decode(raw) as Map<String, dynamic>;
      final n = map['level'] as int;
      // Сохранёнка относится к ДРУГОМУ уровню — игрок явно выбрал с карты не
      // тот уровень, где прервался. Стартуем выбранный с нуля; сохранёнка
      // остаётся в prefs и подхватится при возврате в «свой» уровень (пока её
      // не перезапишет автосейв нового — слот один, живёт последняя партия).
      if (n != initialLevel) return false;
      // Партия дня — только своего дня: вчерашняя недорешённая фигура не должна
      // подменить сегодняшнюю.
      if (isDaily && map['day'] != dailyDay) return false;
      final board = <LevelCube>[
        for (final c in (map['board'] as List))
          LevelCube(
            ((c as List)[0] as int, c[1] as int, c[2] as int),
            Dir6.values[c[3] as int],
            c[4] as int,
          ),
      ];
      if (board.isEmpty) return false; // восстанавливать нечего
      _build(
        n,
        board: board,
        savedTaps: map['taps'] as int?,
        savedHammers: map['hammers'] as int?,
        savedUndos: map['undos'] as int?,
      );
      return true;
    } catch (_) {
      return false; // битый/несовместимый сейв — просто начинаем уровень
    }
  }

  /// Сохранить текущую доску целиком. Вызывается при уходе в фон (paused/hidden) —
  /// гарантированно ДО возможной смерти процесса.
  Future<void> _saveState() async {
    if (!loaded || won.value) return; // пройденный уровень не сохраняем
    // Кубики на доске: покоящиеся и доезжающие (у едущих gridPos/basePos уже
    // указывают на конечную клетку). Вылетающие/мёртвые не сохраняем — они ушли.
    final board = [
      for (final c in _cubes)
        if (c.state == CubeState.idle ||
            c.state == CubeState.sliding ||
            c.state == CubeState.nudging)
          [c.gridPos.$1, c.gridPos.$2, c.gridPos.$3, c.dir.index, c.colorIndex],
    ];
    if (board.isEmpty) return; // нечего сохранять (пустая/несобранная сцена)
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _saveKey,
        json.encode({
          'level': level.value,
          if (isDaily) 'day': dailyDay,
          'board': board,
          'taps': taps.value,
          'hammers': hammers.value,
          // Заряды отмен — такой же расходник уровня, как молотки: без них
          // сворачивание игры дарило бы полный комплект отмен заново.
          'undos': undos.value,
        }),
      );
    } catch (_) {}
  }

  Future<void> _clearSave() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_saveKey);
    } catch (_) {}
  }

  /// Реакция на жизненный цикл приложения (Flame прокидывает сюда состояние):
  ///   • resumed — форсим свежий кадр (при dirty-рендеринге статичный пазл иначе
  ///     остался бы на устаревшем/чёрном кадре до первого тапа);
  ///   • paused/hidden — сохраняем партию перед возможным убийством процесса.
  @override
  void onAppLifecycle(AppLifecycleState state) {
    super.onAppLifecycle(state); // resume → сброс блита + свежий кадр движка
    switch (state) {
      case AppLifecycleState.resumed:
        _forceRender = true;
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        unawaited(_saveState());
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  /// Dirty-рендер: движок растеризует основной кадр, только когда сцена менялась
  /// (драг/инерция камеры или анимация кубика) — иначе показывает последний
  /// готовый кадр. Значение вычисляется в [_updateGame] до рендер-фазы движка.
  @override
  bool get needsRender => _needsRender;

  @override
  void update(double dt) {
    // Без гейта dt>0: движок шлёт первый update, и именно на нём
    // нужно наполнить transientObjects и подогнать камеру ДО первой отрисовки —
    // иначе кадр 0 рисуется с пустой сценой (вспышка фона). _updateGame(0)
    // безопасен: дельты драга 0, invDt = max(dt,1/120), затухание exp(0)=1 (no-op),
    // покоящиеся кубики возвращают false.
    if (loaded) _updateGame(dt);
    super.update(dt); // компоненты движка + растеризация кадра
  }

  void _updateGame(double dt) {
    _animTime += dt; // часы окна анимаций (см. keepAlive)
    _tickTimeOfDay(dt);
    // 1) Орбита: во время драга кластер «следует за пальцем», после отпускания
    //    докручивается по инерции с затуханием. cameraMoved помечает кадр
    //    «грязным» для dirty-рендера (см. needsRender).
    final dx = input.lookDeltaX, dy = input.lookDeltaY;
    input.resetLook();
    var cameraMoved = false;
    if (dx != 0 || dy != 0) {
      _orbitYaw -= dx * _sensitivity;
      _orbitPitch += dy * _sensitivity;
      final invDt = 1 / math.max(dt, 1 / 120);
      _yawVel = -dx * _sensitivity * invDt;
      _pitchVel = dy * _sensitivity * invDt;
      cameraMoved = true;
    } else if (_yawVel != 0 || _pitchVel != 0) {
      _orbitYaw += _yawVel * dt;
      _orbitPitch += _pitchVel * dt;
      final damp = math.exp(-5.0 * dt);
      _yawVel *= damp;
      _pitchVel *= damp;
      if (_yawVel.abs() < 1e-3) _yawVel = 0;
      if (_pitchVel.abs() < 1e-3) _pitchVel = 0;
      cameraMoved = true; // инерция ещё крутит камеру (в т.ч. кадр остановки)
    }
    // Ограничиваем наклон вплотную к полюсу (не «через верх»): фигура остаётся
    // вертикально (без крена) и управление не зеркалится. На упоре гасим инерцию
    // наклона, чтобы «не тыкалось» в предел.
    final clampedPitch = _orbitPitch.clamp(-_maxPitch, _maxPitch);
    if (clampedPitch != _orbitPitch) {
      _orbitPitch = clampedPitch;
      _pitchVel = 0;
    }
    // Тряска камеры (на удар молотком) — затухающее дрожание, держит кадр «грязным».
    if (_shakeT > 0) {
      _shakeT = math.max(0, _shakeT - dt);
      cameraMoved = true;
    }
    // Зум: текущий _zoom плавно догоняет _zoomTarget тем же frame-rate-
    // независимым затуханием, что и орбита. Пока не догнал — кадр «грязный».
    if (_zoom != _zoomTarget) {
      final k = 1 - math.exp(-_zoomRate * dt);
      _zoom += (_zoomTarget - _zoom) * k;
      if ((_zoom - _zoomTarget).abs() < _zoomEps) _zoom = _zoomTarget;
      cameraMoved = true; // тянем зум → камера двигается, перерисовываем
    }

    // 2) Анимации кубиков; улетевшие достаточно далеко — выбрасываем. update()
    //    возвращает true, если кубик двигался в этом кадре (или пришёл в покой).
    var anyDead = false;
    var cubesMoved = false;
    for (final c in _cubes) {
      if (c.update(dt)) cubesMoved = true;
      if (!c.alive) anyDead = true;
    }
    if (anyDead) _cubes.removeWhere((c) => !c.alive);

    // 2.5) Перезапекаем AO-меши кубиков, чьё окружение изменилось после хода.
    final meshesChanged = _rebuildDirtyMeshes();

    // 2.6) Осколки: полёт с гравитацией, вращение, ужимание к концу жизни.
    if (_shards.isNotEmpty) {
      for (final s in _shards) {
        s.t += dt;
        s.vel.y -= 16 * dt; // гравитация
        s.obj.transform.position.addScaled(s.vel, dt);
        s.obj.transform
          ..yaw += s.spinYaw * dt
          ..pitch += s.spinPitch * dt;
        // Последняя треть жизни — ужимание в точку (исчезает без «щелчка»).
        final k = (1 - s.t / s.life).clamp(0.0, 1.0);
        final sc = s.baseScale * (k < 0.35 ? k / 0.35 : 1.0);
        s.obj.transform.scale.setValues(sc, sc, sc);
      }
      _shards.removeWhere((s) => s.t >= s.life);
    }

    // 2.7) Призрак пути: живёт долю секунды после нажатия и исчезает.
    if (_ghost != null) {
      _ghostT += dt;
      if (_ghostT >= _ghostLife) _ghost = null;
    }

    // 2.8) Погода: выключили/включили в настройках посреди партии — один кадр
    //     перерисовать, чтобы хлопья пропали или появились сразу.
    final weatherOn = Settings.weather.value;
    if (weatherOn != _weatherShown) {
      _weatherShown = weatherOn;
      _forceRender = true;
    }

    // Сцена «грязная», если двигалась камера/кубики, перезапекались меши,
    // открыто окно анимаций (осколки/призрак/будущие твины — см. keepAlive)
    // или запрошена перерисовка (первый кадр, загрузка уровня). Иначе кадр не
    // меняется — рендер пропустим.
    _needsRender = cameraMoved ||
        cubesMoved ||
        meshesChanged ||
        _animTime < _animUntil ||
        weatherOn ||
        _forceRender;
    _forceRender = false;

    // 3) Кубики этого кадра. Полностью замурованные (все 26 соседей на месте)
    //    не видны ни под каким углом — не отдаём их в рендер: экономим сетап
    //    граней и растеризацию (на плотных формах это ~20-30% кубиков). Картинка
    //    бит-в-бит та же — их и так целиком перекрывал Z-буфер. Двигающиеся
    //    (не idle) кубики рисуем всегда: они вылетают/отскакивают и видимы.
    //    В «чистых» кадрах список не пересобираем: рендер всё равно пропущен,
    //    прошлый список никто не прочитает.
    if (_needsRender) {
      transientObjects = [
        for (final c in _cubes)
          if (c.state != CubeState.idle || !_isBuried(c)) c.obj,
        for (final s in _shards) s.obj,
        ?_ghost,
        if (weatherOn) _weather.object,
      ];
    }

    // 4) Камера на орбите вокруг центра кластера. Дистанция — под меньшую
    //    сторону экрана, чтобы фигура целиком влезала и в портрете, и в ландшафте.
    _orbitDist = _fitCameraDistance();

    // Туман глубины: дальняя сторона фигуры мягко тонируется цветом темы —
    // передний план отделяется, объём читается силуэтом. Дальности пляшут от
    // дистанции орбиты (размер уровня, зум), поэтому перенастраиваем каждый
    // кадр — setFog дешёвый (несколько полей рендерера). Фон (skybox) туман
    // не трогает: вес считается по вершинам геометрии.
    final fogStart = _orbitDist + _boundRadius * 0.35;
    final fogEnd = _orbitDist + _boundRadius * 4.0;
    renderer3d.setFog(
      start: fogStart,
      end: fogEnd,
      color: _look?.fog ?? cubeTheme.fogColor,
    );
    final cp = math.cos(_orbitPitch), sp = math.sin(_orbitPitch);
    final sy = math.sin(_orbitYaw), cy = math.cos(_orbitYaw);
    camera3d.freeEye.setValues(
      _orbitDist * cp * sy,
      _orbitDist * sp,
      _orbitDist * cp * cy,
    );
    camera3d.freeLookAt.setValues(0, 0, 0);
    // «Верх» камеры — мировой верх, спроецированный перпендикулярно взгляду:
    // горизонт всегда ровный (без крена), и вид не вырождается даже у полюса,
    // т.к. наклон ограничен _maxPitch (< 90°).
    camera3d.up.setValues(-sp * sy, cp, -sp * cy);
    // Дрожание камеры: смещаем глаз на затухающий случайный вектор (lookAt на
    // месте → взгляд чуть «водит», получается резкий удар).
    if (_shakeT > 0) {
      final amp = _orbitDist * 0.05 * (_shakeT / _shakeDur);
      camera3d.freeEye.x += (_rng.nextDouble() * 2 - 1) * amp;
      camera3d.freeEye.y += (_rng.nextDouble() * 2 - 1) * amp;
    }

    // 5) Хлопья погоды — от нового положения камеры (снежинки и пух смотрят
    //    на неё); коробка вокруг фигуры растёт вместе с дистанцией орбиты.
    if (weatherOn) {
      _weather.update(
        dt,
        camera3d.freeEye,
        _orbitDist / SeasonWeather.kBaseDistance,
        // Чуть за туманом: дальше хлопья уже белёсые от тумана.
        far: fogStart + (fogEnd - fogStart) * 0.3,
      );
    }
  }

  /// Дистанция камеры, при которой сфера кластера радиуса [_boundRadius] целиком
  /// помещается в кадр по МЕНЬШЕЙ стороне вьюпорта.
  ///
  /// Перспектива задаётся вертикальным углом [GraphicsSettings.fovY]; полуугол по
  /// горизонтали получаем через пропорции: tan(fovX/2) = tan(fovY/2)·aspect.
  /// Чтобы объект влез по оси, нужно `dist ≥ radius / tan(полуугол по этой оси)`.
  /// Берём МЕНЬШИЙ из тангенсов (меньшая сторона экрана — жёстче ограничение),
  /// поэтому в портрете кадрируем по ширине, в ландшафте — по высоте.
  double _fitCameraDistance() {
    final aspect = (size.x <= 0 || size.y <= 0) ? 1.0 : size.x / size.y;
    final tanV = math.tan(graphics.fovY / 2);
    final tanH = tanV * aspect;
    final tan = math.min(tanV, tanH);
    // Дистанция подгонки под кадр, домноженная на пользовательский зум.
    return math.max(_minDist, _boundRadius / tan * _fitMargin * _zoom);
  }

  /// Зум щипком: [relativeScale] >1 — пальцы разводят (приблизить). Приближение
  /// уменьшает дистанцию → уменьшает [_zoom].
  @override
  void onZoom(double relativeScale) {
    if (relativeScale <= 0) return;
    _setZoom(_zoomTarget / relativeScale);
  }

  /// Зум кнопками: factor <1 — приблизить, >1 — отдалить.
  void zoomBy(double factor) => _setZoom(_zoomTarget * factor);

  /// Задаёт ЦЕЛЬ зума (с клампом). Текущий _zoom догоняет её плавно в _updateGame
  /// — так и щипок, и кнопки едут без рывка, как инерция орбиты. Накопление идёт
  /// по _zoomTarget (а не по отстающему _zoom), иначе быстрые тики/тапы «дерутся»
  /// с ещё едущим твином и картинка дёргается.
  void _setZoom(double z) {
    _zoomTarget = z.clamp(_minZoom, _maxZoom);
  }

  /// Кубик под точкой экрана [p] — ближайший к камере из тех, по кому вообще
  /// можно тапнуть. null — палец мимо фигуры. Общий пикинг для нажатия
  /// (предпросмотр хода) и отпускания (сам ход): оба обязаны выбрать ОДИН
  /// кубик, иначе призрак показывал бы путь не того, что потом улетит.
  CubeEntity? _pickCube(Offset p) {
    final ray = Ray3D.fromScreen(
      camera3d,
      size.x / size.y,
      p.dx,
      p.dy,
      size.x,
      size.y,
    );

    CubeEntity? hit;
    var best = double.infinity;
    for (final c in _cubes) {
      if (!c.tappable) continue;
      final b = c.obj.worldBounds;
      final t = ray.intersectBox(
        b.min.x,
        b.max.x,
        b.min.y,
        b.max.y,
        b.min.z,
        b.max.z,
      );
      if (t != null && t < best) {
        best = t;
        hit = c;
      }
    }
    return hit;
  }

  /// Нажатие: кубик под пальцем коротко продавливается, и над ним встаёт
  /// «призрак пути» — куда и докуда он уедет. Отклик приходит ДО результата
  /// хода, а заблокированный кубик заранее объясняет, почему «бодается».
  /// Ход отсюда НЕ делается (см. [onTapUp]): жест ещё может стать вращением,
  /// и тогда обе анимации просто догаснут сами.
  @override
  void onTapDown(TapDownDetails details) {
    if (!loaded || won.value || size.x <= 0 || size.y <= 0) return;
    final hit = _pickCube(details.localPosition);
    if (hit == null) return;
    hit.startPress();
    // В режиме молотка призрак пути врал бы: кубик разобьётся на месте,
    // а не поедет по стрелке.
    if (!hammerArmed.value) _showGhost(hit);
  }

  /// Тап по экрану: луч в сцену, ближайший кубик — выбить, толкнуть ряд или (в
  /// режиме молотка) разбить. Сам ход — на onTapUp (а не Down), чтобы начало
  /// вращения не считалось тапом.
  @override
  void onTapUp(TapUpDetails details) {
    if (!loaded || won.value || size.x <= 0 || size.y <= 0) return;
    final hit = _pickCube(details.localPosition);
    _ghost = null; // ход начался — предпросмотр больше не нужен

    // Режим молотка: следующий выбранный кубик разбивается независимо от стрелки.
    // Тап мимо кубиков — просто выходим из режима (не тратя молоток).
    if (hammerArmed.value) {
      if (hit != null) {
        _snapshot(); // для undo (ход меняет доску)
        final at = hit.basePos.clone(); // точка покоя ДО старта разлёта
        _smashCube(hit);
        // Удар молотком — щедрее обычного снятия: больше крошек, быстрее
        // разлёт и белая пыль поверх цветных осколков.
        _spawnShards(at, hit.colorIndex, count: 16, speed: 4.6, dust: true);
      } else {
        hammerArmed.value = false;
      }
      return;
    }

    if (hit == null) return;

    if (_pathClear(hit)) {
      // Путь свободен до самого конца — кубик вылетает из кластера и снимается.
      _snapshot();
      taps.value++;
      _occupied.remove(hit.gridPos);
      _markAoDirtyAround(hit.gridPos); // соседи «раскрылись» — обновить их AO
      hit.startFly(clearance: _flyClearance(hit));
      hit.obj.mesh =
          _plainMeshes[hit.dir]!; // в полёте углы уже ничто не зажимает
      remaining.value--;
      _spawnShards(hit.basePos, hit.colorIndex);
      Sfx.pop();
      _haptic(HapticFeedback.lightImpact);
      if (remaining.value == 0) _handleWin();
    } else {
      final steps = _freeCellsAhead(hit);
      if (steps > 0) {
        // Есть зазор — кубик доезжает до преграды и встаёт вплотную (slideTo).
        _snapshot();
        taps.value++;
        final (dx, dy, dz) = hit.dir.step;
        final (ox, oy, oz) = hit.gridPos;
        final dest = (ox + dx * steps, oy + dy * steps, oz + dz * steps);
        _occupied.remove(hit.gridPos);
        hit.slideTo(dest, steps.toDouble());
        _occupied[dest] = hit;
        // Кубик сменил клетку: AO обновляется и вокруг старой, и вокруг новой
        // (сам доезжающий кубик попадает во вторую пометку через _occupied[dest]).
        _markAoDirtyAround((ox, oy, oz));
        _markAoDirtyAround(dest);
        Sfx.pop();
        _haptic(HapticFeedback.lightImpact);
      } else {
        // Впритык двигаться некуда — «толчок ВОЛНОЙ»: тапнутый кубик дёргается
        // первым, затем по очереди каждый стоящий впереди вплотную (с нарастающей
        // задержкой) — импульс бежит по ряду. Доска не меняется, undo не пишем.
        taps.value++;
        final push = hit.dir.vector;
        final (dx, dy, dz) = hit.dir.step;
        var (x, y, z) = hit.gridPos;
        const waveStep = 0.035; // задержка волны на каждый следующий кубик, сек
        var delay = 0.0;
        hit.startNudge(push, delay);
        for (var i = 0; i < 64; i++) {
          x += dx;
          y += dy;
          z += dz;
          final c = _occupied[(x, y, z)];
          if (c == null) break; // ряд соприкасающихся кончился
          delay += waveStep;
          c.startNudge(push, delay);
        }
        Sfx.thud();
        _haptic(HapticFeedback.mediumImpact);
      }
    }
  }

  /// Поставить «призрак пути» тапнутого [cube]: полупрозрачный брус от его
  /// передней грани вдоль стрелки — до преграды (тогда кубик доедет и встанет
  /// вплотную) или до выхода из кластера (тогда улетит совсем). Кубику,
  /// упёршемуся в преграду ВПРИТЫК, показывать нечего: он «бодается», и пустой
  /// призрак нулевой длины только мигал бы под пальцем.
  void _showGhost(CubeEntity cube) {
    final cells = _pathClear(cube)
        ? _flyClearance(cube) // до выхода из кластера
        : _freeCellsAhead(cube).toDouble(); // до преграды
    if (cells < 0.5) {
      _ghost = null;
      return;
    }
    // Меш — единичный куб, поворотов нет: растягиваем его по оси стрелки на
    // длину пути, а поперёк ужимаем — брус читается лучом, а не вторым кубиком.
    const thin = 0.45;
    final (dx, dy, dz) = cube.dir.step;
    _ghost = GameObject3D(
      mesh: _ghostMesh,
      material: _ghostMaterial,
      transform: Transform3D(
        // Центр бруса: от передней грани кубика (полклетки) плюс половина длины.
        position: cube.basePos + cube.dir.vector * (0.5 + cells / 2),
        scale: Vector3(
          dx != 0 ? cells : thin,
          dy != 0 ? cells : thin,
          dz != 0 ? cells : thin,
        ),
      ),
      isStatic: false,
    );
    _ghostT = 0;
    // Призрак не двигает ни камеру, ни кубики — окно анимаций держим сами.
    keepAlive(_ghostLife);
  }

  /// Сколько КЛЕТОК вперёд по стрелке свободно, пока не встретится первая занятая
  /// (преграда). 0 — преграда сразу впритык. Вызывается только для заблокированного
  /// кубика, поэтому преграда гарантированно есть.
  int _freeCellsAhead(CubeEntity cube) {
    final (dx, dy, dz) = cube.dir.step;
    var (x, y, z) = cube.gridPos;
    for (var d = 1; d <= 64; d++) {
      x += dx;
      y += dy;
      z += dz;
      if (_occupied.containsKey((x, y, z))) return d - 1;
    }
    return 64; // не должно случиться (путь не был свободен)
  }

  /// Полностью ли замурован кубик — заняты ли ВСЕ 26 соседних клеток (6 граней +
  /// 12 рёбер + 8 углов). Только тогда он гарантированно не виден ни под каким
  /// углом (даже углы не торчат в диагональные щели между гранями-соседями),
  /// и его можно не рисовать без изменения картинки. Ранний выход на первом
  /// свободном соседе делает проверку дешёвой для поверхностных кубиков.
  ///
  /// Сосед считается закрывающим, только когда он СТОИТ (idle): у доезжающего
  /// кубика клетка занята уже логически, но визуально он ещё в пути — без этой
  /// проверки замурованный им кубик исчезал бы из рендера на время анимации
  /// (сквозная «дыра» в кластере). Дёргающийся (nudging) сосед тоже приоткрывает
  /// щели — тоже не считаем его закрывающим.
  bool _isBuried(CubeEntity cube) {
    final (x, y, z) = cube.gridPos;
    for (var dx = -1; dx <= 1; dx++) {
      for (var dy = -1; dy <= 1; dy++) {
        for (var dz = -1; dz <= 1; dz++) {
          if (dx == 0 && dy == 0 && dz == 0) continue;
          final n = _occupied[(x + dx, y + dy, z + dz)];
          if (n == null || n.state != CubeState.idle) return false;
        }
      }
    }
    return true;
  }

  // ── Запечённая ambient occlusion (AO) ───────────────────────────────────────
  //
  // Классическая «майнкрафтовская» AO по сетке: каждый угол каждой грани
  // затемняется по числу занятых клеток, примыкающих к нему в слое перед гранью
  // (два соседа по рёбрам + диагональный). Свет интерполируется по вершинам,
  // поэтому затемнение получается мягким градиентом — кластер читается объёмным.
  // AO запекается в меш кубика и пересчитывается только при изменении доски.

  /// Уровни яркости угла по числу «зажимающих» соседей (0..3). Подобраны
  /// умеренными, чтобы фигура осталась «конфетной», но обрела глубину.
  static const List<double> _aoLevels = [1.0, 0.85, 0.72, 0.60];

  /// Меш кубика в клетке [pos] со стрелкой [dir] и AO от текущих соседей.
  /// [occupied] — переопределение источника занятости (нужно на этапе сборки
  /// уровня, когда `_occupied` ещё не заполнен); по умолчанию — текущая доска.
  Mesh _aoMeshFor(GridPos pos, Dir6 dir, {bool Function(GridPos)? occupied}) {
    final occ = occupied ?? _occupied.containsKey;
    final (px, py, pz) = pos;
    return buildCubeMesh(
      dir: dir,
      ao: (corner, normal) {
        final nx = normal.x.round(),
            ny = normal.y.round(),
            nz = normal.z.round();
        // Клетка слоя сразу ЗА гранью (если она занята, грань прижата к соседу и
        // всё равно не видна — значение AO там неважно).
        final lx = px + nx, ly = py + ny, lz = pz + nz;
        // Смещения к двум рёберным соседям угла — по осям, поперечным нормали,
        // в сторону знака соответствующей компоненты угла.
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
        // Оба рёберных соседа на месте — угол зажат полностью (диагональную
        // клетку из него уже не видно, считаем максимум затемнения).
        final n = side1 && side2
            ? 3
            : (side1 ? 1 : 0) + (side2 ? 1 : 0) + (diag ? 1 : 0);
        return _aoLevels[n];
      },
    );
  }

  /// Пометить кубики вокруг клетки [p] (26 соседей + сама клетка) на перезапе-
  /// кание AO. Вызывается после каждого изменения занятости клетки.
  void _markAoDirtyAround(GridPos p) {
    final (px, py, pz) = p;
    for (var dx = -1; dx <= 1; dx++) {
      for (var dy = -1; dy <= 1; dy++) {
        for (var dz = -1; dz <= 1; dz++) {
          final c = _occupied[(px + dx, py + dy, pz + dz)];
          if (c != null) _aoDirty.add(c);
        }
      }
    }
  }

  /// Перезапечь меши помеченных кубиков. true — что-то поменялось и кадр надо
  /// перерисовать (учитывается в dirty-рендере).
  bool _rebuildDirtyMeshes() {
    if (_aoDirty.isEmpty) return false;
    for (final c in _aoDirty) {
      // Вылетающий кубик уже получил «чистый» меш и с сетки снят — его bывшая
      // клетка дала бы устаревшую AO (кубик мог быть помечен ходом, сделанным
      // тем же кадром чуть раньше его собственного вылета).
      if (!c.alive || c.state == CubeState.flying) continue;
      c.obj.mesh = _aoMeshFor(c.gridPos, c.dir);
    }
    _aoDirty.clear();
    return true;
  }

  /// Дистанция (в клетках), после которой вылетающий кубик выходит из кластера
  /// и может начинать кувырок, не прорезая углами стенки «шахты». Идём вдоль
  /// стрелки по свободному пути и запоминаем последний шаг, у которого в
  /// 26-окружении ещё есть кубики; +1.3 — запас на собственный корпус.
  /// Вызывается один раз на вылет (после снятия кубика с сетки), стоимость
  /// мизерная: ≤64 шага × 26 проверок хеша.
  double _flyClearance(CubeEntity cube) {
    final (dx, dy, dz) = cube.dir.step;
    var (x, y, z) = cube.gridPos;
    // Сканируем весь возможный путь без раннего выхода: у вогнутой фигуры
    // траектория может выйти из одной «доли» кластера и снова пройти вплотную
    // к другой — кувырок должен ждать до последнего сближения.
    var last = 0;
    for (var d = 1; d <= 64; d++) {
      x += dx;
      y += dy;
      z += dz;
      if (_cellHasNeighbor(x, y, z)) last = d;
    }
    return last + 1.3;
  }

  /// Есть ли кубики в 26-окружении клетки (сама клетка не проверяется —
  /// на пути вылета она свободна по построению).
  bool _cellHasNeighbor(int x, int y, int z) {
    for (var dx = -1; dx <= 1; dx++) {
      for (var dy = -1; dy <= 1; dy++) {
        for (var dz = -1; dz <= 1; dz++) {
          if (dx == 0 && dy == 0 && dz == 0) continue;
          if (_occupied.containsKey((x + dx, y + dy, z + dz))) return true;
        }
      }
    }
    return false;
  }

  /// Свободен ли путь кубика вдоль его стрелки (по клеткам сетки).
  bool _pathClear(CubeEntity cube) {
    final (dx, dy, dz) = cube.dir.step;
    var (x, y, z) = cube.gridPos;
    for (var i = 0; i < 64; i++) {
      x += dx;
      y += dy;
      z += dz;
      if (_occupied.containsKey((x, y, z))) return false;
    }
    return true;
  }

  // ── Бустер «молоток» ──────────────────────────────────────────────────────

  /// Включить/выключить режим удара. Включается только если молотки есть.
  void toggleHammer() {
    if (hammers.value <= 0) {
      hammerArmed.value = false;
      return;
    }
    hammerArmed.value = !hammerArmed.value;
  }

  /// Разбить кубик молотком: снять с сетки, отправить в «смэш», списать молоток.
  void _smashCube(CubeEntity cube) {
    _occupied.remove(cube.gridPos);
    _markAoDirtyAround(cube.gridPos); // соседи «раскрылись» — обновить их AO
    cube.startSmash();
    cube.obj.mesh =
        _plainMeshes[cube.dir]!; // разбитый летит без запечённых теней
    remaining.value--;
    hammers.value--;
    taps.value++;
    hammerArmed.value = false;
    Sfx.hammer();
    _haptic(HapticFeedback.heavyImpact);
    _shake(); // тряска камеры на удар
    if (remaining.value == 0) _handleWin();
  }

  void _handleWin() {
    won.value = true;
    hammerArmed.value = false;
    // Звёзды по числу тапов: 3 — идеально (по тапу на кубик), 2 — с запасом, 1 —
    // просто пройдено. «Пар» = размер уровня (минимум тапов для очистки).
    final par = total.value;
    stars.value = taps.value <= par
        ? 3
        : (taps.value <= (par * 1.6).ceil() ? 2 : 1);
    // Статистика партии — снимок СЕЙЧАС: дальше всё асинхронно, а игрок может
    // уже нажать «дальше» и сменить доску.
    final cubes = total.value;
    final usedHammer = hammers.value < _hammersPerLevel;
    Future<void> recordAndCheck() async {
      await Stats.recordWin(cubes: cubes, usedHammer: usedHammer, daily: isDaily);
      final fresh = await Achievements.check();
      // Доска уже другая (игрок ушёл дальше) — «новое» к ней не относится.
      if (won.value && fresh.isNotEmpty) newAchievements.value = fresh;
    }

    if (isDaily) {
      // Уровень дня: только серия (и лучшие звёзды дня). Прогресс дорожки и
      // её звёзды не трогаем — день не должен открывать главы.
      unawaited(
        Daily.complete(dailyDay!, stars.value).then((s) {
          dailyStreak.value = s.streak;
          // Сегодня пройден: вечернее напоминание снять, завтрашнее — про серию.
          Reminders.reschedule();
          return recordAndCheck(); // серия уже записана — достижения её видят
        }),
      );
      Sfx.win();
      unawaited(_clearSave());
      return;
    }
    // Ворота считаем ПОСЛЕ записи звезды: свежая звезда за этот уровень входит
    // в сумму и вполне может сама открыть следующую главу. Достижения — тоже
    // после: «100 звёзд» должна видеть свежую звезду.
    unawaited(
      _saveStars(level.value, stars.value).then((_) {
        unawaited(_updateNextGate());
        return recordAndCheck();
      }),
    );
    Sfx.win();
    _saveProgress(level.value + 1);
    unawaited(_clearSave()); // уровень пройден — сохранённую доску стираем
  }

  Future<void> _saveProgress(int nextLevel) async {
    final prefs = await SharedPreferences.getInstance();
    // Прогресс только растёт: с карты можно переиграть старый уровень, и его
    // победа не должна откатывать максимальный открытый уровень назад.
    final current = prefs.getInt(Progress.kLevelKey) ?? 1;
    if (nextLevel > current) await prefs.setInt(Progress.kLevelKey, nextLevel);
  }

  /// Пересчитать «звёздные ворота» перед следующим уровнем — по тому же правилу
  /// [isLevelUnlockedByStars], которым карта запирает кружки.
  ///
  /// Звёзды не тратятся, сумма только растёт, поэтому у главы без порога
  /// (первой) читать prefs незачем — выходим сразу.
  Future<void> _updateNextGate() async {
    final next = level.value + 1;
    if (chapterForLevel(next).starsRequired <= 0) {
      nextGated.value = false;
      return;
    }
    final byLevel = await Progress.starsByLevel();
    final earned = byLevel.values.fold(0, (a, b) => a + b);
    nextGated.value = !isLevelUnlockedByStars(next, earned);
  }

  /// Лучшие звёзды по уровням: JSON-словарь `{ "уровень": звёзды }` в prefs.
  Future<void> _saveStars(int lvl, int s) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = <String, dynamic>{};
      final raw = prefs.getString(Progress.kStarsKey);
      if (raw != null) map.addAll(json.decode(raw) as Map<String, dynamic>);
      final prev = (map['$lvl'] as int?) ?? 0;
      if (s > prev) {
        map['$lvl'] = s;
        await prefs.setString(Progress.kStarsKey, json.encode(map));
      }
    } catch (_) {}
  }

  // ── Undo / тряска / партиклы ────────────────────────────────────────────────

  /// Снимок текущей доски и счётчиков — ДО хода, меняющего доску. Снимок ОДИН:
  /// новый ход затирает прошлый, поэтому вернуться можно только на шаг назад.
  void _snapshot() {
    _undoSnapshot = (
      board: [
        for (final c in _cubes)
          if (c.state == CubeState.idle ||
              c.state == CubeState.sliding ||
              c.state == CubeState.nudging)
            LevelCube(c.gridPos, c.dir, c.colorIndex),
      ],
      taps: taps.value,
      hammers: hammers.value,
    );
    _refreshCanUndo();
  }

  /// Доступность отмены: нужен и снимок, и оставшийся заряд.
  void _refreshCanUndo() =>
      canUndo.value = _undoSnapshot != null && undos.value > 0;

  /// Отменить последний ход: восстановить доску и счётчики из снимка, списав
  /// заряд (как удар молотком). Ракурс камеры НЕ трогаем (resetView: false),
  /// чтобы не «дёргать» вид.
  void undo() {
    final s = _undoSnapshot;
    if (s == null || undos.value <= 0) return;
    // Снимок расходуется вместе с зарядом: два шага назад подряд не пройдут,
    // даже если зарядов ещё много — сначала нужно сделать новый ход.
    _undoSnapshot = null;
    _build(
      level.value,
      board: s.board,
      savedTaps: s.taps,
      savedHammers: s.hammers,
      savedUndos: undos.value - 1,
      resetView: false,
    );
    Sfx.pop();
    _haptic(HapticFeedback.lightImpact);
  }

  /// Полный сброс прогресса (из настроек): стираем сохранёнки, звёзды и серию
  /// дня и стартуем с 1-го уровня. Уровень дня просто начинается заново: он
  /// открыт из меню, и выкидывать игрока на 1-й уровень посреди него незачем.
  Future<void> resetProgress() async {
    await Progress.reset(); // ошибки гасит сам
    loadLevel(isDaily ? initialLevel : 1);
  }

  void _shake() => _shakeT = _shakeDur;

  void _haptic(void Function() f) {
    if (Settings.haptics.value) f();
  }

  /// Разлёт осколков из мировой точки [at] цветом [colorIndex] палитры главы —
  /// «сок» на снятие кубика. Пришли на смену экранным 2D-искрам: осколки живут
  /// В МИРЕ, поэтому едут вместе с орбитой камеры, честно уходят за фигуру по
  /// глубине и тонут в тумане главы — экранным искрам это было недоступно.
  ///
  /// [dust] подмешивает светлые «пылинки» (удар молотком): цветные крошки от
  /// самого кубика плюс белая пыль от удара.
  void _spawnShards(
    Vector3 at,
    int colorIndex, {
    int count = 10,
    double speed = 3.4,
    bool dust = false,
  }) {
    // Тема ещё не применялась (сборка сцены упала) — материалов нет, молчим.
    if (_shardMaterials.isEmpty) return;
    final color = _shardMaterials[colorIndex % _shardMaterials.length];
    // Скин осколков из коллекции: материал, форма, калибр и число крошек.
    final style = Skins.shards.value;
    Material materialFor(int i) => switch (style) {
      ShardStyle.classic => dust && i.isEven ? _dustMaterial : color,
      ShardStyle.gold => i % 3 == 0 ? _sparkWarmMaterial : _goldMaterial,
      ShardStyle.sparkle => i.isEven ? _sparkMaterial : _sparkWarmMaterial,
      ShardStyle.confetti =>
        _shardMaterials[_rng.nextInt(_shardMaterials.length)],
    };
    if (style == ShardStyle.sparkle) count = count * 3 ~/ 2;
    var longest = 0.0;
    for (var i = 0; i < count; i++) {
      // Равномерное направление по сфере (выборка по z) плюс общий подъём
      // вверх: получается фонтан, а не расползающийся по горизонту блин.
      final z = _rng.nextDouble() * 2 - 1;
      final a = _rng.nextDouble() * math.pi * 2;
      final r = math.sqrt(1 - z * z);
      final vel =
          Vector3(math.cos(a) * r, z, math.sin(a) * r) *
          (speed * (0.55 + _rng.nextDouble() * 0.65));
      vel.y += 2.2;
      final life = 0.42 + _rng.nextDouble() * 0.26;
      if (life > longest) longest = life;
      // Крошки разного калибра; искры — мельче.
      final scale = style == ShardStyle.sparkle
          ? 0.35 + _rng.nextDouble() * 0.4
          : 0.7 + _rng.nextDouble() * 0.75;
      _shards.add(
        _Shard(
          obj: GameObject3D(
            mesh: style == ShardStyle.confetti ? _confettiMesh : _shardMesh,
            material: materialFor(i),
            transform: Transform3D(
              position: at.clone(),
              scale: Vector3.all(scale),
            ),
            isStatic: false,
          ),
          vel: vel,
          life: life,
          spinYaw: (_rng.nextDouble() * 2 - 1) * 9,
          spinPitch: (_rng.nextDouble() * 2 - 1) * 9,
          baseScale: scale,
        ),
      );
    }
    // Осколки не двигают ни камеру, ни кубики — без окна анимаций они доиграли
    // бы в замороженном кадре dirty-рендера (см. keepAlive).
    keepAlive(longest);
  }
}

/// Осколок: 3D-крошка, разлетающаяся из точки события. Летит с гравитацией,
/// кувыркается и в последней трети жизни ужимается в точку — см. блок 2.6
/// в [TapAwayGame._updateGame], где это всё и интегрируется.
class _Shard {
  _Shard({
    required this.obj,
    required this.vel,
    required this.life,
    required this.spinYaw,
    required this.spinPitch,
    required this.baseScale,
  });

  final GameObject3D obj;

  /// Скорость, ед/сек. Меняется на месте: гравитация тянет вниз каждый кадр.
  final Vector3 vel;

  /// Сколько живёт и сколько уже прожил, сек.
  final double life;
  double t = 0;

  /// Угловые скорости кувырка, рад/сек.
  final double spinYaw;
  final double spinPitch;

  /// Исходный масштаб — от него считается ужимание в конце жизни.
  final double baseScale;
}
