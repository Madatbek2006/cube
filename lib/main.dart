import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:tiny3d/ui/splash.dart';

import 'game/chapters.dart';
import 'game/progress.dart';
import 'game/settings.dart';
import 'game/sfx.dart';
import 'game/sky_environment.dart';
import 'ui/home_screen.dart';
import 'ui/splash_screen.dart';

/// ============================================================================
/// ТОЧКА ВХОДА
/// ============================================================================
///
/// 3D-головоломка «выбей все кубики» (жанр tap-away) на движке tiny3d.
/// Навигация: главный экран (ИГРАТЬ) → карта уровней (дорожка) → игра.
/// Прогресс (уровень/звёзды) хранится в SharedPreferences; экраны читают его
/// через Progress сами.
///
/// ЗАГРУЗКА — НА ЗАСТАВКЕ движка (Tiny3dSplash), как в обычных играх: полоса
/// с подписью, пока грузятся настройки, небо главы и звуки и прогревается
/// видеокарта; главный экран открывается готовым. Ни одна задача не держит
/// дольше своего предела: зависший плагин настроек или звука не запрёт игру
/// на заставке (раньше main ждал Settings.load без предела вовсе).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(Tiny3dSplash(
    // Логотипу дать прочитаться, а не мелькнуть.
    minDuration: const Duration(milliseconds: 900),
    tasks: [
      // Звук/вибро из сохранённых настроек (ошибки гасит сам).
      SplashTask('Настройки', Settings.load,
          timeout: const Duration(seconds: 3)),
      // Небо-360 главы (декод + кубмапа в фоновом изоляте) — в игру фон
      // приходит готовым. Раньше грелось в фоне, пока игрок в меню.
      SplashTask('Небо', _warmUpSky, weight: 3),
      // Пулы плееров: раньше поднимались на входе в первую партию — первый
      // «поп» кубика мог прийти с задержкой.
      SplashTask('Звуки', Sfx.preload, timeout: const Duration(seconds: 5)),
    ],
    builder: (context, p) => CubeSplash(progress: p),
    child: const CubeTapApp(),
  ));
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
