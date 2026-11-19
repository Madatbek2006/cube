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
  /// **'Уровень вернётся к 1-му, звёзды, серия дней и текущая партия сотрутся.'**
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
