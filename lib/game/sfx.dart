import 'package:flutter/foundation.dart' show debugPrint;

import 'package:audioplayers/audioplayers.dart';

/// ============================================================================
/// SFX — короткие звуковые эффекты игры
/// ============================================================================
///
/// Файлы генерируются процедурно (см. tool/gen_sfx.dart) и лежат в
/// assets/audio/. Играем через `audioplayers` напрямую (без flame_audio): на
/// каждый звук заводим ФИКСИРОВАННЫЙ набор переиспользуемых плееров и играем их
/// по кругу. Это важно — иначе создавать новый [AudioPlayer] на КАЖДЫЙ вызов
/// нельзя: за сессию нативные плееры/подписки копились бы без предела (на Android
/// c low-latency это в итоге глушит звук). Пул переиспользует плееры — течь
/// нечему.
///
/// Звук — «приправа», а не логика: любые ошибки воспроизведения (например,
/// политика автоплея в браузере до первого жеста) молча гасятся и никогда не
/// роняют игру.
class Sfx {
  Sfx._();

  static bool muted = false;
  static bool _loading = false;

  /// Общий аудиоконтекст приложения — до создания плееров (SFX и музыки).
  ///
  /// По умолчанию audioplayers на Android при КАЖДОМ старте плеера забирает
  /// аудиофокус целиком (AUDIOFOCUS_GAIN): «поп» кубика ставил бы на паузу и
  /// нашу же музыку (её плеер получает потерю фокуса), и музыку игрока в
  /// стороннем плеере. Поэтому фокус не берём вовсе — звуки игры смешиваются
  /// с остальным. На iOS — категория ambient: тоже смешивается и уважает
  /// беззвучный режим, как принято у игр.
  static Future<void> configureSession() async {
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            usageType: AndroidUsageType.game,
            contentType: AndroidContentType.sonification,
            audioFocus: AndroidAudioFocus.none,
          ),
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
        ),
      );
    } catch (e) {
      debugPrint('Sfx.configureSession failed: $e');
    }
  }

  // Пути внутри assets/audio/. audioplayers сам добавляет префикс assets/,
  // поэтому источник — 'audio/<файл>' (итог: assets/audio/<файл>).
  static const _pop = 'pop.wav'; // успешный вылет кубика
  static const _thud = 'thud.wav'; // путь заблокирован
  static const _hammer = 'hammer.wav'; // удар молотком
  static const _win = 'win.wav'; // уровень пройден

  // Пул плееров на каждый звук + индекс «следующего» для игры по кругу.
  // Размер = сколько одновременных наложений держим (частые pop/thud могут
  // перекрываться при быстрых тапах; win — одиночный).
  static final Map<String, List<AudioPlayer>> _pools = {};
  static final Map<String, int> _next = {};
  static const Map<String, int> _poolSizes = {
    _pop: 4,
    _thud: 3,
    _hammer: 2,
    _win: 1,
  };

  /// Создать пулы плееров и прогреть источники. Идемпотентно.
  static Future<void> preload() async {
    if (_loading || _pools.isNotEmpty) return;
    _loading = true;
    try {
      for (final entry in _poolSizes.entries) {
        final players = <AudioPlayer>[];
        for (var i = 0; i < entry.value; i++) {
          final p = AudioPlayer();
          // low-latency: минимальная задержка старта (для частых коротких SFX).
          // ReleaseMode.stop — не освобождать нативный плеер после проигрывания
          // (иначе пул терял бы смысл), просто останавливать.
          await p.setReleaseMode(ReleaseMode.stop);
          await p.setPlayerMode(PlayerMode.lowLatency);
          await p.setSource(AssetSource('audio/${entry.key}')); // прогрев/кэш
          players.add(p);
        }
        _pools[entry.key] = players;
        _next[entry.key] = 0;
      }
    } catch (e, st) {
      // Не удалось поднять пулы — играем без звука (см. _play).
      debugPrint('Sfx.preload failed: $e\n$st');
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
    if (pool == null || pool.isEmpty) return; // пулы ещё не готовы — тихо мимо
    final i = (_next[file] ?? 0) % pool.length;
    _next[file] = i + 1;
    final player = pool[i];
    // Fire-and-forget: не ждём и гасим любые ошибки. Источник уже загружен.
    //
    // ВАЖНО: НЕ вызываем seek() — в режиме lowLatency бэкенд Android — SoundPool,
    // а его seek() ждёт события onSeekComplete, которое SoundPool НИКОГДА не шлёт
    // (оно есть только у MediaPlayer). Итог: seek() висит 30 c, падает по
    // таймауту, resume() не доходит — звук пропадает. Вместо перемотки делаем
    // stop() (обнуляет stream у SoundPool), тогда resume() запускает семпл
    // заново с начала. setVolume — до resume: SoundPool.play() читает громкость
    // в момент старта.
    () async {
      try {
        await player.stop();
        await player.setVolume(volume);
        await player.resume();
      } catch (e) {
        // Автоплей заблокирован / кодек недоступен — просто без звука.
        debugPrint('Sfx._play($file) failed: $e');
      }
    }();
  }
}
