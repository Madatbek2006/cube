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
      'Игра начнётся с 1-го уровня: звёзды, серия дней, достижения и скины сотрутся.';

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

  @override
  String get music => 'Музыка';

  @override
  String get achievementsTitle => 'Достижения';

  @override
  String get statsTitle => 'Статистика';

  @override
  String achCount(int done, int total) {
    return '$done из $total';
  }

  @override
  String get achNew => 'НОВОЕ ДОСТИЖЕНИЕ';

  @override
  String achMore(int count) {
    return 'и ещё $count';
  }

  @override
  String get statLevels => 'уровней пройдено';

  @override
  String get statStars => 'звёзд собрано';

  @override
  String get statPerfect => 'уровней на 3 звезды';

  @override
  String get statCubes => 'кубиков выбито';

  @override
  String get statBestStreak => 'лучшая серия дней';

  @override
  String get statDaily => 'уровней дня пройдено';

  @override
  String get achFirstWin => 'Первый шаг';

  @override
  String get achLevels10 => 'Разогрев';

  @override
  String get achLevels30 => 'Знаток фигур';

  @override
  String get achLevels75 => 'Мастер кубиков';

  @override
  String get achLevels150 => 'Легенда';

  @override
  String get achStars100 => 'Звездопад';

  @override
  String get achStars300 => 'Созвездие';

  @override
  String get achPerfect10 => 'Точность';

  @override
  String get achPerfect50 => 'Снайпер';

  @override
  String get achPerfectChapter => 'Безупречная глава';

  @override
  String get achCubes1000 => 'Тысяча кубиков';

  @override
  String get achCubes10000 => 'Кубопад';

  @override
  String get achNoHammer25 => 'Голыми руками';

  @override
  String get achStreak3 => 'Привычка';

  @override
  String get achStreak7 => 'Целая неделя';

  @override
  String get achStreak30 => 'Целый месяц';

  @override
  String achDescLevels(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString уровня',
      many: '$countString уровней',
      few: '$countString уровня',
      one: '$countString уровень',
    );
    return 'Пройди $_temp0';
  }

  @override
  String achDescStars(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString звезды',
      many: '$countString звёзд',
      few: '$countString звезды',
      one: '$countString звезду',
    );
    return 'Собери $_temp0';
  }

  @override
  String achDescPerfect(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString уровня',
      many: '$countString уровней',
      few: '$countString уровня',
      one: '$countString уровень',
    );
    return 'Пройди $_temp0 на 3 звезды';
  }

  @override
  String get achDescPerfectChapter =>
      'Пройди все уровни одной главы на 3 звезды';

  @override
  String achDescCubes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString кубика',
      many: '$countString кубиков',
      few: '$countString кубика',
      one: '$countString кубик',
    );
    return 'Выбей $_temp0';
  }

  @override
  String achDescNoHammer(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString уровня',
      many: '$countString уровней',
      few: '$countString уровня',
      one: '$countString уровень',
    );
    return 'Пройди $_temp0 без молотка';
  }

  @override
  String achDescStreak(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString дня',
      many: '$countString дней',
      few: '$countString дня',
      one: '$countString день',
    );
    return 'Проходи уровень дня $_temp0 подряд';
  }

  @override
  String get collectionTitle => 'Коллекция';

  @override
  String get collectionHint =>
      'Скины открываются за собранные звёзды — тратить их не нужно.';

  @override
  String get skinCubes => 'Кубики';

  @override
  String get skinArrows => 'Стрелки';

  @override
  String get skinShards => 'Эффект вылета';

  @override
  String get skinSelected => 'Выбрано';

  @override
  String get skinCubeClassic => 'Классика';

  @override
  String get skinCubePastel => 'Пастель';

  @override
  String get skinCubeNeon => 'Неон';

  @override
  String get skinCubeJelly => 'Мармелад';

  @override
  String get skinArrowClassic => 'Стрелка';

  @override
  String get skinArrowChevron => 'Галочки';

  @override
  String get skinArrowTriangle => 'Треугольник';

  @override
  String get skinArrowFeather => 'Стрела';

  @override
  String get skinShardsClassic => 'Крошки';

  @override
  String get skinShardsGold => 'Золото';

  @override
  String get skinShardsSparkle => 'Искры';

  @override
  String get skinShardsConfetti => 'Конфетти';

  @override
  String get reminders => 'Напоминания';

  @override
  String get weather => 'Погода';

  @override
  String get remindTomorrow => 'Напомнить завтра';

  @override
  String get reminderChannel => 'Уровень дня';

  @override
  String get reminderChannelDescription =>
      'Вечернее напоминание о новой фигуре дня';

  @override
  String get reminderTitle => 'Новая фигура дня';

  @override
  String get reminderBody =>
      'Сегодняшняя головоломка ждёт — пара минут, и готово.';

  @override
  String get reminderTitleFestive => 'Новогодняя фигура дня';

  @override
  String get reminderBodyFestive =>
      'Под ёлкой — новая праздничная головоломка!';

  @override
  String get dailyBadgeFestive => 'НОВОГОДНИЙ УРОВЕНЬ';

  @override
  String get skinCubeFrost => 'Иней';

  @override
  String get collectionFestiveHint =>
      '«Иней» — подарок за 3 новогодних уровня дня, до 10 января.';

  @override
  String reminderStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Серия: $count дня подряд — не прерви её!',
      many: 'Серия: $count дней подряд — не прерви её!',
      few: 'Серия: $count дня подряд — не прерви её!',
      one: 'Серия: $count день подряд — не прерви её!',
    );
    return '$_temp0';
  }

  @override
  String dailyFestiveDate(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.MMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Новогодний · $dateString';
  }

  @override
  String get updateTitle => 'Вышло обновление';

  @override
  String get updateMessage =>
      'В Google Play новая версия Cubeway. Она загрузится в фоне — играть можно сразу.';

  @override
  String get updateLater => 'ПОЗЖЕ';

  @override
  String get updateNow => 'ОБНОВИТЬ';

  @override
  String get updateDownloading => 'Загружаем обновление…';

  @override
  String get updateDownloadingHint => 'А пока можно играть';

  @override
  String get updateReady => 'Обновление загружено';

  @override
  String get updateReadyHint => 'Перезапустите игру, чтобы установить';

  @override
  String get updateRestart => 'ПЕРЕЗАПУСТИТЬ';

  @override
  String get updateRequiredTitle => 'Нужно обновить игру';

  @override
  String get updateRequiredMessage =>
      'Эта версия Cubeway устарела. Обновите игру в Google Play, чтобы играть дальше, — весь прогресс сохранится.';
}
