import 'package:flutter/material.dart';

import '../game/progress.dart';
import '../l10n/l10n.dart';
import 'game_screen.dart' show showGameSettings;
import 'level_map_screen.dart';
import 'style.dart';

/// ============================================================================
/// ГЛАВНЫЙ ЭКРАН (play screen): герой-кубик, «ИГРАТЬ», сводка прогресса
/// ============================================================================
///
/// Точка входа приложения. Большая кнопка «ИГРАТЬ» ведёт на карту уровней
/// (дорожку), сверху — сумма звёзд и настройки. Прогресс перечитывается при
/// каждом возврате сюда — после игры уровень/звёзды могли измениться.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _level = 1;
  int _totalStars = 0;
  bool _navigating = false; // защита от двойного push при быстрых тапах

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final level = await Progress.currentLevel();
    final stars = await Progress.starsByLevel();
    if (!mounted) return;
    setState(() {
      _level = level;
      _totalStars = stars.values.fold(0, (a, b) => a + b);
    });
  }

  Future<void> _play() async {
    if (_navigating) return; // второй тап во время анимации перехода
    _navigating = true;
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const LevelMapScreen()));
    _navigating = false;
    _load(); // вернулись с карты/игры — прогресс мог сдвинуться
  }

  Future<void> _openSettings() async {
    await showGameSettings(context);
    // Лист закрыт: игрок мог сбросить прогресс — перечитываем уровень/звёзды.
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return AnnotatedRegion(
      value: kSystemUiStyle,
      child: Scaffold(
        body: Container(
          decoration: menuBackground(),
          child: SafeArea(
            child: Stack(
              children: [
                // Верхняя строка: сумма звёзд слева, настройки справа.
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Pill(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 22,
                              color: kStarGold,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '$_totalStars',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: kInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      RoundButton(
                        icon: Icons.settings_rounded,
                        // Без game: сброс прогресса чистит prefs напрямую.
                        onTap: _openSettings,
                      ),
                    ],
                  ),
                ),
                // Основной блок: в портрете — столбик, в ландшафте — герой слева,
                // текст и кнопка справа (столбик по высоте не помещается).
                Center(
                  child: isLandscape
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const _Hero(size: 230),
                            const SizedBox(width: 24),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const _Title(),
                                const SizedBox(height: 20),
                                _PlayButton(level: _level, onTap: _play),
                              ],
                            ),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const _Hero(size: 300),
                            const _Title(),
                            const SizedBox(height: 36),
                            _PlayButton(level: _level, onTap: _play),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Герой-кубик: рендер уровня 1 (тот же, что на иконке приложения).
class _Hero extends StatelessWidget {
  const _Hero({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/icon/foreground.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
  }
}

class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'CUBEWAY',
      style: TextStyle(
        fontSize: 42,
        fontWeight: FontWeight.w900,
        color: kInk,
        letterSpacing: 4,
        shadows: [Shadow(color: Colors.white54, offset: Offset(0, 2))],
      ),
    );
  }
}

/// Большая зелёная «ИГРАТЬ» — «кнопка-кубик» с номером текущего уровня внутри.
class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.level, required this.onTap});

  final int level;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GameButton(
      onTap: onTap,
      palette: ButtonPalette.green,
      radius: 28,
      depth: 6,
      padding: const EdgeInsets.fromLTRB(40, 12, 46, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.play_arrow_rounded, size: 36),
              const SizedBox(width: 4),
              Text(
                context.l10n.play,
                style: const TextStyle(fontSize: 27, letterSpacing: 2),
              ),
            ],
          ),
          Text(
            context.l10n.levelLabel(level),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}
