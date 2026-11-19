import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

export 'app_localizations.dart';

/// ============================================================================
/// ЯЗЫК ИНТЕРФЕЙСА — выбор локали и доступ к строкам
/// ============================================================================
///
/// Строки живут в ARB (lib/l10n/app_*.arb), классы генерирует gen-l10n.
/// Язык по умолчанию — системный; в настройках его можно закрепить вручную
/// (Settings.language): в Узбекистане телефоны часто стоят на русском, а
/// играть хотят на узбекском — и наоборот.

/// Языки в порядке показа в настройках: код и самоназвание (каждый язык
/// подписан на самом себе — так его найдёт тот, кто других не читает).
const List<(String, String)> kLanguages = [
  ('ru', 'Русский'),
  ('en', 'English'),
  ('uz', 'O‘zbekcha'),
];

/// Языки, носителям которых русский интерфейс понятнее английского, когда
/// своего перевода нет (Беларусь и Центральная Азия).
const Set<String> _ruFallback = {'be', 'kk', 'ky', 'tg', 'tk'};

/// Локаль приложения по списку предпочтений системы (или закреплённому
/// языку): первый поддерживаемый язык; если раньше встретился «русскоязычный
/// сосед» — русский; иначе английский — для остального мира.
Locale resolveAppLocale(List<Locale>? preferred, Iterable<Locale> supported) {
  final codes = {for (final l in supported) l.languageCode};
  for (final l in preferred ?? const <Locale>[]) {
    if (codes.contains(l.languageCode)) return Locale(l.languageCode);
    if (_ruFallback.contains(l.languageCode)) return const Locale('ru');
  }
  return const Locale('en');
}

/// Строки без BuildContext — для заставки: она рисуется ДО MaterialApp, где
/// делегатов локализации ещё нет. [override] — закреплённый язык из настроек
/// (null — системный).
AppLocalizations l10nFor(String? override) {
  final preferred = override != null
      ? [Locale(override)]
      : WidgetsBinding.instance.platformDispatcher.locales;
  return lookupAppLocalizations(
    resolveAppLocale(preferred, AppLocalizations.supportedLocales),
  );
}

extension L10nContext on BuildContext {
  /// Строки текущего языка. Без делегатов в дереве (офлайн-инструменты
  /// tool/*, собирающие свой MaterialApp) — русский, как было до локализации.
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ?? lookupAppLocalizations(const Locale('ru'));
}
