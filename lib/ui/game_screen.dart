import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:tiny3d/engine/engine_view.dart';

import '../game/achievements.dart' show Achievement;
import '../game/cube_visuals.dart' show kCubePalette;
import '../game/daily.dart';
import '../game/new_year.dart';
import '../game/progress.dart';
import '../game/reminders.dart';
import '../game/review.dart';
import '../game/settings.dart';
import '../game/tap_away_game.dart';
import '../game/time_of_day.dart';
import '../game/weather.dart';
import '../l10n/l10n.dart';
import 'achievements_screen.dart' show NewAchievementChip;
import 'dialogs.dart';
import 'style.dart';
import 'weather_layer.dart';

/// ============================================================================
/// ЭКРАН ИГРЫ: 3D-мир + Flutter-интерфейс поверх
/// ============================================================================
///
/// Engine3DView рисует кадр движка, а весь HUD (уровень, прогресс, кнопки,
/// экран победы) — обычные Flutter-виджеты в Stack. Связь одностороняя:
/// игра публикует состояние через ValueNotifier'ы, интерфейс подписывается.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.initialLevel}) : dailyDay = null;

  /// Уровень дня [day] (см. lib/game/daily.dart) — открывается с главного
  /// экрана, минуя карту.
  const GameScreen.daily({super.key, required int day})
    : initialLevel = 0,
      dailyDay = day;

  final int initialLevel;

  /// День головоломки; null — номерной уровень [initialLevel].
  final int? dailyDay;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final TapAwayGame game = widget.dailyDay == null
      ? TapAwayGame(initialLevel: widget.initialLevel)
      : TapAwayGame.daily(widget.dailyDay!);

  @override
  Widget build(BuildContext context) {
    // В ландшафте фигура вписана по МЕНЬШЕЙ стороне (высоте) и стоит по центру,
    // поэтому свободны левые/правые поля, а верх/низ фигуры — заняты. Портретные
    // панели (Row поверху + Row понизу) при повороте выглядели почти так же, как
    // в портрете. Поэтому в ландшафте — отдельная раскладка: вертикальные РЕЛЬСЫ
    // управления по бокам (в пустых полях), центр фигуры полностью открыт.
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    // Значки системных панелей — под небо этого часа: днём тёмные, в
    // сумерки и ночью светлые (см. skyUiStyle).
    return AnnotatedRegion(
      value: skyUiStyle(DayLook.current().uiSky),
      child: Scaffold(
        // Движок рисует кадр на весь экран, HUD — поверх в Stack. (Раньше здесь был
        // Column [Expanded(Stack), BottomBanner]; рекламный баннер убран —
        // feat: remove ads — осталась чистая раскладка на весь экран.)
        body: Stack(
          fit: StackFit.expand,
          children: [
            Engine3DView(engine: game),
            SafeArea(
              // Все стороны включены: на Android 15+ приложение рисуется
              // edge-to-edge ПОД системными панелями, поэтому HUD надо отодвинуть
              // от статус-бара (верх), кнопок навигации (низ) и боковых вырезов
              // камеры/чёлки в ландшафте (лево/право) — иначе панели налезают на
              // угловые кластеры HUD. (Прежний bottom:false был из-за баннера,
              // занимавшего низ; баннера больше нет.)
              child: Padding(
                // В ландшафте отступы меньше — рельсы жмутся к самым краям.
                padding: EdgeInsets.symmetric(
                  horizontal: isLandscape ? 6 : 14,
                  vertical: isLandscape ? 6 : 10,
                ),
                child: isLandscape
                    ? _LandscapeHud(game: game)
                    : Column(
                        children: [
                          _TopBar(game: game),
                          const Spacer(),
                          _BottomHud(game: game),
                        ],
                      ),
              ),
            ),
            _WinOverlay(game: game),
          ],
        ),
      ),
    );
  }
}

