import 'dart:math' as math;
import 'dart:ui' show Color, lerpDouble;

import 'package:vector_math/vector_math_64.dart' show Vector3;

import 'daily.dart';
import 'weather.dart';

/// ============================================================================
/// ВРЕМЯ СУТОК — по часам телефона: рассвет, день, закат, сумерки, ночь
/// ============================================================================
///
/// Логика из snake (lib/game/time_of_day.dart, season.dart). Время суток
/// ложится на всю игру: небо-360 (свои панорамы, соседние смешиваются —
/// lib/game/time_sky.dart), тон сцены (тёплый на рассвете и закате, холодный
/// лунный ночью), цвет и направление света, туман глубины. Небо меню —
/// градиент тех же цветов со звёздами и луной ночью (lib/ui/menu_sky.dart).
/// У миров глав остаются свои палитры кубиков и музыка.
///
/// Ключевые моменты дня — [kDayKeys]; между соседними — плавная смесь по
/// минутам, поэтому смена идёт вживую и незаметно, как в жизни. Длина дня —
/// по дате ([sunTimes]): зимой темнеет к пяти, летом светло до девяти.

/// Один ключевой момент дня.
class DayKey {
  const DayKey({
    required this.minute,
    required this.sky,
    required this.tint,
    Color? shadowTint,
    this.saturation = 1.0,
    required this.sunColor,
    required this.sun,
    required this.ambient,
    required this.ambientSky,
    required this.ambientGround,
    required this.sunElevation,
    required this.sunAzimuth,
    required this.fog,
    required this.night,
  }) : shadowTint = shadowTint ?? tint;

  /// Тот же момент в другую минуту суток (сутки по дате — [dayKeysFor]).
  DayKey at(int m) => DayKey(
    minute: m,
    sky: sky,
    tint: tint,
    shadowTint: shadowTint,
    saturation: saturation,
    sunColor: sunColor,
    sun: sun,
    ambient: ambient,
    ambientSky: ambientSky,
    ambientGround: ambientGround,
    sunElevation: sunElevation,
    sunAzimuth: sunAzimuth,
    fog: fog,
    night: night,
  );

  /// Минута суток 0..1440.
  final int minute;

  /// Панорама неба: `assets/sky/time/{sky}.png`.
  final String sky;

  /// Тон мира: множитель цвета всей сцены, кроме неба. [tint] — освещённого,
  /// [shadowTint] — теней (закат: тёплый свет, сиреневые тени).
  final Color tint;
  final Color shadowTint;

  /// Насыщенность мира (ночью цвета блекнут — так видит глаз в темноте).
  final double saturation;

  /// Свет сцены (числа snake; cube пересчитывает их под свою сцену — см.
  /// [DayLook.ambientLevel]).
  final Color sunColor;
  final double sun, ambient;
  final Color ambientSky, ambientGround;

  /// Солнце: высота над горизонтом и азимут, градусы — по солнцу и луне НА
  /// ПАНОРАМЕ неба этого часа: свет падает от видимого светила.
  final double sunElevation, sunAzimuth;

  /// Туман — сшит с горизонтом неба этого часа.
  final Color fog;

  /// Сила ночи 0..1 (звёзды в меню, доля тона у кубиков).
  final double night;
}

