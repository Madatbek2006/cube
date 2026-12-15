import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/cube_visuals.dart' show kCubePalette, paintCubeFace;
import '../game/daily.dart';
import '../game/new_year.dart';
import '../game/progress.dart';
import '../game/skins.dart';
import '../l10n/l10n.dart';
import 'menu_page.dart';
import 'style.dart';

/// ============================================================================
/// КОЛЛЕКЦИЯ — скины за накопленные звёзды
/// ============================================================================
///
/// Три раздела (кубики, стрелки, вылет), в каждом — карточки с превью.
/// Открытый скин выбирается тапом (зелёная рамка и галочка), закрытый
/// показывает замок и порог звёзд. Звёзды не тратятся — см. lib/game/skins.dart.
/// Превью граней рисует тот же код, что печёт атлас кубиков (paintCubeFace).
class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key});

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  int? _stars;

  /// Пройдено новогодних уровней дня (скин события, см. [SkinItem.festive]).
  int _festive = 0;

  /// Идёт ли новогоднее событие: закрытый скин события виден только в его дни.
  final bool _event = NewYear.isEventDay(Daily.today());

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final byLevel = await Progress.starsByLevel();
    final stars = byLevel.values.fold(0, (a, b) => a + b);
    final festive = await Skins.festiveSolved();
    // Заглянул — значит, новинки увидены: точка на кнопке главного гаснет.
    await Skins.markSeen(unlockedSkinCount(stars, festiveSolved: festive));
    if (mounted) {
      setState(() {
        _stars = stars;
        _festive = festive;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stars = _stars;
    return MenuPage(
      title: l10n.collectionTitle,
      icon: Icons.palette_rounded,
      trailing: stars == null ? null : _StarsPill(stars: stars),
      children: stars == null
          ? const []
          : [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
                child: Text(
                  _event
                      ? '${l10n.collectionHint} ${l10n.collectionFestiveHint}'
                      : l10n.collectionHint,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: kInk.withValues(alpha: 0.75),
                  ),
                ),
              ),
              for (final category in SkinCategory.values) ...[
                MenuSectionTitle(_categoryTitle(l10n, category)),
                _SkinGrid(
                  items: [
                    for (final s in kSkins)
                      if (s.category == category &&
                          (!s.isFestive ||
                              _event ||
                              s.isUnlocked(stars, festiveSolved: _festive)))
                        s,
                  ],
                  stars: stars,
                  festive: _festive,
                  onSelect: (item) async {
                    await Skins.select(item);
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ],
    );
  }
}

String _categoryTitle(AppLocalizations l, SkinCategory c) => switch (c) {
  SkinCategory.cube => l.skinCubes,
  SkinCategory.arrow => l.skinArrows,
  SkinCategory.shards => l.skinShards,
};

String _skinName(AppLocalizations l, SkinItem s) => switch (s.category) {
  SkinCategory.cube => switch (CubeStyle.values[s.index]) {
    CubeStyle.classic => l.skinCubeClassic,
    CubeStyle.pastel => l.skinCubePastel,
    CubeStyle.neon => l.skinCubeNeon,
    CubeStyle.jelly => l.skinCubeJelly,
    CubeStyle.frost => l.skinCubeFrost,
  },
  SkinCategory.arrow => switch (ArrowStyle.values[s.index]) {
    ArrowStyle.classic => l.skinArrowClassic,
    ArrowStyle.chevron => l.skinArrowChevron,
    ArrowStyle.triangle => l.skinArrowTriangle,
    ArrowStyle.feather => l.skinArrowFeather,
  },
  SkinCategory.shards => switch (ShardStyle.values[s.index]) {
    ShardStyle.classic => l.skinShardsClassic,
    ShardStyle.gold => l.skinShardsGold,
    ShardStyle.sparkle => l.skinShardsSparkle,
    ShardStyle.confetti => l.skinShardsConfetti,
  },
};

class _StarsPill extends StatelessWidget {
  const _StarsPill({required this.stars});

  final int stars;

  @override
  Widget build(BuildContext context) {
    return Pill(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, size: 22, color: kStarGold),
          const SizedBox(width: 5),
          Text(
            '$stars',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: kInk,
            ),
          ),
        ],
      ),
    );
  }
}

class _SkinGrid extends StatelessWidget {
  const _SkinGrid({
    required this.items,
    required this.stars,
    required this.festive,
    required this.onSelect,
  });

