import 'package:flutter/material.dart';

import '../game/app_update.dart';
import '../game/chapters.dart';
import '../game/daily.dart';
import '../game/music.dart';
import '../game/new_year.dart';
import '../game/progress.dart';
import '../game/skins.dart';
import '../l10n/l10n.dart';
import 'achievements_screen.dart';
import 'collection_screen.dart';
import 'game_screen.dart' show GameScreen, showGameSettings;
import 'level_map_screen.dart';
import 'menu_sky.dart';
import 'style.dart';
import 'update_ui.dart';
import 'weather_layer.dart';

/// ============================================================================
/// ГЛАВНЫЙ ЭКРАН (play screen): герой-кубик, «ИГРАТЬ», сводка прогресса
/// ============================================================================
///
/// Точка входа приложения. Большая кнопка «ИГРАТЬ» ведёт на карту уровней
/// (дорожку), под ней — «УРОВЕНЬ ДНЯ» (сразу в игру, минуя карту), сверху —
/// сумма звёзд и настройки. Прогресс перечитывается при каждом возврате сюда —
/// после игры уровень/звёзды/серия могли измениться.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _level = 1;
  int _totalStars = 0;

  /// Уровень дня на сегодня; null — ещё не прочитан (кнопку не показываем).
  DailyStatus? _daily;

  /// В коллекции открылось что-то, чего игрок ещё не видел (точка на кнопке).
  bool _newSkins = false;

  /// Идёт новогоднее событие (lib/game/new_year.dart): снег, зимняя музыка,
  /// праздничная кнопка дня.
  bool _event = false;
  bool _navigating = false; // защита от двойного push при быстрых тапах

  /// Окно «Вышло обновление» уже показывали в этом запуске.
  bool _updateOffered = false;

  @override
  void initState() {
    super.initState();
    AppUpdates.stage.addListener(_maybeOfferUpdate);
    _load();
  }

  @override
  void dispose() {
    AppUpdates.stage.removeListener(_maybeOfferUpdate);
    super.dispose();
  }

  /// Необязательное обновление предлагаем окном — раз за запуск и только
  /// когда игрок на главном экране (не посреди уровня). Ответ Play приходит
  /// позже первого кадра — отсюда слушатель; вернулся из игры — [_load].
  void _maybeOfferUpdate() {
    if (_updateOffered || !mounted) return;
    if (AppUpdates.stage.value != UpdateStage.available) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
    _updateOffered = true;
    showUpdateOffer(context);
  }

  Future<void> _load() async {
    final level = await Progress.currentLevel();
    final stars = await Progress.starsByLevel();
    final daily = await Daily.status();
    final seen = await Skins.seenCount();
    final festive = await Skins.festiveSolved();
    if (!mounted) return;
    setState(() {
      _level = level;
      _totalStars = stars.values.fold(0, (a, b) => a + b);
      _daily = daily;
      _event = NewYear.isEventDay(daily.today);
      _newSkins = unlockedSkinCount(_totalStars, festiveSolved: festive) > seen;
    });
    _maybeOfferUpdate();
    if (_event) {
      Music.play(kThemeWinter.id); // праздники — зимняя мелодия и в меню
      return;
    }
    // Мелодия мира, в котором игрок реально играет: если ворота текущей главы
    // ещё закрыты — предыдущей (то же правило, что у прогрева неба в main).
    final chapter = chapterForLevel(level);
    final playable = _totalStars < chapter.starsRequired && chapter.index > 0
        ? chapter.firstLevel - 1
        : level;
    Music.play(themeForLevel(playable).id);
  }

  /// Уровень дня — после обучения (см. [Daily.kUnlockLevel]).
  bool get _dailyOpen => _daily != null && _level >= Daily.kUnlockLevel;

  Future<void> _openDaily() async {
    if (_navigating) return;
    _navigating = true;
    // День берём в момент нажатия, а не из [_daily]: экран мог простоять
    // открытым за полночь — играть надо уже сегодняшнюю фигуру.
    final day = Daily.today();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => GameScreen.daily(day: day)),
    );
    _navigating = false;
    _load(); // серия могла вырасти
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

  /// Открыть вторичный экран меню (достижения, коллекция) и перечитать
  /// прогресс по возвращении: точка «новое» на коллекции гаснет.
  Future<void> _openPage(Widget page) async {
    if (_navigating) return;
    _navigating = true;
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));
    _navigating = false;
    _load();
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
        body: MenuSky(
          child: SafeArea(
            child: Stack(
              children: [
                // Погода по времени года (в новогоднее событие — снег).
                const Positioned.fill(child: SeasonalWeather()),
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
                        icon: Icons.emoji_events_rounded,
                        onTap: () => _openPage(const AchievementsScreen()),
                      ),
                      const SizedBox(width: 10),
                      _Dotted(
                        on: _newSkins,
                        child: RoundButton(
                          icon: Icons.palette_rounded,
                          onTap: () => _openPage(const CollectionScreen()),
                        ),
                      ),
                      const SizedBox(width: 10),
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
                                if (_dailyOpen) ...[
                                  const SizedBox(height: 14),
                                  _DailyButton(status: _daily!, festive: _event, onTap: _openDaily),
                                ],
                              ],
                            ),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // С кнопкой дня столбик выше — на низких экранах
                            // герой уступает ей место, а не налезает на шапку.
                            _Hero(size: _dailyOpen ? 260 : 300),
                            const _Title(),
                            SizedBox(height: _dailyOpen ? 28 : 36),
                            _PlayButton(level: _level, onTap: _play),
                            if (_dailyOpen) ...[
                              const SizedBox(height: 18),
                              _DailyButton(status: _daily!, festive: _event, onTap: _openDaily),
                            ],
                          ],
                        ),
                ),
                // Обновление качается / скачано: в портрете — внизу, в
                // ландшафте — сверху между звёздами и кнопками (внизу там
                // герой и «ИГРАТЬ»). Последним — поверх остального.
                Positioned(
                  left: isLandscape ? 120 : 0,
                  right: isLandscape ? 210 : 0,
                  top: isLandscape ? 6 : null,
                  bottom: isLandscape ? null : 14,
                  child: const Center(child: UpdateBanner()),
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
  Widget build(BuildContext context) => skyTitle(MenuSky.of(context));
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

/// «УРОВЕНЬ ДНЯ»: оранжевая «кнопка-кубик» с датой, пока сегодняшний не пройден;
/// белая с отметкой — когда пройден (переиграть можно, серию это не растит).
/// Справа — огонёк серии, если она есть.
class _DailyButton extends StatelessWidget {
  const _DailyButton({
    required this.status,
    required this.festive,
    required this.onTap,
  });

  final DailyStatus status;

  /// Новогоднее событие: красная кнопка со снежинкой и подписью «Новогодний».
  final bool festive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final done = status.done;
    final ink = done ? kInk : Colors.white;
    return GameButton(
      onTap: onTap,
      palette: done
          ? ButtonPalette.white
          : festive
              ? ButtonPalette.red
              : ButtonPalette.orange,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(18, 9, 14, 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            done
                ? Icons.event_available_rounded
                : festive
                    ? Icons.ac_unit_rounded
                    : Icons.calendar_today_rounded,
            size: 26,
          ),
          const SizedBox(width: 10),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.dailyBadge, style: const TextStyle(fontSize: 17)),
              Text(
                done
                    ? l10n.dailyDone
                    : festive
                        ? l10n.dailyFestiveDate(Daily.dateOf(status.today))
                        : l10n.dailyDate(Daily.dateOf(status.today)),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                  color: ink.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
          if (status.streak > 0) ...[
            const SizedBox(width: 12),
            StreakChip(text: '${status.streak}'),
          ],
        ],
      ),
    );
  }
}

/// Красная точка «новое» в углу кнопки.
class _Dotted extends StatelessWidget {
  const _Dotted({required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (on)
          Positioned(
            right: -1,
            top: -1,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: const Color(0xFFEE5A3E),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
              ),
            ),
          ),
      ],
    );
  }
}
