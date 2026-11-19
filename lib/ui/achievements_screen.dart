import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../game/achievements.dart';
import '../game/stats.dart';
import '../l10n/l10n.dart';
import 'menu_page.dart';
import 'style.dart';

/// ============================================================================
/// ДОСТИЖЕНИЯ И СТАТИСТИКА
/// ============================================================================
///
/// Вверху — сводка игрока (плитки с числами), ниже — все достижения: открытые
/// цветные с галочкой, закрытые серые с полосой прогресса «сколько осталось».
/// Данные — свежий снимок Stats при открытии экрана.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  StatsSnapshot? _snap;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // Заодно отметить открытые: серия или звёзды могли дорасти вне победы
    // (например, после обновления игры) — «новое» тогда уже не покажем, но
    // запись об открытии будет честной.
    await Achievements.check();
    final snap = await Stats.snapshot();
    if (mounted) setState(() => _snap = snap);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final snap = _snap;
    final done = snap == null
        ? 0
        : kAchievements.where((a) => a.isDone(snap)).length;
    return MenuPage(
      title: l10n.achievementsTitle,
      icon: Icons.emoji_events_rounded,
      children: snap == null
          ? const []
          : [
              MenuSectionTitle(l10n.statsTitle),
              _StatsGrid(snap: snap),
              MenuSectionTitle(
                l10n.achievementsTitle,
                trailing: l10n.achCount(done, kAchievements.length),
              ),
              for (final a in kAchievements) ...[
                _AchievementTile(achievement: a, snap: snap),
                const SizedBox(height: 10),
              ],
            ],
    );
  }
}