/// Ключевые моменты — для РАВНОДЕНСТВИЯ (восход 6:30, закат 18:15). Первый и
/// последний — одна и та же ночь (полночь), чтобы сутки замыкались без
/// скачка. На конкретную дату они сдвигаются за восходом и закатом
/// ([dayKeysFor]).
final List<DayKey> kDayKeys = [
  _night(0),
  _night(4 * 60 + 40),
  const DayKey(
    minute: 5 * 60 + 40,
    sky: 'dusk',
    tint: Color(0xFFB4A0DA),
    shadowTint: Color(0xFF464488),
    saturation: 0.75,
    sunColor: Color(0xFFFFB9A0),
    sun: 0.30,
    ambient: 0.36,
    ambientSky: Color(0xFF9C8FD0),
    ambientGround: Color(0xFF5E4E7A),
    sunElevation: 8,
    sunAzimuth: 333,
    fog: Color(0xFF8C7FB8),
    night: 0.6,
  ),
  const DayKey(
    minute: 6 * 60 + 30,
    sky: 'dawn',
    tint: Color(0xFFFFE2CC),
    shadowTint: Color(0xFF9C88D0),
    saturation: 1.0,
    sunColor: Color(0xFFFFC79A),
    sun: 0.55,
    ambient: 0.40,
    ambientSky: Color(0xFFE6C9E6),
    ambientGround: Color(0xFFC9A98C),
    sunElevation: 12,
    sunAzimuth: 333,
    fog: Color(0xFFFFC4A6),
    night: 0.0,
  ),
  _day(8 * 60 + 30),
  _day(16 * 60 + 30),
  const DayKey(
    minute: 18 * 60 + 15,
    sky: 'sunset',
    tint: Color(0xFFFF9488),
    shadowTint: Color(0xFF5E4490),
    saturation: 0.9,
    sunColor: Color(0xFFFFA860),
    sun: 0.62,
    ambient: 0.38,
    ambientSky: Color(0xFFE09AB4),
    ambientGround: Color(0xFFB9785C),
    sunElevation: 12,
    sunAzimuth: 153,
    fog: Color(0xFFFF9E6E),
    night: 0.0,
  ),
  const DayKey(
    minute: 19 * 60 + 25,
    sky: 'dusk',
    tint: Color(0xFFA898D0),
    shadowTint: Color(0xFF34347E),
    saturation: 0.75,
    sunColor: Color(0xFFFF9A84),
    sun: 0.25,
    ambient: 0.34,
    ambientSky: Color(0xFF8A7CC8),
    ambientGround: Color(0xFF4E3F6E),
    sunElevation: 10,
    sunAzimuth: 160,
    fog: Color(0xFF6E5C9C),
    night: 0.55,
  ),
  _night(20 * 60 + 40),
  _night(24 * 60),
];

/// Ночь — лунная: мир темнеет и синеет, цвета блекнут.
DayKey _night(int minute) => DayKey(
  minute: minute,
  sky: 'night',
  tint: const Color(0xFF5468B8),
  shadowTint: const Color(0xFF1A2452),
  saturation: 0.6,
  sunColor: const Color(0xFFA8BCFF),
  sun: 0.5,
  ambient: 0.38,
  ambientSky: const Color(0xFF6C80C8),
  ambientGround: const Color(0xFF2E3560),
  sunElevation: 35,
  sunAzimuth: 189,
  fog: const Color(0xFF1E2C5C),
  night: 1.0,
);

/// День — тон белый (кубики как есть), свет как в snake.
DayKey _day(int minute) => DayKey(
  minute: minute,
  sky: 'day',
  tint: const Color(0xFFFFFFFF),
  sunColor: const Color(0xFFFFF6E2),
  sun: 0.62,
  ambient: 0.45,
  ambientSky: const Color(0xFFDCEBFF),
  ambientGround: const Color(0xFFC2C79A),
  sunElevation: 44,
  sunAzimuth: 30,
  fog: const Color(0xFFCDEBFF),
  night: 0.0,
);

/// Восход и закат (минуты суток) на дату [d].
///
/// Широта — 41° (Ташкент; для всей средней полосы разница — минуты), полдень
/// по часам — 12:20. Склонение Солнца — по дню года, длина дня — из
/// cos H = −tg φ · tg δ. Зимой выходит 7:50 – 16:50, летом 4:50 – 19:50, в
/// равноденствие 6:20 – 18:20 — как в жизни.
(double, double) sunTimes(DateTime d) {
  final doy =
      DateTime.utc(
        d.year,
        d.month,
        d.day,
      ).difference(DateTime.utc(d.year)).inDays +
      1;
  final decl =
      23.44 * math.pi / 180 * math.sin(2 * math.pi * (284 + doy) / 365);
  const lat = 41.0 * math.pi / 180;
  final cosH = (-math.tan(lat) * math.tan(decl)).clamp(-1.0, 1.0);
  final half = math.acos(cosH) * 180 / math.pi * 4; // минут от полудня
  const noon = 12 * 60 + 20.0;
  return (noon - half, noon + half);
}

