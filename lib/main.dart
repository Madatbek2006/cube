import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'game/consent.dart';
import 'game/settings.dart';
import 'ui/game_screen.dart';

/// ============================================================================
/// ТОЧКА ВХОДА
/// ============================================================================
///
/// 3D-головоломка «выбей все кубики» (жанр tap-away) на движке tiny3d.
/// Прогресс (номер уровня) хранится в SharedPreferences и подхватывается
/// при старте — игра продолжается с того места, где остановился игрок.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Чтение прогресса не должно ронять старт: если SharedPreferences почему-то
  // недоступны (редко, но на холодном рестарте после смерти процесса всякое
  // бывает), всё равно запускаем UI с уровнем 1 — иначе main() бросит ДО первого
  // кадра, окно-сплэш не снимется и пользователь застрянет на чёрном экране.
  var initialLevel = 1;
  try {
    final prefs = await SharedPreferences.getInstance();
    initialLevel = prefs.getInt('cube_level') ?? 1;
  } catch (_) {}
  await Settings.load(); // звук/вибро из сохранённых настроек
  runApp(CubeTapApp(initialLevel: initialLevel));
  // Приватность и реклама — ПОСЛЕ старта UI: нативные окна согласия (UMP) и
  // трекинга (ATT) должны показываться поверх уже запущенного приложения.
  // Флоу сам определит платформу (на web/desktop — no-op) и после согласия
  // включит рекламу (Consent.canRequestAds), которую ждёт BottomBanner.
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => unawaited(Consent.initialize()),
  );
}

class CubeTapApp extends StatelessWidget {
  const CubeTapApp({super.key, required this.initialLevel});

  final int initialLevel;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cubeway',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3BB4F6)),
      ),
      home: GameScreen(initialLevel: initialLevel),
    );
  }
}
