// ПРОМО-ВИДЕО для Google Play — два ролика ~25 с из НАСТОЯЩИХ экранов игры
// (захват — store_capture.dart, как у скриншотов):
//   • телефон — 1080×1920, поле «Видео» основной страницы;
//   • ПК — 1920×1080, «Видео для Google Play Games на компьютере».
// Сценарий одинаковый:
//   1) уровень 1: фигура крутится, кубики вылетают до победы → карточка
//      «Уровень 1 пройден!» (на ПК подсказку про палец гасит первый ход до
//      записи);
//   2) карта уровней: медленный проезд по дорожке;
//   3) пять миров (своё небо и палитра): фигура крутится, вылетают кубики;
//   4) заставка: логотип и слоган.
// Google Play сам проигрывает первые 30 с — ролик укладывается в них целиком.
// Кадры идут в ffmpeg сырыми RGBA; звуки игры (вылет, победа) пишутся
// событиями, их сводит build_store_promo.py. Движок шагаем вручную (его тикер
// на время записи гасит tiny3d_compat.py), интерфейс анимируется своими
// тикерами — как в настоящей игре.
//
// Запуск: python3 tool/build_store_promo.py
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cube/game/cube_visuals.dart';
import 'package:cube/game/directions.dart';
import 'package:cube/game/progress.dart';
import 'package:cube/game/settings.dart';
import 'package:cube/game/sfx.dart';
import 'package:cube/game/tap_away_game.dart';
import 'package:cube/ui/level_map_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'store_art.dart';
import 'store_capture.dart';

const int _kFps = 30;

/// Ролики: устройство, имя, слоган заставки (на ПК — без «тапай»).
const _kVideos = [
  (kPhone, 'phone', 'Тапай по стрелкам —\nвыбей все кубики!'),
  (kPc, 'pc', 'Разбери фигуру —\nвыбей все кубики!'),
];

/// Миры: уровень и скорость поворота камеры (сдвиг «пальца» за кадр).
const _kWorlds = [(19, -0.7), (33, 0.7), (48, -0.6), (63, 0.5), (90, 0.7)];

class _Recorder {
  _Recorder(this.tester, this.device, this.encoder);

  final WidgetTester tester;
  final StoreDevice device;
  final Process encoder;
  final GlobalKey key = GlobalKey();
  final List<Map<String, Object>> events = [];
  int frames = 0;

  void sound(String name) => events.add({'time': frames / _kFps, 'sound': name});

  /// Кадр приложения: шаг движка (если идёт игра), его CPU-кадр — в вид,
  /// кадр интерфейса (+1/30 с его анимациям), снимок — в ffmpeg.
  Future<void> appFrame([TapAwayGame? game]) async {
    if (game != null) {
      game.update(1 / _kFps);
      await Future<void>.delayed(const Duration(milliseconds: 12));
      markEngineDirty();
    }
    await tester.pump(const Duration(microseconds: 1000000 ~/ _kFps));
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await frame(await boundary.toImage(pixelRatio: device.pixelRatio));
  }

  /// Готовый кадр (заставка) — в ffmpeg.
  Future<void> frame(ui.Image image) async {
    final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    encoder.stdin.add(rgba!.buffer.asUint8List());
    await encoder.stdin.flush();
    frames++;
  }

  /// Открыть уровень и довести первый кадр движка до вида — без записи.
  Future<TapAwayGame> openClip(int level) async {
    final game = await openGame(tester, level, (screen) => storeApp(key, screen));
    game.renderer3d.setTargetHeight(device.frameHeight);
    for (var i = 0; i < 3; i++) {
      game.update(1 / _kFps);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      markEngineDirty();
      await tester.pump(const Duration(milliseconds: 33));
    }
    return game;
  }
}

