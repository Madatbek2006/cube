import 'package:flutter/material.dart';

import 'style.dart';

/// ============================================================================
/// СТРАНИЦА МЕНЮ — каркас вторичных экранов (достижения, коллекция)
/// ============================================================================
///
/// Небо-фон главного экрана, шапка «назад + заголовок-пилюля» и прокручиваемое
/// содержимое шириной не больше [maxWidth] по центру — на планшете и в
/// ландшафте карточки не растягиваются во весь экран. Шапка под системными
/// панелями (SafeArea), низ списка — тоже.
class MenuPage extends StatelessWidget {
  const MenuPage({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.trailing,
    this.maxWidth = 560,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  /// Справа в шапке (например, сумма звёзд).
  final Widget? trailing;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      value: kSystemUiStyle,
      child: Scaffold(
        body: Container(
          decoration: menuBackground(),
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                  child: Row(
                    children: [
                      RoundButton(
                        icon: Icons.arrow_back_rounded,
                        onTap: () => Navigator.maybePop(context),
                      ),
                      const SizedBox(width: 12),
                      // Expanded + Align: пилюля по размеру текста, но может
                      // занять всё место до [trailing] (Flexible + Spacer
                      // делили бы его пополам и резали заголовок).
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Pill(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(icon, size: 22, color: kInk),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: kInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        ),
                      ),
                      if (trailing != null) ...[
                        const SizedBox(width: 10),
                        trailing!,
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final side = ((box.maxWidth - maxWidth) / 2).clamp(14.0, double.infinity);
                      return ListView(
                        padding: EdgeInsets.fromLTRB(side, 8, side, 24),
                        children: children,
                      );
                    },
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

/// Заголовок раздела на странице меню: крупный текст и (необязательно) справа
/// мелкая сводка — «5 из 16».
class MenuSectionTitle extends StatelessWidget {
  const MenuSectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    const shadow = [Shadow(color: Colors.white54, offset: Offset(0, 1.5))];
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w900,
                color: kInk,
                shadows: shadow,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: kInk.withValues(alpha: 0.7),
              ),
            ),
        ],
      ),
    );
  }
}

/// Белая карточка меню — тот же вид, что у строк настроек.
class MenuCard extends StatelessWidget {
  const MenuCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(12, 12, 14, 12),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Color(0x2E2266AA), blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: child,
    );
  }
}
