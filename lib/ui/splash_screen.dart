import 'package:flutter/material.dart';
import 'package:tiny3d/ui/splash.dart';

import '../game/settings.dart';
import '../l10n/l10n.dart';
import 'style.dart';

/// Ключи задач заставки (SplashTask.label в main.dart) — текст подписи
/// берётся из локализации по ним.
const String kSplashSettings = 'settings';
const String kSplashSky = 'sky';
const String kSplashSounds = 'sounds';

/// ============================================================================
/// ЗАСТАВКА — вид для [Tiny3dSplash] движка
/// ============================================================================
///
/// Тот же фон-небо, тот же кубик-герой и та же надпись, что на главном
/// экране: заставка растворяется, и под ней уже стоит главная — картинка не
/// сменяется, а «оживает» кнопкой «ИГРАТЬ». Полоса — цвета этой кнопки.
///
/// Рисуется НАД приложением, где ещё нет MaterialApp и темы: направление и
/// стиль текста задаются здесь.
class CubeSplash extends StatelessWidget {
  const CubeSplash({super.key, required this.progress});

  final SplashProgress progress;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // Герой — как на главной (300 в портрете, 230 в ландшафте), но не выше
    // трети экрана: на низком ландшафте столбик иначе не помещается. Не меньше
    // 120 — и без clamp: на первом кадре Android отдаёт экран высотой 0, и
    // clamp(120, 0) бросал ArgumentError.
    final cap = size.height * 0.36;
    final hero = (size.width > size.height ? 230.0 : 300.0)
        .clamp(120.0, cap < 120.0 ? 120.0 : cap);
    // Своих делегатов у заставки нет (она над MaterialApp) — строки берём по
    // языку системы или закреплённому в настройках: настройки грузятся первой
    // задачей, дальше подписи уже на выбранном языке.
    final s = l10nFor(Settings.language.value);
    final label = switch (progress.label) {
      null => null,
      kSplashSettings => s.splashSettings,
      kSplashSky => s.splashSky,
      kSplashSounds => s.splashSounds,
      final other => other,
    };
    return Directionality(
      textDirection: TextDirection.ltr,
      child: DefaultTextStyle(
        style: const TextStyle(color: kInk, decoration: TextDecoration.none),
        child: DecoratedBox(
          decoration: menuBackground(),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/icon/foreground.png',
                  width: hero,
                  height: hero,
                  fit: BoxFit.contain,
                  // Картинку декодирует первый кадр заставки — без плавного
                  // проявления кубик «выскакивал» бы через пару кадров.
                  frameBuilder: (context, child, frame, sync) => sync
                      ? child
                      : AnimatedOpacity(
                          opacity: frame == null ? 0 : 1,
                          duration: const Duration(milliseconds: 250),
                          child: child,
                        ),
                ),
                const Text(
                  'CUBEWAY',
                  style: TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.w900,
                    color: kInk,
                    letterSpacing: 4,
                    shadows: [Shadow(color: Colors.white54, offset: Offset(0, 2))],
                  ),
                ),
                const SizedBox(height: 30),
                _Bar(value: progress.value),
                const SizedBox(height: 10),
                Text(
                  label == null ? s.splashAlmostReady : '$label…',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: kInk,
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

/// Полоса загрузки: белая «пилюля», как у HUD, с зелёной заливкой кнопки
/// «ИГРАТЬ» (лицо — градиент, к низу — тон бортика). Заливка едет плавно:
/// задачи кончаются рывками.
class _Bar extends StatelessWidget {
  const _Bar({required this.value});

  final double value;

  static const double width = 240, height = 22;

  // Цвета зелёной «кнопки-кубика» «ИГРАТЬ» (ButtonPalette.green в style.dart):
  // лицо — градиент, к низу — тон бортика. Свои константы, а не палитра:
  // заставка не должна зависеть от виджетов меню.
  static const Color _top = Color(0xFF74E184);
  static const Color _bottom = Color(0xFF44C25A);
  static const Color _edge = Color(0xFF2C9442);

  @override
  Widget build(BuildContext context) {
    final v = value.isFinite ? value.clamp(0.0, 1.0) : 0.0;
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(height / 2),
        boxShadow: const [
          BoxShadow(color: kSoftShadow, blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: AnimatedFractionallySizedBox(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          widthFactor: v,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height / 2),
              // Бортик кнопки — нижней полосой градиента: рамку только снизу
              // со скруглением Flutter рисовать отказывается.
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_top, _bottom, _edge],
                stops: [0.0, 0.72, 1.0],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
