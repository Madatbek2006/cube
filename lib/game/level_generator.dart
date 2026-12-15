import 'dart:math' as math;

import 'chapters.dart'
    show
        kLevelsPerChapter,
        kWinterBark,
        kWinterCoal,
        kWinterGold,
        kWinterIce,
        kWinterPine,
        kWinterRed,
        kWinterSnow,
        kWinterTangerine;
import 'directions.dart';
import 'new_year.dart';

/// Позиция кубика в целочисленной сетке уровня.
typedef GridPos = (int, int, int);

/// Описание одного кубика уровня: где стоит, куда смотрит стрелка, каким
/// цветом палитры покрашен.
class LevelCube {
  const LevelCube(this.pos, this.dir, this.colorIndex);

  final GridPos pos;
  final Dir6 dir;
  final int colorIndex;
}

/// Сгенерированный уровень.
class LevelData {
  const LevelData(this.level, this.cubes);

  final int level;
  final List<LevelCube> cubes;
}

/// Как строится форма из одного размерного параметра [s] (условный «радиус в
/// клетках»). Число клеток обязано расти по [s] монотонно — по этому свойству
/// работает подбор размера под бюджет (см. [LevelGenerator._fit]).
typedef _Build = List<GridPos> Function(double s);

/// Семейство форм каталога.
class _Family {
  const _Family(
    this.id,
    this.unlock,
    this.airy,
    this.build, {
    this.stretchy = true,
    this.upright = false,
  });

  /// Имя для тестов и отладки.
  final String id;

  /// С какой главы (индекс с нуля) форма входит в игру. Ранние главы держим на
  /// простых силуэтах: игрок сначала осваивает правило, потом — экзотику.
  final int unlock;

  /// «Воздушная» ли форма (сквозная, с дырами). Плотные можно выдалбливать
  /// модификатором, воздушные — уже сквозные, второй раз дырявить нечего.
  final bool airy;

  /// Есть ли у формы собственный «верх». Такие не кладём на бок: винтовая
  /// лестница и арка лёжа читаются грудой обломков, а не постройкой — им
  /// оставляем только повороты вокруг вертикали.
  final bool upright;

  /// Можно ли растягивать форму по оси (см. [LevelGenerator._stretch]).
  /// У КОМПАКТНЫХ тел растяжение даёт узнаваемое «дыню/веретено/овал», а вот
  /// скелетные (крестовина, арка, винтовая лестница, каркас) от него
  /// рассыпаются в мусор: тонкие лучи раздваиваются и силуэт перестаёт читаться.
  /// Им разнообразия хватает от поворота — они несимметричны.
  final bool stretchy;

  final _Build build;
}

/// ============================================================================
/// ГЕНЕРАТОР УРОВНЕЙ
/// ============================================================================
///
/// Три шага:
///   1. ПЛАН — по номеру уровня: какое СЕМЕЙСТВО формы, какой БЮДЖЕТ (сколько
///      кубиков и какой габарит), какая ориентация, выдалбливать ли нутро.
///   2. ФОРМА — размерный параметр семейства подбирается двоичным поиском ПОД
///      бюджет, а не берётся из таблицы. Поэтому фигура растёт с уровнем
///      непрерывно и никогда не пробивает потолок кубиков.
///   3. СТРЕЛКИ — назначаются «разборкой»: пока фигура не пуста, ищем кубик, у
///      которого есть направление без соседей ВПЕРЕДИ (среди ещё не разобранных),
///      назначаем ему случайное из свободных направлений и убираем из фигуры.
///
/// Такой кубик существует всегда (например, крайний по любой оси — его луч
/// наружу свободен), поэтому цикл гарантированно завершается. Порядок разборки —
/// готовое решение головоломки, а так как снятие кубика может только ОСВОБОДИТЬ
/// чужие пути (но не закрыть), игрок не способен загнать себя в тупик: любой
/// снимаемый кубик безопасно снимать в любой момент. Решаемость обеспечена ДЛЯ
/// ЛЮБОГО набора клеток — новые формы каталога безопасны по построению.
///
/// Почему план, а не `switch (level % N)`, как было раньше: прежняя схема брала
/// форму по модулю, а размер — из `3 + min((level - 4) ~/ 5, 3)`, который
/// упирался в потолок на 19-м уровне. Дальше игра шла по кругу из семи фигур:
/// на 120 уровней приходилось 27 неповторяющихся наборов клеток, первый точный
/// повтор — на 24-м уровне, последняя новая фигура — на 45-м, а всё после было
/// точной копией. Теперь размер непрерывен, форма берётся из перемешанного
/// «мешка» на главу, а сверху ложится ориентация — повторов нет.
///
/// Random сеется номером уровня — уровень N у всех игроков (и после рестарта)
/// выглядит одинаково. Решения ПЛАНА вообще не трогают Random: они чистая
/// функция номера уровня (см. [_hash]), поэтому добавление новой формы в
/// каталог не сдвигает стрелки и цвета у соседних уровней.
class LevelGenerator {
  LevelGenerator._();

  /// Максимальная длина луча при проверке «свободен ли путь» (запас больше
  /// любого габарита фигуры: бюджет держит габарит в пределах ~20 клеток).
  static const int _maxRay = 64;

  static LevelData generate(int level, {required int paletteSize}) {
    final rng = math.Random(0x5EED + level * 7919);
    final cells = _shape(level);
    final dirs = _assignSolvable(cells, rng);
    final cubes = [
      for (final cell in cells)
        LevelCube(cell, dirs[cell]!, rng.nextInt(paletteSize)),
    ];
    return LevelData(level, cubes);
  }

  /// Имя семейства формы уровня — для тестов и инструментов (в игре не нужно).
  static String familyOf(int level) =>
      level <= 3 ? 'box' : _planFamily(level).id;

  // ── Уровень дня ────────────────────────────────────────────────────────────

