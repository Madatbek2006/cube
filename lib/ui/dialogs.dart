import 'package:flutter/material.dart';

import 'style.dart';

/// ============================================================================
/// ШТОРКИ И ДИАЛОГИ — в стиле игры, а не системного Material
/// ============================================================================
///
/// Общий вид: светлая карточка с мягким градиентом «в небо», круглый
/// значок-медаль, заголовок цветом kInk и «кнопки-кубики» (GameButton).
/// Шторка выезжает снизу (showModalBottomSheet с прозрачным фоном — фон
/// рисуем сами), диалог появляется по центру «пружиной».

/// Фон карточек и шторок: белый, к низу — в голубизну неба.
const Gradient _kCardGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Colors.white, Color(0xFFEDF5FF)],
);

/// Затемнение под шторкой/диалогом — тёмно-синее, а не чёрное: сцена под ним
/// остаётся «небом», а не гаснет.
const Color _kScrim = Color(0x80102A47);

/// Шторка снизу: «ручка», шапка (значок-медаль + заголовок + закрыть) и
/// содержимое из [builder]. Future завершается при закрытии шторки.
///
/// [title] — функцией от контекста шторки, а не готовой строкой: язык можно
/// сменить прямо в открытых настройках, и заголовок обязан перевестись вместе
/// с содержимым.
Future<T?> showGameSheet<T>(
  BuildContext context, {
  required IconData icon,
  required String Function(BuildContext context) title,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    // isScrollControlled: без него лист ограничен высотой 9/16 экрана — в
    // ландшафте этого мало, и нижние кнопки обрезались. С ним лист тянется по
    // содержимому, а SingleChildScrollView страхует совсем низкие экраны.
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: _kScrim,
    builder: (ctx) => _GameSheet(icon: icon, title: title, child: builder(ctx)),
  );
}

class _GameSheet extends StatelessWidget {
  const _GameSheet({required this.icon, required this.title, required this.child});

  final IconData icon;
  final String Function(BuildContext context) title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: _kCardGradient,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: [BoxShadow(color: kSoftShadow, blurRadius: 24, offset: Offset(0, -4))],
      ),
      // Фон доходит до самого низа (под кнопки навигации), а содержимое —
      // над ними.
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC6D7EA),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  IconBadge(icon: icon, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title(context),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: kInk,
                      ),
                    ),
                  ),
                  RoundButton(
                    icon: Icons.close_rounded,
                    onTap: () => Navigator.maybePop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Карточка с медалью: значок [icon] наполовину выступает над верхним краем.
/// Общий вид диалогов и карточки победы.
class MedalCard extends StatelessWidget {
  const MedalCard({
    super.key,
    required this.icon,
    required this.child,
    this.palette = ButtonPalette.blue,
    this.medalSize = 76,
  });

  final IconData icon;
  final Widget child;
  final ButtonPalette palette;
  final double medalSize;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Container(
          margin: EdgeInsets.only(top: medalSize / 2),
          padding: EdgeInsets.fromLTRB(24, medalSize / 2 + 14, 24, 22),
          decoration: BoxDecoration(
            gradient: _kCardGradient,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const [
              BoxShadow(color: Color(0x662266AA), blurRadius: 32, offset: Offset(0, 14)),
            ],
          ),
          child: child,
        ),
        IconBadge(icon: icon, palette: palette, size: medalSize),
      ],
    );
  }
}

/// Диалог по центру: медаль [icon], заголовок, текст и ряд кнопок — обычно
/// одна-две GameButton, делят ширину поровну. Появляется «пружиной».
Future<T?> showGameDialog<T>(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
  required List<Widget> Function(BuildContext dialogContext) actions,
  ButtonPalette palette = ButtonPalette.blue,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: _kScrim,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (ctx, _, _) => _GameDialog(
      icon: icon,
      palette: palette,
      title: title,
      message: message,
      actions: actions(ctx),
    ),
    transitionBuilder: (_, animation, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.82, end: 1).animate(CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeInCubic,
        )),
        child: child,
      ),
    ),
  );
}

class _GameDialog extends StatelessWidget {
  const _GameDialog({
    required this.icon,
    required this.palette,
    required this.title,
    required this.message,
    required this.actions,
  });

  final IconData icon;
  final ButtonPalette palette;
  final String title;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    // Material-предок для текста: showGeneralDialog его не даёт.
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: MedalCard(
                icon: icon,
                palette: palette,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: kInk,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                        color: kInk.withValues(alpha: 0.72),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        for (var i = 0; i < actions.length; i++) ...[
                          if (i > 0) const SizedBox(width: 12),
                          Expanded(child: actions[i]),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