/// Уровень 1 до победы и карточка «Уровень пройден!».
Future<void> _levelOne(_Recorder r) async {
  final game = await r.openClip(1);
  final zone = r.device.tapZone;
  final board = Board(1);
  if (!r.device.tutorial) {
    // ПК: подсказку про палец гасит первый тап — делаем его до записи, и
    // настоящим вылетом, а не «толчком»: лишний тап снял бы звезду с победы.
    expect(board.knockOut(game, zone, keepInView: false), isTrue);
    for (var i = 0; i < 20; i++) {
      game.update(1 / _kFps);
      await r.tester.pump(const Duration(milliseconds: 33)); // подсказка гаснет
    }
  }
  for (var f = 0; !game.won.value; f++) {
    expect(f, lessThan(420), reason: 'уровень 1 должен решиться в кадре');
    game.input.addLook(-0.8, 0);
    // На телефоне первые кадры видна подсказка-обучение — она и объясняет игру.
    if (f >= 24 && f % 18 == 6 && board.knockOut(game, zone)) {
      r.sound('pop');
      if (game.won.value) r.sound('win');
    }
    await r.appFrame(game);
  }
  for (var i = 0; i < 54; i++) {
    await r.appFrame(game); // звёзды и конфетти
  }
}

/// Карта уровней: игрок на 18-м, медленный проезд к пройденным со звёздами.
Future<void> _map(_Recorder r) async {
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({
    Progress.kLevelKey: 18,
    Progress.kStarsKey: jsonEncode({for (var l = 1; l < 18; l++) '$l': l % 4 == 2 ? 2 : 3}),
  });
  await r.tester.pumpWidget(storeApp(r.key, const LevelMapScreen()));
  for (var i = 0; i < 3; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await r.tester.pump(const Duration(milliseconds: 50));
  }
  final scroll = r.tester.widget<ListView>(find.byType(ListView)).controller!;
  for (var i = 0; i < 66; i++) {
    scroll.jumpTo(scroll.offset - 1.4);
    await r.appFrame();
  }
}

/// Мир: фигура крутится, три кубика вылетают.
Future<void> _world(_Recorder r, int level, double look) async {
  final game = await r.openClip(level);
  final board = Board(level);
  for (var f = 0; f < 78; f++) {
    game.input.addLook(look, 0);
    if ((f == 9 || f == 31 || f == 53) && board.knockOut(game, r.device.tapZone)) {
      r.sound('pop');
    }
    await r.appFrame(game);
  }
}

/// Заставка: на ПК — фон и логотип карточки Google Play Games; на телефоне —
/// небо игры, логотип и вылетающие кубики. Медленный наезд, логотип
/// «впрыгивает», под ним слоган.
Future<void> _endCard(_Recorder r, String tagline,
    {required ui.Image sky, required ui.Image cover, required ui.Image logo,
    required List<ui.Image> flyers}) async {
  final w = r.device.frameWidth.toDouble(), h = r.device.frameHeight.toDouble();
  final portrait = h > w;
  final fs = portrait ? 54.0 : 44.0;
  final pill = TaglinePill(tagline,
      fontSize: fs,
      padH: fs * 0.87,
      padV: fs * 0.53,
      radius: fs * 0.8,
      shadowDy: fs * 0.13,
      shadowBlur: fs * 0.17,
      align: TextAlign.center);
  final logoW = portrait ? w * 0.86 : w * 0.45;
  final logoH = logoW * logo.height / logo.width;
  final logoY = portrait ? h * 0.40 : h * 0.43;
  final hq = Paint()..filterQuality = FilterQuality.high;
  for (var i = 0; i < 75; i++) {
    final zoom = 1 + 0.04 * i / 74;
    final pop = Curves.easeOutBack.transform(math.min(1.0, i / 14));
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, Rect.fromLTWH(0, 0, w, h));
    c.save();
    c.translate(w / 2, h / 2);
    c.scale(zoom);
    c.translate(-w / 2, -h / 2);
    if (portrait) {
      // Вертикальная полоса панорамы 9:16 и вылетающие кубики по краям.
      c.drawImageRect(sky, const Rect.fromLTWH(560, 0, 576, 1024),
          Rect.fromLTWH(0, 0, w, h), hq);
      for (final (k, at, size, deg, course) in const [
        (0, Offset(190, 300), 150.0, -12.0, 140.0),
        (1, Offset(900, 230), 120.0, 14.0, 50.0),
        (2, Offset(840, 1560), 140.0, -10.0, -60.0),
      ]) {
        flyerTrail(c, at, size, course);
        drawCentered(c, flyers[k], at.dx, at.dy, size, deg);
      }
    } else {
      c.drawImageRect(cover,
          Rect.fromLTWH(0, 0, cover.width.toDouble(), cover.height.toDouble()),
          Rect.fromLTWH(0, 0, w, h), hq);
    }
    c.restore();
    c.drawCircle(
      Offset(w / 2, logoY),
      logoW * 0.7,
      Paint()
        ..shader = ui.Gradient.radial(Offset(w / 2, logoY), logoW * 0.7,
            [const Color(0x59FFFFFF), const Color(0x00FFFFFF)]),
    );
    c.drawImageRect(
      logo,
      Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble()),
      Rect.fromCenter(
          center: Offset(w / 2, logoY), width: logoW * pop, height: logoH * pop),
      hq,
    );
    if (i >= 8) {
      pill.paint(c, Offset((w - pill.size.width) / 2, logoY + logoH / 2 + fs * 0.6));
    }
    await r.frame(await rec.endRecording().toImage(w.toInt(), h.toInt()));
  }
}

