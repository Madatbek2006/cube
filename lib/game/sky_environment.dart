import 'package:flutter/foundation.dart' show compute, debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:tiny3d/build/image_plane.dart' show decodeImageTexture;
import 'package:tiny3d/engine3d.dart' show Environment;
import 'package:tiny3d/render/cpu_texture.dart';
import 'package:tiny3d/render/equirect.dart';
import 'package:tiny3d/render/skybox.dart';

import 'chapters.dart';

/// ============================================================================
/// НЕБО-360 — окружения игры из панорам assets/sky/ (по теме главы)
/// ============================================================================
///
/// Панорама (equirect, генерится tool/gen_sky.dart) перегоняется в кубмапу
/// [Environment] ОДИН раз на жизнь приложения и кэшируется ПО АССЕТУ: конверсия
/// — это ~1.6 млн текселей с atan2/asin, гонять её на каждый вход в игру или
/// смену главы незачем.
///
/// Тяжёлая часть уходит в фоновый изолят ([compute]): главному потоку остаётся
/// декод картинки и применение готовой кубмапы. [warmUpFor] зовётся из main()
/// с текущим уровнем игрока — пока он в меню, небо его главы успевает
/// собраться, и в игру фон приходит готовым. До готовности игра показывает
/// фон-градиент из GraphicsSettings — подмена мягкая, «мигания» нет.
class SkyEnvironment {
  SkyEnvironment._(); // статический кэш, экземпляры не нужны

  static final Map<String, Future<Environment>> _cache = {};

  /// Кэшированная загрузка панорамы [asset]: первый вызов запускает работу,
  /// остальные ждут её же.
  static Future<Environment> load(String asset) =>
      _cache[asset] ??= _load(asset);

  /// Убрать панораму [asset] из кэша (кубмапа ~6 МБ): небо по времени суток
  /// держит в памяти только панорамы текущего часа (lib/game/time_sky.dart).
  static void evict(String asset) => _cache.remove(asset);

  /// Прогрев из main(): небо главы текущего уровня [level]. Ошибки глотает
  /// (без неба играбельно — останется фон-градиент), иначе unawaited-вызов
  /// уронил бы zone unhandled-ошибкой.
  static Future<void> warmUpFor(int level) =>
      load(themeForLevel(level).skyAsset).then(
        (_) {},
        onError: (Object e) => debugPrint('SkyEnvironment warmUp failed: $e'),
      );

  static Future<Environment> _load(String asset) async {
    final bytes = (await rootBundle.load(asset)).buffer.asUint8List();
    // maxSize 2048 — не дать дефолтному клампу (1024) съесть детализацию;
    // мипы не нужны: текстура уходит в конвертер кубмапы, не в рендер кадра.
    final (panorama, _) = await decodeImageTexture(
      bytes,
      maxSize: 2048,
      mips: false,
    );
    final skybox = await compute(_convert, panorama);
    return Environment.skybox(skybox);
  }

  /// Грань 512 — под внутренний буфер рендера (resolutionHeight 1080, fovY 42°):
  /// skybox сэмплится nearest, но облака панорам нарисованы мягкими, и текселя
  /// кубмапы на экране не читаются. 1024 дала бы вчетверо больше памяти
  /// (полоса 6 граней: 6 → 25 МиБ на КАЖДУЮ тему) без видимой прибавки.
  static Skybox _convert(CpuTexture panorama) =>
      equirectToSkybox(panorama, faceSize: 512);
}
