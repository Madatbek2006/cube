import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, debugPrint;
import 'package:tiny3d/engine3d.dart' show Environment;
import 'package:tiny3d/render/cpu_texture.dart';
import 'package:tiny3d/render/skybox.dart';

import 'sky_environment.dart';
import 'time_of_day.dart';

/// ============================================================================
/// НЕБО-360 ПО ВРЕМЕНИ СУТОК — панорамы snake: рассвет, день, закат,
/// сумерки, ночь (assets/sky/time/)
/// ============================================================================
///
/// Панорама перегоняется в кубмапу через [SkyEnvironment] (декод + перегон в
/// фоновом изоляте). Между соседними по часам небо СМЕШИВАЕТСЯ: смесь тоже
/// считается в изоляте (полоса 6×512² — полтора миллиона пикселей) и
/// приходит готовым небом.
///
/// В памяти — только панорамы этого часа (одна или две соседние, по ~6 МБ)
/// и одна смесь: за сутки их иначе набралось бы пять.
class TimeSky {
  TimeSky._();

  static String asset(String name) => 'assets/sky/time/$name.png';

  static String? _mixKey;
  static Future<Environment?>? _mixed;

  /// Небо на вид [look]: одна панорама или смесь двух соседних. null — неба
  /// нет (не загрузилось): игра остаётся на градиенте, играбельно.
  static Future<Environment?> forLook(DayLook look) {
    for (final name in kUiSkies.keys) {
      if (name != look.skyA && name != look.skyB) {
        SkyEnvironment.evict(asset(name));
      }
    }
    final key = look.skyKey;
    if (_mixKey == key && _mixed != null) return _mixed!;
    _mixKey = key;
    return _mixed = _mix(look.skyA, look.skyB, (look.skyMix * 50).round() / 50);
  }

  /// Прогрев из main(): небо текущего часа успевает собраться, пока игрок в
  /// меню. Ошибки глотает — без неба играбельно.
  static Future<void> warmUp() => forLook(DayLook.current()).then(
    (_) {},
    onError: (Object e) => debugPrint('TimeSky warmUp failed: $e'),
  );

  static Future<Environment?> _mix(String skyA, String skyB, double t) async {
    try {
      final a = await SkyEnvironment.load(asset(skyA));
      if (t <= 0.004) return a;
      final b = await SkyEnvironment.load(asset(skyB));
      if (t >= 0.996) return b;
      final mixed = await compute(_blendStrips, (
        a.skybox.strip.pixels,
        b.skybox.strip.pixels,
        t,
      ));
      return Environment.skybox(_fromStrip(mixed, a.skybox.faceSize));
    } catch (e) {
      debugPrint('TimeSky: небо не загрузилось: $e');
      _mixKey = null; // следующая попытка — заново
      return null;
    }
  }

  static Skybox _fromStrip(Uint32List strip, int size) {
    final n = size * size;
    return Skybox([
      for (var i = 0; i < 6; i++)
        CpuTexture(
          size,
          size,
          Uint32List.sublistView(strip, i * n, (i + 1) * n),
        ),
    ]);
  }
}

/// Смесь двух полос кубмапы (пиксели 0xAABBGGRR) с долей [t] второй.
Uint32List _blendStrips((Uint32List, Uint32List, double) job) {
  final (a, b, t) = job;
  final k = (t * 256).round().clamp(0, 256);
  final ik = 256 - k;
  final out = Uint32List(a.length);
  for (var i = 0; i < a.length; i++) {
    final pa = a[i], pb = b[i];
    final r = ((pa & 0xFF) * ik + (pb & 0xFF) * k) >> 8;
    final g = (((pa >> 8) & 0xFF) * ik + ((pb >> 8) & 0xFF) * k) >> 8;
    final bl = (((pa >> 16) & 0xFF) * ik + ((pb >> 16) & 0xFF) * k) >> 8;
    out[i] = 0xFF000000 | (bl << 16) | (g << 8) | r;
  }
  return out;
}
