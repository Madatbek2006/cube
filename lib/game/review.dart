import 'package:flutter/foundation.dart' show debugPrint;
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ============================================================================
/// ПРОСЬБА ОЦЕНИТЬ ИГРУ — системное окно Google Play / App Store
/// ============================================================================
///
/// Просим в «удачный момент»: игрок только что прошёл уровень на 3★ и уже
/// втянулся (не раньше [kFirstLevel]). Повторно — не раньше, чем через
/// [kRepeatGap] уровней: окно и так ограничено квотами магазинов (Play
/// показывает его редко, iOS — до трёх раз в год), но лишний раз дёргать
/// игрока незачем. Переигровка старых уровней просьбу не вызывает.
///
/// Окно может не показаться вовсе (квота, нет Play-сервисов, отладочная
/// сборка) — это нормально: мы не узнаём, оценил ли игрок, и ничего не ждём.
class ReviewPrompt {
  ReviewPrompt._();

  /// Уровень, на котором просили в последний раз.
  static const String kAskedKey = 'review_asked_level';

  static const int kFirstLevel = 10;
  static const int kRepeatGap = 40;

  /// Стоит ли просить после победы на [level] с [stars] звёздами — без учёта
  /// истории (её проверяет [afterWin]). Синхронно: экран победы решает, ставить
  /// ли таймер, не трогая prefs.
  static bool isGoodMoment({required int level, required int stars}) =>
      stars >= 3 && level >= kFirstLevel;

  /// Попросить оценку, если момент удачный и давно не просили. Ошибки (нет
  /// плагина, нет магазина) молча гасятся — это не логика игры.
  static Future<void> afterWin({required int level, required int stars}) async {
    if (!isGoodMoment(level: level, stars: stars)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final asked = prefs.getInt(kAskedKey);
      if (asked != null && level < asked + kRepeatGap) return;
      final review = InAppReview.instance;
      if (!await review.isAvailable()) return;
      // Отмечаем ДО показа: окно асинхронное, а второй победный экран мог бы
      // успеть спросить ещё раз.
      await prefs.setInt(kAskedKey, level);
      await review.requestReview();
    } catch (e) {
      debugPrint('ReviewPrompt: $e');
    }
  }
}