  final List<SkinItem> items;
  final int stars;
  final int festive;
  final ValueChanged<SkinItem> onSelect;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 10.0;
        final cols = box.maxWidth >= 480 ? 4 : 2;
        final w = (box.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in items)
              SizedBox(
                width: w,
                child: _SkinCard(
                  item: item,
                  festive: festive,
                  unlocked: item.isUnlocked(stars, festiveSolved: festive),
                  selected: Skins.isSelected(item),
                  onTap: () => onSelect(item),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SkinCard extends StatelessWidget {
  const _SkinCard({
    required this.item,
    required this.festive,
    required this.unlocked,
    required this.selected,
    required this.onTap,
  });

  final SkinItem item;

  /// Пройдено новогодних дней — прогресс скина события.
  final int festive;
  final bool unlocked;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      button: unlocked,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: unlocked && !selected ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? kAccentGreen : Colors.transparent,
              width: 3,
            ),
            boxShadow: const [
              BoxShadow(color: Color(0x2E2266AA), blurRadius: 12, offset: Offset(0, 4)),
            ],
          ),
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(
                      opacity: unlocked ? 1 : 0.35,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: CustomPaint(painter: _SkinPreview(item)),
                      ),
                    ),
                    if (!unlocked)
                      Center(
                        child: Icon(
                          Icons.lock_rounded,
                          size: 34,
                          color: kInk.withValues(alpha: 0.7),
                        ),
                      ),
                    if (selected)
                      const Align(
                        alignment: Alignment.topRight,
                        child: Icon(
                          Icons.check_circle_rounded,
                          size: 28,
                          color: kAccentGreen,
                          shadows: [Shadow(color: Colors.white, blurRadius: 6)],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _skinName(l10n, item),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: kInk,
                ),
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 18,
                child: unlocked
                    ? Text(
                        selected ? l10n.skinSelected : '',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: kAccentGreen,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          item.isFestive
                              ? const Icon(Icons.ac_unit_rounded, size: 15, color: kSnowBlue)
                              : const Icon(Icons.star_rounded, size: 16, color: kStarGold),
                          const SizedBox(width: 2),
                          Text(
                            item.isFestive ? '$festive / ${item.festive}' : '${item.stars}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: kInk.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Превью скина. Кубики и стрелки — настоящая грань из кода атласа (кубик
/// показан с текущей стрелкой, стрелка — на текущем кубике, чтобы видно было
/// сочетание). Вылет — россыпь крошек в цветах скина.
class _SkinPreview extends CustomPainter {
  _SkinPreview(this.item);

  final SkinItem item;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    switch (item.category) {
      case SkinCategory.cube:
        _sky(canvas, rect);
        paintCubeFace(
          canvas,
          rect.deflate(size.width * 0.12),
          kCubePalette[4],
          style: CubeStyle.values[item.index],
          arrow: Skins.arrow.value,
        );
      case SkinCategory.arrow:
        _sky(canvas, rect);
        paintCubeFace(
          canvas,
          rect.deflate(size.width * 0.12),
          kCubePalette[1],
          style: Skins.cube.value,
          arrow: ArrowStyle.values[item.index],
        );
      case SkinCategory.shards:
        _burst(canvas, rect, ShardStyle.values[item.index]);
    }
  }

  void _sky(Canvas canvas, Rect rect) {
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFDDEFFF), Color(0xFFBFDCF7)],
        ).createShader(rect),
    );
  }

  void _burst(Canvas canvas, Rect rect, ShardStyle style) {
    // Ночное небо — на нём видны и светлые искры, и золото.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3A5A9C), Color(0xFF27407A)],
        ).createShader(rect),
    );
    final rng = math.Random(7 + style.index);
    final c = rect.center;
    final n = style == ShardStyle.sparkle ? 22 : 15;
    for (var i = 0; i < n; i++) {
      final a = rng.nextDouble() * math.pi * 2;
      final r = rect.width * (0.12 + rng.nextDouble() * 0.3);
      final p = c + Offset(math.cos(a) * r, math.sin(a) * r * 0.85);
      final color = switch (style) {
        ShardStyle.classic => kCubePalette[3],
        ShardStyle.gold => i % 3 == 0 ? const Color(0xFFFFF0B3) : const Color(0xFFFFC93C),
        ShardStyle.sparkle => i.isEven ? Colors.white : const Color(0xFFFFF0B3),
        ShardStyle.confetti => kCubePalette[rng.nextInt(kCubePalette.length)],
      };
      final s = rect.width *
          (style == ShardStyle.sparkle ? 0.025 + rng.nextDouble() * 0.025 : 0.045 + rng.nextDouble() * 0.04);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(rng.nextDouble() * math.pi);
      final paint = Paint()..color = color;
      if (style == ShardStyle.sparkle) {
        // Искра — светящаяся точка с ореолом.
        canvas.drawCircle(
          Offset.zero,
          s * 2.2,
          Paint()
            ..color = color.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        );
        canvas.drawCircle(Offset.zero, s, paint);
      } else if (style == ShardStyle.confetti) {
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: s * 2.6, height: s * 0.9), paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: s * 2, height: s * 2),
            Radius.circular(s * 0.35),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SkinPreview old) => true; // дёшево; меняется выбор соседней категории
}
