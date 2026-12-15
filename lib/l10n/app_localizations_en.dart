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
      'You\'ll start again from level 1: stars, daily streak, achievements and skins will be erased.';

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

  @override
  String get music => 'Music';

  @override
  String get achievementsTitle => 'Achievements';

  @override
  String get statsTitle => 'Statistics';

  @override
  String achCount(int done, int total) {
    return '$done of $total';
  }

  @override
  String get achNew => 'NEW ACHIEVEMENT';

  @override
  String achMore(int count) {
    return '+$count more';
  }

  @override
  String get statLevels => 'levels completed';

  @override
  String get statStars => 'stars collected';

  @override
  String get statPerfect => 'levels with 3 stars';

  @override
  String get statCubes => 'cubes knocked out';

  @override
  String get statBestStreak => 'best daily streak';

  @override
  String get statDaily => 'daily puzzles solved';

  @override
  String get achFirstWin => 'First Step';

  @override
  String get achLevels10 => 'Warm-up';

  @override
  String get achLevels30 => 'Shape Expert';

  @override
  String get achLevels75 => 'Cube Master';

  @override
  String get achLevels150 => 'Legend';

  @override
  String get achStars100 => 'Starfall';

  @override
  String get achStars300 => 'Constellation';

  @override
  String get achPerfect10 => 'Precision';

  @override
  String get achPerfect50 => 'Sharpshooter';

  @override
  String get achPerfectChapter => 'Flawless Chapter';

  @override
  String get achCubes1000 => 'A Thousand Cubes';

  @override
  String get achCubes10000 => 'Cubefall';

  @override
  String get achNoHammer25 => 'Bare Hands';

  @override
  String get achStreak3 => 'Habit';

  @override
  String get achStreak7 => 'Full Week';

  @override
  String get achStreak30 => 'Full Month';

  @override
  String achDescLevels(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString levels',
      one: '$countString level',
    );
    return 'Complete $_temp0';
  }

  @override
  String achDescStars(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString stars',
      one: '$countString star',
    );
    return 'Collect $_temp0';
  }

  @override
  String achDescPerfect(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString levels',
      one: '$countString level',
    );
    return 'Get 3 stars on $_temp0';
  }

  @override
  String get achDescPerfectChapter => 'Get 3 stars on every level of a chapter';

  @override
  String achDescCubes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString cubes',
      one: '$countString cube',
    );
    return 'Knock out $_temp0';
  }

  @override
  String achDescNoHammer(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString levels',
      one: '$countString level',
    );
    return 'Complete $_temp0 without the hammer';
  }

  @override
  String achDescStreak(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days',
      one: '$countString day',
    );
    return 'Solve the daily puzzle $_temp0 in a row';
  }

  @override
  String get collectionTitle => 'Collection';

  @override
  String get collectionHint =>
      'Skins unlock as you collect stars — you never spend them.';

  @override
  String get skinCubes => 'Cubes';

  @override
  String get skinArrows => 'Arrows';

  @override
  String get skinShards => 'Burst effect';

  @override
  String get skinSelected => 'Selected';

  @override
  String get skinCubeClassic => 'Classic';

  @override
  String get skinCubePastel => 'Pastel';

  @override
  String get skinCubeNeon => 'Neon';

  @override
  String get skinCubeJelly => 'Jelly';

  @override
  String get skinArrowClassic => 'Arrow';

  @override
  String get skinArrowChevron => 'Chevrons';

  @override
  String get skinArrowTriangle => 'Triangle';

  @override
  String get skinArrowFeather => 'Feathered';

  @override
  String get skinShardsClassic => 'Crumbs';

  @override
  String get skinShardsGold => 'Gold';

  @override
  String get skinShardsSparkle => 'Sparks';

  @override
  String get skinShardsConfetti => 'Confetti';

  @override
  String get reminders => 'Reminders';

  @override
  String get weather => 'Weather';

  @override
  String get remindTomorrow => 'Remind me tomorrow';

  @override
  String get reminderChannel => 'Daily puzzle';

  @override
  String get reminderChannelDescription =>
      'An evening reminder about the new daily puzzle';

  @override
  String get reminderTitle => 'New daily puzzle';

  @override
  String get reminderBody =>
      'Today\'s puzzle is waiting — it only takes a couple of minutes.';

  @override
  String get reminderTitleFestive => 'Holiday daily puzzle';

  @override
  String get reminderBodyFestive =>
      'A new holiday puzzle is waiting under the tree!';

  @override
  String get dailyBadgeFestive => 'HOLIDAY PUZZLE';

  @override
  String get skinCubeFrost => 'Frost';

  @override
  String get collectionFestiveHint =>
      'Frost is a gift for solving 3 holiday daily puzzles, until January 10.';

  @override
  String reminderStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Your $count-day streak is waiting — don\'t break it!',
      one: 'Your $count-day streak is waiting — don\'t break it!',
    );
    return '$_temp0';
  }

  @override
  String dailyFestiveDate(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.MMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Holiday · $dateString';
  }

  @override
  String get updateTitle => 'Update available';

  @override
  String get updateMessage =>
      'A new version of Cubeway is on Google Play. It downloads in the background — keep playing.';

  @override
  String get updateLater => 'LATER';

  @override
  String get updateNow => 'UPDATE';

  @override
  String get updateDownloading => 'Downloading the update…';

  @override
  String get updateDownloadingHint => 'You can keep playing';

  @override
  String get updateReady => 'Update downloaded';

  @override
  String get updateReadyHint => 'Restart the game to install it';

  @override
  String get updateRestart => 'RESTART';

  @override
  String get updateRequiredTitle => 'Update required';

  @override
  String get updateRequiredMessage =>
      'This version of Cubeway is out of date. Update the game on Google Play to keep playing — all your progress is kept.';
}
