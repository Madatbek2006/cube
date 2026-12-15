import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemNavigator;

import '../game/app_update.dart';
import '../l10n/l10n.dart';
import 'dialogs.dart';
import 'menu_sky.dart';
import 'style.dart';

/// ============================================================================
/// ОБНОВЛЕНИЕ ИГРЫ — окно, плашка и экран-заглушка (см. lib/game/app_update.dart)
/// ============================================================================

/// Окно «Вышло обновление» [Позже] [Обновить]. «Позже» (и тап мимо окна)
/// откладывает эту версию на [AppUpdates.kSnoozeDays] дней.
Future<void> showUpdateOffer(BuildContext context) async {
  final l10n = context.l10n;
  final go = await showGameDialog<bool>(
    context,
    icon: Icons.system_update_rounded,
    palette: ButtonPalette.green,
    title: l10n.updateTitle,
    message: l10n.updateMessage,
    actions: (dCtx) => [
      GameButton(
        palette: ButtonPalette.white,
        padding: const EdgeInsets.symmetric(vertical: 14),
        onTap: () => Navigator.pop(dCtx, false),
        child: _Label(l10n.updateLater),
      ),
      GameButton(
        palette: ButtonPalette.green,
        padding: const EdgeInsets.symmetric(vertical: 14),
        onTap: () => Navigator.pop(dCtx, true),
        child: _Label(l10n.updateNow),
      ),
    ],
  );
  if (go == true) {
    await AppUpdates.startOptional();
  } else {
    await AppUpdates.snooze();
  }
}

/// Плашка на главном экране, пока Play качает обновление и когда скачано
/// («Перезапустить»). В остальных состояниях пусто.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UpdateStage>(
      valueListenable: AppUpdates.stage,
      builder: (context, stage, _) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SizeTransition(sizeFactor: a, child: child),
        ),
        child: switch (stage) {
          UpdateStage.downloading => const _BannerCard(
            key: ValueKey('downloading'),
            ready: false,
          ),
          UpdateStage.ready => const _BannerCard(
            key: ValueKey('ready'),
            ready: true,
          ),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({super.key, required this.ready});

  final bool ready;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 14),
        padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [
            BoxShadow(color: kSoftShadow, blurRadius: 16, offset: Offset(0, 6)),
          ],
        ),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: ready
                  ? const IconBadge(
                      icon: Icons.download_done_rounded,
                      palette: ButtonPalette.green,
                      size: 44,
                    )
                  : const Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(
                        strokeWidth: 4,
                        color: kAccentGreen,
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ready ? l10n.updateReady : l10n.updateDownloading,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: kInk,
                    ),
                  ),
                  Text(
                    ready ? l10n.updateReadyHint : l10n.updateDownloadingHint,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: kInk.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
            if (ready) ...[
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: GameButton(
                  palette: ButtonPalette.green,
                  radius: 16,
                  depth: 4,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  onTap: AppUpdates.install,
                  child: _Label(l10n.updateRestart, size: 14),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Корневой навигатор приложения (MaterialApp.navigatorKey): экран
/// обязательного обновления встаёт в нём поверх всех экранов.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// Следит за [AppUpdates.stage] и, пока обновление обязательное, держит
/// поверх ВСЕЙ игры отдельный экран-заглушку (своим маршрутом в корневом
/// навигаторе, а не слоем над ним: так системное «Назад» достаётся заглушке
/// и закрывает игру, а не листает невидимые экраны под ней). Ставится в
/// MaterialApp.builder.
class UpdateGate extends StatefulWidget {
  const UpdateGate({super.key, required this.child});

  final Widget child;

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> {
  Route<void>? _route;

  @override
  void initState() {
    super.initState();
    AppUpdates.stage.addListener(_sync);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void dispose() {
    AppUpdates.stage.removeListener(_sync);
    super.dispose();
  }

  void _sync() {
    if (!mounted) return;
    final nav = appNavigatorKey.currentState;
    if (nav == null) {
      // Навигатор ещё не построен — на следующем кадре.
      WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
      return;
    }
    final required = AppUpdates.stage.value == UpdateStage.required;
    if (required && _route == null) {
      final route = PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (_, _, _) => const _RequiredScreen(),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      );
      _route = route;
      nav.push(route);
    } else if (!required && _route != null) {
      final route = _route!;
      _route = null;
      if (route.isActive) nav.removeRoute(route);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _RequiredScreen extends StatelessWidget {
  const _RequiredScreen();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // «Назад» не уводит с заглушки, а закрывает игру.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) SystemNavigator.pop();
      },
      child: AnnotatedRegion(
        value: kSystemUiStyle,
        child: Material(
          type: MaterialType.transparency,
          child: MenuSky(
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 16,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(
                          'assets/icon/foreground.png',
                          width: 170,
                          height: 170,
                        ),
                        MedalCard(
                          icon: Icons.system_update_rounded,
                          palette: ButtonPalette.green,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                l10n.updateRequiredTitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w900,
                                  color: kInk,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                l10n.updateRequiredMessage,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  height: 1.35,
                                  color: kInk.withValues(alpha: 0.72),
                                ),
                              ),
                              const SizedBox(height: 22),
                              SizedBox(
                                width: double.infinity,
                                child: GameButton(
                                  palette: ButtonPalette.green,
                                  radius: 22,
                                  depth: 6,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 15,
                                  ),
                                  onTap: AppUpdates.startRequired,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.system_update_rounded,
                                        size: 26,
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: _Label(l10n.updateNow, size: 19),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Подпись кнопки в одну строку: длинный перевод ужимается, а не ломается.
class _Label extends StatelessWidget {
  const _Label(this.text, {this.size = 16});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, maxLines: 1, style: TextStyle(fontSize: size)),
  );
}