// ── Верхняя панель: кнопки + этажом ниже «уровень + прогресс» ────────────────
//
// Два этажа: в один ряд с кнопками пилюля «УРОВЕНЬ N» на узких экранах
// сжималась FittedBox'ом до нечитаемости. Теперь ряд кнопок сверху, а пилюля с
// прогресс-баром — по центру под ним. Бустеры (отмена, молоток) живут внизу.

class _TopBar extends StatelessWidget {
  const _TopBar({required this.game});

  final TapAwayGame game;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            // Назад — на карту уровней (экран игры всегда открыт поверх неё).
            RoundButton(
              icon: Icons.arrow_back_rounded,
              onTap: () => Navigator.maybePop(context),
            ),
            const SizedBox(width: 10),
            RoundButton(icon: Icons.refresh_rounded, onTap: game.restartLevel),
            // Отмена переехала вниз, к молотку: это такой же расходуемый бустер
            // со счётчиком, а не постоянная кнопка навигации.
            const Spacer(),
            RoundButton(
              icon: Icons.settings_rounded,
              onTap: () => showGameSettings(context, game: game),
            ),
            const SizedBox(width: 10),
            _RemainingPill(game: game),
          ],
        ),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: Column(
            children: [
              _LevelPill(game: game),
              const SizedBox(height: 8),
              _ProgressBar(game: game),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Ландшафтный HUD: вертикальные боковые рельсы ─────────────────────────────
//
// В ландшафте фигура вписана по высоте и занимает центр, а слева/справа —
// пустые поля. Туда и уводим всё управление вертикальными рельсами: слева —
// назад/рестарт/настройки, справа — зум +/− и бустеры. По центру лишь узкий
// блок «уровень + прогресс» сверху, счётчик кубиков в углу и (непопадаемая,
// IgnorePointer) подсказка снизу. Весь вертикальный центр фигуры открыт для
// вращения и тапов. Рельсы смещены чуть ниже центра — под большие пальцы при
// двуручном хвате. Все элементы переиспользованы из портрета без рестайла.

class _LandscapeHud extends StatelessWidget {
  const _LandscapeHud({required this.game});

  final TapAwayGame game;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Верх-лево: счётчик оставшихся кубиков (он же индикатор прогресса —
        // видно, сколько кубиков ещё на доске).
        Align(
          alignment: Alignment.topLeft,
          child: _RemainingPill(game: game),
        ),
        // Верх-право: номер уровня. Прогресс-бар в ландшафте убран — на невысоких
        // экранах центральный блок «уровень + прогресс» налезал на верх фигуры.
        // Теперь оба угла заняты компактными пилюлями, а верх фигуры свободен.
        Align(
          alignment: Alignment.topRight,
          child: _LevelPill(game: game),
        ),
        // Левый рельс: назад / рестарт / отмена / настройки — в пустом левом поле.
        Align(
          alignment: const Alignment(-1, 0.3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RoundButton(
                icon: Icons.arrow_back_rounded,
                onTap: () => Navigator.maybePop(context),
              ),
              const SizedBox(height: 12),
              RoundButton(
                icon: Icons.refresh_rounded,
                onTap: game.restartLevel,
              ),
              const SizedBox(height: 12),
              RoundButton(
                icon: Icons.settings_rounded,
                onTap: () => showGameSettings(context, game: game),
              ),
            ],
          ),
        ),
        // Правый рельс: зум +/− и молоток — в пустом правом поле.
        Align(
          alignment: const Alignment(1, 0.3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _ZoomControls(game: game),
              const SizedBox(height: 14),
              _UndoButton(game: game),
              const SizedBox(height: 10),
              _HammerButton(game: game),
            ],
          ),
        ),
        // Низ-центр: подсказка/баннер режима удара (IgnorePointer внутри).
        Align(
          alignment: Alignment.bottomCenter,
          child: _HintOrBanner(game: game),
        ),
      ],
    );
  }
}