/// Сутки на дату [date]: те же моменты, привязанные к восходу и закату этого
/// дня ([sunTimes]). Зимой ночь наступает к семи вечера, летом — к десяти.
List<DayKey> dayKeysFor(DateTime date) {
  final key = date.year * 1000 + date.month * 40 + date.day;
  final hit = _keysCache;
  if (hit != null && hit.$1 == key) return hit.$2;
  final (rise, set) = sunTimes(date);
  final sr = rise.round(), ss = set.round();
  // Сдвиг каждого момента от восхода или заката — как в шаблоне
  // (равноденствие: восход 6:30, закат 18:15).
  final minutes = [
    0,
    sr - 110, // конец ночи
    sr - 50, // предрассветные сумерки
    sr, // рассвет
    sr + 120, // день
    ss - 105, // день кончается
    ss, // закат
    ss + 70, // сумерки
    ss + 145, // ночь
    24 * 60,
  ];
  final keys = [
    for (var i = 0; i < kDayKeys.length; i++) kDayKeys[i].at(minutes[i]),
  ];
  _keysCache = (key, keys);
  return keys;
}

(int, List<DayKey>)? _keysCache;

/// Как время года красит мир поверх времени суток (из snake).
const Map<Season, (Color, Color)> _kSeasonTint = {
  Season.spring: (Color(0xFFFFFFFF), Color(0xFFFFFFFF)),
  Season.summer: (Color(0xFFFFFFFF), Color(0xFFFFFFFF)),
  // Осень — чуть теплее и золотистее.
  Season.autumn: (Color(0xFFFFF4E4), Color(0xFFF4ECF4)),
  // Зима — холоднее: голубые тени.
  Season.winter: (Color(0xFFF4F8FF), Color(0xFFD8E4FF)),
};

/// Состояние неба и света на конкретную минуту — уже смешанное.
class DayLook {
  DayLook._(this.a, this.b, this.t, this.season);

  /// Соседние ключевые моменты и доля второго (0..1, сглаженная).
  final DayKey a, b;
  final double t;

  /// Время года: красит тон дня.
  final Season season;

  String get skyA => a.sky;
  String get skyB => b.sky;

  /// Доля неба [skyB]; 0, если небо одно и то же.
  double get skyMix => a.sky == b.sky ? 0.0 : t;

  Color get tint =>
      _times(Color.lerp(a.tint, b.tint, t)!, _kSeasonTint[season]!.$1);
  Color get shadowTint => _times(
    Color.lerp(a.shadowTint, b.shadowTint, t)!,
    _kSeasonTint[season]!.$2,
  );

  static Color _times(Color x, Color y) =>
      Color.from(alpha: 1, red: x.r * y.r, green: x.g * y.g, blue: x.b * y.b);
  double get saturation => lerpDouble(a.saturation, b.saturation, t)!;
  Color get sunColor => Color.lerp(a.sunColor, b.sunColor, t)!;
  double get sun => lerpDouble(a.sun, b.sun, t)!;
  double get ambient => lerpDouble(a.ambient, b.ambient, t)!;
  Color get ambientSky => Color.lerp(a.ambientSky, b.ambientSky, t)!;
  Color get ambientGround => Color.lerp(a.ambientGround, b.ambientGround, t)!;
  Color get fog => Color.lerp(a.fog, b.fog, t)!;
  double get night => lerpDouble(a.night, b.night, t)!;

  /// Свет под сцену cube: числа snake подобраны под её остров, а у кубиков
  /// днём фон 0.56 и солнце 0.46 (прежняя тема «Небеса»). Пропорция дня
  /// сохраняется для всех часов.
  double get ambientLevel => ambient * (0.56 / 0.45);
  double get sunLevel => sun * (0.46 / 0.62);

  /// Доля тона суток у кубиков ([Material.sceneTintAmount]): кубики —
  /// головоломка, их цвета и стрелки должны читаться и ночью, поэтому
  /// ночью они берут только половину лунного тона (как змейка в snake).
  static const double kCubeTint = 0.4;

  /// Куда светит солнце (вектор «от солнца»).
  Vector3 get sunDirection {
    final el = lerpDouble(a.sunElevation, b.sunElevation, t)! * math.pi / 180;
    final az = _lerpAngle(a.sunAzimuth, b.sunAzimuth, t) * math.pi / 180;
    return Vector3(
      -math.cos(el) * math.sin(az),
      -math.sin(el),
      -math.cos(el) * math.cos(az),
    );
  }

  static double _lerpAngle(double x, double y, double t) {
    var d = (y - x) % 360;
    if (d > 180) d -= 360;
    return x + d * t;
  }

