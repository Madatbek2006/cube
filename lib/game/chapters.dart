import 'dart:ui' show Color;

/// ============================================================================
/// ГЛАВЫ-МИРЫ — темы оформления и «звёздные ворота»
/// ============================================================================
///
/// Уровни идут главами по [kLevelsPerChapter]. У каждой главы своя ТЕМА
/// ([CubeTheme]): панорама неба, свет, туман, палитра кубиков и цвета карточки
/// на карте. Смена мира — это `environment` + `lighting` + `setFog` + перепечка
/// атласа: движок делает это несколькими полями, без нового контента.
///
/// Вход в главу закрыт «звёздными воротами»: нужно НАКОПИТЬ звёзды (сумма
/// лучших результатов). Звёзды не тратятся — сумма только растёт, карта
/// остаётся витриной. Порог подобран так, чтобы честного прохождения (1★ за
/// уровень) чуть-чуть не хватало: пара уровней на 2-3★ — и ворота открыты.
///
/// Данные чистые (только Color/числа): файл видят и игра, и экраны меню, и
/// офлайн-инструменты — без импортов движка.
class CubeTheme {
  const CubeTheme({
    required this.id,
    required this.skyAsset,
    required this.uiTop,
    required this.uiBottom,
    required this.ambient,
    required this.sun,
    required this.fogColor,
    required this.palette,
  });

  /// Короткий идентификатор (имя файла панорамы, ключи инструментов).
  final String id;

  /// 360°-панорама главы (см. tool/gen_sky.dart).
  final String skyAsset;

  /// Градиент карточки главы на карте уровней (верх/низ).
  final Color uiTop;
  final Color uiBottom;

  /// Свет сцены: фоновая подсветка и вес солнца (направление у всех глав одно —
  /// панорамы рисуют солнце/луну ровно там, куда светит свет сцены).
  final double ambient;
  final double sun;

  /// Цвет тумана глубины (дальняя часть фигуры мягко тонируется).
  final Color fogColor;

  /// Палитра кубиков главы (8 цветов; индекс приходит из генератора уровня).
  final List<Color> palette;
}

/// Глава: номер, название, порог звёзд на входе, тема.
class Chapter {
  const Chapter(this.index, this.title, this.starsRequired, this.theme);

  /// Индекс с нуля (глава 1 — index 0).
  final int index;

  /// Внутреннее имя главы (отладка, инструменты). В интерфейсе НЕ показывается
  /// и поэтому не переведено: выводить на экран — сначала перенести в ARB
  /// (lib/l10n), иначе en/uz-игроки увидят русский.
  final String title;

  /// Сколько ВСЕГО звёзд нужно накопить, чтобы играть уровни этой главы.
  final int starsRequired;
  final CubeTheme theme;

  /// Первый и последний уровни главы.
  int get firstLevel => index * kLevelsPerChapter + 1;
  int get lastLevel => (index + 1) * kLevelsPerChapter;
}

const int kLevelsPerChapter = 15;

// ── Темы ─────────────────────────────────────────────────────────────────────

const CubeTheme kThemeDay = CubeTheme(
  id: 'day',
  skyAsset: 'assets/sky/sky.jpg',
  uiTop: Color(0xFF4C9BEF),
  uiBottom: Color(0xFFDDEFFF),
  ambient: 0.56,
  sun: 0.46,
  fogColor: Color(0xFFD9ECFF),
  palette: [
    Color(0xFFFF5A5F), // красный
    Color(0xFFFF9F2E), // оранжевый
    Color(0xFFFFD34E), // жёлтый
    Color(0xFF57CE6B), // зелёный
    Color(0xFF3BB4F6), // голубой
    Color(0xFF7A6CF0), // фиолетовый
    Color(0xFFF067C2), // розовый
    Color(0xFF2FD6C3), // бирюзовый
  ],
);

