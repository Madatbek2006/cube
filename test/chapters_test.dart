import 'package:cube/game/chapters.dart';
import 'package:cube/game/level_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('главы и звёздные ворота', () {
    test('уровни раскладываются по главам по 15', () {
      expect(chapterForLevel(1).index, 0);
      expect(chapterForLevel(15).index, 0);
      expect(chapterForLevel(16).index, 1);
      expect(chapterForLevel(30).index, 1);
      expect(chapterForLevel(31).index, 2);
      expect(chapterForLevel(90).index, 5);
      expect(chapterForLevel(91).index, 6); // за таблицей — темы по кругу
      expect(chapterForLevel(91).theme, kThemeDay);
    });

    test('первая глава открыта, пороги ворот строго растут', () {
      expect(kChapters.first.starsRequired, 0);
      for (var i = 1; i < 12; i++) {
        expect(
          starsRequiredForChapter(i),
          greaterThan(starsRequiredForChapter(i - 1)),
          reason: 'ворота главы $i должны быть дороже предыдущих',
        );
      }
    });

    test('ворота достижимы: порог не выше 3★ за все уровни до главы', () {
      // До входа в главу i пройдено i*15 уровней — максимум звёзд i*15*3.
      for (var i = 1; i < 12; i++) {
        expect(
          starsRequiredForChapter(i),
          lessThanOrEqualTo(i * kLevelsPerChapter * 3),
          reason: 'ворота главы $i недостижимы даже с идеальными 3★',
        );
      }
    });

    test('у каждой темы палитра из 8 цветов и свой ассет неба', () {
      final assets = <String>{};
      for (final ch in kChapters) {
        expect(ch.theme.palette.length, 8);
        expect(assets.add(ch.theme.skyAsset), isTrue,
            reason: 'ассет неба не должен повторяться между темами');
      }
    });

    test('ворота: первая глава всегда открыта, вторая — только с порога', () {
      // Правило одно на всю игру: по нему карта запирает кружки, а экран
      // победы решает, вести ли «дальше» на уровень или к воротам.
      expect(isLevelUnlockedByStars(1, 0), isTrue);
      expect(isLevelUnlockedByStars(15, 0), isTrue);

      final gate = kChapters[1].starsRequired;
      expect(isLevelUnlockedByStars(16, gate - 1), isFalse);
      expect(isLevelUnlockedByStars(16, gate), isTrue);
      // Ворота запирают ВСЮ главу, а не только её первый уровень — иначе с
      // карты можно было бы зайти в закрытую главу со второго кружка.
      expect(isLevelUnlockedByStars(30, gate - 1), isFalse);
      expect(isLevelUnlockedByStars(30, gate), isTrue);
    });

    test('границы глав: firstLevel/lastLevel стыкуются без дыр', () {
      for (final ch in kChapters) {
        expect(ch.lastLevel - ch.firstLevel + 1, kLevelsPerChapter);
        expect(chapterForLevel(ch.firstLevel).index, ch.index);
        expect(chapterForLevel(ch.lastLevel).index, ch.index);
      }
    });
  });

  group('генератор с формами поздних глав', () {
    test('уровни 1..120 собираются: все клетки получают стрелку', () {
      for (var level = 1; level <= 120; level++) {
        final data = LevelGenerator.generate(level, paletteSize: 8);
        expect(data.cubes, isNotEmpty, reason: 'уровень $level пуст');
        // Каждая клетка уникальна и со стрелкой (разборка дошла до конца —
        // порядок разборки и есть решение, см. LevelGenerator).
        final cells = {for (final c in data.cubes) c.pos};
        expect(cells.length, data.cubes.length,
            reason: 'дубликаты клеток в уровне $level');
      }
    });

    test('генерация детерминирована по номеру уровня', () {
      for (final level in [5, 31, 38, 40, 62]) {
        final a = LevelGenerator.generate(level, paletteSize: 8);
        final b = LevelGenerator.generate(level, paletteSize: 8);
        expect(a.cubes.length, b.cubes.length);
        for (var i = 0; i < a.cubes.length; i++) {
          expect(a.cubes[i].pos, b.cubes[i].pos);
          expect(a.cubes[i].dir, b.cubes[i].dir);
          expect(a.cubes[i].colorIndex, b.cubes[i].colorIndex);
        }
      }
    });

    test('«воздушные» формы поздних глав не раздувают число кубиков', () {
      // Полый куб и кольцо выглядят крупнее плотных форм, но кубиков в них
      // должно быть умеренно — бюджет рендера (и внимания) ограничен.
      // Потолок 470: самая большая существующая форма — сфера при base 6
      // (461 кубик, была в игре и до «воздушных» форм).
      for (var level = 31; level <= 90; level++) {
        final data = LevelGenerator.generate(level, paletteSize: 8);
        expect(data.cubes.length, lessThanOrEqualTo(470),
            reason: 'уровень $level слишком большой');
      }
    });
  });
}
