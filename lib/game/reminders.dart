import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../l10n/l10n.dart';
import 'daily.dart';
import 'new_year.dart';
import 'progress.dart';
import 'settings.dart';

/// Одно запланированное напоминание: день головоломки, момент показа и серия,
/// которую он бережёт (0 — серии на этот день нет, текст общий).
class Reminder {
  const Reminder(this.day, this.at, this.streak);

  final int day;
  final DateTime at;
  final int streak;
}

/// ============================================================================
/// НАПОМИНАНИЕ ОБ УРОВНЕ ДНЯ — локальное уведомление вечером
/// ============================================================================
///
/// Только на устройстве (flutter_local_notifications): ни сервера, ни сети —
/// обещание «без интернета» в силе. Включается ЯВНО: кнопкой «Напомнить
/// завтра» на карточке победы уровня дня или переключателем в настройках
/// (оба спрашивают системное разрешение). До выбора игрока ([Settings.reminders]
/// == null) ничего не планируется.
///
/// План — максимум [kMaxAhead] напоминаний в [kHour]:00 на ближайшие дни, где
/// уровень дня ещё не пройден. Каждый запуск игры и каждая победа дня строят
/// план заново, поэтому игрок, забросивший игру, получит не больше трёх
/// напоминаний подряд — дальше тишина, без вечного «вернись».
/// Пока жива серия, текст про неё («Серия 5 дней — не прерви!»).
class Reminders {
  Reminders._();

  /// Час напоминания по местному времени.
  static const int kHour = 19;

  /// Другое время напоминания — только для ручной проверки на устройстве:
  /// `flutter run --dart-define=CUBEWAY_REMIND_AT=18:42`. Без флага пусто.
  static const String _kAtDefine = String.fromEnvironment('CUBEWAY_REMIND_AT');

  /// Сколько дней вперёд напоминать без визита в игру.
  static const int kMaxAhead = 3;

  /// id уведомлений: [_baseId] … [_baseId] + [kMaxAhead].
  static const int _baseId = 7100;

  static FlutterLocalNotificationsPlugin? _plugin;
  static Future<void> _chain = Future.value();

  /// Есть ли уведомления на этой платформе (телефоны).
  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Поднять плагин и разложить план. Идемпотентно; ошибки — молча (игра без
  /// напоминаний). Системное разрешение здесь НЕ спрашивается.
  static Future<void> init() async {
    if (!supported || _plugin != null) return;
    try {
      final p = FlutterLocalNotificationsPlugin();
      await p.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_cube'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestSoundPermission: false,
            requestBadgePermission: false,
          ),
        ),
      );
      _plugin = p;
    } catch (e) {
      debugPrint('Reminders.init failed: $e');
      return;
    }
    // Тексты — на языке игры: сменили язык — переписываем план.
    Settings.reminders.addListener(reschedule);
    Settings.language.addListener(reschedule);
    reschedule();
  }

  /// План напоминаний от момента [now] при состоянии дня [status]. Чистая
  /// функция — её проверяют тесты.
  static List<Reminder> plan({
    required DateTime now,
    required DailyStatus status,
    int hour = kHour,
    int minute = 0,
  }) {
    // Последний пройденный день: сегодня, вчера (серия жива) или «давно».
    final last = status.done
        ? status.today
        : status.streak > 0
            ? status.today - 1
            : null;
    final out = <Reminder>[];
    for (var i = 0; i <= kMaxAhead && out.length < kMaxAhead; i++) {
      final day = status.today + i;
      if (i == 0 && status.done) continue;
      final date = Daily.dateOf(day);
      final at = DateTime(date.year, date.month, date.day, hour, minute);
      if (!at.isAfter(now)) continue;
      out.add(Reminder(day, at, last == day - 1 ? status.streak : 0));
    }
    return out;
  }

  /// Пересобрать план (после победы дня, сброса прогресса, смены настроек).
  /// Вызовы встают в очередь: два параллельных не перемешают id.
  static void reschedule() {
    final p = _plugin;
    if (p == null) return;
    _chain = _chain.then((_) => _apply(p)).catchError((Object e) {
      debugPrint('Reminders: $e');
    });
  }

  static Future<void> _apply(FlutterLocalNotificationsPlugin p) async {
    for (var i = 0; i <= kMaxAhead; i++) {
      await p.cancel(id: _baseId + i);
    }
    if (Settings.reminders.value != true) return;
    // Уровень дня открывается после обучения — до него и звать некуда.
    if (await Progress.currentLevel() < Daily.kUnlockLevel) return;
    final status = await Daily.status();
    final s = l10nFor(Settings.language.value);
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'daily_reminder',
        s.reminderChannel,
        channelDescription: s.reminderChannelDescription,
        icon: 'ic_stat_cube',
        color: const Color(0xFF3BB4F6),
      ),
      iOS: const DarwinNotificationDetails(),
    );
    final at = _kAtDefine.split(':');
    final slots = _kAtDefine.isEmpty
        ? plan(now: DateTime.now(), status: status)
        : plan(
            now: DateTime.now(),
            status: status,
            hour: int.parse(at[0]),
            minute: int.parse(at[1]),
          );
    for (final (i, r) in slots.indexed) {
      final festive = NewYear.isEventDay(r.day);
      await p.zonedSchedule(
        id: _baseId + i,
        // Абсолютный момент в UTC: часовой пояс устройства уже учтён в [r.at].
        scheduledDate: tz.TZDateTime.from(r.at.toUtc(), tz.UTC),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: festive ? s.reminderTitleFestive : s.reminderTitle,
        body: r.streak > 0
            ? s.reminderStreak(r.streak)
            : festive
                ? s.reminderBodyFestive
                : s.reminderBody,
      );
    }
  }

  /// Спросить у системы разрешение на уведомления. true — можно.
  static Future<bool> requestPermission() async {
    final p = _plugin;
    if (p == null) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await p
                .resolvePlatformSpecificImplementation<
                    AndroidFlutterLocalNotificationsPlugin>()
                ?.requestNotificationsPermission() ??
            false;
      }
      return await p
              .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin>()
              ?.requestPermissions(alert: true, sound: true) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Включить/выключить напоминания по выбору игрока. Включение спрашивает
  /// разрешение; отказ системы оставляет их выключенными. Возвращает итог.
  static Future<bool> setEnabled(bool on) async {
    final granted = on && await requestPermission();
    await Settings.setReminders(granted);
    return granted;
  }
}