const CubeTheme kThemeMint = CubeTheme(
  id: 'mint',
  skyAsset: 'assets/sky/sky_mint.jpg',
  uiTop: Color(0xFF2FBFA4),
  uiBottom: Color(0xFFE2FBF2),
  ambient: 0.58,
  sun: 0.42,
  fogColor: Color(0xFFD6F2E9),
  palette: [
    Color(0xFFFF6B6B), // коралл
    Color(0xFFFFAE3D), // манго
    Color(0xFFF7E04B), // лимон
    Color(0xFF8FDE5D), // лайм
    Color(0xFF34D8B0), // мята
    Color(0xFF3FC1F2), // небо
    Color(0xFF9A8CF5), // сирень
    Color(0xFFF58BC9), // роза
  ],
);

const CubeTheme kThemeSunset = CubeTheme(
  id: 'sunset',
  skyAsset: 'assets/sky/sky_sunset.jpg',
  uiTop: Color(0xFFFF8A5C),
  uiBottom: Color(0xFFFFE4C9),
  ambient: 0.52,
  sun: 0.50,
  fogColor: Color(0xFFFFDDC2),
  palette: [
    Color(0xFFE84A5F), // вишня
    Color(0xFFFF8A3D), // апельсин
    Color(0xFFFFC145), // золото
    Color(0xFF66C97D), // зелень
    Color(0xFF3FA9E0), // вода
    Color(0xFF8A79E8), // ирис
    Color(0xFFEF6BB0), // фуксия
    Color(0xFF2FBFAE), // лагуна
  ],
);

const CubeTheme kThemeDusk = CubeTheme(
  id: 'dusk',
  skyAsset: 'assets/sky/sky_dusk.jpg',
  uiTop: Color(0xFF8B6CD9),
  uiBottom: Color(0xFFEADFF7),
  ambient: 0.50,
  sun: 0.42,
  fogColor: Color(0xFFD8C9F0),
  palette: [
    Color(0xFFD94A6A), // малина
    Color(0xFFF2794B), // терракота
    Color(0xFFE8C84B), // мёд
    Color(0xFF5BBF7A), // хвоя
    Color(0xFF4A90D9), // синева
    Color(0xFF8C6CE8), // аметист
    Color(0xFFD960B8), // орхидея
    Color(0xFF3FBFC9), // морская волна
  ],
);

const CubeTheme kThemeNight = CubeTheme(
  id: 'night',
  skyAsset: 'assets/sky/sky_night.jpg',
  uiTop: Color(0xFF27407A),
  uiBottom: Color(0xFF9FB6E4),
  ambient: 0.52, // ночью фон темнее — кубикам чуть больше подсветки
  sun: 0.34,
  fogColor: Color(0xFF4A5E8C),
  palette: [
    Color(0xFFFF5570), // неон-красный
    Color(0xFFFF9436), // янтарь
    Color(0xFFFFD23F), // светлячок
    Color(0xFF4ADE80), // неон-зелёный
    Color(0xFF38BDF8), // электрик
    Color(0xFF8B7CF8), // ультрафиолет
    Color(0xFFF472B6), // неон-розовый
    Color(0xFF2DD4BF), // лагуна
  ],
);

const CubeTheme kThemeAurora = CubeTheme(
  id: 'aurora',
  skyAsset: 'assets/sky/sky_aurora.jpg',
  uiTop: Color(0xFF1F6E6A),
  uiBottom: Color(0xFFB9EFE2),
  ambient: 0.50, // тёмная тема — кубикам чуть больше подсветки
  sun: 0.36,
  fogColor: Color(0xFF3E7C74),
  palette: [
    Color(0xFFFF6292), // северная роза
    Color(0xFFFF9F45), // янтарь
    Color(0xFFF9E14B), // сияние
    Color(0xFF5BE584), // аврора-зелёный
    Color(0xFF45C4F0), // лёд
    Color(0xFF9D8CFF), // фиалка
    Color(0xFFF07ADB), // сполох
    Color(0xFF35E0C9), // изумруд
  ],
);

