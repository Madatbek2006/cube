import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback, SystemUiOverlayStyle;

import '../game/settings.dart';
import '../game/time_of_day.dart';

/// ============================================================================
/// ОБЩИЙ СТИЛЬ ИНТЕРФЕЙСА — палитра, системные панели, мелкие виджеты
/// ============================================================================
///
/// Один источник для всех экранов (игра, главный, карта уровней), чтобы меню
/// выглядели «как игра»: те же цвета, те же пилюли и «кнопки-кубики».

/// Основной тёмно-синий текста и иконок.
const Color kInk = Color(0xFF1E4E79);

/// Зелёный акцент действий («ИГРАТЬ», «ДАЛЬШЕ»).
const Color kAccentGreen = Color(0xFF57CE6B);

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

/// Системные панели над небом [sky]: на тёмном (сумерки, ночь) значки
/// светлые, на дневном — тёмные, как [kSystemUiStyle].
SystemUiOverlayStyle skyUiStyle(UiSky sky) => kSystemUiStyle.copyWith(
  statusBarIconBrightness: sky.darkTop ? Brightness.light : Brightness.dark,
  statusBarBrightness: sky.darkTop ? Brightness.dark : Brightness.light,
  systemNavigationBarIconBrightness: sky.low.computeLuminance() < 0.2
      ? Brightness.light
      : Brightness.dark,
);

/// Фон экранов-меню: градиент неба ЭТОГО часа (lib/game/time_of_day.dart) —
/// днём голубой, на закате розово-оранжевый, ночью тёмно-синий. Те же цвета,
/// что у фона игры, — переход между экранами не «мигает». Живой фон со
/// звёздами и сменой по часам — MenuSky (lib/ui/menu_sky.dart).
BoxDecoration menuBackground([UiSky? sky]) {
  final s = sky ?? DayLook.current().uiSky;
  return BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [s.top, s.mid, s.low],
      stops: const [0.0, 0.55, 1.0],
    ),
  );
}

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

/// Лёгкий «щелчок» под пальцем — если игрок не выключил вибрацию.
void _tick() {
  if (Settings.haptics.value) HapticFeedback.selectionClick();
}

/// Окраска «кнопки-кубика»: лицо — градиент [top]→[bottom], бортик-толщина под
/// ним — [edge], подпись и иконка — [ink]. Оттенки из палитры кубиков, чтобы
/// кнопки выглядели частью игры, а не системным Material.
class ButtonPalette {
  const ButtonPalette(this.top, this.bottom, this.edge, this.ink);

  final Color top, bottom, edge, ink;

  static const green = ButtonPalette(
    Color(0xFF74E184), Color(0xFF44C25A), Color(0xFF2C9442), Colors.white);
  static const orange = ButtonPalette(
    Color(0xFFFFBF5E), Color(0xFFFF962C), Color(0xFFD06D10), Colors.white);
  static const red = ButtonPalette(
    Color(0xFFFF8E74), Color(0xFFEE5A3E), Color(0xFFBF3F27), Colors.white);
  static const blue = ButtonPalette(
    Color(0xFF72CCFF), Color(0xFF34A0F0), Color(0xFF1F78C8), Colors.white);
  static const purple = ButtonPalette(
    Color(0xFFA996FF), Color(0xFF7A6CF0), Color(0xFF5848C9), Colors.white);
  static const white = ButtonPalette(
    Colors.white, Color(0xFFE8F2FF), Color(0xFFB4CDEA), kInk);

  /// Белая с красной подписью — опасное, но второстепенное действие.
  static const whiteDanger = ButtonPalette(
    Colors.white, Color(0xFFFFEFEA), Color(0xFFF0BBAE), Color(0xFFE0533A));

  /// Недоступная кнопка: приглушённая и без нажатия.
  static const disabled = ButtonPalette(
    Color(0xFFEFF3F8), Color(0xFFDDE5EE), Color(0xFFBDC9D6), Color(0xFF93A6BA));
}

/// «Кнопка-кубик»: выпуклое лицо с бликом стоит на бортике-толщине и при
/// нажатии проседает на него — ощущается физической, как кубики в игре.
/// [onTap] null — кнопка недоступна. [circle] — круглая (под иконку), иначе
/// скруглённый прямоугольник [radius]. [glow] — ореол (включённый бустер).
class GameButton extends StatefulWidget {
  const GameButton({
    super.key,
    required this.onTap,
    required this.child,
    this.palette = ButtonPalette.green,
    this.radius = 20,
    this.depth = 5,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
    this.circle = false,
    this.glow,
  });

  final VoidCallback? onTap;
  final Widget child;
  final ButtonPalette palette;
  final double radius;
  final double depth;
  final EdgeInsetsGeometry padding;
  final bool circle;
  final Color? glow;

  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> {
  bool _down = false;

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final p = enabled ? widget.palette : ButtonPalette.disabled;
    final d = widget.depth;
    final ShapeBorder shape = widget.circle
        ? const CircleBorder()
        : RoundedRectangleBorder(borderRadius: BorderRadius.circular(widget.radius));
    // Блик — светлая полоса по верхней половине лица.
    final ShapeBorder glossShape = widget.circle
        ? const StadiumBorder()
        : RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(widget.radius - 3));
    final onColor = p.ink == Colors.white;