// ── Пилюли верхней панели (общие для портрета и ландшафта) ────────────────────

class _LevelPill extends StatelessWidget {
  const _LevelPill({required this.game});

  final TapAwayGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: game.level,
      // FittedBox: на узких экранах пилюля зажата между кнопками верхнего
      // ряда, и без него «УРОВЕНЬ N» переносился на 2-3 строки. Одна строка
      // + автоусадка размера шрифта.
      builder: (context, level, _) => Pill(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            game.isDaily
                ? NewYear.isEventDay(game.dailyDay!)
                    ? context.l10n.dailyBadgeFestive
                    : context.l10n.dailyBadge
                : context.l10n.levelBadge(level),
            maxLines: 1,
            softWrap: false,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1E4E79),
              letterSpacing: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _RemainingPill extends StatelessWidget {
  const _RemainingPill({required this.game});

  final TapAwayGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: game.remaining,
      builder: (_, left, _) => Pill(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.view_in_ar_rounded,
              size: 20,
              color: Color(0xFF1E4E79),
            ),
            const SizedBox(width: 5),
            Text(
              '$left',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1E4E79),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.game});

  final TapAwayGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: game.remaining,
      builder: (_, left, _) {
        final total = game.total.value;
        final progress = total == 0 ? 1.0 : 1 - left / total;
        return Container(
          height: 14,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(9),
          ),
          clipBehavior: Clip.antiAlias,
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              widthFactor: progress.clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF57CE6B), Color(0xFF2FD6C3)],
                  ),
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ── Нижняя панель: подсказка/баннер режима удара + кнопка-молоток ─────────────

class _BottomHud extends StatelessWidget {
  const _BottomHud({required this.game});

  final TapAwayGame game;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _HintOrBanner(game: game),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _ZoomControls(game: game),
            const Spacer(),
            // Два бустера в одном ряду: отмена и молоток. FittedBox — на узких
            // экранах пара кнопок с зумом слева иначе не влезала бы в ряд.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _UndoButton(game: game),
                    const SizedBox(width: 10),
                    _HammerButton(game: game),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Кнопки зума (＋/−) — удобно рассмотреть крупные уровни. Щипок двумя пальцами
/// тоже работает; кнопки дают точный шаг и подсказывают, что зум есть.
class _ZoomControls extends StatelessWidget {
  const _ZoomControls({required this.game});

  final TapAwayGame game;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RoundButton(icon: Icons.add_rounded, onTap: () => game.zoomBy(0.82)),
        const SizedBox(height: 10),
        RoundButton(icon: Icons.remove_rounded, onTap: () => game.zoomBy(1.22)),
      ],
    );
  }
}

/// Показывает баннер «выбери кубик для удара» в режиме молотка, иначе — обучающую
/// подсказку на первом уровне (и ничего в остальных случаях).
class _HintOrBanner extends StatelessWidget {
  const _HintOrBanner({required this.game});

  final TapAwayGame game;