/// Зимний мир новогоднего события (lib/game/new_year.dart): только уровень дня
/// с 20 декабря по 10 января, в главы не входит. Палитра — не «по кругу», а по
/// РОЛЯМ: праздничные фигуры (LevelGenerator.daily) красят клетки индексами
/// [kWinterRed] … [kWinterCoal] — ёлка зелёная со стволом, снеговик белый.
const CubeTheme kThemeWinter = CubeTheme(
  id: 'winter',
  skyAsset: 'assets/sky/sky_winter.jpg',
  uiTop: Color(0xFF5A72C8),
  uiBottom: Color(0xFFE6E8FA),
  ambient: 0.54,
  sun: 0.40,
  fogColor: Color(0xFFD9DCF2),
  palette: [
    Color(0xFFE63B4F), // kWinterRed — игрушки, подарок, шарф, полоски леденца
    Color(0xFFFF9438), // kWinterTangerine — морковка, мандарины
    Color(0xFFFFC93C), // kWinterGold — звезда, лента, золотые игрушки
    Color(0xFF2DB36B), // kWinterPine — хвоя
    Color(0xFF4DC2F2), // kWinterIce — лёд, снежинка, голубые игрушки
    Color(0xFFEEF4FB), // kWinterSnow — снег (стрелки на нём — тёмные)
    Color(0xFF9A6644), // kWinterBark — ствол, руки снеговика
    Color(0xFF3E4A66), // kWinterCoal — угольки, шляпа
  ],
);

/// Индексы ролей в палитре [kThemeWinter].
const int kWinterRed = 0,
    kWinterTangerine = 1,
    kWinterGold = 2,
    kWinterPine = 3,
    kWinterIce = 4,
    kWinterSnow = 5,
    kWinterBark = 6,
    kWinterCoal = 7;

/// Главы 1-6. Пороги: честное прохождение даёт минимум 15★ за главу — ворот
/// следующей чуть не хватает, пара переигровок на 2-3★ закрывает разницу.
const List<Chapter> kChapters = [
  Chapter(0, 'Небеса', 0, kThemeDay),
  Chapter(1, 'Мятное утро', 18, kThemeMint),
  Chapter(2, 'Закат', 45, kThemeSunset),
  Chapter(3, 'Сумерки', 85, kThemeDusk),
  Chapter(4, 'Звёздная ночь', 130, kThemeNight),
  Chapter(5, 'Аврора', 180, kThemeAurora),
];

/// Глава уровня [level]. После 6-й темы идут по кругу (уровни бесконечны),
/// порог ворот продолжает расти линейно.
Chapter chapterForLevel(int level) {
  final index = (level - 1) ~/ kLevelsPerChapter;
  if (index < kChapters.length) return kChapters[index];
  final base = kChapters[index % kChapters.length];
  return Chapter(
    index,
    '${base.title} ${index ~/ kChapters.length + 1}',
    starsRequiredForChapter(index),
    base.theme,
  );
}

/// Порог звёзд по индексу главы. За пределами таблицы — +40 за главу: РОВНО
/// МЕДЛЕННЕЕ максимального заработка (45★ за главу при идеальных 3★), иначе
/// далёкие ворота становились бы математически недостижимыми.
int starsRequiredForChapter(int index) => index < kChapters.length
    ? kChapters[index].starsRequired
    : 180 + 40 * (index - 5);

CubeTheme themeForLevel(int level) => chapterForLevel(level).theme;

/// Открыты ли «звёздные ворота» перед уровнем [level] при накопленных [stars]
/// звёздах (сумма лучших результатов по всем уровням).
///
/// ЕДИНОЕ правило для всей игры: по нему карта решает, какие кружки запирать, а
/// экран победы — вести ли кнопку «дальше» на следующий уровень или к воротам.
/// Разъедься эти два места — игрок либо упирался бы в мёртвую кнопку, либо
/// заходил бы в закрытую главу с карты в обход порога.
bool isLevelUnlockedByStars(int level, int stars) =>
    stars >= chapterForLevel(level).starsRequired;