    final face = DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.top, p.bottom],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Padding(
                padding: EdgeInsets.all(widget.circle ? 5 : 3),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: FractionallySizedBox(
                    heightFactor: 0.48,
                    widthFactor: 1,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: glossShape,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: onColor ? 0.45 : 0.8),
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: widget.padding,
            child: IconTheme.merge(
              data: IconThemeData(color: p.ink),
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  color: p.ink,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.1,
                  // На цветной кнопке подпись «вдавлена» тенью цвета бортика.
                  shadows: onColor
                      ? [Shadow(color: p.edge.withValues(alpha: 0.7), offset: const Offset(0, 1.5))]
                      : null,
                ),
                child: widget.child,
              ),
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _press(true) : null,
        onTapUp: enabled ? (_) => _press(false) : null,
        onTapCancel: enabled ? () => _press(false) : null,
        onTap: enabled
            ? () {
                _tick();
                widget.onTap!();
              }
            : null,
        child: Padding(
          // Место под бортик: он выглядывает из-под лица на [d] вниз.
          padding: EdgeInsets.only(bottom: d),
          // passthrough: растянутая кнопка (Expanded, stretch) растягивает и
          // лицо, а не только бортик под ним.
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.passthrough,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: d,
                bottom: -d,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: shape,
                    color: p.edge,
                    shadows: [
                      BoxShadow(
                        color: kSoftShadow,
                        blurRadius: _down ? 6 : 10,
                        offset: const Offset(0, 3),
                      ),
                      if (widget.glow != null)
                        BoxShadow(color: widget.glow!, blurRadius: 18, spreadRadius: 2),
                    ],
                  ),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 70),
                curve: Curves.easeOut,
                transform: Matrix4.translationValues(0, _down ? d * 0.8 : 0, 0),
                child: face,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Круглая «кнопка-кубик» с иконкой — навигация и зум в HUD и меню.
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.palette = ButtonPalette.white,
  });

  final IconData icon;

  /// null — кнопка недоступна (приглушена и не нажимается).
  final VoidCallback? onTap;
  final ButtonPalette palette;

  @override
  Widget build(BuildContext context) {
    return GameButton(
      onTap: onTap,
      palette: palette,
      circle: true,
      depth: 4,
      padding: const EdgeInsets.all(11),
      child: Icon(icon, size: 24),
    );
  }
}

/// Круглый значок-медаль: белая окантовка, градиент палитры, иконка цвета
/// подписи палитры. Шапки шторок, строки настроек, медали над карточками.
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    this.palette = ButtonPalette.blue,
    this.size = 44,
  });

  final IconData icon;
  final ButtonPalette palette;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.top, palette.bottom],
        ),
        border: Border.all(color: Colors.white, width: (size * 0.07).clamp(2.0, 6.0)),
        boxShadow: [
          BoxShadow(
            color: palette.edge.withValues(alpha: 0.45),
            blurRadius: size * 0.3,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: Icon(icon, color: palette.ink, size: size * 0.5),
    );
  }
}

/// Переключатель в стиле игры: дорожка-«пилюля» (зелёная — включено) и белый
/// кругляш с галочкой/крестиком, переезжающий с анимацией.
class GameSwitch extends StatelessWidget {
  const GameSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    const on = ButtonPalette.green;
    return Semantics(
      toggled: value,
      child: GestureDetector(
        onTap: () {
          _tick();
          onChanged(!value);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          width: 60,
          height: 34,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: value
                  ? [on.bottom, on.top]
                  : const [Color(0xFFC9D5E3), Color(0xFFDCE5EF)],
            ),
            border: Border.all(
              color: value ? on.edge.withValues(alpha: 0.35) : const Color(0x22000000),
            ),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [
                  BoxShadow(color: Color(0x40000000), blurRadius: 4, offset: Offset(0, 2)),
                ],
              ),
              child: Icon(
                value ? Icons.check_rounded : Icons.close_rounded,
                size: 16,
                color: value ? on.bottom : const Color(0xFF9FB0C4),
              ),
            ),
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

/// Огонёк серии дней (уровень дня) — тёплый оранжевый, как «горящая» серия.
const Color kStreakFlame = Color(0xFFFF7A1A);

/// Голубой снежинки — значки новогоднего события.
const Color kSnowBlue = Color(0xFF4DB6F0);

/// Плашка серии дней подряд: огонёк + [text] («3 дня подряд» на карточке
/// победы, просто число на кнопке главного экрана). Та же форма, что у плашки
/// «Тапов: N», но в тёплых тонах — серия читается наградой, а не статистикой.
class StreakChip extends StatelessWidget {
  const StreakChip({super.key, required this.text});

  final String text;

  static const Color _ink = Color(0xFFC2560C);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 4, 12, 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEBD9),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.local_fire_department_rounded,
            size: 18,
            color: kStreakFlame,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: _ink,
              letterSpacing: 0,
              shadows: [],
            ),
          ),
        ],
      ),
    );
  }
}
