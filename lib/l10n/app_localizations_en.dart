// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get splashSettings => 'Settings';

  @override
  String get splashSky => 'Sky';

  @override
  String get splashSounds => 'Sounds';

  @override
  String get splashAlmostReady => 'Almost ready';

  @override
  String get play => 'PLAY';

  @override
  String levelLabel(int level) {
    return 'Level $level';
  }

  @override
  String levelBadge(int level) {
    return 'LEVEL $level';
  }

  @override
  String get hammerHint => 'Pick a cube to smash';

  @override
  String get tutorial =>
      'Tap cubes — they fly off along their arrows.\nDrag to spin the shape';

  @override
  String levelComplete(int level) {
    return 'Level $level complete!';
  }

  @override
  String tapsCount(int taps) {
    return 'Taps: $taps';
  }

  @override
  String get nextLevel => 'NEXT';

  @override
  String get toGate => 'TO THE GATE';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get sound => 'Sound';

  @override
  String get haptics => 'Vibration';

  @override
  String get language => 'Language';

  @override
  String get resetProgress => 'RESET PROGRESS';

  @override
  String get resetTitle => 'Reset progress?';

  @override
  String get resetMessage =>
      'You\'ll go back to level 1, and your stars, daily streak and current game will be erased.';

  @override
  String get cancel => 'CANCEL';

  @override
  String get reset => 'RESET';

  @override
  String get dailyBadge => 'DAILY PUZZLE';

  @override
  String dailyDate(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.MMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return '$dateString';
  }

  @override
  String get dailyDone => 'Solved · new one tomorrow';

  @override
  String get dailyComplete => 'Daily puzzle solved!';

  @override
  String dailyStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days in a row',
      one: '$count day in a row',
    );
    return '$_temp0';
  }

  @override
  String get done => 'DONE';
}