  @override
  Widget build(BuildContext context) {
    // IgnorePointer обязателен: скрытая через Opacity(0) подсказка иначе
    // продолжает перехватывать тапы, и кубики под ней не реагируют.
    return IgnorePointer(
      child: ListenableBuilder(
        listenable: Listenable.merge([game.taps, game.level, game.hammerArmed]),
        builder: (context, _) {
          if (game.hammerArmed.value) {
            return Pill(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.gavel_rounded, size: 20, color: Color(0xFFE8730C)),
                  const SizedBox(width: 8),
                  // Flexible: длинный перевод на узком экране переносится,
                  // а не вылезает за пилюлю.
                  Flexible(
                    child: Text(
                      context.l10n.hammerHint,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFE8730C),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }
          final showTutorial = game.level.value == 1 && game.taps.value == 0;
          return AnimatedOpacity(
            duration: const Duration(milliseconds: 400),
            opacity: showTutorial ? 1 : 0,
            child: Pill(
              child: Text(
                context.l10n.tutorial,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1E4E79),
                  height: 1.35,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Кнопка-бустер: значок бустера + счётчик оставшихся зарядов. Одна форма на
/// молоток и отмену — они стоят рядом и обязаны читаться как пара однотипных
/// расходников; различает их цвет значка [badge]. [armed] зажигает кнопку
/// (режим молотка ждёт выбора кубика), [enabled] гасит её, когда заряды
/// кончились или применять бустер не к чему.
class _BoosterButton extends StatelessWidget {
  const _BoosterButton({
    required this.icon,
    required this.badge,
    required this.count,
    required this.enabled,
    required this.onTap,
    this.armed = false,
  });

  final IconData icon;
  final ButtonPalette badge;
  final int count;
  final bool enabled;
  final bool armed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GameButton(
      onTap: enabled ? onTap : null,
      palette: armed ? ButtonPalette.orange : ButtonPalette.white,
      glow: armed ? const Color(0xAAFF9F2E) : null,
      radius: 24,
      depth: 4,
      padding: const EdgeInsets.fromLTRB(7, 7, 15, 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconBadge(
            icon: icon,
            palette: !enabled
                ? ButtonPalette.disabled
                : armed
                    ? ButtonPalette.white
                    : badge,
            size: 36,
          ),
          const SizedBox(width: 8),
          Text('×$count', style: const TextStyle(fontSize: 18)),
        ],
      ),
    );
  }
}

/// Бустер «молоток»: разбивает любой кубик мимо стрелки. При нуле молотков —
/// приглушён и не нажимается.
class _HammerButton extends StatelessWidget {
  const _HammerButton({required this.game});

  final TapAwayGame game;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([game.hammers, game.hammerArmed]),
      builder: (_, _) => _BoosterButton(
        icon: Icons.gavel_rounded,
        badge: ButtonPalette.orange,
        count: game.hammers.value,
        enabled: game.hammers.value > 0,
        armed: game.hammerArmed.value,
        onTap: game.toggleHammer,
      ),
    );
  }
}

/// Бустер «отмена»: возвращает ровно на ОДИН ход назад и тратит заряд. Гаснет,
/// когда зарядов не осталось или отменять нечего — ход ещё не сделан либо
/// прошлый уже отменён (canUndo считает и то, и другое).
class _UndoButton extends StatelessWidget {
  const _UndoButton({required this.game});

  final TapAwayGame game;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([game.undos, game.canUndo]),
      builder: (_, _) => _BoosterButton(
        icon: Icons.undo_rounded,
        badge: ButtonPalette.blue,
        count: game.undos.value,
        enabled: game.canUndo.value,
        onTap: game.undo,
      ),
    );
  }
}

// ── Экран победы с конфетти ──────────────────────────────────────────────────

class _WinOverlay extends StatelessWidget {
  const _WinOverlay({required this.game});

  final TapAwayGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: game.won,
      builder: (_, won, _) {
        if (!won) return const SizedBox.shrink();
        return _WinContent(game: game);
      },
    );
  }
}

class _WinContent extends StatefulWidget {
  const _WinContent({required this.game});

  final TapAwayGame game;

  @override
  State<_WinContent> createState() => _WinContentState();
}