  /// Вид на минуту суток [minute] (0..1440) дня [date] (по умолчанию —
  /// сегодня по Daily: `--dart-define=CUBEWAY_TODAY` меняет и его).
  factory DayLook.at(double minute, [DateTime? date]) {
    final today = Daily.today();
    final d = date ?? Daily.dateOf(today);
    final keys = dayKeysFor(d);
    final season = Weathers.seasonOf(Daily.dayOf(d));
    final m = minute % 1440;
    for (var i = 0; i < keys.length - 1; i++) {
      final a = keys[i], b = keys[i + 1];
      if (m >= a.minute && m <= b.minute) {
        final raw = (m - a.minute) / math.max(1, b.minute - a.minute);
        // Сглаживание: смена ускоряется в середине перехода, у ключей — плато.
        return DayLook._(a, b, raw * raw * (3 - 2 * raw), season);
      }
    }
    return DayLook._(keys.first, keys.first, 0, season);
  }

  /// Вид, который игра показывает сейчас: часы телефона. Для снимков и
  /// проверок время задаётся сборкой: `--dart-define=CUBEWAY_CLOCK=19:10`.
  factory DayLook.current([DateTime? clock]) {
    final m = _defineMinute;
    if (m != null) return DayLook.at(m);
    final c = clock ?? DateTime.now();
    return DayLook.at(c.hour * 60 + c.minute + c.second / 60);
  }

  static const String _kClock = String.fromEnvironment('CUBEWAY_CLOCK');
  static final double? _defineMinute = () {
    final p = _kClock.split(':');
    if (p.length != 2) return null;
    final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
    return h == null || m == null ? null : (h * 60 + m).toDouble();
  }();

  /// Небо меню этого часа: смесь тех же панорам, что у игры.
  UiSky get uiSky =>
      UiSky.lerp(kUiSkies[skyA]!, kUiSkies[skyB]!, skyMix, night);

  /// Тот же ли вид для неба (чтобы не пересобирать небо зря): смесь шагами
  /// по 2% — глазом разница не видна.
  String get skyKey => '$skyA>$skyB@${(skyMix * 50).round()}';
}

/// Небо меню — плоский градиент, цвета — с панорам неба игры, чтобы меню и
/// партия жили в одном часе.
class UiSky {
  const UiSky({
    required this.top,
    required this.mid,
    required this.low,
    this.stars = 0.0,
  });

  final Color top, mid, low;

  /// Звёзды и луна 0..1.
  final double stars;

  /// Тёмное небо там, где на нём подписи (середина экрана): текст — светлый.
  bool get isDark => mid.computeLuminance() < 0.15;

  /// Тёмный верх: значки статус-бара (часы, сеть) — светлые.
  bool get darkTop => top.computeLuminance() < 0.25;

  static UiSky lerp(UiSky a, UiSky b, double t, double night) => UiSky(
    top: Color.lerp(a.top, b.top, t)!,
    mid: Color.lerp(a.mid, b.mid, t)!,
    low: Color.lerp(a.low, b.low, t)!,
    stars: night,
  );

  @override
  bool operator ==(Object other) =>
      other is UiSky &&
      other.top == top &&
      other.mid == mid &&
      other.low == low &&
      other.stars == stars;

  @override
  int get hashCode => Object.hash(top, mid, low, stars);
}

/// Небо меню на каждую панораму (цвета snake; день — прежнее небо cube).
const Map<String, UiSky> kUiSkies = {
  'dawn': UiSky(
    top: Color(0xFF4F67BE),
    mid: Color(0xFFB79CDA),
    low: Color(0xFFFFC7A6),
  ),
  'day': UiSky(
    top: Color(0xFF4C9BEF),
    mid: Color(0xFF8FC8FF),
    low: Color(0xFFDDEFFF),
  ),
  'sunset': UiSky(
    top: Color(0xFF3B3F8E),
    mid: Color(0xFFD0629C),
    low: Color(0xFFFFA65C),
  ),
  'dusk': UiSky(
    top: Color(0xFF162058),
    mid: Color(0xFF55468E),
    low: Color(0xFFD9788F),
  ),
  'night': UiSky(
    top: Color(0xFF070D2C),
    mid: Color(0xFF16265E),
    low: Color(0xFF2E4684),
  ),
};
