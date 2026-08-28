import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'game/chapters.dart';
import 'game/progress.dart';
import 'game/settings.dart';
import 'game/sky_environment.dart';
import 'ui/home_screen.dart';

/// ============================================================================
/// ТОЧКА ВХОДА
/// ============================================================================
///
/// 3D-головоломка «выбей все кубики» (жанр tap-away) на движке tiny3d.
/// Навигация: главный экран (ИГРАТЬ) → карта уровней (дорожка) → игра.
/// Прогресс (уровень/звёзды) хранится в SharedPreferences; экраны читают его
/// через Progress сами — main ничего не ждёт и не может застрять до 1-го кадра.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Settings.load(); // звук/вибро из сохранённых настроек (ошибки гасит сам)
  runApp(const CubeTapApp());
  // Небо-360 греем сразу (декод + кубмапа в фоновом изоляте): пока игрок в
  // меню, окружение успевает собраться — в игру фон приходит готовым.
  unawaited(_warmUpSky());
  // Рекламы в этом релизе нет (SDK убран целиком — см. git-историю:
  // BottomBanner/Consent + google_mobile_ads/app_tracking_transparency).
  // Вернуть — revert коммита «убрать рекламу».
}

/// Прогреть небо главы, в которую игрок РЕАЛЬНО может войти: если «звёздные
/// ворота» текущей главы ещё закрыты, играть он будет предыдущую — её тему
/// и греем. Ошибки внутри гасятся (SkyEnvironment.warmUpFor).
Future<void> _warmUpSky() async {
  final level = await Progress.currentLevel();
  final stars = (await Progress.starsByLevel()).values.fold(0, (a, b) => a + b);
  final chapter = chapterForLevel(level);
  final playable = stars < chapter.starsRequired
      ? math.max(1, chapter.firstLevel - 1)
      : level;
  await SkyEnvironment.warmUpFor(playable);
}

class CubeTapApp extends StatelessWidget {
  const CubeTapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cubeway',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3BB4F6)),
      ),
      home: const HomeScreen(),
    );
  }
}
