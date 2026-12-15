// ПРЕВЬЮ ПОГОДЫ — все виды погоды на фоне меню, кадр на 4-й секунде:
// build/weather_preview.png. Тот же художник, что на экранах (WeatherPainter).
//
// Запуск: flutter test tool/preview_weather.dart
import 'dart:ui' as ui;

import 'package:cube/game/weather.dart';
import 'package:cube/ui/style.dart';
import 'package:cube/ui/weather_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'store_art.dart' show writePng;

void main() {
  test('превью погоды → build/weather_preview.png', () async {
    const panel = Size(360, 720);
    const gap = 12.0;
    const scale = 2.0;
    final w = gap + Weather.values.length * (panel.width + gap);
    final h = panel.height + gap * 2;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFF223344),
    );
    for (final (i, weather) in Weather.values.indexed) {
      final origin = Offset(gap + i * (panel.width + gap), gap);
      final rect = origin & panel;
      canvas.save();
      canvas.clipRect(rect);
      menuBackground().createBoxPainter().paint(
        canvas,
        origin,
        const ImageConfiguration(size: panel),
      );
      canvas.translate(origin.dx, origin.dy);
      WeatherPainter(
        ValueNotifier(4.0),
        weather,
        WeatherParticle.forWeather(weather, 1),
      ).paint(canvas, panel);
      canvas.restore();
    }
    final image = await recorder.endRecording().toImage(
      (w * scale).round(),
      (h * scale).round(),
    );
    await writePng(image, 'build/weather_preview.png');
  });
}
