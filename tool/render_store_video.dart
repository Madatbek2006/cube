// Capture the real GameScreen and game engine with scripted player inputs.
// Run through python3 tool/build_store_video.py, which temporarily adapts
// the app to the local engine and then restores the original source files.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cube/game/settings.dart';
import 'package:cube/game/sfx.dart';
import 'package:cube/game/tap_away_game.dart';
import 'package:cube/game/cube_entity.dart';
import 'package:cube/game/directions.dart';
import 'package:cube/game/sky_environment.dart';
import 'package:cube/ui/game_screen.dart';
import 'package:cube/ui/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tiny3d/engine/engine_view.dart';
import 'package:tiny3d/math/ray3d.dart';

Offset? nextTap(TapAwayGame game) {
  final cubes = game.videoCubes.where((c) => c.tappable).toList();
  for (final c in cubes) {
    final (dx, dy, dz) = c.dir.step;
    final (x, y, z) = c.gridPos;
    final blocked = cubes.any((o) {
      if (identical(c, o)) return false;
      final (ox, oy, oz) = o.gridPos;
      return dx != 0 ? oy == y && oz == z && (ox - x) * dx > 0
          : dy != 0 ? ox == x && oz == z && (oy - y) * dy > 0
          : ox == x && oy == y && (oz - z) * dz > 0;
    });
    if (blocked) continue;
    final p = game.camera3d.worldToScreen(c.basePos, game.size.x, game.size.y);
    if (p == null || p.dy < 140 || p.dy > 585 || p.dx < 20 || p.dx > 412) continue;
    final ray = Ray3D.fromScreen(game.camera3d, game.size.x / game.size.y,
      p.dx, p.dy, game.size.x, game.size.y);
    CubeEntity? hit;
    var nearest = double.infinity;
    for (final other in cubes) {
      final b = other.obj.worldBounds;
      final distance = ray.intersectBox(b.min.x, b.max.x, b.min.y, b.max.y, b.min.z, b.max.z);
      if (distance != null && distance < nearest) { nearest = distance; hit = other; }
    }
    if (identical(hit, c)) return p;
  }
  return null;
}

void main() {
  testWidgets('capture Cubeway store preview', (tester) async {
    tester.view.physicalSize = const Size(432, 768);
    tester.view.devicePixelRatio = 1;
    SharedPreferences.setMockInitialValues({});
    Sfx.muted = true;
    Settings.sound.value = false;
    Settings.haptics.value = false;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers.global/events', 'xyz.luan/audioplayers', 'xyz.luan/audioplayers/events']) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), (call) async => null);
    }
    final root = Platform.environment['FLUTTER_ROOT'] ??
        '/Users/madatbeknematjonov/development/flutter_3.38.10';
    final fonts = FontLoader('Roboto');
    for (final name in ['Roboto-Regular.ttf', 'Roboto-Bold.ttf']) {
      final bytes = File('$root/bin/cache/artifacts/material_fonts/$name').readAsBytesSync();
      fonts.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await fonts.load();
    final icons = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(
      File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync())));
    await icons.load();
    await tester.runAsync(() async {
      Directory('store/video').createSync(recursive: true);
      final encoder = await Process.start('ffmpeg', [
        '-y', '-hide_banner', '-loglevel', 'error', '-f', 'rawvideo',
        '-pixel_format', 'rgba', '-video_size', '1080x1920', '-framerate', '30',
        '-i', 'pipe:0', '-an', '-c:v', 'libx264', '-preset', 'veryfast',
        '-crf', '18', '-pix_fmt', 'yuv420p', '-movflags', '+faststart',
        'store/video/cubeway_gameplay_silent.mp4',
      ]);
      final errors = encoder.stderr.transform(utf8.decoder).join();
      final output = encoder.stdout.drain<void>();
      final events = <Map<String, Object>>[];
      var globalFrame = 0;
      Future<void> capture(GlobalKey key, {TapAwayGame? game}) async {
        if (game != null) {
          game.update(1 / 30);
          // CPU frame upload completes on the real event loop.
          await Future<void>.delayed(const Duration(milliseconds: 8));
          for (final element in find.descendant(of: find.byType(Engine3DView), matching: find.byType(CustomPaint)).evaluate()) {
            (element.renderObject as RenderCustomPaint).markNeedsPaint();
          }
        }
        await tester.pump(const Duration(microseconds: 33333));
        final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2.5);
        if (globalFrame % 90 == 0 || globalFrame == 899) {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('store/video/frame_${globalFrame.toString().padLeft(4, '0')}.png')
              .writeAsBytesSync(png!.buffer.asUint8List());
          // ignore: avoid_print
          print('Captured ${globalFrame ~/ 30}s / 30s');
        }
        final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        encoder.stdin.add(rgba!.buffer.asUint8List());
        await encoder.stdin.flush();
        image.dispose();
        globalFrame++;
      }

      for (final clip in [(1, 390), (5, 150), (7, 150), (16, 150)]) {
        final (level, frames) = clip;
        SharedPreferences.setMockInitialValues({});
        await SkyEnvironment.warmUpFor(level);
        final key = GlobalKey();
        await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3BB4F6)),
            fontFamily: 'Roboto'),
          home: RepaintBoundary(key: key,
            child: GameScreen(key: ValueKey(level), initialLevel: level)),
        ));
        final game = tester.widget<Engine3DView>(find.byType(Engine3DView)).engine as TapAwayGame;
        await game.ready.timeout(const Duration(seconds: 40));
        await tester.pump();
        game.renderer3d.setTargetHeight(1920);
        game.update(0);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        for (var f = 0; f < frames; f++) {
          if (!game.won.value) {
            game.input.addLook(level == 1 ? -2.6 : -1.15, f < 45 ? 0.1 : 0);
            if (f >= 45 && f % 24 == 0) {
              final p = nextTap(game);
              if (p != null) {
                final before = game.remaining.value;
                game.onTapDown(TapDownDetails(localPosition: p));
                game.onTapUp(TapUpDetails(kind: ui.PointerDeviceKind.touch, localPosition: p));
                if (game.remaining.value < before) {
                  events.add({'time': globalFrame / 30, 'sound': 'pop'});
                  if (game.won.value) events.add({'time': globalFrame / 30, 'sound': 'win'});
                }
              }
            }
          }
          await capture(key, game: game);
        }
        if (level == 1) expect(game.won.value, isTrue, reason: 'First level should be solved in the preview');
        await tester.pumpWidget(const SizedBox());
      }
      SharedPreferences.setMockInitialValues({});
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(useMaterial3: true, fontFamily: 'Roboto',
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3BB4F6))),
        home: RepaintBoundary(key: key, child: const HomeScreen()),
      ));
      await tester.pump();
      for (var f = 0; f < 60; f++) { await capture(key); }
      await encoder.stdin.close();
      final code = await encoder.exitCode;
      await output;
      expect(code, 0, reason: await errors);
      File('store/video/sound_events.json').writeAsStringSync(jsonEncode(events));
      expect(globalFrame, 900);
    });
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 20)));
}
