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
      'O‘yin 1-darajadan boshlanadi: yulduzlar, kunlik seriya, yutuqlar va skinlar o‘chib ketadi.';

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

  @override
  String get music => 'Musiqa';

  @override
  String get achievementsTitle => 'Yutuqlar';

  @override
  String get statsTitle => 'Statistika';

  @override
  String achCount(int done, int total) {
    return '$total tadan $done ta';
  }

  @override
  String get achNew => 'YANGI YUTUQ';

  @override
  String achMore(int count) {
    return 'va yana $count ta';
  }

  @override
  String get statLevels => 'o‘tilgan daraja';

  @override
  String get statStars => 'to‘plangan yulduz';

  @override
  String get statPerfect => '3 yulduz bilan o‘tilgan';

  @override
  String get statCubes => 'urib chiqarilgan kubik';

  @override
  String get statBestStreak => 'eng uzun kunlik seriya';

  @override
  String get statDaily => 'o‘tilgan kunlik daraja';

  @override
  String get achFirstWin => 'Birinchi qadam';

  @override
  String get achLevels10 => 'Qizishish';

  @override
  String get achLevels30 => 'Shakllar bilimdoni';

  @override
  String get achLevels75 => 'Kubiklar ustasi';

  @override
  String get achLevels150 => 'Afsona';

  @override
  String get achStars100 => 'Yulduz yomg‘iri';

  @override
  String get achStars300 => 'Yulduz turkumi';

  @override
  String get achPerfect10 => 'Aniqlik';

  @override
  String get achPerfect50 => 'Mergan';

  @override
  String get achPerfectChapter => 'Benuqson bob';

  @override
  String get achCubes1000 => 'Ming kubik';

  @override
  String get achCubes10000 => 'Kubiklar sharsharasi';

  @override
  String get achNoHammer25 => 'Yalang qo‘l bilan';

  @override
  String get achStreak3 => 'Odat';

  @override
  String get achStreak7 => 'Butun hafta';

  @override
  String get achStreak30 => 'Butun oy';

  @override
  String achDescLevels(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString ta darajani o‘ting';
  }

  @override
  String achDescStars(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString ta yulduz to‘plang';
  }

  @override
  String achDescPerfect(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString ta darajani 3 yulduz bilan o‘ting';
  }

  @override
  String get achDescPerfectChapter =>
      'Bitta bobning barcha darajalarini 3 yulduz bilan o‘ting';

  @override
  String achDescCubes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString ta kubikni urib chiqaring';
  }

  @override
  String achDescNoHammer(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString ta darajani bolg‘asiz o‘ting';
  }

  @override
  String achDescStreak(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Kunlik darajani $countString kun ketma-ket o‘ting';
  }

  @override
  String get collectionTitle => 'Kolleksiya';

  @override
  String get collectionHint =>
      'Skinlar to‘plangan yulduzlar bilan ochiladi — ularni sarflash shart emas.';

  @override
  String get skinCubes => 'Kubiklar';

  @override
  String get skinArrows => 'Strelkalar';

  @override
  String get skinShards => 'Uchish effekti';

  @override
  String get skinSelected => 'Tanlangan';

  @override
  String get skinCubeClassic => 'Klassik';

  @override
  String get skinCubePastel => 'Pastel';

  @override
  String get skinCubeNeon => 'Neon';

  @override
  String get skinCubeJelly => 'Marmelad';

  @override
  String get skinArrowClassic => 'Ko‘rsatkich';

  @override
  String get skinArrowChevron => 'Burchaklar';

  @override
  String get skinArrowTriangle => 'Uchburchak';

  @override
  String get skinArrowFeather => 'O‘q';

  @override
  String get skinShardsClassic => 'Ushoqlar';

  @override
  String get skinShardsGold => 'Oltin';

  @override
  String get skinShardsSparkle => 'Uchqunlar';

  @override
  String get skinShardsConfetti => 'Konfetti';

  @override
  String get reminders => 'Eslatmalar';

  @override
  String get weather => 'Ob-havo';

  @override
  String get remindTomorrow => 'Ertaga eslatish';

  @override
  String get reminderChannel => 'Kunlik daraja';

  @override
  String get reminderChannelDescription =>
      'Yangi kunlik shakl haqida kechki eslatma';

  @override
  String get reminderTitle => 'Yangi kunlik shakl';

  @override
  String get reminderBody =>
      'Bugungi boshqotirma kutmoqda — bir-ikki daqiqa xolos.';

  @override
  String get reminderTitleFestive => 'Yangi yil kunlik shakli';

  @override
  String get reminderBodyFestive => 'Archa tagida yangi bayramona boshqotirma!';

  @override
  String get dailyBadgeFestive => 'YANGI YIL DARAJASI';

  @override
  String get skinCubeFrost => 'Qirov';

  @override
  String get collectionFestiveHint =>
      '«Qirov» — 3 ta yangi yil kunlik darajasi uchun sovg‘a, 10-yanvargacha.';

  @override
  String reminderStreak(int count) {
    return '$count kunlik seriya — uzib qo‘ymang!';
  }

  @override
  String dailyFestiveDate(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.MMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Bayram · $dateString';
  }

  @override
  String get updateTitle => 'Yangilanish chiqdi';

  @override
  String get updateMessage =>
      'Cubeway o‘yinining yangi versiyasi chiqdi. U fonda yuklanadi — o‘ynashda davom etavering.';

  @override
  String get updateLater => 'KEYINROQ';

  @override
  String get updateNow => 'YANGILASH';

  @override
  String get updateDownloading => 'Yangilanish yuklanmoqda…';

  @override
  String get updateDownloadingHint => 'Bu orada o‘ynayvering';

  @override
  String get updateReady => 'Yangilanish yuklandi';

  @override
  String get updateReadyHint => 'O‘rnatish uchun o‘yinni qayta ishga tushiring';

  @override
  String get updateRestart => 'QAYTA ISHGA TUSHIRISH';

  @override
  String get updateRequiredTitle => 'O‘yinni yangilash kerak';

  @override
  String get updateRequiredMessage =>
      'O‘yinning bu versiyasi eskirgan. Davom etish uchun uni Google Play orqali yangilang — barcha natijalaringiz saqlanib qoladi.';
}
