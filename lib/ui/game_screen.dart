import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:tiny3d/engine/engine_view.dart';

import '../game/cube_visuals.dart' show kCubePalette;
import '../game/settings.dart';
import '../game/tap_away_game.dart';

/// ============================================================================
/// ЭКРАН ИГРЫ: 3D-мир + Flutter-интерфейс поверх
/// ============================================================================
///
/// Engine3DView рисует кадр движка, а весь HUD (уровень, прогресс, кнопки,
/// экран победы) — обычные Flutter-виджеты в Stack. Связь одностороняя:
/// игра публикует состояние через ValueNotifier'ы, интерфейс подписывается.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.initialLevel});

  final int initialLevel;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final TapAwayGame game = TapAwayGame(initialLevel: widget.initialLevel);

  @override
  Widget build(BuildContext context) {
    // В ландшафте фигура вписана по МЕНЬШЕЙ стороне (высоте) и стоит по центру,
    // поэтому свободны левые/правые поля, а верх/низ фигуры — заняты. Портретные
    // панели (Row поверху + Row понизу) при повороте выглядели почти так же, как
    // в портрете. Поэтому в ландшафте — отдельная раскладка: вертикальные РЕЛЬСЫ
    // управления по бокам (в пустых полях), центр фигуры полностью открыт.
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return Scaffold(
      // Игра занимает всё пространство над рекламным баннером; баннер прижат
      // к низу (на web/desktop схлопывается в ноль, на мобиле резервирует высоту).
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Engine3DView(engine: game),
                SafeArea(
                  bottom:
                      false, // низ отдаём баннеру, чтобы не задваивать отступ
                  // left/right/top по умолчанию true → в ландшафте боковые вырезы
                  // (камера/челка сбоку) не перекрывают угловые кластеры HUD.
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
        ],
      ),
    );
  }
}

// ── Верхняя панель: рестарт, уровень + прогресс, счётчик кубиков ─────────────

class _TopBar extends StatelessWidget {
  const _TopBar({required this.game});

  final TapAwayGame game;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _RoundButton(icon: Icons.refresh_rounded, onTap: game.restartLevel),
        const SizedBox(width: 10),
        // Undo — активна, только когда есть что отменять.
        ValueListenableBuilder<bool>(
          valueListenable: game.canUndo,
          builder: (_, can, _) => _RoundButton(
            icon: Icons.undo_rounded,
            onTap: can ? game.undo : null,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            children: [
              _LevelPill(game: game),
              const SizedBox(height: 8),
              _ProgressBar(game: game),
            ],
          ),
        ),
        const SizedBox(width: 10),
        _RoundButton(
          icon: Icons.settings_rounded,
          onTap: () => showGameSettings(context, game),
        ),
        const SizedBox(width: 10),
        _RemainingPill(game: game),
      ],
    );
  }
}

