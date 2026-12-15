import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:in_app_review/in_app_review.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'daily.dart';

/// Что сейчас показать игроку об обновлении.
enum UpdateStage {
  /// Обновлений нет (или проверить не удалось — офлайн, не из Play).
  none,

  /// Вышла новая версия, обновляться не обязательно: окно на главном экране.
  available,

  /// Игрок согласился — Play качает обновление в фоне, играть можно.
  downloading,

  /// Скачано: осталось перезапустить игру (плашка на главном экране).
  ready,

  /// Обязательное обновление: экран поверх всей игры, дальше без него нельзя.
  required,
}

/// ============================================================================
/// ОБНОВЛЕНИЯ ИГРЫ — Google Play In-App Updates
/// ============================================================================
///
/// Игра сама в сеть не ходит: о новой версии ей сообщает приложение Google
/// Play на устройстве (плагин in_app_update). Обещание «без интернета и без
/// сбора данных» в силе, разрешения INTERNET в релизе по-прежнему нет.
///
/// ОБЯЗАТЕЛЬНОЕ или НЕТ — решает «приоритет» релиза (0…5), который задаётся
/// при выкладке через Google Play Developer API (`tool/publish_release.py
/// --priority N`; в веб-консоли Play такого поля нет):
///   * 0–3 — необязательное: окно «Вышло обновление» [Позже] [Обновить],
///     Play качает в фоне, потом плашка «Перезапустить»;
///   * 4–5 ([kMandatoryPriority]) — обязательное: экран поверх игры, Play
///     обновляет на весь экран, пропустить нельзя.
/// Релиз, выложенный руками через консоль, получает приоритет 0 — игроки
/// увидят необязательное обновление.
///
/// Проверка — при запуске и при возвращении в игру (не чаще [kRecheck]).
/// Офлайн или сборка не из Play (эмулятор, debug) — тихо [UpdateStage.none]:
/// без сети обязательное обновление всё равно не скачать, запирать игру
/// незачем.
class AppUpdates {
  AppUpdates._();

  /// С какого приоритета обновление обязательное.
  static const int kMandatoryPriority = 4;

  /// «Позже» в окне необязательного обновления — не напоминать столько дней.
  static const int kSnoozeDays = 3;

  /// Повторная проверка при возвращении в игру — не чаще.
  static const Duration kRecheck = Duration(hours: 1);

  /// Ручная проверка экранов без Play: `flutter run
  /// --dart-define=CUBEWAY_UPDATE=optional` (или mandatory / downloading /
  /// ready). Кнопки тогда изображают процесс, ничего не скачивая.
  static const String _kFake = String.fromEnvironment('CUBEWAY_UPDATE');

  static const String kSkipVersionKey = 'upd_skip_ver';
  static const String kSkipDayKey = 'upd_skip_day';

  /// Текущее состояние — слушают главный экран и экран-заглушка в main.
  static final ValueNotifier<UpdateStage> stage =
      ValueNotifier(UpdateStage.none);

  static AppUpdateInfo? _info;
  static DateTime? _checkedAt;
  static bool _checking = false;
  static bool _started = false;
  static StreamSubscription<InstallStatus>? _installSub;
  static AppLifecycleListener? _lifecycle;

  /// Есть ли In-App Updates на платформе (только Android из Google Play).
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Что показать по ответу Play. Чистая функция — её проверяют тесты.
  ///
  /// [skipVersion]/[skipDay] — какую версию и в какой день игрок отложил
  /// кнопкой «Позже»; [today] — номер сегодняшнего дня ([Daily.today]).
  static UpdateStage decide({
    required UpdateAvailability availability,
    required InstallStatus install,
    required int priority,
    int? version,
    int? skipVersion,
    int? skipDay,
    required int today,
  }) {
    // Обязательное обновление было начато и прервано (игрок свернул экран
    // Play) — продолжаем его.
    if (availability == UpdateAvailability.developerTriggeredUpdateInProgress) {
      return UpdateStage.required;
    }
    final mandatory = priority >= kMandatoryPriority;
    if (install == InstallStatus.downloaded) {
      return mandatory ? UpdateStage.required : UpdateStage.ready;
    }
    if (availability != UpdateAvailability.updateAvailable) {
      return UpdateStage.none;
    }
    if (mandatory) return UpdateStage.required;
    if (install == InstallStatus.pending ||
        install == InstallStatus.downloading) {
      return UpdateStage.downloading;
    }
    final snoozed = version != null &&
        skipVersion == version &&
        skipDay != null &&
        today - skipDay < kSnoozeDays;
    return snoozed ? UpdateStage.none : UpdateStage.available;
  }

  /// Запуск: первая проверка и проверки при возвращении в игру.
  /// Идемпотентно; ошибки — молча.
  static Future<void> init() async {
    if (_started) return;
    _started = true;
    if (_kFake.isNotEmpty) {
      stage.value = switch (_kFake) {
        'mandatory' => UpdateStage.required,
        'downloading' => UpdateStage.downloading,
        'ready' => UpdateStage.ready,
        _ => UpdateStage.available,
      };
      return;
    }
    if (!supported) return;
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    await check();
  }

