import 'dart:async' show Completer;

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:flutter/foundation.dart'
    show ValueNotifier, defaultTargetPlatform, kIsWeb, kReleaseMode, TargetPlatform;
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// ============================================================================
/// ПРИВАТНОСТЬ ПЕРЕД РЕКЛАМОЙ (UMP + ATT)
/// ============================================================================
///
/// Последовательность (рекомендация Google):
///   1) UMP — форма согласия Google (GDPR: обязательна для пользователей EEA/UK);
///   2) ATT — системный запрос App Tracking Transparency на iOS 14+;
///   3) если согласие позволяет — инициализируем AdMob и разрешаем грузить рекламу.
///
/// На web/desktop — no-op. Вызывать ОДИН раз после старта UI (нативные окна
/// UMP/ATT должны показываться поверх уже запущенного приложения).
class Consent {
  Consent._();

  /// Можно ли грузить рекламу (истинно после получения согласия). На это
  /// подписан [BottomBanner] — до истины он держит слот-плейсхолдер.
  static final ValueNotifier<bool> canRequestAds = ValueNotifier(false);

  static bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// ТЕСТ: чтобы увидеть форму согласия на своём устройстве в debug — добавь сюда
  /// его hashed-id. Он печатается в логах при первом запросе строкой вида
  /// `Use ... addTestDeviceHashedId("XXXX") ... to set this device as debug`.
  /// В релизе список пуст — форму видят реальные пользователи EEA.
  static const List<String> _debugTestDeviceIds = <String>[];

  static bool _started = false;

  /// Полный флоу приватности. Идемпотентно, ошибки не роняют игру.
  static Future<void> initialize() async {
    if (!_mobile || _started) return;
    _started = true;

    // 1) UMP-согласие (форма при необходимости). С таймаутом: если нативный
    // плагин по какой-то причине не вызовет ни один колбэк (напр. бросит
    // не-PlatformException), флоу не зависнет навсегда, а пойдёт дальше.
    try {
      await _gatherUmpConsent().timeout(const Duration(seconds: 10));
    } catch (_) {
      // Приватность/таймаут не должны ломать игру — идём дальше.
    }

    // 2) ATT — только iOS и ПОСЛЕ формы согласия.
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        final status =
            await AppTrackingTransparency.trackingAuthorizationStatus;
        if (status == TrackingStatus.notDetermined) {
          await AppTrackingTransparency.requestTrackingAuthorization();
        }
      } catch (_) {}
    }

    // 3) Если согласие позволяет — инициализируем SDK и разрешаем рекламу.
    try {
      if (await ConsentInformation.instance.canRequestAds()) {
        await MobileAds.instance.initialize();
        canRequestAds.value = true;
      }
    } catch (_) {}
  }

  static Future<void> _gatherUmpConsent() {
    final params = ConsentRequestParameters(
      // В debug/profile форсим EEA-гео, чтобы протестировать форму; в релизе —
      // реальная география пользователя.
      consentDebugSettings: kReleaseMode
          ? null
          : ConsentDebugSettings(
              debugGeography: DebugGeography.debugGeographyEea,
              testIdentifiers: _debugTestDeviceIds,
            ),
    );
    final completer = Completer<void>();
    void finish() {
      if (!completer.isCompleted) completer.complete();
    }

    ConsentInformation.instance.requestConsentInfoUpdate(
      params,
      () async {
        // Инфо о согласии обновлено — показываем форму, если она требуется.
        try {
          await ConsentForm.loadAndShowConsentFormIfRequired((_) => finish());
        } catch (_) {
          finish();
        }
      },
      (FormError error) => finish(), // сбой обновления — не блокируем игру
    );
    return completer.future;
  }
}