// ── Сводка ───────────────────────────────────────────────────────────────────

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.snap});

  final StatsSnapshot snap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final n = NumberFormat.decimalPattern(Localizations.localeOf(context).toString());
    final tiles = [
      (Icons.flag_rounded, const Color(0xFF34A0F0), n.format(snap.levelsPassed), l10n.statLevels),
      (Icons.star_rounded, kStarGold, n.format(snap.totalStars), l10n.statStars),
      (
        Icons.gps_fixed_rounded,
        const Color(0xFFEE5A3E),
        '${(snap.perfectShare * 100).round()}%',
        l10n.statPerfect,
      ),
      (Icons.view_in_ar_rounded, const Color(0xFF7A6CF0), n.format(snap.cubes), l10n.statCubes),
      (
        Icons.local_fire_department_rounded,
        kStreakFlame,
        n.format(snap.bestStreak),
        l10n.statBestStreak,
      ),
      (Icons.calendar_today_rounded, const Color(0xFF44C25A), n.format(snap.dailyWins), l10n.statDaily),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 10.0;
        final cols = box.maxWidth >= 480 ? 3 : 2;
        final w = (box.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (icon, color, value, label) in tiles)
              SizedBox(
                width: w,
                child: MenuCard(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                value,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  color: kInk,
                                ),
                              ),
                            ),
                          ),
                          Icon(icon, size: 22, color: color),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        label,
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: kInk.withValues(alpha: 0.62),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ── Достижения ───────────────────────────────────────────────────────────────

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({required this.achievement, required this.snap});

  final Achievement achievement;
  final StatsSnapshot snap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final a = achievement;
    final done = a.isDone(snap);
    final value = a.valueOf(snap).clamp(0, a.target);
    final n = NumberFormat.decimalPattern(Localizations.localeOf(context).toString());
    final palette = achievementPalette(a);
    return MenuCard(
      child: Row(
        children: [
          IconBadge(
            icon: achievementIcon(a),
            palette: done ? palette : ButtonPalette.disabled,
            size: 48,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  achievementTitle(l10n, a),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: done ? kInk : kInk.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  achievementDescription(l10n, a),
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                    color: kInk.withValues(alpha: 0.62),
                  ),
                ),
                if (!done) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _Progress(value: value / a.target, color: palette.bottom),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${n.format(value)} / ${n.format(a.target)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: kInk.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (done) ...[
            const SizedBox(width: 8),
            const Icon(Icons.check_circle_rounded, size: 28, color: kAccentGreen),
          ],
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 8,
      decoration: BoxDecoration(
        color: const Color(0xFFE1EEFC),
        borderRadius: BorderRadius.circular(4),
      ),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: value.clamp(0.0, 1.0),
        heightFactor: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
  }
}

/// Плашка «Новое достижение» на карточке победы: значок + название первого
/// открытого и «и ещё N», если открылось несколько сразу.
class NewAchievementChip extends StatelessWidget {
  const NewAchievementChip({super.key, required this.achievements});

  final List<Achievement> achievements;

  static const Color _ink = Color(0xFF8A5A00);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final first = achievements.first;
    final more = achievements.length - 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1CC),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconBadge(icon: achievementIcon(first), palette: achievementPalette(first), size: 30),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.achNew,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                    letterSpacing: 0.3,
                  ),
                ),
                Text(
                  more > 0
                      ? '${achievementTitle(l10n, first)} ${l10n.achMore(more)}'
                      : achievementTitle(l10n, first),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Вид достижения: значок, цвет, тексты ─────────────────────────────────────

IconData achievementIcon(Achievement a) => switch (a.id) {
  'first_win' => Icons.flag_rounded,
  'levels_10' => Icons.directions_run_rounded,
  'levels_30' => Icons.extension_rounded,
  'levels_75' => Icons.workspace_premium_rounded,
  'levels_150' => Icons.emoji_events_rounded,
  'stars_100' => Icons.star_rounded,
  'stars_300' => Icons.auto_awesome_rounded,
  'perfect_10' => Icons.gps_fixed_rounded,
  'perfect_50' => Icons.center_focus_strong_rounded,
  'perfect_chapter' => Icons.military_tech_rounded,
  'cubes_1000' => Icons.view_in_ar_rounded,
  'cubes_10000' => Icons.apps_rounded,
  'no_hammer_25' => Icons.back_hand_rounded,
  _ => Icons.local_fire_department_rounded, // серия дней
};

ButtonPalette achievementPalette(Achievement a) => switch (a.kind) {
  AchievementKind.levels => ButtonPalette.blue,
  AchievementKind.stars => ButtonPalette.orange,
  AchievementKind.perfect || AchievementKind.perfectChapter => ButtonPalette.red,
  AchievementKind.cubes => ButtonPalette.purple,
  AchievementKind.noHammer => ButtonPalette.green,
  AchievementKind.streak => ButtonPalette.orange,
};

String achievementTitle(AppLocalizations l, Achievement a) => switch (a.id) {
  'first_win' => l.achFirstWin,
  'levels_10' => l.achLevels10,
  'levels_30' => l.achLevels30,
  'levels_75' => l.achLevels75,
  'levels_150' => l.achLevels150,
  'stars_100' => l.achStars100,
  'stars_300' => l.achStars300,
  'perfect_10' => l.achPerfect10,
  'perfect_50' => l.achPerfect50,
  'perfect_chapter' => l.achPerfectChapter,
  'cubes_1000' => l.achCubes1000,
  'cubes_10000' => l.achCubes10000,
  'no_hammer_25' => l.achNoHammer25,
  'streak_3' => l.achStreak3,
  'streak_7' => l.achStreak7,
  'streak_30' => l.achStreak30,
  _ => a.id,
};

String achievementDescription(AppLocalizations l, Achievement a) => switch (a.kind) {
  AchievementKind.levels => l.achDescLevels(a.target),
  AchievementKind.stars => l.achDescStars(a.target),
  AchievementKind.perfect => l.achDescPerfect(a.target),
  AchievementKind.perfectChapter => l.achDescPerfectChapter,
  AchievementKind.cubes => l.achDescCubes(a.target),
  AchievementKind.noHammer => l.achDescNoHammer(a.target),
  AchievementKind.streak => l.achDescStreak(a.target),
};