class _WinContentState extends State<_WinContent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat();
  final List<_ConfettiParticle> _particles = _ConfettiParticle.burst(
    math.Random(),
    90,
  );

  @override
  void initState() {
    super.initState();
    // Удачный момент попросить оценку — после 3★ (см. ReviewPrompt). С паузой:
    // сначала игрок видит свои звёзды, потом системное окно. Таймер ставим,
    // только если момент подходит, — лишних таймеров в тестах не плодим.
    final game = widget.game;
    if (!game.isDaily &&
        ReviewPrompt.isGoodMoment(level: game.level.value, stars: game.stars.value)) {
      Future<void>.delayed(const Duration(milliseconds: 1600), () {
        if (!mounted) return;
        ReviewPrompt.afterWin(level: game.level.value, stars: game.stars.value);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Лёгкое затемнение, чтобы карточка читалась.
        Container(color: Colors.black.withValues(alpha: 0.35)),
        IgnorePointer(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (_, _) => CustomPaint(
              painter: _ConfettiPainter(_particles, _controller.value),
            ),
          ),
        ),
        // Карточка победы — единственный HUD-элемент вне корневого SafeArea
        // (скрим и конфетти под ней намеренно полноэкранные). Даём ей свой
        // SafeArea, чтобы кнопка «ДАЛЬШЕ» не уходила под кнопки навигации на
        // низких ландшафтных экранах; SingleChildScrollView страхует от
        // переполнения по высоте при крупном системном шрифте.
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
              child: _PopIn(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: MedalCard(
                    icon: Icons.celebration_rounded,
                    palette: ButtonPalette.orange,
                    medalSize: 84,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ValueListenableBuilder<int>(
                          valueListenable: widget.game.stars,
                          builder: (_, s, _) => _PopStars(count: s),
                        ),
                        const SizedBox(height: 12),
                        ValueListenableBuilder<int>(
                          valueListenable: widget.game.level,
                          builder: (context, level, _) => Text(
                            widget.game.isDaily
                                ? context.l10n.dailyComplete
                                : context.l10n.levelComplete(level),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: kInk,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ValueListenableBuilder<int>(
                          valueListenable: widget.game.taps,
                          builder: (context, taps, _) => _InfoChip(
                            icon: Icons.touch_app_rounded,
                            text: context.l10n.tapsCount(taps),
                          ),
                        ),
                        // Уровень дня: серия. Считается асинхронно (prefs) —
                        // плашка появляется, как только число готово.
                        if (widget.game.isDaily)
                          ValueListenableBuilder<int>(
                            valueListenable: widget.game.dailyStreak,
                            builder: (context, streak, _) => streak <= 0
                                ? const SizedBox.shrink()
                                : Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: _PopIn(
                                      child: StreakChip(
                                        text: context.l10n.dailyStreak(streak),
                                      ),
                                    ),
                                  ),
                          ),
                        // Напоминания ещё не выбирали — предложить здесь: игрок
                        // только что прошёл день, просьба к месту. Кнопка
                        // спрашивает системное разрешение и исчезает после выбора.
                        if (widget.game.isDaily && Reminders.supported)
                          ValueListenableBuilder<bool?>(
                            valueListenable: Settings.reminders,
                            builder: (context, on, _) => on != null
                                ? const SizedBox.shrink()
                                : Padding(
                                    padding: const EdgeInsets.only(top: 10),
                                    child: _PopIn(
                                      child: GameButton(
                                        onTap: () => Reminders.setEnabled(true),
                                        palette: ButtonPalette.white,
                                        radius: 18,
                                        depth: 4,
                                        padding: const EdgeInsets.fromLTRB(14, 8, 16, 8),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.notifications_active_rounded,
                                              size: 20,
                                              color: kStreakFlame,
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                context.l10n.remindTomorrow,
                                                style: const TextStyle(fontSize: 15),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                        // Открытые этой победой достижения — тоже асинхронно
                        // (после статистики и звёзд).
                        ValueListenableBuilder<List<Achievement>>(
                          valueListenable: widget.game.newAchievements,
                          builder: (context, fresh, _) => fresh.isEmpty
                              ? const SizedBox.shrink()
                              : Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: _PopIn(
                                    child: NewAchievementChip(achievements: fresh),
                                  ),
                                ),
                        ),
                        const SizedBox(height: 22),
                        // FittedBox: на узких экранах ряд из двух кнопок шире
                        // карточки — мягко ужимаем.
                        if (widget.game.isDaily)
                          // У уровня дня «дальше» нет — назад в меню, завтра
                          // будет новый.
                          GameButton(
                            onTap: () => Navigator.maybePop(context),
                            palette: ButtonPalette.green,
                            padding: const EdgeInsets.fromLTRB(28, 12, 22, 12),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  context.l10n.done,
                                  style: const TextStyle(fontSize: 19),
                                ),
                                const SizedBox(width: 6),
                                const Icon(Icons.check_rounded, size: 28),
                              ],
                            ),
                          )
                        else
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // На карту уровней: скрим оверлея перекрывает HUD
                                // (и кнопку «назад» в нём) — выход прямо с карточки.
                                RoundButton(
                                  icon: Icons.map_rounded,
                                  onTap: () => Navigator.maybePop(context),
                                ),
                                const SizedBox(width: 12),
                                // Следующий уровень открывает новую главу, а звёзд
                                // на её «ворота» не хватает: игра всё равно
                                // откажется его грузить (TapAwayGame.nextLevel
                                // перепроверяет порог в момент нажатия), поэтому
                                // кнопка честно ведёт на карту — там видно и главу,
                                // и сколько звёзд собрать.
                                ValueListenableBuilder<bool>(
                                  valueListenable: widget.game.nextGated,
                                  builder: (ctx, gated, _) => GameButton(
                                    onTap: gated
                                        ? () => Navigator.maybePop(ctx)
                                        : widget.game.nextLevel,
                                    palette: gated
                                        ? ButtonPalette.orange
                                        : ButtonPalette.green,
                                    padding: const EdgeInsets.fromLTRB(26, 12, 18, 12),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          gated
                                              ? ctx.l10n.toGate
                                              : ctx.l10n.nextLevel,
                                          style: const TextStyle(fontSize: 19),
                                        ),
                                        const SizedBox(width: 6),
                                        Icon(
                                          gated
                                              ? Icons.lock_rounded
                                              : Icons.play_arrow_rounded,
                                          size: 28,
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
      ],
    );
  }
}

/// Появление «пружиной»: из 80% размера с лёгким перелётом и проявлением.
class _PopIn extends StatelessWidget {
  const _PopIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (_, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.8 + 0.2 * t, child: child),
      ),
      child: child,
    );
  }
}

/// Звёзды победы: выскакивают по очереди с упругим отскоком, средняя — крупнее
/// и выше, заработанные — золотые со свечением.
class _PopStars extends StatefulWidget {
  const _PopStars({required this.count});

  final int count;

  @override
  State<_PopStars> createState() => _PopStarsState();
}

class _PopStarsState extends State<_PopStars> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, _) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Transform.translate(
                offset: Offset(0, i == 1 ? -8 : 0),
                child: Transform.scale(
                  scale: Curves.elasticOut.transform(
                    Interval(0.1 + i * 0.18, 0.6 + i * 0.18).transform(_controller.value),
                  ),
                  child: Icon(
                    Icons.star_rounded,
                    size: i == 1 ? 60 : 48,
                    color: i < widget.count ? kStarGold : kStarEmpty,
                    shadows: i < widget.count
                        ? const [Shadow(color: Color(0x99FFB300), blurRadius: 14)]
                        : null,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Небольшая плашка-факт под заголовком (иконка + текст).
class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ink = kInk.withValues(alpha: 0.7);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFE1EEFC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: ink),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ink),
          ),
        ],
      ),
    );
  }
}