  /// Головоломка дня номер [day] (сутки с 1970-01-01 по местному календарю,
  /// см. lib/game/daily.dart). Чистая функция дня: у всех игроков в этот день
  /// одна и та же фигура, а номерные уровни её не задевают — свой план, свой
  /// Random. В [LevelData.level] — 0: это не номерной уровень.
  ///
  /// План отличается от номерного: формы — из ВСЕГО каталога (поздние главы
  /// тоже, уровень дня — витрина), а размер не растёт с прогрессом, а ходит по
  /// неделе: понедельник — короткая разминка, к воскресенью — крупная фигура.
  /// Так ежедневная партия — пара минут, а не 300 кубиков «полки» поздних глав.
  static LevelData daily(int day, {required int paletteSize}) {
    final rng = math.Random(0xDA1 + day * 7919);
    if (NewYear.isEventDay(day)) {
      // Праздничная фигура красится сама — по ролям палитры зимнего мира.
      final colored = _festive(day);
      final dirs = _assignSolvable(colored.keys.toList(), rng);
      return LevelData(0, [
        for (final MapEntry(key: cell, value: color) in colored.entries)
          LevelCube(cell, dirs[cell]!, color % paletteSize),
      ]);
    }
    final cells = _dailyShape(day);
    final dirs = _assignSolvable(cells, rng);
    final cubes = [
      for (final cell in cells)
        LevelCube(cell, dirs[cell]!, rng.nextInt(paletteSize)),
    ];
    return LevelData(0, cubes);
  }

  /// Имя семейства формы дня — для тестов и инструментов.
  static String dailyFamilyOf(int day) =>
      NewYear.isEventDay(day) ? festiveOf(day) : _dailyFamily(day).id;

  // ── Новогодние фигуры дня ──────────────────────────────────────────────────

  /// Праздничные фигуры по кругу сезона (20 декабря — первая). Порядок такой,
  /// что 25 и 31 декабря выпадает ёлка, а 1 января — подарок.
  static const List<String> kFestiveShapes = [
    'gift',
    'snowman',
    'bauble',
    'snowflake',
    'candy',
    'tree',
  ];

  /// Праздничная фигура дня [day] (только для дней события).
  static String festiveOf(int day) =>
      kFestiveShapes[NewYear.indexInSeason(day) % kFestiveShapes.length];

  /// Клетки праздничной фигуры с цветами (индексы ролей kThemeWinter). Стоят
  /// «прямо» (y — вверх), лицом к +z: туда смотрит камера в начале партии.
  /// Повторы одной фигуры за сезон различаются раскраской — от номера дня.
  static Map<GridPos, int> _festive(int day) => switch (festiveOf(day)) {
    'gift' => _gift(day),
    'snowman' => _snowman(),
    'bauble' => _bauble(day),
    'snowflake' => _snowflake(),
    'candy' => _candy(),
    _ => _tree(day),
  };

