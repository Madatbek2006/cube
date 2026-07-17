// Генератор звуковых эффектов: синтезирует короткие WAV-блипы прямо кодом —
// в духе проекта, где вся графика тоже процедурная (никаких скачанных ассетов).
//
// Запуск: dart run tool/gen_sfx.dart
// Кладёт файлы в assets/audio/ (там их ищет flame_audio).
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const int kSampleRate = 44100;

void main() {
  final dir = Directory('assets/audio');
  dir.createSync(recursive: true);

  _write('pop.wav', _pop());
  _write('thud.wav', _thud());
  _write('hammer.wav', _hammer());
  _write('win.wav', _win());

  stdout.writeln('SFX сгенерированы в assets/audio/');
}

// ── Звуки ────────────────────────────────────────────────────────────────────

/// Успешный вылет: яркий «пыщ» — быстрый свип вверх с мягким телом.
List<double> _pop() => _render(0.16, (t, dur) {
      final p = t / dur;
      final freq = 420 + 620 * p; // 420 → 1040 Гц
      final env = math.exp(-9 * p); // резкая атака, быстрый спад
      final body = math.sin(2 * math.pi * freq * t);
      final click = math.exp(-70 * p) * 0.4; // щелчок в начале
      return (body * 0.7 + click) * env * 0.42;
    });

/// Заблокировано: низкий глухой «бум» с призвуком.
List<double> _thud() => _render(0.18, (t, dur) {
      final p = t / dur;
      final freq = 150 * math.exp(-2.4 * p); // падает 150 → ~14 Гц
      final env = math.exp(-14 * p);
      final tone = math.sin(2 * math.pi * freq * t);
      final noise = (_rng.nextDouble() * 2 - 1) * math.exp(-40 * p) * 0.25;
      return (tone * 0.8 + noise) * env * 0.5;
    });

/// Удар молотком: короткий шумовой всплеск + низкий «чанк».
List<double> _hammer() => _render(0.22, (t, dur) {
      final p = t / dur;
      final crackle = (_rng.nextDouble() * 2 - 1) * math.exp(-26 * p);
      final thumpFreq = 120 * math.exp(-3 * p);
      final thump = math.sin(2 * math.pi * thumpFreq * t) * math.exp(-11 * p);
      return (crackle * 0.55 + thump * 0.7) * 0.5;
    });

/// Победа: восходящее трезвучие C5–E5–G5 (мягкие треугольные тоны).
List<double> _win() {
  const notes = [523.25, 659.25, 783.99];
  const step = 0.12; // сдвиг между нотами
  const dur = 0.55;
  return _render(dur, (t, total) {
    var sample = 0.0;
    for (var i = 0; i < notes.length; i++) {
      final start = i * step;
      if (t < start) continue;
      final local = t - start;
      final env = math.exp(-4.5 * local) * (1 - math.exp(-80 * local));
      sample += _triangle(notes[i], t) * env * 0.33;
    }
    return sample * 0.6;
  });
}

// ── Помощники синтеза ─────────────────────────────────────────────────────────

final math.Random _rng = math.Random(12345);

double _triangle(double freq, double t) {
  final phase = (freq * t) % 1.0;
  return 4 * (phase < 0.5 ? phase : 1 - phase) - 1;
}

/// Отрисовать [durSec] секунд сэмплов функцией [fn](t, dur) → амплитуда [-1..1].
List<double> _render(double durSec, double Function(double t, double dur) fn) {
  final n = (durSec * kSampleRate).round();
  final out = List<double>.filled(n, 0);
  for (var i = 0; i < n; i++) {
    out[i] = fn(i / kSampleRate, durSec);
  }
  // Короткий фейд на концах, чтобы не щёлкало.
  const fade = 64;
  for (var i = 0; i < fade && i < n; i++) {
    final k = i / fade;
    out[i] *= k;
    out[n - 1 - i] *= k;
  }
  return out;
}

void _write(String name, List<double> samples) {
  final bytes = _encodeWav(samples);
  File('assets/audio/$name').writeAsBytesSync(bytes);
}

/// Кодирует моно 16-бит PCM WAV.
Uint8List _encodeWav(List<double> samples) {
  final dataSize = samples.length * 2;
  final buffer = BytesBuilder();
  final header = ByteData(44);
  var o = 0;
  void str(String s) {
    for (final c in s.codeUnits) {
      header.setUint8(o++, c);
    }
  }

  void u32(int v) {
    header.setUint32(o, v, Endian.little);
    o += 4;
  }

  void u16(int v) {
    header.setUint16(o, v, Endian.little);
    o += 2;
  }

  str('RIFF');
  u32(36 + dataSize);
  str('WAVE');
  str('fmt ');
  u32(16); // размер fmt-чанка
  u16(1); // PCM
  u16(1); // моно
  u32(kSampleRate);
  u32(kSampleRate * 2); // byteRate = sr * channels * bytesPerSample
  u16(2); // blockAlign
  u16(16); // бит на сэмпл
  str('data');
  u32(dataSize);
  buffer.add(header.buffer.asUint8List());

  final data = ByteData(dataSize);
  for (var i = 0; i < samples.length; i++) {
    final v = (samples[i].clamp(-1.0, 1.0) * 32767).round();
    data.setInt16(i * 2, v, Endian.little);
  }
  buffer.add(data.buffer.asUint8List());
  return buffer.toBytes();
}