// ── Конфетти ──────────────────────────────────────────────────────────────────

class _ConfettiParticle {
  _ConfettiParticle(
    this.x,
    this.speed,
    this.phase,
    this.size,
    this.color,
    this.spin,
    this.drift,
  );

  final double x; // стартовая доля ширины экрана
  final double speed; // доли высоты экрана в секунду
  final double phase; // смещение по времени, чтобы падали вразнобой
  final double size;
  final Color color;
  final double spin; // обороты в секунду
  final double drift; // горизонтальное покачивание

  static List<_ConfettiParticle> burst(math.Random rng, int count) => [
    for (var i = 0; i < count; i++)
      _ConfettiParticle(
        rng.nextDouble(),
        0.25 + rng.nextDouble() * 0.45,
        rng.nextDouble(),
        6 + rng.nextDouble() * 8,
        kCubePalette[rng.nextInt(kCubePalette.length)],
        (rng.nextDouble() - 0.5) * 6,
        (rng.nextDouble() - 0.5) * 0.15,
      ),
  ];
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.particles, this.t);

  final List<_ConfettiParticle> particles;
  final double t; // 0..1, зациклено

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in particles) {
      final progress = (t + p.phase) % 1.0;
      final y = progress / p.speed;
      if (y > 1.3) continue; // эта частица в текущем цикле уже упала
      final dx =
          (p.x + math.sin(progress * math.pi * 4) * p.drift) * size.width;
      final dy = y * size.height - 40;
      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(progress * p.spin * math.pi * 2);
      paint.color = p.color;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 0.62,
          ),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) => oldDelegate.t != t;
}