  /// Ёлка-пагода: ствол, три яруса «юбок» (широкий слой + узкий), макушка и
  /// объёмная золотая звезда. На краях ярусов — игрушки трёх цветов.
  static Map<GridPos, int> _tree(int salt) {
    final m = <GridPos, int>{};
    for (var y = 0; y < 2; y++) {
      for (final (x, z) in const [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)]) {
        m[(x, y, z)] = kWinterBark;
      }
    }
    const ornaments = [kWinterRed, kWinterGold, kWinterIce];
    var y = 2;
    for (final r in const [3.6, 2.6, 2.9, 1.9, 2.1, 1.1]) {
      final ri = r.ceil();
      for (var x = -ri; x <= ri; x++) {
        for (var z = -ri; z <= ri; z++) {
          final d2 = x * x + z * z;
          if (d2 > r * r) continue;
          var color = kWinterPine;
          if (d2 > (r - 1) * (r - 1)) {
            final h = _hash(salt, (x + 16) * 1089 + y * 33 + (z + 16)) % 100;
            if (h < 24) color = ornaments[h % ornaments.length];
          }
          m[(x, y, z)] = color;
        }
      }
      y++;
    }
    m[(0, y, 0)] = kWinterPine;
    y++;
    for (final (x, dy, z) in const [
      (0, 0, 0), (1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1), (0, 1, 0), //
    ]) {
      m[(x, y + dy, z)] = kWinterGold;
    }
    return m;
  }

  /// Снеговик: три снежных кома, шарф, шляпа, угольки-глаза, морковка и
  /// руки-веточки. Лицо и пуговицы — на стороне +z.
  static Map<GridPos, int> _snowman() {
    final m = <GridPos, int>{};
    void ball(int cy, double r) {
      final ri = r.ceil();
      final lim = r * r + 0.3;
      for (var x = -ri; x <= ri; x++) {
        for (var y = cy - ri; y <= cy + ri; y++) {
          for (var z = -ri; z <= ri; z++) {
            final dy = y - cy;
            if (x * x + dy * dy + z * z <= lim) m[(x, y, z)] = kWinterSnow;
          }
        }
      }
    }

    ball(0, 2.5);
    ball(4, 2.0);
    ball(7, 1.5);
    // Шарф — нижний слой головы, и хвостик на груди.
    for (final cell in m.keys.where((c) => c.$2 == 6).toList()) {
      m[cell] = kWinterRed;
    }
    m[(1, 5, 1)] = kWinterRed;
    // Пуговицы — передние клетки среднего кома.
    for (final (y, z) in const [(3, 1), (4, 2)]) {
      m[(0, y, z)] = kWinterCoal;
    }
    // Лицо: глаза — угольки по углам, морковка торчит вперёд.
    m[(-1, 8, 1)] = kWinterCoal;
    m[(1, 8, 1)] = kWinterCoal;
    m[(0, 7, 1)] = kWinterTangerine;
    m[(0, 7, 2)] = kWinterTangerine;
    // Шляпа: поля, красная лента, тулья.
    for (var x = -2; x <= 2; x++) {
      for (var z = -2; z <= 2; z++) {
        final d2 = x * x + z * z;
        if (d2 <= 4) m[(x, 9, z)] = kWinterCoal;
        if (d2 <= 1) {
          m[(x, 10, z)] = kWinterRed;
          m[(x, 11, z)] = kWinterCoal;
        }
      }
    }
    // Руки-веточки лесенкой вверх.
    for (final s in const [-1, 1]) {
      for (var i = 0; i < 3; i++) {
        m[(s * (3 + i), 4 + i, 0)] = kWinterBark;
      }
    }
    return m;
  }

  /// Подарок: коробка 5×5×5 с лентой крест-накрест и бантом. Сочетание цветов
  /// коробки и ленты — от дня.
  static Map<GridPos, int> _gift(int salt) {
    const looks = [
      (kWinterRed, kWinterGold),
      (kWinterSnow, kWinterRed),
      (kWinterIce, kWinterGold),
      (kWinterPine, kWinterRed),
    ];
    final (box, ribbon) = looks[_hash(salt, 0x61F7) % looks.length];
    final m = <GridPos, int>{};
    for (var x = -2; x <= 2; x++) {
      for (var y = 0; y < 5; y++) {
        for (var z = -2; z <= 2; z++) {
          m[(x, y, z)] = x == 0 || z == 0 ? ribbon : box;
        }
      }
    }
    for (final (x, y, z) in const [
      (0, 5, 0), (1, 5, 0), (-1, 5, 0), (0, 5, 1), (0, 5, -1), //
      (1, 6, 0), (-1, 6, 0),
    ]) {
      m[(x, y, z)] = ribbon;
    }
    return m;
  }

  /// Ёлочный шар: круглый шар основного цвета с золотым поясом и редкими
  /// снежными искрами, сверху — колпачок и петелька. Основной цвет — от дня.
  static Map<GridPos, int> _bauble(int salt) {
    const mains = [kWinterRed, kWinterIce, kWinterPine];
    final main = mains[_hash(salt, 0xBA1B) % mains.length];
    final m = <GridPos, int>{};
    const r = 3.2, lim = r * r + 0.3;
    for (var x = -4; x <= 4; x++) {
      for (var y = -4; y <= 4; y++) {
        for (var z = -4; z <= 4; z++) {
          if (x * x + y * y + z * z > lim) continue;
          final sparkle = _hash(salt, (x + 8) * 289 + (y + 8) * 17 + z + 8) % 100 < 9;
          m[(x, y, z)] = y == 0
              ? kWinterGold
              : sparkle
                  ? kWinterSnow
                  : main;
        }
      }
    }
    for (final (x, y, z) in const [
      (0, 4, 0), (1, 4, 0), (-1, 4, 0), (0, 4, 1), (0, 4, -1), (0, 5, 0), //
    ]) {
      m[(x, y, z)] = kWinterGold;
    }
    return m;
  }

  /// Снежинка: шесть длинных лучей с двумя парами веточек в плоскости XY
  /// (лицом к камере), в один слой — так силуэт читается чётко. Сердцевина
  /// золотая, лучи ледяные, кончики веточек снежные.
  static Map<GridPos, int> _snowflake() {
    final m = <GridPos, int>{};
    void ray(double x0, double y0, double angle, double len, int color, {int? tip}) {
      final dx = math.cos(angle), dy = math.sin(angle);
      for (var t = 0.0; t <= len + 1e-9; t += 0.2) {
        final cell = ((x0 + dx * t).round(), (y0 + dy * t).round(), 0);
        final end = tip != null && t > len - 0.6;
        if (end) {
          m[cell] = tip;
        } else {
          m.putIfAbsent(cell, () => color);
        }
      }
    }

    for (var k = 0; k < 6; k++) {
      final a = math.pi / 2 + k * math.pi / 3;
      for (final (at, len) in const [(3.4, 2.6), (6.0, 1.8)]) {
        final bx = math.cos(a) * at, by = math.sin(a) * at;
        ray(bx, by, a + math.pi / 3, len, kWinterIce, tip: kWinterSnow);
        ray(bx, by, a - math.pi / 3, len, kWinterIce, tip: kWinterSnow);
      }
      ray(0, 0, a, 8.2, kWinterIce, tip: kWinterSnow);
    }
    for (var x = -1; x <= 1; x++) {
      for (var y = -1; y <= 1; y++) {
        m[(x, y, 0)] = kWinterGold;
      }
    }
    return m;
  }

  /// Леденец-трость: ствол 2×2 и крюк полукольцом, в косую красно-белую
  /// полоску.
  static Map<GridPos, int> _candy() {
    final cells = <(int, int)>{};
    for (var y = 0; y < 10; y++) {
      cells.add((0, y));
      cells.add((1, y));
    }
    // Крюк: полуокружность по центру трубки (x = 0.5 → −4.5) над стволом.
    const cx = -2.0, cy = 9.5, rr = 2.5;
    for (var t = 0.0; t <= math.pi; t += 0.05) {
      final px = cx + rr * math.cos(t), py = cy + rr * math.sin(t);
      for (final ox in const [-0.5, 0.5]) {
        for (final oy in const [-0.5, 0.5]) {
          cells.add(((px + ox).floor(), (py + oy).floor()));
        }
      }
    }
    for (var y = 7; y < 10; y++) {
      cells.add((-5, y));
      cells.add((-4, y));
    }
    final m = <GridPos, int>{};
    for (final (x, y) in cells) {
      final stripe = ((x + y + 64) ~/ 2).isEven ? kWinterRed : kWinterSnow;
      for (var z = 0; z < 2; z++) {
        m[(x, y, z)] = stripe;
      }
    }
    return m;
  }

  /// Целевое число кубиков дня по дню недели (0 — понедельник … 6 —
  /// воскресенье): 96 … 180, уровни 6-20 номерной дорожки по массе.
  static int dailyBudget(int day) => _dailyMinCells + 14 * _weekday(day);

  static const int _dailyMinCells = 96;
  static const double _dailyRadius = 6.4;

  /// Формы дня: те, что помещаются в САМЫЙ короткий день даже минимального
  /// размера. «Воздушные» тяжеловесы (труба, тор, ёж, купол) мельче 150-270
  /// кубиков не бывают — [_fit] откатился бы на их минимум и раздул разминку.
  /// На номерной дорожке они появляются с 3-й главы, где бюджет и так больше.
  static final List<_Family> _dailyPool = [
    for (final f in _families)
      if (_fitsDaily(f.build(1.0))) f,
  ];

  static bool _fitsDaily(List<GridPos> cells) =>
      cells.length <= _dailyMinCells && _radius(cells) <= _dailyRadius;

  /// День недели дня [day]: 0 — понедельник. 1970-01-01 был четвергом.
  static int _weekday(int day) => (day + 3) % 7;

  /// Форма дня — из «мешка» [_dailyPool], перемешанного на цикл длиной в
  /// пул: за цикл каждая форма выпадает ровно раз, и два дня подряд одной
  /// формы не бывает (на стыке циклов первые две меняются местами).
  static _Family _dailyFamily(int day) {
    final n = _dailyPool.length;
    List<_Family> shuffled(int cycle) =>
        _dailyPool.toList()..shuffle(math.Random(0xDA7 + cycle * 104729));
    final cycle = day ~/ n;
    final bag = shuffled(cycle);
    if (identical(bag.first, shuffled(cycle - 1).last)) {
      final first = bag[0];
      bag[0] = bag[1];
      bag[1] = first;
    }
    return bag[day % n];
  }

  static List<GridPos> _dailyShape(int day) {
    final family = _dailyFamily(day);
    final budget = dailyBudget(day);
    List<GridPos> plan({required bool hollow, required int stretch}) =>
        _planned(
          family,
          hollow: hollow,
          stretch: stretch,
          maxCells: budget,
          maxRadius: _dailyRadius,
          orient: _hash(day, 0xD22),
        );

    final hollow = !family.airy && _hash(day, 0xD11) % 100 < 30;
    final stretch = family.stretchy ? _hash(day, 0xD33) % 6 : 9;
    // Модификаторы растят минимальный размер формы (растяжение — вдвое): если
    // с ними фигура не влезает в бюджет дня, снимаем их по одному. Голая форма
    // влезает всегда — пул [_dailyPool] собран по этому условию.
    var cells = plan(hollow: hollow, stretch: stretch);
    if (cells.length > budget) cells = plan(hollow: hollow, stretch: 9);
    if (cells.length > budget) cells = plan(hollow: false, stretch: 9);
    return cells;
  }

  // ── План уровня ────────────────────────────────────────────────────────────

  /// Смешивающий хеш: из пары целых делает «шум» без Random. Нужен, чтобы
  /// решения плана были ЧИСТОЙ функцией номера уровня и не расходовали общий
  /// Random (иначе правка каталога сдвигала бы стрелки и цвета соседних уровней).
  static int _hash(int a, int b) {
    var h = (a * 0x9E3779B1) ^ (b * 0x85EBCA77);
    h &= 0x3FFFFFFF;
    h ^= h >> 15;
    h = (h * 0x2C1B3C6D) & 0x3FFFFFFF;
    h ^= h >> 12;
    h = (h * 0x297A2D39) & 0x3FFFFFFF;
    h ^= h >> 15;
    return h;
  }

  /// Ритм главы: множитель бюджета по позиции в ней. Чётные такты — «вдох»,
  /// короткий уровень на пару минут; нечётные — крупнее. Последний такт — босс
  /// главы, самый большой уровень перед сменой неба. Без этой волны бюджет рос
  /// бы монотонно и все уровни главы читались бы одинаковыми по массе.
  static const List<double> _wave = [
    0.62, 0.86, 0.68, 0.94, 0.64, 0.90, 0.74, 1.02, //
    0.66, 0.92, 0.70, 0.98, 0.68, 0.96, 1.18,
  ];

  /// Целевое число кубиков без учёта ритма: быстрый рост на первых главах и
  /// выход на полку. Полка нужна не из-за рендера (кадр упирается в заливку
  /// пикселей, а не в число объектов), а из-за ДЛИТЕЛЬНОСТИ: число кубиков —
  /// это минимальное число тапов, 300 кубиков это уже 4-5 минут чистого
  /// тапанья, и запекание AO-мешей на сборке уровня тоже линейно по ним.
  static double _budgetCubes(int level) =>
      52 + 300 * (1 - math.exp(-(level - 3) / 20));

  /// Потолок габаритного радиуса. Камера подгоняет дистанцию под габарит, значит
  /// чем крупнее фигура, тем мельче кубик на экране: при радиусе ~7.3 кубик уже
  /// около 22 pt — на грани попадания пальцем. Поэтому у бюджета две оси, и
  /// «воздушным» формам (кольцо, каркас, арка) радиус ограничивает размер
  /// раньше, чем число кубиков.
  static double _budgetRadius(int level) =>
      5.4 + 2.0 * (1 - math.exp(-(level - 3) / 30));

  /// Каталог форм. `unlock` — глава, с которой форма входит в игру.
  static final List<_Family> _families = [
    // Глава 1: простые узнаваемые тела — правило игры важнее экзотики.
    _Family('box', 0, false, (s) {
      final n = math.max(2, (1.6 + 0.62 * s).round());
      return _box(n + 1, n, n);
    }),
    _Family('tower', 0, false, (s) {
      final w = math.max(2, (1.2 + 0.38 * s).round());
      return _box(w, math.max(3, (2.0 + 0.95 * s).round()), w);
    }),
    _Family('slab', 0, false, (s) {
      final w = math.max(2, (1.8 + 0.78 * s).round());
      return _box(w, math.max(2, (1.0 + 0.24 * s).round()), w);
    }),
    _Family(
      'pyramid',
      0,
      false,
      (s) => _pyramid(math.max(2, (2 + 0.72 * s).round())),
    ),
    _Family('sphere', 0, false, (s) => _sphere(1.2 + 0.42 * s)),
    _Family(
      'plus',
      0,
      true,
      (s) => _plus(math.max(1, (0.8 + 0.5 * s).round())),
      stretchy: false,
    ),
    // Глава 2: полые и сквозные тела — силуэт тот же, а нутро исчезает.
    _Family(
      'shell',
      1,
      true,
      (s) => _shell(math.max(3, (2.6 + 0.62 * s).round())),
    ),
    _Family('ring', 1, true, (s) => _ring(1.6 + 0.42 * s)),
    _Family(
      'octa',
      1,
      false,
      (s) => _octa(math.max(2, (1.4 + 0.5 * s).round())),
    ),
    _Family('dome', 1, true, (s) => _dome(2.2 + 0.42 * s)),
    // Глава 3: каркасы и тела вращения — совсем другая геометрия.
    _Family(
      'frame',
      2,
      true,
      (s) => _lattice(math.max(3, (3.4 + 0.8 * s).round()), 2),
      stretchy: false,
    ),
    _Family(
      'lattice',
      2,
      true,
      (s) => _lattice(math.max(5, (4.0 + 0.7 * s).round()), 3),
      stretchy: false,
    ),
    _Family('torus', 2, true, (s) => _torus(2.2 + 0.40 * s, 1.1 + 0.09 * s)),
    _Family('tube', 2, true, (s) {
      final ro = 2.0 + 0.24 * s;
      return _tube(ro, ro - 1.6, math.max(3, (4 + 0.9 * s).round()));
    }),
    _Family(
      'jack',
      2,
      true,
      (s) => _jack(math.max(2, (1.6 + 0.42 * s).round())),
      stretchy: false,
    ),
    // Глава 4: формы с явным «верхом» и «низом».
    _Family(
      'arch',
      3,
      true,
      (s) => _arch(
        math.max(2, (1.6 + 0.40 * s).round()),
        math.max(1, (0.8 + 0.25 * s).round()),
        math.max(2, (1.6 + 0.20 * s).round()),
      ),
      stretchy: false,
      upright: true,
    ),
    _Family(
      'drilled',
      3,
      false,
      (s) => _drilled(math.max(4, (3.4 + 0.55 * s).round())),
    ),
    _Family(
      'stair',
      3,
      true,
      (s) => _spiralStair(math.max(4, (4 + 0.9 * s).round()), 1.8 + 0.28 * s),
      stretchy: false,
      upright: true,
    ),
    // Глава 5: самые вычурные силуэты — на них игрок уже насмотрелся простых.
    _Family(
      'hourglass',
      4,
      true,
      (s) => _hourglass(math.max(2, (1.6 + 0.32 * s).round())),
      stretchy: false,
    ),
    _Family(
      'dumbbell',
      4,
      false,
      (s) => _dumbbell(1.4 + 0.22 * s, math.max(2, (2.4 + 0.42 * s).round())),
    ),
    _Family(
      'spikeball',
      4,
      false,
      (s) => _spikeBall(1.4 + 0.24 * s, math.max(2, (2.4 + 0.45 * s).round())),
    ),
  ];

  /// Мешок семейств на главу [ch]: пятнадцать позиций, перемешивание сеется
  /// НОМЕРОМ ГЛАВЫ — значит в разных главах порядок разный. Пока каталог не
  /// раскрылся (первые главы), мешок добирается повторными кругами, но два
  /// одинаковых семейства подряд не ставятся никогда.
  /// Готовые мешки по главам. Строятся ПОДРЯД от нулевой: мешок главы должен
  /// видеть хвост предыдущей, иначе на стыке глав два уровня подряд выпадают
  /// одной формой.
  static final Map<int, List<_Family>> _bags = {};

  static List<_Family> _bag(int ch) {
    for (var c = _bags.length; c <= ch; c++) {
      final pool = [
        for (final f in _families)
          if (f.unlock <= c) f,
      ];
      final rng = math.Random(0xBA6 + c * 104729);
      final prev = c > 0 ? _bags[c - 1]!.last : null;
      final bag = <_Family>[];
      while (bag.length < kLevelsPerChapter) {
        final round = pool.toList()..shuffle(rng);
        var added = 0;
        for (final f in round) {
          final last = bag.isEmpty ? prev : bag.last;
          if (last != null && identical(last, f)) continue;
          bag.add(f);
          added++;
          if (bag.length == kLevelsPerChapter) break;
        }
        // Пул из одного семейства — страховка от вечного цикла.
        if (added == 0) break;
      }
      _bags[c] = bag;
    }
    return _bags[ch]!;
  }

  static _Family _planFamily(int level) {
    final ch = (level - 1) ~/ kLevelsPerChapter;
    final p = (level - 1) % kLevelsPerChapter;
    final bag = _bag(ch);
    return bag[p % bag.length];
  }

  // ── Форма уровня ───────────────────────────────────────────────────────────

  static List<GridPos> _shape(int level) {
    // Первые уровни — обучающие, маленькие боксы.
    if (level == 1) return _box(2, 2, 2);
    if (level == 2) return _box(3, 2, 3);
    if (level == 3) return _box(3, 3, 3);

    final ch = (level - 1) ~/ kLevelsPerChapter;
    final p = (level - 1) % kLevelsPerChapter;
    final family = _planFamily(level);

    return _planned(
      family,
      // Выдалбливание нутра: только плотным формам и только с 3-й главы.
      // Силуэт остаётся прежним, а кубиков внутри нет — знакомая фигура
      // читается заново.
      hollow: !family.airy && ch >= 2 && _hash(level, 0x11) % 100 < 34,
      // Растяжение по оси: половина уровней. Для СИММЕТРИЧНЫХ форм (шар,
      // октаэдр, полый куб, крестовина) это единственный способ отличаться —
      // поворот на них не виден вовсе, и без растяжения два уровня с одним
      // бюджетом давали бы кубик-в-кубик одинаковую фигуру.
      stretch: family.stretchy ? _hash(level, 0x33) % 6 : 9,
      maxCells: (_budgetCubes(level) * _wave[p]).round().clamp(12, 400),
      maxRadius: _budgetRadius(level),
      orient: _hash(level, 0x22),
    );
  }

  /// Собрать форму по плану: семейство [family], модификаторы ([hollow] —
  /// выдолбить нутро, [stretch] < 3 — растянуть по этой оси), бюджет
  /// ([maxCells], [maxRadius]) и ориентация из «шума» [orient]. Общая часть
  /// номерных уровней и уровня дня — планы у них разные, сборка одна.
  static List<GridPos> _planned(
    _Family family, {
    required bool hollow,
    required int stretch,
    required int maxCells,
    required double maxRadius,
    required int orient,
  }) {
    List<GridPos> build(double s) {
      var cells = family.build(s);
      if (stretch < 3) cells = _stretch(cells, stretch, 2);
      if (hollow) cells = _hollowed(cells, 2);
      return cells;
    }

    final cells = _fit(build, maxCells, maxRadius);

    // Ориентация — бесплатный множитель разнообразия: та же форма, положенная
    // на бок или поставленная торцом, читается как новая. Кроме первых трёх
    // уровней (они собраны вручную и до сюда не доходят) применяется везде: без
    // неё в первой главе, где каталог ещё узкий, соседние уровни с близким
    // бюджетом давали фигуру кубик-в-кубик (замерено: 6-й и 9-й совпадали).
    // У форм с собственным «верхом» берём только повороты вокруг вертикали:
    // это ориентации 0..3 и 20..23 (перестановки осей, оставляющие Y на месте).
    return _orient(
      cells,
      family.upright ? (orient % 2) * 20 + orient % 4 : orient % 24,
    );
  }

  /// Подобрать размерный параметр формы под бюджет: двоичный поиск наибольшего
  /// [s], при котором и число клеток, и габаритный радиус в пределах.
  ///
  /// Это ядро новой прогрессии. Раньше размер брался из таблицы и упирался в
  /// потолок, отчего уровни после 19-го повторялись буквально; теперь размер —
  /// следствие бюджета, и растёт он ровно настолько, насколько бюджет позволяет.
  /// Заодно потолок кубиков соблюдается ПО ПОСТРОЕНИЮ, а не «по наблюдению».
  static List<GridPos> _fit(_Build build, int maxCells, double maxRadius) {
    var lo = 1.0, hi = 22.0;
    var best = build(1.0);
    for (var i = 0; i < 18; i++) {
      final mid = (lo + hi) / 2;
      final cells = build(mid);
      if (cells.length <= maxCells && _radius(cells) <= maxRadius) {
        best = cells;
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return best;
  }

  /// Габаритный радиус фигуры — тот же, что считает игра при подгонке камеры.
  static double _radius(List<GridPos> cells) {
    if (cells.isEmpty) return 0;
    var minX = 1 << 30, minY = 1 << 30, minZ = 1 << 30;
    var maxX = -(1 << 30), maxY = -(1 << 30), maxZ = -(1 << 30);
    for (final (x, y, z) in cells) {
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
    var r = 1.0;
    for (final (x, y, z) in cells) {
      final dx = x - cx, dy = y - cy, dz = z - cz;
      r = math.max(r, math.sqrt(dx * dx + dy * dy + dz * dz) + 0.87);
    }
    return r;
  }

  // ── Модификаторы ───────────────────────────────────────────────────────────

  /// Выдолбить нутро: оставить клетки, у которых в пределах L1-расстояния [t]
  /// есть пустота. Толщина стенки меньше 2 не берётся: у круглых форм корка в
  /// одну клетку рассыпается на несвязные кусочки (соседи по диагонали гранями
  /// не соприкасаются), и фигура выглядит крошкой, а не оболочкой.
  static List<GridPos> _hollowed(List<GridPos> cells, int t) {
    final set = cells.toSet();
    final out = <GridPos>[];
    for (final c in cells) {
      var surface = false;
      for (var dx = -t; dx <= t && !surface; dx++) {
        for (var dy = -t; dy <= t && !surface; dy++) {
          for (var dz = -t; dz <= t && !surface; dz++) {
            if (dx.abs() + dy.abs() + dz.abs() > t) continue;
            if (!set.contains((c.$1 + dx, c.$2 + dy, c.$3 + dz))) {
              surface = true;
            }
          }
        }
      }
      if (surface) out.add(c);
    }
    // Совсем тонкую фигуру выдалбливать нечего — возвращаем исходную.
    return out.length < 8 ? cells : out;
  }

  /// Растянуть фигуру вдоль оси [axis] дублированием слоёв в [k] раз: шар
  /// становится дыней, октаэдр — веретеном, кольцо — овалом, полый куб — башней-
  /// колодцем. Клеток ровно ×[k], связность сохраняется (каждая клетка
  /// превращается в столбик), а бюджет компенсирует рост сам — подбор размера
  /// идёт уже по растянутой форме.
  static List<GridPos> _stretch(List<GridPos> cells, int axis, int k) {
    final out = <GridPos>[];
    for (final (x, y, z) in cells) {
      for (var j = 0; j < k; j++) {
        out.add(switch (axis) {
          0 => (x * k + j, y, z),
          1 => (x, y * k + j, z),
          _ => (x, y, z * k + j),
        });
      }
    }
    return out;
  }

  /// Одна из 24 ориентаций куба: перестановка осей + смена знаков. Число клеток
  /// не меняется, меняется только ракурс, под которым фигура читается.
  static List<GridPos> _orient(List<GridPos> cells, int k) {
    const perms = [
      [0, 1, 2],
      [0, 2, 1],
      [1, 0, 2],
      [1, 2, 0],
      [2, 0, 1],
      [2, 1, 0],
    ];
    final p = perms[k ~/ 4];
    final sx = (k & 1) == 0 ? 1 : -1;
    final sz = (k & 2) == 0 ? 1 : -1;
    return [
      for (final c in cells)
        () {
          final v = [c.$1, c.$2, c.$3];
          return (sx * v[p[0]], v[p[1]], sz * v[p[2]]);
        }(),
    ];
  }

  // ── Каталог форм ───────────────────────────────────────────────────────────

  /// Бокс w×h×d от (0,0,0).
  static List<GridPos> _box(int w, int h, int d) => [
    for (var x = 0; x < w; x++)
      for (var y = 0; y < h; y++)
        for (var z = 0; z < d; z++) (x, y, z),
  ];

  /// Ступенчатая пирамида: нижний слой [layers]×[layers], кверху сужается.
  static List<GridPos> _pyramid(int layers) {
    final cells = <GridPos>[];
    for (var y = 0; y < layers; y++) {
      final side = layers - y;
      final off = y ~/ 2; // центрируем слой над нижним
      for (var x = 0; x < side; x++) {
        for (var z = 0; z < side; z++) {
          cells.add((x + off, y, z + off));
        }
      }
    }
    return cells;
  }

  /// Объёмный «плюс»: три бруса толщиной 2, пересекающиеся в центре.
  static List<GridPos> _plus(int halfArm) {
    final cells = <GridPos>{};
    for (var a = -halfArm; a <= halfArm; a++) {
      for (var u = 0; u <= 1; u++) {
        for (var v = 0; v <= 1; v++) {
          cells.add((a, u, v)); // брус вдоль X
          cells.add((u, a, v)); // вдоль Y
          cells.add((u, v, a)); // вдоль Z
        }
      }
    }
    return cells.toList();
  }

  /// Полый куб [n]×[n]×[n]: остаются только клетки на поверхности.
  static List<GridPos> _shell(int n) => [
    for (var x = 0; x < n; x++)
      for (var y = 0; y < n; y++)
        for (var z = 0; z < n; z++)
          if (x == 0 ||
              y == 0 ||
              z == 0 ||
              x == n - 1 ||
              y == n - 1 ||
              z == n - 1)
            (x, y, z),
  ];

  /// Кольцо в плоскости XZ радиуса [r]: радиальная толщина ~2, высота 2 слоя.
  static List<GridPos> _ring(double r) {
    final n = (r + 1.2).ceil();
    return [
      for (var x = -n; x <= n; x++)
        for (var z = -n; z <= n; z++)
          if ((math.sqrt(x * x + z * z) - r).abs() <= 1.05)
            for (var y = 0; y <= 1; y++) (x, y, z),
    ];
  }

  /// Дискретный шар радиуса [r].
  static List<GridPos> _sphere(double r) {
    final n = r.ceil();
    return [
      for (var x = -n; x <= n; x++)
        for (var y = -n; y <= n; y++)
          for (var z = -n; z <= n; z++)
            if (x * x + y * y + z * z <= r * r + 0.26) (x, y, z),
    ];
  }

  /// Октаэдр («алмаз»): все клетки с |x|+|y|+|z| ≤ [n]. Острые вершины по шести
  /// осям — силуэт, которого нет ни у одной другой формы каталога.
  static List<GridPos> _octa(int n) => [
    for (var x = -n; x <= n; x++)
      for (var y = -n; y <= n; y++)
        for (var z = -n; z <= n; z++)
          if (x.abs() + y.abs() + z.abs() <= n) (x, y, z),
  ];

  /// Купол: полусферическая оболочка радиуса [r]. Снаружи гладкий колокол, при
  /// повороте под нижний край видно, что внутри пусто.
  static List<GridPos> _dome(double r) {
    final n = r.ceil();
    return [
      for (var x = -n; x <= n; x++)
        for (var y = 0; y <= n; y++)
          for (var z = -n; z <= n; z++)
            if ((math.sqrt(x * x + y * y + z * z) - r).abs() <= 0.9) (x, y, z),
    ];
  }

  /// Каркас: только «рёбра» решётки [m]×[m] плоскостей на куб стороной [n] —
  /// при m = 2 это голый каркас куба, при m = 3 строительные леса. Сквозная
  /// форма: сквозь неё видно небо, и почти каждый кубик снимается сразу.
  static List<GridPos> _lattice(int n, int m) {
    final planes = <int>{
      for (var i = 0; i < m; i++) (i * (n - 1) / (m - 1)).round(),
    };
    return [
      for (var x = 0; x < n; x++)
        for (var y = 0; y < n; y++)
          for (var z = 0; z < n; z++)
            if ((planes.contains(x) ? 1 : 0) +
                    (planes.contains(y) ? 1 : 0) +
                    (planes.contains(z) ? 1 : 0) >=
                2)
              (x, y, z),
    ];
  }

  /// Тор («бублик») с круглым сечением: большой радиус [bigR], малый [smallR].
  static List<GridPos> _torus(double bigR, double smallR) {
    final n = (bigR + smallR).ceil();
    final ny = smallR.ceil();
    return [
      for (var x = -n; x <= n; x++)
        for (var y = -ny; y <= ny; y++)
          for (var z = -n; z <= n; z++)
            if (() {
              final q = math.sqrt(x * x + z * z) - bigR;
              return q * q + y * y <= smallR * smallR + 0.25;
            }())
              (x, y, z),
    ];
  }

  /// Труба-колодец: кольцевой цилиндр высотой [h] со стенкой между [ri] и [ro].
  static List<GridPos> _tube(double ro, double ri, int h) {
    final n = ro.ceil();
    return [
      for (var x = -n; x <= n; x++)
        for (var z = -n; z <= n; z++)
          if (() {
            final q = math.sqrt(x * x + z * z);
            return q >= ri - 0.5 && q <= ro + 0.25;
          }())
            for (var y = 0; y < h; y++) (x, y, z),
    ];
  }

  /// Диагональная крестовина: восемь лучей из центра к УГЛАМ куба (в отличие от
  /// [_plus], который смотрит по осям).
  static List<GridPos> _jack(int n) => [
    for (var x = -n; x <= n; x++)
      for (var y = -n; y <= n; y++)
        for (var z = -n; z <= n; z++)
          if ((x.abs() - y.abs()).abs() <= 1 &&
              (y.abs() - z.abs()).abs() <= 1 &&
              (x.abs() - z.abs()).abs() <= 1)
            (x, y, z),
  ];

  /// Арка: две ноги высотой [legH] и полукруглый свод радиуса [r], глубина [d].
  /// Единственная форма каталога с явным «низом» — читается как ворота.
  static List<GridPos> _arch(int r, int legH, int d) {
    final cells = <GridPos>{};
    for (var z = 0; z < d; z++) {
      for (var x = -r - 1; x <= r + 1; x++) {
        // Ноги — два столба по краям пролёта.
        if ((x.abs() - r).abs() <= 1) {
          for (var y = 0; y < legH; y++) {
            cells.add((x, y, z));
          }
        }
        // Свод — полукольцо над ногами.
        for (var y = legH; y <= legH + r + 1; y++) {
          final q = math.sqrt(x * x + (y - legH) * (y - legH));
          if ((q - r).abs() <= 1) cells.add((x, y, z));
        }
      }
    }
    return cells.toList();
  }

  /// Куб стороной [n], просверленный тремя квадратными тоннелями насквозь по
  /// всем трём осям (губка Менгера первого уровня): смотришь в дырку и видишь
  /// небо, а сама фигура остаётся плотной и увесистой.
  static List<GridPos> _drilled(int n) {
    final c = (n - 1) / 2.0;
    final half = (math.max(1, n ~/ 3) - 1) / 2.0;
    return [
      for (var x = 0; x < n; x++)
        for (var y = 0; y < n; y++)
          for (var z = 0; z < n; z++)
            if (((x - c).abs() <= half + 0.01 ? 1 : 0) +
                    ((y - c).abs() <= half + 0.01 ? 1 : 0) +
                    ((z - c).abs() <= half + 0.01 ? 1 : 0) <
                2)
              (x, y, z),
    ];
  }

  /// Винтовая лестница: центральная колонна и радиальные ступени, поворачивающиеся
  /// с высотой. Фигура, которая сильнее всех меняется при вращении камеры.
  static List<GridPos> _spiralStair(int h, double r) {
    final cells = <GridPos>{};
    for (var y = 0; y < h; y++) {
      for (var cx = -1; cx <= 1; cx++) {
        for (var cz = -1; cz <= 1; cz++) {
          cells.add((cx, y, cz)); // колонна 3×3
        }
      }
      final th = 2 * math.pi * 1.35 * y / h;
      for (var u = 1.0; u <= r; u += 0.5) {
        cells.add(((u * math.cos(th)).round(), y, (u * math.sin(th)).round()));
      }
    }
    return cells.toList();
  }

  /// Песочные часы: оболочка двух конусов, сходящихся в тонкой талии. Узнаваемая
  /// «восьмёрка» с любого бокового ракурса.
  static List<GridPos> _hourglass(int halfH) {
    final cells = <GridPos>{};
    for (var y = -halfH; y <= halfH; y++) {
      final rr = 1.2 + 0.7 * y.abs();
      final n = rr.ceil();
      for (var x = -n; x <= n; x++) {
        for (var z = -n; z <= n; z++) {
          if ((math.sqrt(x * x + z * z) - rr).abs() <= 0.9) {
            cells.add((x, y, z));
          }
        }
      }
    }
    return cells.toList();
  }

  /// Гантель: два шара радиуса [rs], разнесённые на ±[d] по X, и перемычка.
  static List<GridPos> _dumbbell(double rs, int d) {
    final cells = <GridPos>{};
    final n = rs.ceil();
    for (final cx in [-d, d]) {
      for (var x = cx - n; x <= cx + n; x++) {
        for (var y = -n; y <= n; y++) {
          for (var z = -n; z <= n; z++) {
            final dx = x - cx;
            if (dx * dx + y * y + z * z <= rs * rs + 0.26) cells.add((x, y, z));
          }
        }
      }
    }
    for (var x = -d; x <= d; x++) {
      for (var y = -1; y <= 0; y++) {
        for (var z = -1; z <= 0; z++) {
          cells.add((x, y, z));
        }
      }
    }
    return cells.toList();
  }

  /// «Ёж»: плотное шаровое ядро радиуса [r0] и шесть шипов по осям длиной [len].
  static List<GridPos> _spikeBall(double r0, int len) {
    final cells = <GridPos>{};
    final n = math.max(r0.ceil(), len);
    for (var x = -n; x <= n; x++) {
      for (var y = -n; y <= n; y++) {
        for (var z = -n; z <= n; z++) {
          if (x * x + y * y + z * z <= r0 * r0 + 0.26) {
            cells.add((x, y, z));
            continue;
          }
          // Шип: две координаты почти нулевые, третья тянется до len.
          final small = [x, y, z].where((c) => c.abs() <= 1).length;
          final far = math.max(x.abs(), math.max(y.abs(), z.abs()));
          if (small >= 2 && far <= len) cells.add((x, y, z));
        }
      }
    }
    return cells.toList();
  }

  // ── Назначение стрелок с гарантией решаемости ─────────────────────────────

  static Map<GridPos, Dir6> _assignSolvable(
    List<GridPos> cells,
    math.Random rng,
  ) {
    final remaining = cells.toSet();
    final result = <GridPos, Dir6>{};
    final free = <Dir6>[];

    while (remaining.isNotEmpty) {
      final order = remaining.toList()..shuffle(rng);
      GridPos? picked;
      Dir6? pickedDir;
      for (final cell in order) {
        free.clear();
        for (final d in Dir6.values) {
          if (_rayClear(cell, d, remaining)) free.add(d);
        }
        if (free.isNotEmpty) {
          picked = cell;
          pickedDir = free[rng.nextInt(free.length)];
          break;
        }
      }
      // Кубик со свободным лучом существует всегда (см. комментарий класса);
      // assert — страховка от регрессий в _rayClear.
      assert(picked != null, 'разборка застряла — ошибка в _rayClear');
      if (picked == null) break;
      result[picked] = pickedDir!;
      remaining.remove(picked);
    }
    return result;
  }

  /// Свободен ли луч из [cell] вдоль [d] среди ячеек [occupied] (сама ячейка
  /// не считается).
  static bool _rayClear(GridPos cell, Dir6 d, Set<GridPos> occupied) {
    final (dx, dy, dz) = d.step;
    var (x, y, z) = cell;
    for (var i = 0; i < _maxRay; i++) {
      x += dx;
      y += dy;
      z += dz;
      if (occupied.contains((x, y, z))) return false;
    }
    return true;
  }
}
