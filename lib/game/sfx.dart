import 'package:flame_audio/flame_audio.dart';

/// ============================================================================
/// SFX — короткие звуковые эффекты игры
/// ============================================================================
///
/// Файлы генерируются процедурно (см. tool/gen_sfx.dart) и лежат в
/// assets/audio/. Играем через пулы аудиоплееров ([AudioPool]): на каждый звук
/// заводится ФИКСИРОВАННЫЙ набор переиспользуемых плееров. Это важно — иначе
/// `FlameAudio.play` создавал бы новый `AudioPlayer` на КАЖДЫЙ вызов, а
/// `ReleaseMode.release` его не освобождает (лишь обнуляет источник), и за
/// сессию нативные плееры/подписки копились бы без предела (на Android с
/// low-latency это в итоге глушит звук). Пул переиспользует плееры и сам
/// возвращает их обратно по завершении — течь нечему.
///
/// Звук — «приправа», а не логика: любые ошибки воспроизведения (например,
/// политика автоплея в браузере до первого жеста) молча гасятся и никогда не
/// роняют игру.
class Sfx {
  Sfx._();

  static bool muted = false;
  static bool _loading = false;

  static const _pop = 'pop.wav'; // успешный вылет кубика
  static const _thud = 'thud.wav'; // путь заблокирован
  static const _hammer = 'hammer.wav'; // удар молотком
  static const _win = 'win.wav'; // уровень пройден

  // Пул на каждый звук. maxPlayers — сколько одновременных наложений держим
  // (частые pop/thud могут перекрываться при быстрых тапах; win — одиночный).
  static final Map<String, AudioPool> _pools = {};
  static const Map<String, int> _poolSizes = {
    _pop: 4,
    _thud: 3,
    _hammer: 2,
    _win: 1,
  };

  /// Создать пулы плееров (и заодно прогреть кэш сэмплов). Идемпотентно.
  static Future<void> preload() async {
    if (_loading || _pools.isNotEmpty) return;
    _loading = true;
    try {
      for (final entry in _poolSizes.entries) {
        _pools[entry.key] = await FlameAudio.createPool(
          entry.key,
          maxPlayers: entry.value,
        );
      }
    } catch (_) {
      // Не удалось создать пулы — играем без звука (см. _play).
    } finally {
      _loading = false;
    }
  }

  static void pop() => _play(_pop, 0.7);
  static void thud() => _play(_thud, 0.7);
  static void hammer() => _play(_hammer, 0.85);
  static void win() => _play(_win, 0.9);

  static void _play(String file, double volume) {
    if (muted) return;
    final pool = _pools[file];
    if (pool == null) return; // пулы ещё не готовы — тихо пропускаем
    // Fire-and-forget: не ждём и гасим любые ошибки воспроизведения. Пул сам
    // вернёт плеер в набор по окончании звука — новых плееров не создаётся.
    () async {
      try {
        await pool.start(volume: volume);
      } catch (_) {
        // Автоплей заблокирован / кодек недоступен — просто без звука.
      }
    }();
  }
}
