import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_uz.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ru'),
    Locale('uz'),
  ];

  /// Заставка: подпись под полосой, пока грузятся настройки (на экране с многоточием).
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get splashSettings;

  /// Заставка: грузится 360°-панорама неба.
  ///
  /// In ru, this message translates to:
  /// **'Небо'**
  String get splashSky;

  /// Заставка: грузятся звуковые эффекты.
  ///
  /// In ru, this message translates to:
  /// **'Звуки'**
  String get splashSounds;

  /// Заставка: все задачи завершены, вот-вот откроется главный экран.
  ///
  /// In ru, this message translates to:
  /// **'Почти готово'**
  String get splashAlmostReady;

  /// Главная кнопка главного экрана (капслоком).
  ///
  /// In ru, this message translates to:
  /// **'ИГРАТЬ'**
  String get play;

  /// Подпись под «ИГРАТЬ»: текущий уровень.
  ///
  /// In ru, this message translates to:
  /// **'Уровень {level}'**
  String levelLabel(int level);

  /// Пилюля вверху экрана игры (капслоком).
  ///
  /// In ru, this message translates to:
  /// **'УРОВЕНЬ {level}'**
  String levelBadge(int level);

  /// Баннер, пока включён бустер-молоток.
  ///
  /// In ru, this message translates to:
  /// **'Выбери кубик, чтобы разбить'**
  String get hammerHint;

  /// Подсказка-обучение на 1-м уровне, две строки.
  ///
  /// In ru, this message translates to:
  /// **'Тапай по кубикам — они вылетают по стрелке.\nВодú пальцем, чтобы крутить фигуру'**
  String get tutorial;

  /// Заголовок карточки победы.
  ///
  /// In ru, this message translates to:
  /// **'Уровень {level} пройден!'**
  String levelComplete(int level);

  /// Сколько тапов ушло на уровень (карточка победы).
  ///
  /// In ru, this message translates to:
  /// **'Тапов: {taps}'**
  String tapsCount(int taps);

  /// Кнопка «следующий уровень» на карточке победы.
  ///
  /// In ru, this message translates to:
  /// **'ДАЛЬШЕ'**
  String get nextLevel;

  /// Та же кнопка, когда звёзд на ворота новой главы не хватает — ведёт на карту.
  ///
  /// In ru, this message translates to:
  /// **'К ВОРОТАМ'**
  String get toGate;

  /// Заголовок шторки настроек.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get settingsTitle;

  /// Переключатель звука.
  ///
  /// In ru, this message translates to:
  /// **'Звук'**
  String get sound;

  /// Переключатель вибрации.
  ///
  /// In ru, this message translates to:
  /// **'Вибрация'**
  String get haptics;

  /// Выбор языка интерфейса.
  ///
  /// In ru, this message translates to:
  /// **'Язык'**
  String get language;

  /// Кнопка в настройках (капслоком).
  ///
  /// In ru, this message translates to:
  /// **'СБРОСИТЬ ПРОГРЕСС'**
  String get resetProgress;

  /// Заголовок подтверждения сброса.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить прогресс?'**
  String get resetTitle;

  /// Текст подтверждения сброса.
  ///
  /// In ru, this message translates to:
  /// **'Игра начнётся с 1-го уровня: звёзды, серия дней, достижения и скины сотрутся.'**
  String get resetMessage;

  /// Кнопка отмены в подтверждении (капслоком).
  ///
  /// In ru, this message translates to:
  /// **'ОТМЕНА'**
  String get cancel;

  /// Кнопка подтверждения сброса (капслоком).
  ///
  /// In ru, this message translates to:
  /// **'СБРОСИТЬ'**
  String get reset;

  /// Кнопка на главном экране и пилюля в игре (капслоком).
  ///
  /// In ru, this message translates to:
  /// **'УРОВЕНЬ ДНЯ'**
  String get dailyBadge;

  /// Дата головоломки дня под кнопкой: «19 ноября».
  ///
  /// In ru, this message translates to:
  /// **'{date}'**
  String dailyDate(DateTime date);

  /// Под кнопкой уровня дня, когда сегодняшний уже пройден.
  ///
  /// In ru, this message translates to:
  /// **'Пройден · новый завтра'**
  String get dailyDone;

  /// Заголовок карточки победы в уровне дня.
  ///
  /// In ru, this message translates to:
  /// **'Уровень дня пройден!'**
  String get dailyComplete;

  /// Серия: сколько дней подряд пройден уровень дня.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} день подряд} few{{count} дня подряд} many{{count} дней подряд} other{{count} дня подряд}}'**
  String dailyStreak(int count);

  /// Кнопка на карточке победы уровня дня — назад в меню (капслоком).
  ///
  /// In ru, this message translates to:
  /// **'ГОТОВО'**
  String get done;

  /// Переключатель фоновой музыки.
  ///
  /// In ru, this message translates to:
  /// **'Музыка'**
  String get music;

  /// Заголовок экрана и раздела достижений.
  ///
  /// In ru, this message translates to:
  /// **'Достижения'**
  String get achievementsTitle;

  /// Раздел сводки игрока на экране достижений.
  ///
  /// In ru, this message translates to:
  /// **'Статистика'**
  String get statsTitle;

  /// Сколько достижений открыто из всех.
  ///
  /// In ru, this message translates to:
  /// **'{done} из {total}'**
  String achCount(int done, int total);

  /// Надпись над названием на карточке победы (капслоком).
  ///
  /// In ru, this message translates to:
  /// **'НОВОЕ ДОСТИЖЕНИЕ'**
  String get achNew;

  /// Если открылось несколько достижений сразу.
  ///
  /// In ru, this message translates to:
  /// **'и ещё {count}'**
  String achMore(int count);

  /// Подпись под числом в сводке.
  ///
  /// In ru, this message translates to:
  /// **'уровней пройдено'**
  String get statLevels;

  /// Подпись под числом в сводке.
  ///
  /// In ru, this message translates to:
  /// **'звёзд собрано'**
  String get statStars;

  /// Подпись под процентом уровней с лучшим результатом в 3 звезды (символ ★ не используем: его нет в шрифте Android).
  ///
  /// In ru, this message translates to:
  /// **'уровней на 3 звезды'**
  String get statPerfect;

  /// Подпись под числом в сводке.
  ///
  /// In ru, this message translates to:
  /// **'кубиков выбито'**
  String get statCubes;

  /// Подпись под числом в сводке.
  ///
  /// In ru, this message translates to:
  /// **'лучшая серия дней'**
  String get statBestStreak;

  /// Подпись под числом в сводке.
  ///
  /// In ru, this message translates to:
  /// **'уровней дня пройдено'**
  String get statDaily;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Первый шаг'**
  String get achFirstWin;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Разогрев'**
  String get achLevels10;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Знаток фигур'**
  String get achLevels30;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Мастер кубиков'**
  String get achLevels75;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Легенда'**
  String get achLevels150;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Звездопад'**
  String get achStars100;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Созвездие'**
  String get achStars300;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Точность'**
  String get achPerfect10;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Снайпер'**
  String get achPerfect50;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Безупречная глава'**
  String get achPerfectChapter;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Тысяча кубиков'**
  String get achCubes1000;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Кубопад'**
  String get achCubes10000;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Голыми руками'**
  String get achNoHammer25;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Привычка'**
  String get achStreak3;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Целая неделя'**
  String get achStreak7;

  /// Название достижения.
  ///
  /// In ru, this message translates to:
  /// **'Целый месяц'**
  String get achStreak30;

  /// Условие достижения.
  ///
  /// In ru, this message translates to:
  /// **'Пройди {count, plural, one{{count} уровень} few{{count} уровня} many{{count} уровней} other{{count} уровня}}'**
  String achDescLevels(int count);

  /// Условие достижения.
  ///
  /// In ru, this message translates to:
  /// **'Собери {count, plural, one{{count} звезду} few{{count} звезды} many{{count} звёзд} other{{count} звезды}}'**
  String achDescStars(int count);

  /// Условие достижения.
  ///
  /// In ru, this message translates to:
  /// **'Пройди {count, plural, one{{count} уровень} few{{count} уровня} many{{count} уровней} other{{count} уровня}} на 3 звезды'**
  String achDescPerfect(int count);

  /// Условие достижения.
  ///
  /// In ru, this message translates to:
  /// **'Пройди все уровни одной главы на 3 звезды'**
  String get achDescPerfectChapter;

  /// Условие достижения.
  ///
  /// In ru, this message translates to:
  /// **'Выбей {count, plural, one{{count} кубик} few{{count} кубика} many{{count} кубиков} other{{count} кубика}}'**
  String achDescCubes(int count);

  /// Условие достижения.
  ///
  /// In ru, this message translates to:
  /// **'Пройди {count, plural, one{{count} уровень} few{{count} уровня} many{{count} уровней} other{{count} уровня}} без молотка'**
  String achDescNoHammer(int count);

  /// Условие достижения.
  ///
  /// In ru, this message translates to:
  /// **'Проходи уровень дня {count, plural, one{{count} день} few{{count} дня} many{{count} дней} other{{count} дня}} подряд'**
  String achDescStreak(int count);

  /// Заголовок экрана скинов.
  ///
  /// In ru, this message translates to:
  /// **'Коллекция'**
  String get collectionTitle;

  /// Пояснение вверху экрана коллекции.
  ///
  /// In ru, this message translates to:
  /// **'Скины открываются за собранные звёзды — тратить их не нужно.'**
  String get collectionHint;

  /// Раздел коллекции: вид граней кубика.
  ///
  /// In ru, this message translates to:
  /// **'Кубики'**
  String get skinCubes;

  /// Раздел коллекции: рисунок стрелки.
  ///
  /// In ru, this message translates to:
  /// **'Стрелки'**
  String get skinArrows;

  /// Раздел коллекции: осколки при вылете кубика.
  ///
  /// In ru, this message translates to:
  /// **'Эффект вылета'**
  String get skinShards;

  /// Подпись под выбранным скином.
  ///
  /// In ru, this message translates to:
  /// **'Выбрано'**
  String get skinSelected;

  /// Скин кубика.
  ///
  /// In ru, this message translates to:
  /// **'Классика'**
  String get skinCubeClassic;

  /// Скин кубика: светлый матовый.
  ///
  /// In ru, this message translates to:
  /// **'Пастель'**
  String get skinCubePastel;

  /// Скин кубика: тёмный со светящейся рамкой.
  ///
  /// In ru, this message translates to:
  /// **'Неон'**
  String get skinCubeNeon;

  /// Скин кубика: сочный глянцевый.
  ///
  /// In ru, this message translates to:
  /// **'Мармелад'**
  String get skinCubeJelly;

  /// Рисунок стрелки: классический.
  ///
  /// In ru, this message translates to:
  /// **'Стрелка'**
  String get skinArrowClassic;

  /// Рисунок стрелки: две галочки.
  ///
  /// In ru, this message translates to:
  /// **'Галочки'**
  String get skinArrowChevron;

  /// Рисунок стрелки: треугольник.
  ///
  /// In ru, this message translates to:
  /// **'Треугольник'**
  String get skinArrowTriangle;

  /// Рисунок стрелки: стрела с оперением.
  ///
  /// In ru, this message translates to:
  /// **'Стрела'**
  String get skinArrowFeather;

  /// Эффект вылета: цветные осколки.
  ///
  /// In ru, this message translates to:
  /// **'Крошки'**
  String get skinShardsClassic;

  /// Эффект вылета: золотые осколки.
  ///
  /// In ru, this message translates to:
  /// **'Золото'**
  String get skinShardsGold;

  /// Эффект вылета: светящиеся искры.
  ///
  /// In ru, this message translates to:
  /// **'Искры'**
  String get skinShardsSparkle;

  /// Эффект вылета: разноцветное конфетти.
  ///
  /// In ru, this message translates to:
  /// **'Конфетти'**
  String get skinShardsConfetti;

  /// Переключатель в настройках: вечернее напоминание об уровне дня.
  ///
  /// In ru, this message translates to:
  /// **'Напоминания'**
  String get reminders;

  /// Переключатель в настройках: снег, дождь, листопад, лепестки или солнце по времени года.
  ///
  /// In ru, this message translates to:
  /// **'Погода'**
  String get weather;

  /// Кнопка на карточке победы уровня дня: включить напоминания.
  ///
  /// In ru, this message translates to:
  /// **'Напомнить завтра'**
  String get remindTomorrow;

  /// Название канала уведомлений в настройках Android.
  ///
  /// In ru, this message translates to:
  /// **'Уровень дня'**
  String get reminderChannel;

  /// Описание канала уведомлений в настройках Android.
  ///
  /// In ru, this message translates to:
  /// **'Вечернее напоминание о новой фигуре дня'**
  String get reminderChannelDescription;

  /// Заголовок уведомления-напоминания.
  ///
  /// In ru, this message translates to:
  /// **'Новая фигура дня'**
  String get reminderTitle;

  /// Текст напоминания, когда серии нет.
  ///
  /// In ru, this message translates to:
  /// **'Сегодняшняя головоломка ждёт — пара минут, и готово.'**
  String get reminderBody;

  /// Заголовок напоминания в дни новогоднего события.
  ///
  /// In ru, this message translates to:
  /// **'Новогодняя фигура дня'**
  String get reminderTitleFestive;

  /// Текст напоминания в новогоднее событие, когда серии нет.
  ///
  /// In ru, this message translates to:
  /// **'Под ёлкой — новая праздничная головоломка!'**
  String get reminderBodyFestive;

  /// Плашка уровня в игре в дни новогоднего события.
  ///
  /// In ru, this message translates to:
  /// **'НОВОГОДНИЙ УРОВЕНЬ'**
  String get dailyBadgeFestive;

  /// Скин кубиков новогоднего события: ледяные грани с морозным узором.
  ///
  /// In ru, this message translates to:
  /// **'Иней'**
  String get skinCubeFrost;

  /// Подсказка в коллекции в дни новогоднего события.
  ///
  /// In ru, this message translates to:
  /// **'«Иней» — подарок за 3 новогодних уровня дня, до 10 января.'**
  String get collectionFestiveHint;

  /// Текст напоминания, пока жива серия уровня дня.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Серия: {count} день подряд — не прерви её!} few{Серия: {count} дня подряд — не прерви её!} many{Серия: {count} дней подряд — не прерви её!} other{Серия: {count} дня подряд — не прерви её!}}'**
  String reminderStreak(int count);

  /// Подпись кнопки уровня дня в новогоднее событие: «Новогодний · 25 декабря».
  ///
  /// In ru, this message translates to:
  /// **'Новогодний · {date}'**
  String dailyFestiveDate(DateTime date);

  /// Окно необязательного обновления на главном экране.
  ///
  /// In ru, this message translates to:
  /// **'Вышло обновление'**
  String get updateTitle;

  /// Текст окна необязательного обновления.
  ///
  /// In ru, this message translates to:
  /// **'В Google Play новая версия Cubeway. Она загрузится в фоне — играть можно сразу.'**
  String get updateMessage;

  /// Кнопка: отложить необязательное обновление на несколько дней.
  ///
  /// In ru, this message translates to:
  /// **'ПОЗЖЕ'**
  String get updateLater;

  /// Кнопка: начать обновление.
  ///
  /// In ru, this message translates to:
  /// **'ОБНОВИТЬ'**
  String get updateNow;

  /// Плашка на главном экране, пока Google Play качает обновление.
  ///
  /// In ru, this message translates to:
  /// **'Загружаем обновление…'**
  String get updateDownloading;

  /// Подпись под «Загружаем обновление…».
  ///
  /// In ru, this message translates to:
  /// **'А пока можно играть'**
  String get updateDownloadingHint;

  /// Плашка на главном экране: обновление скачано.
  ///
  /// In ru, this message translates to:
  /// **'Обновление загружено'**
  String get updateReady;

  /// Подпись под «Обновление загружено».
  ///
  /// In ru, this message translates to:
  /// **'Перезапустите игру, чтобы установить'**
  String get updateReadyHint;

  /// Кнопка: установить скачанное обновление (игра перезапустится).
  ///
  /// In ru, this message translates to:
  /// **'ПЕРЕЗАПУСТИТЬ'**
  String get updateRestart;

  /// Экран обязательного обновления.
  ///
  /// In ru, this message translates to:
  /// **'Нужно обновить игру'**
  String get updateRequiredTitle;

  /// Текст экрана обязательного обновления.
  ///
  /// In ru, this message translates to:
  /// **'Эта версия Cubeway устарела. Обновите игру в Google Play, чтобы играть дальше, — весь прогресс сохранится.'**
  String get updateRequiredMessage;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru', 'uz'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
    case 'uz':
      return AppLocalizationsUz();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
