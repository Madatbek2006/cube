import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';

import 'new_year.dart';

/// ============================================================================
/// КОЛЛЕКЦИЯ — скины кубиков, стрелок и осколков за накопленные звёзды
/// ============================================================================
///
/// Звёзды не тратятся (как и у «звёздных ворот» глав): каждый скин открывается,
/// когда СУММА лучших звёзд дорастает до его порога, и остаётся открытым.
/// Выбор — по одному скину в каждой категории; применяется к новой партии
/// (атласы кубиков печёт TapAwayGame при сборке темы).
///
/// Пороги разложены между воротами глав (18 / 45 / 85 / 130 / 180★): каждые
/// пару глав что-то открывается, последнее — за пределами шестой главы.
///
/// Особый скин — «Иней» новогоднего события (lib/game/new_year.dart): его
/// открывают не звёзды, а пройденные новогодние уровни дня ([SkinItem.festive]).
/// В коллекции он виден во время события и после того, как открыт.

/// Вид грани кубика.
enum CubeStyle { classic, pastel, neon, jelly, frost }

/// Рисунок стрелки на боковых гранях (торцы — «точка» и «крест» — не меняются:
/// они несут смысл «куда вылетит»).
enum ArrowStyle { classic, chevron, triangle, feather }

/// Осколки при вылете кубика.
enum ShardStyle { classic, gold, sparkle, confetti }

enum SkinCategory { cube, arrow, shards }

/// Скин коллекции: категория, вариант (индекс в enum категории) и порог звёзд.
class SkinItem {
  const SkinItem(this.category, this.index, this.stars, {this.festive = 0});

  final SkinCategory category;
  final int index;

  /// Сколько звёзд всего нужно, чтобы скин открылся (0 — открыт сразу).
  final int stars;

  /// Скин события: сколько новогодних уровней дня пройти (0 — обычный скин,
  /// открывается звёздами).
  final int festive;

  bool get isFestive => festive > 0;

  bool isUnlocked(int totalStars, {int festiveSolved = 0}) =>
      isFestive ? festiveSolved >= festive : totalStars >= stars;
}

/// Все скины по категориям, в порядке показа (внутри категории — по порогу).
const List<SkinItem> kSkins = [
  SkinItem(SkinCategory.cube, 0, 0), // classic
  SkinItem(SkinCategory.cube, 1, 40), // pastel
  SkinItem(SkinCategory.cube, 2, 110), // neon
  SkinItem(SkinCategory.cube, 3, 230), // jelly
  SkinItem(SkinCategory.cube, 4, 0, festive: 3), // frost — новогодний
  SkinItem(SkinCategory.arrow, 0, 0), // classic
  SkinItem(SkinCategory.arrow, 1, 10), // chevron
  SkinItem(SkinCategory.arrow, 2, 60), // triangle
  SkinItem(SkinCategory.arrow, 3, 140), // feather
  SkinItem(SkinCategory.shards, 0, 0), // classic
  SkinItem(SkinCategory.shards, 1, 25), // gold
  SkinItem(SkinCategory.shards, 2, 85), // sparkle
  SkinItem(SkinCategory.shards, 3, 180), // confetti
];

/// Сколько скинов открыто при [totalStars] звёздах и [festiveSolved]
/// пройденных новогодних днях (вместе с базовыми).
int unlockedSkinCount(int totalStars, {int festiveSolved = 0}) => kSkins
    .where((s) => s.isUnlocked(totalStars, festiveSolved: festiveSolved))
    .length;

class Skins {
  Skins._();

  static final ValueNotifier<CubeStyle> cube = ValueNotifier(CubeStyle.classic);
  static final ValueNotifier<ArrowStyle> arrow = ValueNotifier(ArrowStyle.classic);
  static final ValueNotifier<ShardStyle> shards = ValueNotifier(ShardStyle.classic);

  static const String kCubeKey = 'skin_cube';
  static const String kArrowKey = 'skin_arrow';
  static const String kShardsKey = 'skin_shards';

  /// Сколько скинов было открыто, когда игрок последний раз заглядывал в
  /// коллекцию: больше открыто — на кнопке коллекции горит точка «новое».
  static const String kSeenKey = 'skin_seen';

  /// Ключи выбора — для полного сброса прогресса: без звёзд выбранный скин
  /// был бы «закрыт», поэтому сброс возвращает базовые.
  static const List<String> keys = [kCubeKey, kArrowKey, kShardsKey, kSeenKey];

  /// Загрузить выбор (вызывать один раз при старте). Ошибки — базовые скины.
  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      cube.value = _pick(CubeStyle.values, p.getInt(kCubeKey));
      arrow.value = _pick(ArrowStyle.values, p.getInt(kArrowKey));
      shards.value = _pick(ShardStyle.values, p.getInt(kShardsKey));
    } catch (_) {}
  }

  /// Сколько новогодних уровней дня пройдено (для скина события).
  static Future<int> festiveSolved() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getInt(NewYear.kSolvedKey) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static T _pick<T>(List<T> values, int? i) =>
      i != null && i >= 0 && i < values.length ? values[i] : values.first;

  /// Выбран ли [item] сейчас.
  static bool isSelected(SkinItem item) => switch (item.category) {
    SkinCategory.cube => cube.value.index == item.index,
    SkinCategory.arrow => arrow.value.index == item.index,
    SkinCategory.shards => shards.value.index == item.index,
  };

  /// Выбрать [item] (проверку «открыт ли» делает экран коллекции).
  static Future<void> select(SkinItem item) async {
    final key = switch (item.category) {
      SkinCategory.cube => kCubeKey,
      SkinCategory.arrow => kArrowKey,
      SkinCategory.shards => kShardsKey,
    };
    switch (item.category) {
      case SkinCategory.cube:
        cube.value = CubeStyle.values[item.index];
      case SkinCategory.arrow:
        arrow.value = ArrowStyle.values[item.index];
      case SkinCategory.shards:
        shards.value = ShardStyle.values[item.index];
    }
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(key, item.index);
    } catch (_) {}
  }

  /// Вернуть базовые скины в памяти (после полного сброса prefs).
  static void resetSelection() {
    cube.value = CubeStyle.classic;
    arrow.value = ArrowStyle.classic;
    shards.value = ShardStyle.classic;
  }

  /// Сколько скинов открыто на момент последнего визита в коллекцию.
  static Future<int> seenCount() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getInt(kSeenKey) ?? unlockedSkinCount(0);
    } catch (_) {
      return unlockedSkinCount(0);
    }
  }

  static Future<void> markSeen(int count) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(kSeenKey, count);
    } catch (_) {}
  }
}