// ── Настройки (звук / вибрация / язык / сброс прогресса) ──────────────────────

/// Шторка настроек. [game] опционален: с главного экрана настройка открывается
/// без запущенной партии — тогда сброс прогресса чистит только SharedPreferences
/// (Progress.reset), а из игры — ещё и перезапускает текущий уровень.
/// Future завершается при закрытии шторки — вызывающий экран может перечитать
/// прогресс (главный экран после «Сбросить прогресс» иначе показывал бы
/// устаревшие уровень/звёзды).
Future<void> showGameSettings(BuildContext context, {TapAwayGame? game}) {
  return showGameSheet<void>(
    context,
    icon: Icons.settings_rounded,
    title: (ctx) => ctx.l10n.settingsTitle,
    builder: (ctx) => _SettingsBody(game: game),
  );
}

/// Содержимое шторки настроек — отдельным виджетом: строки читаются в ЕГО
/// build, и смена языка (карточка «Язык» ниже) пересобирает его на месте.
class _SettingsBody extends StatelessWidget {
  const _SettingsBody({required this.game});

  final TapAwayGame? game;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder<bool>(
          valueListenable: Settings.sound,
          builder: (_, on, _) => _SettingTile(
            icon: on ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            palette: ButtonPalette.blue,
            title: l10n.sound,
            value: on,
            onChanged: Settings.setSound,
          ),
        ),
        const SizedBox(height: 10),
        ValueListenableBuilder<bool>(
          valueListenable: Settings.music,
          builder: (_, on, _) => _SettingTile(
            icon: on ? Icons.music_note_rounded : Icons.music_off_rounded,
            palette: ButtonPalette.green,
            title: l10n.music,
            value: on,
            onChanged: Settings.setMusic,
          ),
        ),
        const SizedBox(height: 10),
        ValueListenableBuilder<bool>(
          valueListenable: Settings.haptics,
          builder: (_, on, _) => _SettingTile(
            icon: Icons.vibration_rounded,
            palette: ButtonPalette.purple,
            title: l10n.haptics,
            value: on,
            onChanged: Settings.setHaptics,
          ),
        ),
        const SizedBox(height: 10),
        ValueListenableBuilder<bool>(
          valueListenable: Settings.weather,
          builder: (_, on, _) => _SettingTile(
            icon: on
                ? weatherIcon(Weathers.of(Daily.today()))
                : Icons.cloud_off_rounded,
            palette: ButtonPalette.blue,
            title: l10n.weather,
            value: on,
            onChanged: Settings.setWeather,
          ),
        ),
        if (Reminders.supported) ...[
          const SizedBox(height: 10),
          ValueListenableBuilder<bool?>(
            valueListenable: Settings.reminders,
            builder: (_, on, _) => _SettingTile(
              icon: on == true
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_off_rounded,
              palette: ButtonPalette.orange,
              title: l10n.reminders,
              value: on == true,
              onChanged: Reminders.setEnabled,
            ),
          ),
        ],
        const SizedBox(height: 10),
        const _LanguageTile(),
        const SizedBox(height: 22),
        GameButton(
          palette: ButtonPalette.whiteDanger,
          onTap: () => _confirmReset(context, game),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.restart_alt_rounded, size: 22),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  l10n.resetProgress,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Карточка «Язык»: шапка как у [_SettingTile], под ней — три кнопки-кубика
/// с самоназваниями языков. Выбранный — зелёный (как включённый переключатель).
/// Подсвечивается язык, на котором интерфейс СЕЙЧАС (системный или
/// закреплённый), — нажатие закрепляет выбор (Settings.setLanguage).
class _LanguageTile extends StatelessWidget {
  const _LanguageTile();