Future<ui.Image> _decode(String path) async {
  final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
  return (await codec.getNextFrame()).image;
}

void main() {
  testWidgets('промо-видео: телефон и ПК', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Звук в ролик сводится отдельно из событий, сама игра молчит.
    Sfx.muted = true;
    Settings.sound.value = false;
    Settings.haptics.value = false;
    await loadAppFonts();
    await loadStoreFonts(); // RobotoBold для слогана заставки

    await tester.runAsync(() async {
      final materials = await buildCubeMaterials();
      final sky = await loadSky();
      final cover = await _decode('store/pc_feature_graphic_1920x1080.png');
      final logo = await _decode('store/pc_logo_600x400.png');
      final flyers = [
        for (final (color, dir) in const [
          (6, Dir6.xPlus),
          (2, Dir6.yPlus),
          (4, Dir6.zPlus),
        ])
          await matte(singleScene(materials[color], dir), 400),
      ];
      final ffmpeg = Platform.environment['FFMPEG'] ?? 'ffmpeg';
      Directory('build/store_video').createSync(recursive: true);

      for (final (device, name, tagline) in _kVideos) {
        tester.view.physicalSize = device.logical;
        final encoder = await Process.start(ffmpeg, [
          '-y', '-hide_banner', '-loglevel', 'error', //
          '-f', 'rawvideo', '-pixel_format', 'rgba',
          '-video_size', '${device.frameWidth}x${device.frameHeight}',
          '-framerate', '$_kFps', '-i', 'pipe:0', '-an',
          '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '18',
          '-pix_fmt', 'yuv420p', 'build/store_video/promo_${name}_silent.mp4',
        ]);
        final errors = encoder.stderr.transform(utf8.decoder).join();
        final output = encoder.stdout.drain<void>();
        final r = _Recorder(tester, device, encoder);

        await _levelOne(r);
        await _map(r);
        for (final (level, look) in _kWorlds) {
          await _world(r, level, look);
        }
        await _endCard(r, tagline, sky: sky, cover: cover, logo: logo, flyers: flyers);

        await encoder.stdin.close();
        final code = await encoder.exitCode;
        await output;
        expect(code, 0, reason: await errors);
        File('build/store_video/promo_${name}_events.json').writeAsStringSync(
            jsonEncode({'duration': r.frames / _kFps, 'events': r.events}));
        // ignore: avoid_print
        print('promo $name: ${r.frames} кадров, ${(r.frames / _kFps).toStringAsFixed(1)} с');
      }
      await tester.pumpWidget(const SizedBox());
    });
  }, timeout: const Timeout(Duration(minutes: 40)));
}