  static void _onResume() {
    final last = _checkedAt;
    // Обязательное перепроверяем всегда: вдруг игрок обновился через Play.
    if (stage.value == UpdateStage.required ||
        last == null ||
        DateTime.now().difference(last) >= kRecheck) {
      check();
    }
  }

  /// Спросить Play, есть ли новая версия, и обновить [stage].
  static Future<void> check() async {
    if (_checking || !supported || _kFake.isNotEmpty) return;
    _checking = true;
    try {
      final info = await InAppUpdate.checkForUpdate();
      _info = info;
      _checkedAt = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      final next = decide(
        availability: info.updateAvailability,
        install: info.installStatus,
        priority: info.updatePriority,
        version: info.availableVersionCode,
        skipVersion: prefs.getInt(kSkipVersionKey),
        skipDay: prefs.getInt(kSkipDayKey),
        today: Daily.today(),
      );
      // Идущую загрузку не сбиваем на «доступно»: Play мог ещё не
      // отчитаться о прогрессе.
      if (!(stage.value == UpdateStage.downloading &&
          next == UpdateStage.available)) {
        stage.value = next;
      }
      if (next == UpdateStage.downloading) _listenInstall();
    } catch (e) {
      // Нет Play / сборка не из Play / офлайн — игра просто без обновлений.
      debugPrint('AppUpdates.check: $e');
    } finally {
      _checking = false;
    }
  }

  /// «Позже» в окне необязательного обновления: эту версию не предлагать
  /// [kSnoozeDays] дней.
  static Future<void> snooze() async {
    if (stage.value == UpdateStage.available) stage.value = UpdateStage.none;
    final version = _info?.availableVersionCode;
    if (version == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(kSkipVersionKey, version);
      await prefs.setInt(kSkipDayKey, Daily.today());
    } catch (_) {}
  }

  /// «Обновить» в окне необязательного: Play спрашивает согласие и качает в
  /// фоне, игра продолжается. По окончании — [UpdateStage.ready].
  static Future<void> startOptional() async {
    if (_kFake.isNotEmpty) {
      stage.value = UpdateStage.downloading;
      await Future<void>.delayed(const Duration(seconds: 3));
      stage.value = UpdateStage.ready;
      return;
    }
    _listenInstall();
    try {
      final result = await InAppUpdate.startFlexibleUpdate();
      // Future завершается, когда всё скачано (или игрок отказался).
      if (result == AppUpdateResult.success) {
        stage.value = UpdateStage.ready;
      } else if (stage.value == UpdateStage.downloading) {
        stage.value = UpdateStage.available;
      }
    } catch (e) {
      debugPrint('AppUpdates.startOptional: $e');
      if (stage.value == UpdateStage.downloading) {
        stage.value = UpdateStage.available;
      }
    }
  }

  /// «Перезапустить»: Play ставит скачанное обновление и перезапускает игру.
  static Future<void> install() async {
    if (_kFake.isNotEmpty) {
      stage.value = UpdateStage.none;
      return;
    }
    try {
      await InAppUpdate.completeFlexibleUpdate();
    } catch (e) {
      debugPrint('AppUpdates.install: $e');
    }
  }

  /// «Обновить» на экране обязательного обновления: экран Play на весь экран.
  /// Если Play не может (нет места, старый Play) — открываем страницу игры
  /// в магазине. Отказ игрока оставляет экран-заглушку на месте.
  static Future<void> startRequired() async {
    if (_kFake.isNotEmpty) return;
    final info = _info;
    try {
      if (info != null && info.installStatus == InstallStatus.downloaded) {
        await InAppUpdate.completeFlexibleUpdate();
        return;
      }
      if (info != null && info.immediateUpdateAllowed) {
        final result = await InAppUpdate.performImmediateUpdate();
        if (result != AppUpdateResult.inAppUpdateFailed) return;
      }
    } catch (e) {
      debugPrint('AppUpdates.startRequired: $e');
    }
    try {
      await InAppReview.instance.openStoreListing();
    } catch (e) {
      debugPrint('AppUpdates.openStoreListing: $e');
    }
  }

  /// Прогресс фоновой загрузки от Play.
  static void _listenInstall() {
    _installSub ??= InAppUpdate.installUpdateListener.listen(
      (status) {
        switch (status) {
          case InstallStatus.pending:
          case InstallStatus.downloading:
            if (stage.value != UpdateStage.required) {
              stage.value = UpdateStage.downloading;
            }
          case InstallStatus.downloaded:
            if (stage.value != UpdateStage.required) {
              stage.value = UpdateStage.ready;
            }
          case InstallStatus.failed:
          case InstallStatus.canceled:
            if (stage.value == UpdateStage.downloading) {
              stage.value = UpdateStage.available;
            }
          default:
            break;
        }
      },
      onError: (Object e) => debugPrint('AppUpdates.listen: $e'),
    );
  }

  /// Только для тестов: сбросить состояние между тестами.
  @visibleForTesting
  static void debugReset() {
    _installSub?.cancel();
    _installSub = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    _info = null;
    _checkedAt = null;
    _started = false;
    stage.value = UpdateStage.none;
  }
}