  @override
  Widget build(BuildContext context) {
    final current = Localizations.localeOf(context).languageCode;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Color(0x2E2266AA), blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBadge(
                icon: Icons.translate_rounded,
                palette: ButtonPalette.orange,
                size: 42,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  context.l10n.language,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: kInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final (i, (code, name)) in kLanguages.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: GameButton(
                    palette: code == current
                        ? ButtonPalette.green
                        : ButtonPalette.white,
                    radius: 14,
                    depth: 4,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                    onTap: code == current ? () {} : () => Settings.setLanguage(code),
                    // FittedBox: «Oʻzbekcha» на узком экране ужимается, а не
                    // переносится посреди слова.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        name,
                        maxLines: 1,
                        style: const TextStyle(fontSize: 15, letterSpacing: 0.3),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Строка настройки — карточка: цветной значок, название, переключатель.
/// Тап по всей строке тоже переключает.
class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.palette,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final ButtonPalette palette;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(color: Color(0x2E2266AA), blurRadius: 12, offset: Offset(0, 4)),
          ],
        ),
        child: Row(
          children: [
            IconBadge(icon: icon, palette: palette, size: 42),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: kInk,
                ),
              ),
            ),
            GameSwitch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

void _confirmReset(BuildContext sheetCtx, TapAwayGame? game) {
  final l10n = sheetCtx.l10n;
  showGameDialog<void>(
    sheetCtx,
    icon: Icons.restart_alt_rounded,
    palette: ButtonPalette.red,
    title: l10n.resetTitle,
    message: l10n.resetMessage,
    actions: (dCtx) => [
      GameButton(
        palette: ButtonPalette.white,
        padding: const EdgeInsets.symmetric(vertical: 14),
        onTap: () => Navigator.pop(dCtx),
        child: _DialogLabel(l10n.cancel),
      ),
      GameButton(
        palette: ButtonPalette.red,
        padding: const EdgeInsets.symmetric(vertical: 14),
        onTap: () async {
          // Из игры игра сама чистит prefs и перезапускается с 1-го уровня;
          // с главного экрана достаточно стереть сохранённый прогресс.
          // ВАЖНО: сначала await сброса, потом закрытие — иначе главный
          // экран перечитает prefs посреди удаления ключей (future листа
          // завершается на pop) и покажет смесь старого/нового прогресса.
          await (game?.resetProgress() ?? Progress.reset());
          Reminders.reschedule(); // уровень дня снова закрыт — звать некуда
          if (!dCtx.mounted || !sheetCtx.mounted) return;
          Navigator.pop(dCtx); // закрыть диалог
          Navigator.pop(sheetCtx); // закрыть шторку настроек
        },
        child: _DialogLabel(l10n.reset),
      ),
    ],
  );
}

/// Подпись кнопки диалога: в одну строку, длинный перевод («BEKOR QILISH»)
/// ужимается под ширину кнопки, а не ломается на две.
class _DialogLabel extends StatelessWidget {
  const _DialogLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, maxLines: 1, style: const TextStyle(fontSize: 16)),
  );
}
