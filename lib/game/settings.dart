import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';

import 'sfx.dart';

/// ============================================================================
/// НАСТРОЙКИ ИГРЫ (звук / вибрация) — простое персистентное состояние
/// ============================================================================
///
/// Хранится в SharedPreferences, интерфейс подписывается на [sound]/[haptics]
/// через ValueListenableBuilder. Звук физически глушится через [Sfx.muted].
class Settings {
  Settings._();

  static final ValueNotifier<bool> sound = ValueNotifier(true);
  static final ValueNotifier<bool> haptics = ValueNotifier(true);

  static const _kSound = 'set_sound';
  static const _kHaptics = 'set_haptics';

  /// Загрузить сохранённые настройки (вызывать один раз при старте). Ошибки не
  /// критичны — остаёмся на значениях по умолчанию (всё включено).
  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      sound.value = p.getBool(_kSound) ?? true;
      haptics.value = p.getBool(_kHaptics) ?? true;
    } catch (_) {}
    Sfx.muted = !sound.value;
  }

  static Future<void> setSound(bool v) async {
    sound.value = v;
    Sfx.muted = !v;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_kSound, v);
    } catch (_) {}
  }

  static Future<void> setHaptics(bool v) async {
    haptics.value = v;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_kHaptics, v);
    } catch (_) {}
  }
}
