// ПРЕВЬЮ СТРЕЛОК — все стили стрелок коллекции на всех скинах кубиков и
// нескольких цветах палитры, крупно: build/arrows_preview.png. Тот же код, что
// печёт атлас кубиков (paintCubeFace), — что здесь, то и в игре.
//
// Запуск: flutter test tool/preview_arrows.dart
import 'dart:ui' as ui;

import 'package:cube/game/chapters.dart';
import 'package:cube/game/cube_visuals.dart';
import 'package:cube/game/skins.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'store_art.dart' show writePng;

void main() {
  test('превью стрелок → build/arrows_preview.png', () async {
    const cell = 200.0;
    const gap = 16.0;
    final colors = [
      kCubePalette[0],
      kCubePalette[3],
      kThemeWinter.palette[kWinterSnow],
    ];
    final rows = [
      for (final style in CubeStyle.values)
        for (final c in colors) (style, c),
    ];
    final cols = ArrowStyle.values.length + 1; // + торец «точка»
    final w = gap + cols * (cell + gap);
    final h = gap + rows.length * (cell + gap);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFF6FA8E8),
    );
    for (final (r, (style, color)) in rows.indexed) {
      for (var c = 0; c < cols; c++) {
        final rect = Rect.fromLTWH(
          gap + c * (cell + gap),
          gap + r * (cell + gap),
          cell,
          cell,
        );
        paintCubeFace(
          canvas,
          rect,
          color,
          style: style,
          arrow: c < ArrowStyle.values.length
              ? ArrowStyle.values[c]
              : ArrowStyle.classic,
          arrowFace: c < ArrowStyle.values.length,
        );
      }
    }
    final image =
        await recorder.endRecording().toImage(w.round(), h.round());
    await writePng(image, 'build/arrows_preview.png');
  });
}
