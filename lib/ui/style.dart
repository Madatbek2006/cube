import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

/// ============================================================================
/// ОБЩИЙ СТИЛЬ ИНТЕРФЕЙСА — палитра, системные панели, мелкие виджеты
/// ============================================================================
///
/// Один источник для всех экранов (игра, главный, карта уровней), чтобы меню
/// выглядели «как игра»: те же цвета, те же пилюли и круглые кнопки.

/// Основной тёмно-синий текста и иконок.
const Color kInk = Color(0xFF1E4E79);

/// Зелёный акцент действий («ИГРАТЬ», «ДАЛЬШЕ»).
const Color kAccentGreen = Color(0xFF57CE6B);

/// Фоновый градиент неба. Крайние цвета (верх/низ) совпадают с фоном движка в
/// игре (TapAwayGame: backgroundTop/backgroundBottom) — при их правке синхронно
/// менять и там, чтобы переход между экранами не «мигал» сменой фона.
const Color kSkyTop = Color(0xFF4C9BEF); // насыщенный верх
const Color kSkyBottom = Color(0xFFDDEFFF); // светлый низ

/// Звёзды: заработанная / пустая.
const Color kStarGold = Color(0xFFFFC93C);
const Color kStarEmpty = Color(0xFFBFD3E6);

/// Мягкая синяя тень карточек и кнопок.
const Color kSoftShadow = Color(0x552266AA);

/// Единый стиль системных панелей. Приложение рисуется edge-to-edge
/// (Android 15+): панели прозрачны и лежат поверх светлого градиента, поэтому
/// иконки — ТЁМНЫЕ (дефолтные светлые на таком фоне не видны). Оборачивать
/// каждый экран в AnnotatedRegion, а не разово SystemChrome — стиль не слетает
/// после закрытия листов/диалогов.
const SystemUiOverlayStyle kSystemUiStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark, // Android
  statusBarBrightness: Brightness.light, // iOS
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.dark,
  systemNavigationBarContrastEnforced: false,
);

/// Фон экранов-меню: многоступенчатый вертикальный градиент неба — насыщенный
/// вверху, мягко светлеющий к низу (богаче простого двухцветного).
BoxDecoration menuBackground() => const BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [kSkyTop, Color(0xFF6EB6FF), Color(0xFFB4DBFF), kSkyBottom],
    stops: [0.0, 0.30, 0.70, 1.0],
  ),
);

/// Белая полупрозрачная «пилюля» — базовый контейнер HUD и меню.
class Pill extends StatelessWidget {
  const Pill({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(color: kSoftShadow, blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: child,
    );
  }
}

/// Круглая белая кнопка с иконкой.
class RoundButton extends StatelessWidget {
  const RoundButton({super.key, required this.icon, required this.onTap});

  final IconData icon;

  /// null — кнопка недоступна (приглушена и не нажимается), напр. undo без ходов.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Material(
        color: Colors.white.withValues(alpha: 0.9),
        shape: const CircleBorder(),
        elevation: enabled ? 3 : 0,
        shadowColor: kSoftShadow,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Icon(icon, size: 24, color: kInk),
          ),
        ),
      ),
    );
  }
}

/// Ряд из трёх звёзд: [count] золотых, остальные — пустые контуры.
/// Крупный на экране победы (size 46), мелкий под уровнями на карте (size ~15).
class StarsRow extends StatelessWidget {
  const StarsRow({
    super.key,
    required this.count,
    this.size = 46,
    this.spacing = 3,
  });

  final int count;
  final double size;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: spacing),
            child: Icon(
              i < count ? Icons.star_rounded : Icons.star_outline_rounded,
              size: size,
              color: i < count ? kStarGold : kStarEmpty,
            ),
          ),
      ],
    );
  }
}
