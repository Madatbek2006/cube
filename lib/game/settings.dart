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

  /// Фоновая музыка (отдельно от звуков: многие играют под свою музыку, но
  /// со звуками кубиков). Слушает Music.
  static final ValueNotifier<bool> music = ValueNotifier(true);

  /// Закреплённый язык интерфейса (код: 'ru' / 'en' / 'uz', см. kLanguages в
  /// lib/l10n/l10n.dart). null — как в системе. MaterialApp слушает его и
  /// переключает язык на лету.
  static final ValueNotifier<String?> language = ValueNotifier(null);

  /// Вечернее напоминание об уровне дня (lib/game/reminders.dart). null —
  /// игрок ещё не выбирал: напоминаний нет, а на карточке победы дня есть
  /// кнопка «Напомнить завтра». true/false — его выбор.
  static final ValueNotifier<bool?> reminders = ValueNotifier(null);

  /// Погода по времени года над меню и игрой (lib/game/weather.dart).
  static final ValueNotifier<bool> weather = ValueNotifier(true);

  static const _kSound = 'set_sound';
  static const _kHaptics = 'set_haptics';
  static const _kMusic = 'set_music';
  static const _kLanguage = 'set_lang';
  static const _kReminders = 'set_remind';
  static const _kWeather = 'set_weather';

  /// Загрузить сохранённые настройки (вызывать один раз при старте). Ошибки не
  /// критичны — остаёмся на значениях по умолчанию (всё включено, язык системы).
  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      sound.value = p.getBool(_kSound) ?? true;
      haptics.value = p.getBool(_kHaptics) ?? true;
      music.value = p.getBool(_kMusic) ?? true;
      language.value = p.getString(_kLanguage);
      reminders.value = p.getBool(_kReminders);
      weather.value = p.getBool(_kWeather) ?? true;
    } catch (_) {}
    Sfx.muted = !sound.value;
  }

  static Future<void> setLanguage(String code) async {
    language.value = code;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kLanguage, code);
    } catch (_) {}
  }

  static Future<void> setReminders(bool v) async {
    reminders.value = v;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_kReminders, v);
    } catch (_) {}
  }

  static Future<void> setSound(bool v) async {
    sound.value = v;
    Sfx.muted = !v;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_kSound, v);
    } catch (_) {}
  }

  static Future<void> setMusic(bool v) async {
    music.value = v;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_kMusic, v);
    } catch (_) {}
  }

  static Future<void> setWeather(bool v) async {
    weather.value = v;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_kWeather, v);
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
