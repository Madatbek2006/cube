import 'package:flutter/material.dart';

import 'game/settings.dart';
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
  // Рекламы в этом релизе нет (SDK убран целиком — см. git-историю:
  // BottomBanner/Consent + google_mobile_ads/app_tracking_transparency).
  // Вернуть — revert коммита «убрать рекламу».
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
