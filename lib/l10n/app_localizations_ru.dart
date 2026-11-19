// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get splashSettings => 'Настройки';

  @override
  String get splashSky => 'Небо';

  @override
  String get splashSounds => 'Звуки';

  @override
  String get splashAlmostReady => 'Почти готово';

  @override
  String get play => 'ИГРАТЬ';

  @override
  String levelLabel(int level) {
    return 'Уровень $level';
  }

  @override
  String levelBadge(int level) {
    return 'УРОВЕНЬ $level';
  }

  @override
  String get hammerHint => 'Выбери кубик, чтобы разбить';

  @override
  String get tutorial =>
      'Тапай по кубикам — они вылетают по стрелке.\nВодú пальцем, чтобы крутить фигуру';

  @override
  String levelComplete(int level) {
    return 'Уровень $level пройден!';
  }

  @override
  String tapsCount(int taps) {
    return 'Тапов: $taps';
  }

  @override
  String get nextLevel => 'ДАЛЬШЕ';

  @override
  String get toGate => 'К ВОРОТАМ';

  @override
  String get settingsTitle => 'Настройки';

  @override
  String get sound => 'Звук';

  @override
  String get haptics => 'Вибрация';

  @override
  String get language => 'Язык';

  @override
  String get resetProgress => 'СБРОСИТЬ ПРОГРЕСС';

  @override
  String get resetTitle => 'Сбросить прогресс?';

  @override
  String get resetMessage =>
      'Уровень вернётся к 1-му, звёзды, серия дней и текущая партия сотрутся.';

  @override
  String get cancel => 'ОТМЕНА';

  @override
  String get reset => 'СБРОСИТЬ';

  @override
  String get dailyBadge => 'УРОВЕНЬ ДНЯ';

  @override
  String dailyDate(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.MMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString';
  }

  @override
  String get dailyDone => 'Пройден · новый завтра';

  @override
  String get dailyComplete => 'Уровень дня пройден!';

  @override
  String dailyStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня подряд',
      many: '$count дней подряд',
      few: '$count дня подряд',
      one: '$count день подряд',
    );
    return '$_temp0';
  }

  @override
  String get done => 'ГОТОВО';
}
