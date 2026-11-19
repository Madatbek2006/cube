import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/widgets.dart' show AppLifecycleListener;

import 'settings.dart';

/// ============================================================================
/// ФОНОВАЯ МУЗЫКА — своя мелодия у каждого мира
/// ============================================================================
///
/// Петли сгенерированы процедурно (tool/gen_music.dart) и лежат в
/// `assets/music/<id темы>.m4a` — id те же, что у тем глав (chapters.dart).
/// Звучит мелодия текущего мира: главный экран ставит мир текущей главы, игра
/// — мир своего уровня (или дня). Смена — мягкой перекличкой громкости.
///
/// Один плеер в режиме mediaPlayer с ReleaseMode.loop (нативный повтор, без
/// перемотки руками). Все операции идут ЦЕПОЧКОЙ: смена мира посреди
/// затухания не должна запустить два источника разом. В фоне музыка стоит,
/// по возвращении — продолжается с того же места.
///
/// Как и SFX, музыка — «приправа»: нет файла, нет плагина (тесты) — тихо
/// молчим. До [init] (его зовёт заставка) все вызовы — пустые.
class Music {
  Music._();

  static AudioPlayer? _player;

  /// Мир, чья мелодия должна звучать (null — пока ни один экран не просил).
  static String? _wanted;

  /// Мир, чей файл загружен в плеер.
  static String? _loaded;

  static bool _foreground = true;
  static bool _playing = false;
  static AppLifecycleListener? _lifecycle;
  static Future<void> _chain = Future.value();

  /// Громкость музыки: заметно тише SFX (0.7-0.9) — фон, а не событие.
  static const double _volume = 0.4;

  /// Поднять плеер. Идемпотентно; ошибки — молча (играем без музыки).
  static Future<void> init() async {
    if (_player != null) return;
    try {
      final p = AudioPlayer(playerId: 'music');
      await p.setPlayerMode(PlayerMode.mediaPlayer);
      await p.setReleaseMode(ReleaseMode.loop);
      _player = p;
    } catch (e) {
      debugPrint('Music.init failed: $e');
      return;
    }
    Settings.music.addListener(_sync);
    _lifecycle ??= AppLifecycleListener(
      onHide: () {
        _foreground = false;
        _sync();
      },
      onShow: () {
        _foreground = true;
        _sync();
      },
    );
    _sync();
  }

  /// Играть мелодию мира [themeId] (CubeTheme.id). Тот же мир — ничего не
  /// меняется: мелодия продолжается без перезапуска.
  static void play(String themeId) {
    if (_wanted == themeId) return;
    _wanted = themeId;
    _sync();
  }

  static void _sync() {
    if (_player == null) return;
    _chain = _chain.then((_) => _apply()).catchError((Object e) {
      debugPrint('Music: $e');
    });
  }

  static Future<void> _apply() async {
    final p = _player!;
    final want = _wanted;
    final on = want != null && Settings.music.value && _foreground;
    if (!on) {
      if (_playing) {
        // В фон — сразу (таймеры затухания в фоне могут не дойти); выключили
        // в настройках — мягко.
        if (_foreground) await _fade(p, _volume, 0);
        await p.pause();
        _playing = false;
      }
      return;
    }
    if (_loaded != want) {
      if (_playing) await _fade(p, _volume, 0);
      await p.stop();
      _playing = false;
      await p.setSource(AssetSource('music/$want.m4a'));
      _loaded = want;
    }
    if (!_playing) {
      await p.setVolume(0);
      await p.resume();
      _playing = true;
      await _fade(p, 0, _volume);
    }
  }

  static Future<void> _fade(AudioPlayer p, double from, double to) async {
    const steps = 10;
    for (var i = 1; i <= steps; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await p.setVolume(from + (to - from) * i / steps);
    }
  }
}
