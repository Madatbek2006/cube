import 'package:cube/game/app_update.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_update/in_app_update.dart';

void main() {
  const today = 20776;

  UpdateStage decide({
    UpdateAvailability availability = UpdateAvailability.updateAvailable,
    InstallStatus install = InstallStatus.unknown,
    int priority = 0,
    int? version = 1006,
    int? skipVersion,
    int? skipDay,
  }) =>
      AppUpdates.decide(
        availability: availability,
        install: install,
        priority: priority,
        version: version,
        skipVersion: skipVersion,
        skipDay: skipDay,
        today: today,
      );

  test('нет обновления — ничего не показываем', () {
    expect(
      decide(availability: UpdateAvailability.updateNotAvailable),
      UpdateStage.none,
    );
    expect(decide(availability: UpdateAvailability.unknown), UpdateStage.none);
  });

  test('приоритет 0–3 — необязательное, 4–5 — обязательное', () {
    for (var p = 0; p < AppUpdates.kMandatoryPriority; p++) {
      expect(decide(priority: p), UpdateStage.available, reason: 'p=$p');
    }
    for (var p = AppUpdates.kMandatoryPriority; p <= 5; p++) {
      expect(decide(priority: p), UpdateStage.required, reason: 'p=$p');
    }
  });

  test('прерванное обязательное обновление продолжается', () {
    expect(
      decide(
        availability: UpdateAvailability.developerTriggeredUpdateInProgress,
      ),
      UpdateStage.required,
    );
  });

  test('фоновая загрузка и готовое к установке', () {
    expect(decide(install: InstallStatus.downloading), UpdateStage.downloading);
    expect(decide(install: InstallStatus.pending), UpdateStage.downloading);
    expect(decide(install: InstallStatus.downloaded), UpdateStage.ready);
    // Скачанное, но обязательное — экран-заглушка (его кнопка ставит).
    expect(
      decide(install: InstallStatus.downloaded, priority: 5),
      UpdateStage.required,
    );
  });

  test('«Позже» прячет эту версию на несколько дней', () {
    expect(
      decide(skipVersion: 1006, skipDay: today),
      UpdateStage.none,
    );
    expect(
      decide(skipVersion: 1006, skipDay: today - AppUpdates.kSnoozeDays + 1),
      UpdateStage.none,
    );
    expect(
      decide(skipVersion: 1006, skipDay: today - AppUpdates.kSnoozeDays),
      UpdateStage.available,
    );
    // Вышла ещё более новая версия — предлагаем сразу.
    expect(decide(skipVersion: 1006, skipDay: today, version: 1007),
        UpdateStage.available);
    // Обязательное «Позже» не отложить.
    expect(
      decide(skipVersion: 1006, skipDay: today, priority: 4),
      UpdateStage.required,
    );
  });
}