// ── Ландшафтный HUD: вертикальные боковые рельсы ─────────────────────────────
//
// В ландшафте фигура вписана по высоте и занимает центр, а слева/справа —
// пустые поля. Туда и уводим всё управление вертикальными рельсами: слева —
// рестарт/отмена/настройки, справа — зум +/− и молоток. По центру лишь узкий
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
        // Левый рельс: рестарт / отмена / настройки — в пустом левом поле.
        Align(
          alignment: const Alignment(-1, 0.3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _RoundButton(
                icon: Icons.refresh_rounded,
                onTap: game.restartLevel,
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<bool>(
                valueListenable: game.canUndo,
                builder: (_, can, _) => _RoundButton(
                  icon: Icons.undo_rounded,
                  onTap: can ? game.undo : null,
                ),
              ),
              const SizedBox(height: 12),
              _RoundButton(
                icon: Icons.settings_rounded,
                onTap: () => showGameSettings(context, game),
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
      builder: (_, level, _) => _Pill(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'УРОВЕНЬ $level',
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
      builder: (_, left, _) => _Pill(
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
            _HammerButton(game: game),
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
        _RoundButton(icon: Icons.add_rounded, onTap: () => game.zoomBy(0.82)),
        const SizedBox(height: 10),
        _RoundButton(
          icon: Icons.remove_rounded,
          onTap: () => game.zoomBy(1.22),
        ),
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
        builder: (_, _) {
          if (game.hammerArmed.value) {
            return const _Pill(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.gavel_rounded, size: 20, color: Color(0xFFE8730C)),
                  SizedBox(width: 8),
                  Text(
                    'Выбери кубик, чтобы разбить',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFE8730C),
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
            child: const _Pill(
              child: Text(
                'Тапай по кубикам — они вылетают по стрелке.\nВодú пальцем, чтобы крутить фигуру',
                textAlign: TextAlign.center,
                style: TextStyle(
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

/// Кнопка бустера «молоток»: иконка, счётчик оставшихся ударов, подсветка в
/// активном режиме. При нуле молотков — приглушена и не нажимается.
class _HammerButton extends StatelessWidget {
  const _HammerButton({required this.game});

  final TapAwayGame game;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([game.hammers, game.hammerArmed]),
      builder: (_, _) {
        final count = game.hammers.value;
        final armed = game.hammerArmed.value;
        final enabled = count > 0;
        final bg = armed
            ? const Color(0xFFFF9F2E)
            : Colors.white.withValues(alpha: enabled ? 0.92 : 0.55);
        final fg = armed
            ? Colors.white
            : const Color(0xFF1E4E79).withValues(alpha: enabled ? 1 : 0.4);
        return Opacity(
          opacity: enabled ? 1 : 0.75,
          child: Material(
            color: bg,
            borderRadius: BorderRadius.circular(24),
            elevation: armed ? 6 : 3,
            shadowColor: const Color(0x552266AA),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: enabled ? game.toggleHammer : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.gavel_rounded, size: 24, color: fg),
                    const SizedBox(width: 8),
                    Text(
                      '×$count',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: fg,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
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
        Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 36),
            padding: const EdgeInsets.fromLTRB(28, 26, 28, 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x552266AA),
                  blurRadius: 30,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.celebration_rounded,
                  size: 44,
                  color: Color(0xFFFF9F2E),
                ),
                const SizedBox(height: 10),
                ValueListenableBuilder<int>(
                  valueListenable: widget.game.stars,
                  builder: (_, s, _) => _StarsRow(count: s),
                ),
                const SizedBox(height: 12),
                ValueListenableBuilder<int>(
                  valueListenable: widget.game.level,
                  builder: (_, level, _) => Text(
                    'Уровень $level пройден!',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1E4E79),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                ValueListenableBuilder<int>(
                  valueListenable: widget.game.taps,
                  builder: (_, taps, _) => Text(
                    'Тапов: $taps',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E4E79).withValues(alpha: 0.6),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: widget.game.nextLevel,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF57CE6B),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 40,
                      vertical: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'ДАЛЬШЕ',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                      SizedBox(width: 6),
                      Icon(Icons.play_arrow_rounded, size: 26),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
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

// ── Мелкие переиспользуемые виджеты ──────────────────────────────────────────

class _Pill extends StatelessWidget {
  const _Pill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x332266AA),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onTap});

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
        shadowColor: const Color(0x552266AA),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Icon(icon, size: 24, color: const Color(0xFF1E4E79)),
          ),
        ),
      ),
    );
  }
}

// ── Звёзды за уровень (экран победы) ─────────────────────────────────────────

class _StarsRow extends StatelessWidget {
  const _StarsRow({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Icon(
              i < count ? Icons.star_rounded : Icons.star_outline_rounded,
              size: 46,
              color: i < count
                  ? const Color(0xFFFFC93C)
                  : const Color(0xFFBFD3E6),
            ),
          ),
      ],
    );
  }
}

// ── Настройки (звук / вибрация / сброс прогресса) ────────────────────────────

void showGameSettings(BuildContext context, TapAwayGame game) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: Text(
                'Настройки',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E4E79),
                ),
              ),
            ),
            const SizedBox(height: 4),
            ValueListenableBuilder<bool>(
              valueListenable: Settings.sound,
              builder: (_, on, _) => SwitchListTile(
                secondary: const Icon(Icons.volume_up_rounded),
                title: const Text('Звук'),
                value: on,
                onChanged: Settings.setSound,
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: Settings.haptics,
              builder: (_, on, _) => SwitchListTile(
                secondary: const Icon(Icons.vibration_rounded),
                title: const Text('Вибрация'),
                value: on,
                onChanged: Settings.setHaptics,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFE85C39),
                side: const BorderSide(color: Color(0x55E85C39)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Сбросить прогресс'),
              onPressed: () => _confirmReset(ctx, game),
            ),
          ],
        ),
      ),
    ),
  );
}

void _confirmReset(BuildContext sheetCtx, TapAwayGame game) {
  showDialog<void>(
    context: sheetCtx,
    builder: (dCtx) => AlertDialog(
      title: const Text('Сбросить прогресс?'),
      content: const Text(
        'Уровень вернётся к 1-му, звёзды и текущая партия сотрутся.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dCtx),
          child: const Text('Отмена'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFE85C39),
          ),
          onPressed: () {
            game.resetProgress();
            Navigator.pop(dCtx); // закрыть диалог
            Navigator.pop(sheetCtx); // закрыть лист настроек
          },
          child: const Text('Сбросить'),
        ),
      ],
    ),
  );
}
