// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Uzbek (`uz`).
class AppLocalizationsUz extends AppLocalizations {
  AppLocalizationsUz([String locale = 'uz']) : super(locale);

  @override
  String get splashSettings => 'Sozlamalar';

  @override
  String get splashSky => 'Osmon';

  @override
  String get splashSounds => 'Tovushlar';

  @override
  String get splashAlmostReady => 'Deyarli tayyor';

  @override
  String get play => 'O‘YNASH';

  @override
  String levelLabel(int level) {
    return '$level-daraja';
  }

  @override
  String levelBadge(int level) {
    return '$level-DARAJA';
  }

  @override
  String get hammerHint => 'Sindirish uchun kubikni tanlang';

  @override
  String get tutorial =>
      'Kubiklarga bosing — ular strelka bo‘yicha uchib chiqadi.\nShaklni aylantirish uchun barmog‘ingizni suring';

  @override
  String levelComplete(int level) {
    return '$level-daraja o‘tildi!';
  }

  @override
  String tapsCount(int taps) {
    return 'Bosishlar: $taps';
  }

  @override
  String get nextLevel => 'KEYINGI';

  @override
  String get toGate => 'DARVOZAGA';

  @override
  String get settingsTitle => 'Sozlamalar';

  @override
  String get sound => 'Tovush';

  @override
  String get haptics => 'Tebranish';

  @override
  String get language => 'Til';

  @override
  String get resetProgress => 'PROGRESSNI O‘CHIRISH';

  @override
  String get resetTitle => 'Progress o‘chirilsinmi?';

  @override
  String get resetMessage =>
      'O‘yin 1-darajadan qayta boshlanadi, yulduzlar, kunlik seriya va joriy o‘yin o‘chib ketadi.';

  @override
  String get cancel => 'BEKOR QILISH';

  @override
  String get reset => 'O‘CHIRISH';

  @override
  String get dailyBadge => 'KUNLIK DARAJA';

  @override
  String dailyDate(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.MMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString';
  }

  @override
  String get dailyDone => 'O‘tildi · yangisi ertaga';

  @override
  String get dailyComplete => 'Kunlik daraja o‘tildi!';

  @override
  String dailyStreak(int count) {
    return '$count kun ketma-ket';
  }

  @override
  String get done => 'TAYYOR';
}
