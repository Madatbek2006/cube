// Генератор фоновой музыки: семь тихих эмбиент-петель, по одной на мир.
// Всё синтезируется кодом, как SFX в tool/gen_sfx.dart: никаких скачанных
// сэмплов и внешних пакетов. Пэды — расстроенные осцилляторы по волновым
// таблицам, колокольчики — FM, маримба, электропиано и челеста — суммы
// синусов, бубенцы — шум через полосовой фильтр, эхо и реверберация (моно
// Freeverb) — здесь же.
//
// Запуск (из корня проекта): dart run tool/gen_music.dart [id …]
// Без аргументов рендерятся все темы, с аргументами — только перечисленные
// (например, `dart run tool/gen_music.dart winter`), остальные файлы не трогаются.
// WAV рендерятся в build/music_wav/ (build/ в .gitignore), затем системный
// afconvert (macOS) кодирует их в AAC: assets/music/<id мира>.m4a.
// Генерация детерминирована (свой seed у каждой темы): повторный запуск даёт
// те же ноты и те же файлы.
//
// Бесшовная петля. Игра крутит файл по кругу, поэтому буфер имеет ровно длину
// петли L (целое число тактов) и рендерится «по кругу»: хвост ноты, вылезающий
// за конец, дописывается в начало (индекс по модулю L), а фильтры с памятью
// (эхо, реверб, тон мастера) прогоняются по петле дважды — первый проход
// «разогревает» их хвостом конца петли, второй даёт установившийся периодический
// сигнал. Медленные модуляции на всю петлю укладывают в L целое число периодов.
// Итог: переход sample[L-1] → sample[0] непрерывен — без фейда, щелчка и
// тишины в начале. Скрипт сам меряет стык, пик и RMS и печатает их.
// Длина петли ещё и подогнана к целому числу AAC-кадров (темп сдвигается
// меньше чем на 0,03 %): в .m4a нет хвоста-заполнителя, а разгон кодера
// плеер срезает по метке gapless (iTunSMPB) — декодированный файл совпадает
// с WAV по длине сэмпл в сэмпл.
//
// Темы — у каждой своя тональность, темп, гармония, тембр и плотность:
//   day    «Небеса»        — до мажор, 96 BPM, 4/4, 24 такта. Светлый мягкий пэд,
//                            «музыкальная шкатулка» восьмыми по пентатонике.
//   mint   «Мятное утро»   — ре лидийский, 108 BPM, 3/4, 32 такта. Воздушный
//                            высокий пэд, игривая деревянная маримба с форшлагами.
//   sunset «Закат»         — фа мажор, 76 BPM, 16 тактов. Тёплые maj7/maj9,
//                            мягкое электропиано, в конце Bbm6 → F (ностальгия).
//   dusk   «Сумерки»       — ля минор, 66 BPM, 16 тактов. Тёмный «хоровой» пэд
//                            Am9 / Fmaj7, редкая стеклянная мелодия с долгим эхом.
//   night  «Звёздная ночь» — ми минор, 52 BPM, 12 тактов. Низкий почти синусный
//                            пэд на sus-аккордах, редкие высокие «звёзды».
//   aurora «Аврора»        — соль мажор, 62 BPM, 16 тактов. Широкие add9/sus2,
//                            мерцающий пэд с медленными волнами, нарастающие
//                            «стеклянные» ноты.
//   winter «Новогодний вечер» — си-бемоль мажор, 94 BPM, 3/4 (вальс), 32 такта.
//                            Праздничное событие 20.12–10.01. Сочинённая мелодия
//                            колокольчиком-челестой, вальсовое «умпа-па» (бас
//                            pizzicato + двузвучия челесты), тихие бубенцы,
//                            тёплый пэд, редкие «снежинки» высоко.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const int kSampleRate = 44100;

/// Громкость петли: RMS около −20 дБ FS (игра ещё и приглушает музыку), пики не
/// выше −4 дБ FS — с запасом под требование −3: AAC чуть «раздувает» пики.
const double kTargetRmsDb = -20;
const double kPeakCeilingDb = -4;

/// AAC до 64 кбит/с моно — семь петель укладываются меньше чем в 3 МБ.
const int kAacBitrate = 64000;

/// AAC кодирует кадрами по 1024 сэмпла, а кодер Apple добавляет в начало 2112
/// сэмплов разгона (их срезает плеер по метке gapless) — см. [_Song.n].
const int kAacFrame = 1024;
const int kAacPriming = 2112;

const String kWavDir = 'build/music_wav';
const String kOutDir = 'assets/music';

/// [args] — id тем, которые нужно отрендерить; пусто — все.
void main(List<String> args) {
  final clock = Stopwatch()..start();

  final themes = <String, _Song Function()>{
    'day': _day,
    'mint': _mint,
    'sunset': _sunset,
    'dusk': _dusk,
    'night': _night,
    'aurora': _aurora,
    'winter': _winter,
  };
  final unknown = args.where((id) => !themes.containsKey(id)).toList();
  if (unknown.isNotEmpty) {
    stderr.writeln(
      'Неизвестные темы: ${unknown.join(', ')}. '
      'Есть: ${themes.keys.join(', ')}.',
    );
    exitCode = 64;
    return;
  }

  Directory(kWavDir).createSync(recursive: true);
  Directory(kOutDir).createSync(recursive: true);

  var allSeamless = true;
  for (final MapEntry(key: id, value: render) in themes.entries) {
    if (args.isNotEmpty && !args.contains(id)) continue;
    final song = render();
    final samples = _normalize(song.master);
    final stats = _Stats.of(samples);
    final wav = '$kWavDir/$id.wav';
    File(wav).writeAsBytesSync(_encodeWav(samples));
    _toAac(wav, '$kOutDir/$id.m4a');
    stdout.writeln(stats.describe(id, song));
    allSeamless &= stats.seamless;
  }

  stdout.writeln(
    'Музыка сгенерирована в $kOutDir/ '
    'за ${(clock.elapsedMilliseconds / 1000).toStringAsFixed(1)} с',
  );
  if (!allSeamless) {
    stderr.writeln('ВНИМАНИЕ: стык петли хуже соседних сэмплов — см. выше.');
    exitCode = 1;
  }
}

// ── Темы ─────────────────────────────────────────────────────────────────────

/// «Небеса»: до мажор, светло и бодро, но мягко. Пэд и бас держат аккорд два
/// такта; сверху «музыкальная шкатулка» восьмыми — короткий мотив по
/// пентатонике C D E G A, который секвенцией переносится на каждый аккорд.
_Song _day() {
  final s = _Song(
    bpm: 96,
    beatsPerBar: 4,
    bars: 24,
    seed: 1001,
    chords: const [
      _Chord(48, [52, 55, 60, 62]), // Cadd9
      _Chord(47, [50, 55, 59, 64]), // G6/B
      _Chord(45, [52, 57, 60, 67]), // Am7
      _Chord(41, [53, 57, 60, 64]), // Fmaj7
      _Chord(40, [55, 60, 62, 67]), // Cadd9/E
      _Chord(38, [53, 57, 60, 64]), // Dm9
      _Chord(43, [50, 55, 60, 62]), // Gsus4
      _Chord(43, [50, 55, 59, 62]), // G
      _Chord(45, [52, 55, 60, 64]), // Am7
      _Chord(40, [52, 55, 59, 62]), // Em7
      _Chord(41, [53, 57, 60, 64, 67]), // Fmaj9
      _Chord(43, [50, 55, 57, 60]), // G9sus4 → обратно в Cadd9
    ],
  );
  _layPad(
    s,
    table: _table([1, 0.22, 0.07, 0.025]),
    amp: 0.1,
    attack: 1.2,
    release: 2.0,
    detune: 7,
  );
  _layBass(s, amp: 0.045);

  final line = _motifLine(
    s,
    scale: const [0, 2, 4, 7, 9],
    lo: 72,
    hi: 91,
    strongEvery: 4,
    rhythms: [
      _rhythm(s, onBeat: 0.75, offBeat: 0.4),
      _rhythm(s, onBeat: 0.7, offBeat: 0.3),
    ],
  );
  for (final e in line) {
    // Шкатулка: яркий «дзинь» FM 1:4 быстро гаснет, остаётся чистый синус.
    _bell(
      s,
      s.lead,
      s.sec(e.beat) + s.jitter(),
      _hz(e.midi),
      0.075 * e.vel,
      ratio: 4,
      index: 1.0,
      indexDecay: 0.1,
      decay: 1.2,
      attack: 0.005,
    );
  }
  return _mix(
    s,
    echoBeats: 0.75, // пунктирная восьмая — «искрит», не мешая ритму
    echoFeedback: 0.3,
    echoWet: 0.25,
    room: 0.86,
    damp: 0.3,
    reverbWet: 0.25,
    padSend: 0.35,
    lowpass: 9000,
  );
}

/// «Мятное утро»: ре лидийский (с G#), вальсовые 3/4 — свежо и чуть игриво.
/// Воздушный высокий пэд с призвуком октавой выше, деревянная маримба с
/// синкопами и форшлагами, бас мягко «дышит» на каждой сильной доле.
_Song _mint() {
  const lydianD = [2, 4, 6, 8, 9, 11, 1];
  final s = _Song(
    bpm: 108,
    beatsPerBar: 3,
    bars: 32,
    seed: 2002,
    chords: const [
      _Chord(38, [54, 57, 61, 64]), // Dmaj9
      _Chord(38, [56, 59, 64, 66]), // E/D — лидийская краска
      _Chord(42, [52, 57, 61, 66]), // F#m7
      _Chord(47, [54, 57, 61, 62]), // Bm9
      _Chord(43, [54, 59, 61, 62], [7, 9, 11, 1, 2, 4, 6]), // Gmaj7#11
      _Chord(44, [54, 56, 59, 64]), // Eadd9/G#
      _Chord(45, [52, 57, 62, 64]), // Asus4
      _Chord(45, [52, 57, 61, 66]), // A6
    ],
  );
  final airy = _table([1, 0.35, 0.18, 0.1, 0.06, 0.035]);
  _layPad(s, table: airy, amp: 0.085, attack: 0.9, release: 1.6, detune: 8);
  // Верхний голос ещё и октавой выше, тихо — «воздух» над пэдом.
  for (var c = 0; c < s.chords.length; c++) {
    final top = s.chords[c].pad.reduce(math.max);
    _padNote(
      s,
      s.pad,
      s.sec(c * s.chordBeats),
      s.sec(s.chordBeats) + 0.3,
      _hz(top + 12),
      0.03,
      table: airy,
      attack: 1.4,
      release: 1.8,
      detune: 10,
      wobble: 0.3,
    );
  }
  // Бас: мягкий щипок на каждый такт, громче на первом такте аккорда.
  for (var bar = 0; bar < s.bars; bar++) {
    final beat = (bar * s.beatsPerBar).toDouble();
    final chord = s.chordAt(beat);
    final vel = bar % 4 == 0 ? 1.0 : (bar % 2 == 0 ? 0.8 : 0.65);
    _pluck(s, s.bass, s.sec(beat), _hz(chord.bass), 0.06 * vel, const [
      [1, 1, 1.4],
      [2, 0.18, 0.35],
    ], attack: 0.03);
  }

  final line = _motifLine(
    s,
    scale: lydianD,
    lo: 69,
    hi: 88,
    strongEvery: 3,
    rhythms: [
      _rhythm(s, onBeat: 0.55, offBeat: 0.4, tailRest: 1.5),
      _rhythm(s, onBeat: 0.6, offBeat: 0.3, tailRest: 1.5),
    ],
  );
  const marimba = [
    [1.0, 1.0, 0.7],
    [3.99, 0.16, 0.09], // обертон через две октавы — «дерево»
    [9.8, 0.035, 0.03],
  ];
  for (final e in line) {
    final at = s.sec(e.beat) + s.jitter();
    _pluck(s, s.lead, at, _hz(e.midi), 0.09 * e.vel, marimba);
    // Форшлаг: соседняя ступень лада шестнадцатой раньше сильной доли.
    if (e.beat % 3 == 0 && s.rng.nextDouble() < 0.3) {
      final chord = s.chordAt(e.beat);
      final pool = _pool(chord.scale ?? lydianD, 60, 96);
      final i = pool.indexOf(e.midi);
      if (i > 0 && i + 1 < pool.length) {
        final grace = pool[s.rng.nextBool() ? i + 1 : i - 1];
        _pluck(s, s.lead, at - s.sec(0.25), _hz(grace), 0.05 * e.vel, marimba);
      }
    }
  }
  return _mix(
    s,
    echoBeats: 1,
    echoFeedback: 0.25,
    echoWet: 0.2,
    room: 0.84,
    damp: 0.2,
    reverbWet: 0.22,
    padSend: 0.3,
    lowpass: 10000,
  );
}

/// «Закат»: фа мажор, медленно и тепло. Тёплый «аналоговый» пэд (почти пила
/// с завалом верхов), электропиано ведёт ленивую линию по аккордовым звукам и
/// мягко берёт двузвучия на сильных долях. Под конец Bbm6 → Fmaj9 —
/// минорная субдоминанта, самый «ностальгический» оборот.
_Song _sunset() {
  final s = _Song(
    bpm: 76,
    beatsPerBar: 4,
    bars: 16,
    seed: 3003,
    chords: const [
      _Chord(41, [52, 57, 60, 64, 67]), // Fmaj9
      _Chord(45, [52, 55, 60, 64]), // Am7
      _Chord(38, [53, 57, 60, 64]), // Dm9
      _Chord(46, [50, 57, 60, 65]), // Bbmaj9
      _Chord(43, [53, 58, 62, 69]), // Gm9
      _Chord(48, [53, 55, 58, 62]), // C9sus4
      _Chord(46, [53, 57, 62, 65]), // Bbmaj7
      _Chord(46, [53, 55, 61, 65], [5, 7, 10, 1, 0]), // Bbm6
    ],
  );
  _layPad(
    s,
    table: _table([1, 0.45, 0.25, 0.14, 0.08, 0.05, 0.03]),
    amp: 0.075,
    attack: 1.6,
    release: 2.6,
    detune: 9,
  );
  _layBass(s, amp: 0.035, attack: 0.6);

  // Двузвучия электропиано на первой доле каждого такта: средние голоса пэда.
  for (var c = 0; c < s.chords.length; c++) {
    final pad = s.chords[c].pad;
    for (var bar = 0; bar < 2; bar++) {
      final beat = c * s.chordBeats + bar * 4;
      final vel = bar == 0 ? 0.5 : 0.35;
      for (final m in [pad[1], pad[2]]) {
        final up = m < 57 ? m + 12 : m;
        _ep(
          s,
          s.lead,
          s.sec(beat) + s.jitter(4),
          s.sec(3),
          _hz(up),
          0.05 * vel,
        );
      }
    }
  }
  final line = _motifLine(
    s,
    scale: const [5, 7, 9, 0, 2, 4],
    lo: 64,
    hi: 81,
    strongEvery: 4,
    rest: 0.15,
    rhythms: [
      _rhythm(s, onBeat: 0.55, offBeat: 0.3, tailRest: 1.5),
      _rhythm(s, onBeat: 0.5, offBeat: 0.25, tailRest: 2),
    ],
  );
  for (final e in line) {
    final hold = s.sec(math.min(e.dur, 2.0)) + 0.15;
    _ep(s, s.lead, s.sec(e.beat) + s.jitter(), hold, _hz(e.midi), 0.07 * e.vel);
  }
  return _mix(
    s,
    echoBeats: 1,
    echoFeedback: 0.22,
    echoWet: 0.16,
    room: 0.88,
    damp: 0.45,
    reverbWet: 0.3,
    padSend: 0.35,
    lowpass: 6500,
  );
}

/// «Сумерки»: ля минор, медленнее заката. Тёмный широкий пэд из четырёх
/// расстроенных голосов (как далёкий хор), редкая мелодия «стеклянным»
/// колокольчиком FM 1:2 (полый тембр) и долгое пунктирное эхо — мечтательно.
_Song _dusk() {
  final s = _Song(
    bpm: 66,
    beatsPerBar: 4,
    bars: 16,
    seed: 4004,
    chords: const [
      _Chord(45, [52, 55, 59, 60]), // Am9
      _Chord(41, [52, 57, 60, 64]), // Fmaj7
      _Chord(48, [52, 55, 59, 64]), // Cmaj7
      _Chord(40, [50, 55, 59, 62]), // Em7
      _Chord(38, [53, 57, 60, 64]), // Dm9
      _Chord(41, [52, 57, 59, 64]), // Fmaj7#11
      _Chord(45, [52, 57, 59, 60]), // Am(add9)
      _Chord(40, [50, 57, 59, 64]), // E7sus4
    ],
  );
  _layPad(
    s,
    table: _table([1, 0.3, 0.1, 0.04]),
    amp: 0.1,
    attack: 2.2,
    release: 3.2,
    detune: 11,
    voices: 4,
    wobble: 0.15,
  );
  _layBass(s, amp: 0.05, attack: 1.0, release: 2.0);

  final line = _motifLine(
    s,
    scale: const [9, 11, 0, 2, 4, 7],
    lo: 64,
    hi: 84,
    strongEvery: 4,
    rest: 0.15,
    rhythms: [
      _rhythm(s, onBeat: 0.4, offBeat: 0.12, tailRest: 2),
      _rhythm(s, onBeat: 0.35, offBeat: 0.15, tailRest: 2),
    ],
  );
  for (final e in line) {
    _bell(
      s,
      s.lead,
      s.sec(e.beat) + s.jitter(),
      _hz(e.midi),
      0.09 * e.vel,
      ratio: 2,
      index: 0.9,
      indexDecay: 0.5,
      decay: 2.2,
      attack: 0.015,
    );
  }
  return _mix(
    s,
    echoBeats: 1.5, // пунктирная четверть, ~1,4 с
    echoFeedback: 0.45,
    echoWet: 0.4,
    room: 0.91,
    damp: 0.4,
    reverbWet: 0.35,
    padSend: 0.4,
    lowpass: 7000,
  );
}

/// «Звёздная ночь»: ми минор, самая медленная и разреженная. Низкий почти
/// чистый синусный пэд (без отдельного баса — нижний голос и есть бас) на
/// спокойных sus/add9-аккордах; изредка тихая нота «челесты» в среднем
/// регистре, а высоко — случайные звёзды-перезвоны по пентатонике, иногда
/// «падающая звезда» из трёх нот. Долгий реверб.
_Song _night() {
  const pentaE = [4, 7, 9, 11, 2];
  final s = _Song(
    bpm: 52,
    beatsPerBar: 4,
    bars: 12,
    seed: 5005,
    chords: const [
      _Chord(40, [40, 47, 55, 59, 66]), // Em9: E2 B2 G3 B3 F#4
      _Chord(36, [36, 43, 52, 59, 64]), // Cmaj7
      _Chord(38, [38, 45, 52, 57, 62]), // Dsus2
      _Chord(43, [43, 50, 57, 59, 62]), // Gadd9
      _Chord(45, [45, 52, 55, 59, 64]), // Am9 без терции
      _Chord(35, [35, 47, 52, 54, 59], [4, 6, 9, 11, 2]), // Bsus4
    ],
  );
  _layPad(
    s,
    table: _table([1, 0.1, 0.03]),
    amp: 0.11,
    attack: 3.5,
    release: 4.5,
    detune: 3,
    voices: 2,
    wobble: 0.12,
    wobbleRate: 0.08,
    overlap: 0.6,
  );

  // Редкая «челеста»: тёплый FM 1:1 с медленным угасанием.
  final line = _motifLine(
    s,
    scale: pentaE,
    lo: 64,
    hi: 79,
    strongEvery: 4,
    rest: 0.2,
    rhythms: [
      _rhythm(s, grid: 1, onBeat: 0.3, tailRest: 2),
      _rhythm(s, grid: 1, onBeat: 0.25, tailRest: 2),
    ],
  );
  for (final e in line) {
    _bell(
      s,
      s.lead,
      s.sec(e.beat) + s.jitter(),
      _hz(e.midi),
      0.07 * e.vel,
      ratio: 1,
      index: 0.5,
      indexDecay: 0.6,
      decay: 2.5,
      attack: 0.02,
    );
  }

  // Звёзды: пуассоновский поток (в среднем ~0,4 в секунду), высокий регистр.
  final lengthSec = s.n / kSampleRate;
  var t = s.rng.nextDouble();
  while (t < lengthSec) {
    final chord = s.chordAt(t / s.sec(1));
    final pool = _pool(chord.scale ?? pentaE, 88, 100);
    final i = s.rng.nextInt(pool.length);
    final vel = 0.35 + 0.65 * s.rng.nextDouble();
    final count = s.rng.nextDouble() < 0.15 ? 3 : 1;
    for (var k = 0; k < count; k++) {
      _bell(
        s,
        s.air,
        t + k * 0.13,
        _hz(pool[math.max(0, i - k)]),
        0.05 * vel * (1 - 0.2 * k),
        ratio: 3,
        index: 0.4,
        indexDecay: 0.05,
        decay: 1.1,
        attack: 0.006,
      );
    }
    t += 0.3 - math.log(1 - s.rng.nextDouble()) / 0.4;
  }
  return _mix(
    s,
    echoBeats: 1,
    echoFeedback: 0.35,
    echoWet: 0.3,
    room: 0.93,
    damp: 0.35,
    reverbWet: 0.4,
    padSend: 0.3,
    lowpass: 8000,
  );
}

/// «Аврора»: соль мажор, широкие раскрытые add9 / sus2 / maj9#11, по четыре
/// такта на аккорд. Пэд из четырёх голосов с медленным «дыханием», над ним
/// мерцание — верхние звуки аккорда октавой и дуодецимой выше с глубоким
/// медленным тремоло (у каждого голоса свой темп), которое ещё и нарастает
/// волной к середине каждого аккорда. Мелодия — редкие «стеклянные» ноты с
/// плавной атакой, будто сияние разгорается и гаснет.
_Song _aurora() {
  final s = _Song(
    bpm: 62,
    beatsPerBar: 4,
    bars: 16,
    seed: 6006,
    chords: const [
      _Chord(43, [50, 57, 59, 62, 69]), // Gadd9: D3 A3 B3 D4 A4
      _Chord(36, [48, 55, 62, 64, 66, 71]), // Cmaj9#11
      _Chord(40, [52, 59, 62, 66, 69]), // Em11
      _Chord(38, [50, 57, 62, 64, 67, 69]), // Dsus2(add4)
    ],
  );
  _layPad(
    s,
    table: _table([1, 0.3, 0.2, 0.12, 0.08, 0.06, 0.04, 0.03]),
    amp: 0.08,
    attack: 4,
    release: 5,
    detune: 12,
    voices: 4,
    wobble: 0.3,
    wobbleRate: 0.1,
    overlap: 0.8,
  );
  _layBass(s, amp: 0.035, attack: 3, release: 4);

  // Мерцание: чистые тоны выше пэда с глубоким медленным тремоло.
  final pure = _table([1, 0.05]);
  for (var c = 0; c < s.chords.length; c++) {
    final start = s.sec(c * s.chordBeats);
    final hold = s.sec(s.chordBeats) + 1;
    final tops = s.chords[c].pad.where((m) => m >= 57).toList();
    for (final m in tops) {
      _padNote(
        s,
        s.air,
        start,
        hold,
        _hz(m + 12),
        0.028,
        table: pure,
        attack: 3,
        release: 4,
        detune: 4,
        voices: 2,
        wobble: 0.85,
        wobbleRate: 0.3,
      );
    }
    for (final m in tops.reversed.take(2)) {
      _padNote(
        s,
        s.air,
        start,
        hold,
        _hz(m + 19),
        0.016,
        table: pure,
        attack: 3,
        release: 4,
        detune: 4,
        voices: 2,
        wobble: 0.9,
        wobbleRate: 0.4,
      );
    }
  }
  // Волна сияния: целое число периодов (по одному на аккорд) на всю петлю,
  // минимум в стыках аккордов, максимум в их середине.
  final waves = s.chords.length;
  for (var i = 0; i < s.n; i++) {
    final w = math.sin(math.pi * waves * i / s.n);
    s.air[i] *= 0.45 + 0.55 * w * w;
  }

  final line = _motifLine(
    s,
    scale: const [7, 9, 11, 2, 4],
    lo: 74,
    hi: 88,
    strongEvery: 8,
    rest: 0.1,
    rhythms: [
      _rhythm(s, grid: 1, onBeat: 0.3, tailRest: 3),
      _rhythm(s, grid: 1, onBeat: 0.25, tailRest: 3),
    ],
  );
  for (final e in line) {
    _glass(s, s.lead, s.sec(e.beat) + s.jitter(), _hz(e.midi), 0.06 * e.vel);
  }
  return _mix(
    s,
    echoBeats: 1,
    echoFeedback: 0.4,
    echoWet: 0.3,
    room: 0.94,
    damp: 0.25,
    reverbWet: 0.45,
    padSend: 0.4,
    lowpass: 9500,
  );
}

/// «Новогодний вечер» (праздничное событие 20.12–10.01): си-бемоль мажор,
/// неторопливый вальс. Мелодия не случайная, а сочинена нотами (и ничего не
/// цитирует): четыре фразы по 8 тактов — A, A′, B, A″, по аккорду на два
/// такта. Ведёт колокольчик-челеста с негармоническими обертонами пластинки
/// глокеншпиля, на сильных долях долгие ноты — двузвучием, как в шкатулке.
/// Под ней вальсовое «умпа-па»: бас pizzicato на первую долю (через такт —
/// квинта), мягкие двузвучия челесты на вторую и третью, тихие бубенцы. Внизу
/// тёплый пэд; в гармонии немного «волшебной» хроматики — E°7, D7, C9 → Cm9
/// и bVI (Gbmaj7) перед последним оборотом. Изредка высоко падают «снежинки».
_Song _winter() {
  final s = _Song(
    bpm: 94,
    beatsPerBar: 3,
    bars: 32,
    seed: 7007,
    chords: const [
      // A
      _Chord(46, [53, 58, 60, 62]), // Bbadd9
      _Chord(43, [50, 55, 58, 65]), // Gm7
      _Chord(48, [51, 55, 58, 62]), // Cm9
      _Chord(41, [51, 55, 58, 60]), // F9sus4
      // A′
      _Chord(50, [53, 57, 58, 62]), // Bbmaj7/D
      _Chord(51, [55, 58, 62, 65]), // Ebmaj9
      _Chord(52, [55, 58, 61, 64]), // E°7 — бас ползёт D → Eb → E → F
      _Chord(41, [53, 57, 60, 63]), // F7
      // B
      _Chord(51, [55, 58, 62, 65]), // Ebmaj9
      _Chord(50, [54, 57, 60, 62]), // D7
      _Chord(43, [53, 57, 58, 62]), // Gm9
      _Chord(48, [52, 55, 58, 62]), // C9
      // A″
      _Chord(48, [51, 55, 58, 62]), // Cm9
      _Chord(42, [54, 58, 61, 65]), // Gbmaj7
      _Chord(41, [53, 58, 60, 62]), // Bbadd9/F
      _Chord(41, [51, 55, 58, 60]), // F9sus4 → обратно в Bbadd9
    ],
  );
  // Второй такт каждого аккорда бас берёт другой звук (обычно квинту).
  const altBass = [
    41, 50, 43, 48, 53, 46, 46, 48, //
    46, 45, 50, 43, 43, 49, 53, 48, //
  ];
  // Двузвучия «па-па» на вторую и третью доли: Bb4 почти везде — общий звук.
  const pah = [
    [70, 74], [70, 74], [70, 75], [70, 75], //
    [69, 74], [67, 74], [67, 73], [69, 75], //
    [67, 74], [66, 72], [70, 74], [70, 76], //
    [70, 75], [70, 73], [70, 74], [70, 75], //
  ];

  _layPad(
    s,
    table: _table([1, 0.28, 0.1, 0.04, 0.015]),
    amp: 0.075,
    attack: 1.0,
    release: 1.8,
    detune: 8,
    wobble: 0.12,
  );
  _layBass(s, amp: 0.02, attack: 0.8, release: 1.6);

  // «Умпа-па»: щипок баса на первую долю, челеста на вторую и третью. Челеста
  // и бубенцы идут в шину пэда — без эха (оно смазало бы ритм), с реверберацией.
  const pizz = [
    [1.0, 1.0, 0.42],
    [2.0, 0.35, 0.22],
    [3.0, 0.12, 0.12],
    [4.0, 0.05, 0.07],
  ];
  for (var bar = 0; bar < s.bars; bar++) {
    final beat = (bar * s.beatsPerBar).toDouble();
    final c = bar ~/ 2;
    final root = bar.isEven;
    final note = root ? s.chords[c].bass : altBass[c];
    _pluck(
      s,
      s.bass,
      s.sec(beat) + s.jitter(3),
      _hz(note),
      root ? 0.08 : 0.062,
      pizz,
      attack: 0.007,
    );
    for (final (k, vel) in [(1, 1.0), (2, 0.8)]) {
      for (final m in pah[c]) {
        _bell(
          s,
          s.pad,
          s.sec(beat + k) + s.jitter(4),
          _hz(m),
          0.026 * vel,
          ratio: 1,
          index: 0.35,
          indexDecay: 0.06,
          decay: 0.55,
          attack: 0.004,
        );
      }
    }
  }

  // Бубенцы: на вторую и третью доли, в начале фразы — встряхивание связки, в
  // её последнем такте — дробь восьмыми с крещендо. От A к B громче, в A″ тише.
  const level = [0.55, 0.75, 1.0, 0.8];
  for (var bar = 0; bar < s.bars; bar++) {
    final beat = (bar * s.beatsPerBar).toDouble();
    final amp = 0.045 * level[bar ~/ 8];
    if (bar % 8 == 0) {
      _jingle(s, s.pad, s.sec(beat) + 0.004, amp * 0.9, hits: 7, spread: 0.09);
    }
    if (bar % 8 == 7) {
      for (var k = 0; k < 6; k++) {
        final at = s.sec(beat + k / 2) + s.jitter(3);
        _jingle(s, s.pad, at, amp * (0.3 + 0.65 * k / 5));
      }
    } else {
      _jingle(s, s.pad, s.sec(beat + 1) + s.jitter(3), amp * 0.8);
      _jingle(s, s.pad, s.sec(beat + 2) + s.jitter(3), amp * 0.6);
    }
  }

  // Мелодия. Ноты: высота и длительность в долях, «|» — тактовая черта.
  final melody = _score(
    s,
    // A: нисходящая секвенция «снежинок» и подъём к полукаденции.
    'D6:2 Eb6:.5 D6:.5 | C6:1 F5:2 | Bb5:2 C6:.5 Bb5:.5 | A5:1 D5:2 | '
    'G5:1 C6:1 D6:1 | Eb6:2 D6:.5 C6:.5 | F6:2 Eb6:1 | C6:3 | '
    // A′: то же начало, затем выше — к уменьшённому E°7 и доминанте.
    'D6:2 Eb6:.5 D6:.5 | A5:1 F5:2 | Bb5:2 D6:.5 F6:.5 | G6:1 F6:2 | '
    'G6:1 E6:1 Db6:1 | Bb5:3 | A5:1 C6:1 Eb6:1 | F6:3 | '
    // B: «вздохи» секстой вверх, вершина A6 и спуск.
    'G5:1 Eb6:2 | D6:1 Bb5:2 | F#5:1 D6:2 | C6:1 A5:2 | '
    'Bb5:1 D6:1 F6:1 | A6:2 F6:1 | G6:1 E6:2 | D6:2 C6:1 | '
    // A″: начало ступенью выше, Gbmaj7 и затакт F–Bb–C обратно к D6 петли.
    'Eb6:2 F6:.5 Eb6:.5 | D6:1 G5:2 | Db6:2 Bb5:.5 Db6:.5 | F6:3 | '
    'D6:2 C6:1 | Bb5:3 | Eb6:2 C6:1 | F5:1 Bb5:1 C6:1',
  );
  // Колокольчик-челеста: основной тон, тихая октава и изгибные моды
  // пластинки (×2.76, ×5.40, ×8.93) — «стеклянный» звон, быстро гаснущий.
  const celesta = [
    [1.0, 1.0, 1.3],
    [2.0, 0.1, 0.45],
    [2.756, 0.2, 0.3],
    [5.404, 0.07, 0.11],
    [8.933, 0.02, 0.05],
  ];
  for (final e in melody) {
    final at = s.sec(e.beat) + s.jitter();
    _pluck(s, s.lead, at, _hz(e.midi), 0.085 * e.vel, celesta);
    // Долгая нота на сильной доле — двузвучием: ближайший звук аккорда на
    // 3–5 полутонов ниже.
    if (e.beat % s.beatsPerBar == 0 && e.dur >= 2) {
      final tones = s.chordAt(e.beat).tones;
      for (var m = e.midi - 3; m >= e.midi - 5; m--) {
        if (!tones.contains(m % 12)) continue;
        _pluck(s, s.lead, at + 0.012, _hz(m), 0.04 * e.vel, celesta);
        break;
      }
    }
  }

  // Снежинки: редкие высокие ноты на сетке восьмых (в среднем ~12 за петлю)
  // из звуков аккорда; иногда вторая, ниже, — снежинка «падает».
  for (var k = 0; k < s.totalBeats * 2; k++) {
    if (s.rng.nextDouble() >= 0.06) continue;
    final beat = k / 2;
    final pool = _pool(s.chordAt(beat).tones.toList(), 94, 103);
    var i = s.rng.nextInt(pool.length);
    final vel = 0.5 + 0.5 * s.rng.nextDouble();
    final count = s.rng.nextDouble() < 0.25 ? 2 : 1;
    for (var j = 0; j < count; j++) {
      final at = s.sec(beat + j / 2) + s.jitter();
      _pluck(s, s.air, at, _hz(pool[i]), 0.03 * vel * (1 - 0.3 * j), celesta);
      i = math.max(0, i - 1);
    }
  }
  return _mix(
    s,
    echoBeats: 1.5, // полтакта — повтор ложится между долями вальса
    echoFeedback: 0.3,
    echoWet: 0.2,
    room: 0.9,
    damp: 0.3,
    reverbWet: 0.32,
    padSend: 0.3,
    lowpass: 9500,
  );
}

// ── Партитура ────────────────────────────────────────────────────────────────

/// Аккорд петли: нота баса, голоса пэда (MIDI) и, если нужно, свой лад для
/// мелодии над ним (классы высот 0..11; null — лад темы).
class _Chord {
  const _Chord(this.bass, this.pad, [this.scale]);
  final int bass;
  final List<int> pad;
  final List<int>? scale;

  Set<int> get tones => {bass % 12, for (final m in pad) m % 12};
}

/// Петля: темп, размер, аккорды (поровну тактов на каждый) и шины, в которые
/// инструменты дописывают ноты. Длина буфера [n] — ровно длина петли.
class _Song {
  _Song({
    required this.bpm,
    required this.beatsPerBar,
    required this.bars,
    required this.chords,
    required int seed,
  }) : rng = math.Random(seed);

  /// Номинальный темп; реальный чуть подогнан под AAC-кадры (см. [n]).
  final double bpm;
  final int beatsPerBar;
  final int bars;
  final List<_Chord> chords;
  final math.Random rng;

  late final double totalBeats = (bars * beatsPerBar).toDouble();
  late final double chordBeats = totalBeats / chords.length;

  /// Длина петли в сэмплах. Подогнана к целому числу AAC-кадров (1024
  /// сэмпла) с учётом разгона (priming, 2112 сэмплов) кодера Apple: тогда в
  /// конце файла нет хвоста-заполнителя, и даже плеер, который срезает только
  /// разгон, а метку конца (iTunSMPB) не читает, крутит петлю без паузы.
  /// Темп от этого сдвигается меньше чем на 0,03 %.
  late final int n = _alignToAacFrames(totalBeats * 60 / bpm * kSampleRate);

  /// Секунд на долю — из точной длины петли; реальный темп [realBpm].
  late final double secPerBeat = n / kSampleRate / totalBeats;
  double get realBpm => 60 / secPerBeat;

  late final Float64List pad = Float64List(n);
  late final Float64List bass = Float64List(n);
  late final Float64List lead = Float64List(n); // мелодия
  late final Float64List air = Float64List(n); // звёзды, мерцание

  /// Готовое сведение (до нормализации громкости).
  late final Float64List master;

  /// Доли → секунды.
  double sec(double beats) => beats * secPerBeat;

  _Chord chordAt(double beat) =>
      chords[(beat / chordBeats).floor() % chords.length];

  /// Живая неровность: сдвиг ноты на ±[ms] мс.
  double jitter([double ms = 6]) => (rng.nextDouble() * 2 - 1) * ms / 1000;

  /// Дописать ноту в шину ПО КРУГУ: всё, что вылезает за конец петли,
  /// попадает в её начало. [fn] вызывается по порядку для t = 0, 1/sr, …
  /// (инструменты держат в замыкании фазы осцилляторов). Края ноты
  /// сглаживаются (1 мс / 30 мс), чтобы обрезка хвоста не щёлкала.
  void add(
    Float64List bus,
    double startSec,
    double lenSec,
    double Function(double t) fn,
  ) {
    final start = (startSec * kSampleRate).round();
    final m = math.min((lenSec * kSampleRate).round(), n);
    const fadeIn = 44;
    final fadeOut = math.min(1323, m ~/ 4);
    for (var i = 0; i < m; i++) {
      var v = fn(i / kSampleRate);
      if (i < fadeIn) v *= i / fadeIn;
      final left = m - 1 - i;
      if (left < fadeOut) v *= left / fadeOut;
      bus[(start + i) % n] += v;
    }
  }
}

/// Ближайшая к [samples] длина, при которой разгон кодера + петля = целое
/// число AAC-кадров.
int _alignToAacFrames(double samples) =>
    ((samples + kAacPriming) / kAacFrame).round() * kAacFrame - kAacPriming;

class _Ev {
  _Ev(this.beat, this.midi, this.vel);
  final double beat;
  final int midi;
  final double vel;

  /// Расстояние до следующей ноты, в долях.
  double dur = 1;
}

/// Ритм фразы длиной в аккорд: сетка [grid] долей, вероятности ноты на доле и
/// между долями; последние [tailRest] долей — «вдох» перед следующей фразой.
List<double> _rhythm(
  _Song s, {
  double grid = 0.5,
  double onBeat = 0.7,
  double offBeat = 0.3,
  double tailRest = 1,
}) {
  final r = <double>[0];
  for (var b = grid; b < s.chordBeats - tailRest - 1e-9; b += grid) {
    final onTheBeat = (b - b.roundToDouble()).abs() < 1e-9;
    if (s.rng.nextDouble() < (onTheBeat ? onBeat : offBeat)) r.add(b);
  }
  return r;
}

/// Мелодия секвенцией: ритм и контур (шаги по ладу) придумываются один раз на
/// фразу и повторяются над каждым аккордом с небольшими мутациями — так
/// получается узнаваемый мотив, а не случайная россыпь нот. На сильных долях
/// нота притягивается к ближайшему звуку аккорда, фраза начинается рядом с
/// концом предыдущей (плавное голосоведение), не уползая к краям диапазона.
List<_Ev> _motifLine(
  _Song s, {
  required List<int> scale,
  required int lo,
  required int hi,
  required List<List<double>> rhythms,
  required double strongEvery,
  double rest = 0.1,
  double mutate = 0.2,
}) {
  final rng = s.rng;
  const steps = [-2, -1, -1, 0, 1, 1, 2];
  final contours = [
    for (final r in rhythms)
      [for (var i = 0; i < r.length; i++) steps[rng.nextInt(steps.length)]],
  ];
  final center = (lo + hi) ~/ 2;
  final out = <_Ev>[];
  int? prev;
  for (var c = 0; c < s.chords.length; c++) {
    final chord = s.chords[c];
    final pool = _pool(chord.scale ?? scale, lo, hi);
    final tones = chord.tones;
    bool isTone(int m) => tones.contains(m % 12);
    final rhythm = rhythms[c % rhythms.length];
    final contour = contours[c % rhythms.length];
    final anchor = prev == null ? center : ((2 * prev + center) / 3).round();
    var idx = _nearestIdx(pool, anchor, isTone);
    for (var k = 0; k < rhythm.length; k++) {
      if (k > 0) {
        idx += rng.nextDouble() < mutate
            ? steps[rng.nextInt(steps.length)]
            : contour[k];
        if (idx < 0) idx = math.min(-idx, pool.length - 1);
        if (idx >= pool.length) idx = math.max(2 * pool.length - 2 - idx, 0);
      }
      final beat = rhythm[k];
      final strong = beat % strongEvery == 0;
      if (strong) idx = _nearestIdx(pool, pool[idx], isTone);
      if (!strong && rng.nextDouble() < rest) continue;
      final vel = strong ? 1.0 : 0.6 + 0.3 * rng.nextDouble();
      out.add(_Ev(c * s.chordBeats + beat, pool[idx], vel));
      prev = pool[idx];
    }
  }
  for (var i = 0; i < out.length; i++) {
    final next = i + 1 < out.length
        ? out[i + 1].beat
        : out[0].beat + s.totalBeats;
    out[i].dur = next - out[i].beat;
  }
  return out;
}

/// Все MIDI-ноты лада [pcs] в диапазоне [lo]..[hi].
List<int> _pool(List<int> pcs, int lo, int hi) => [
  for (var m = lo; m <= hi; m++)
    if (pcs.contains(m % 12)) m,
];

/// Индекс ноты из [pool], ближайшей к [target] среди подходящих под [ok].
int _nearestIdx(List<int> pool, int target, bool Function(int m) ok) {
  var best = -1;
  var bestDist = 1 << 30;
  for (var i = 0; i < pool.length; i++) {
    if (!ok(pool[i])) continue;
    final d = (pool[i] - target).abs();
    if (d < bestDist) {
      best = i;
      bestDist = d;
    }
  }
  return best >= 0 ? best : _nearestIdx(pool, target, (_) => true);
}

/// Мелодия, записанная нотами: 'D6:2 Eb6:.5 D6:.5 | C6:1 F5:2 | …' — высота
/// (буква, b/#, октава; C4 = MIDI 60) и длительность в долях, '-' — пауза,
/// '|' — тактовая черта. Проверяет, что каждый такт полон и тактов ровно
/// [_Song.bars]. Громкость: сильная доля 1, остальные доли 0,8, восьмые между
/// долями 0,65 — с небольшим разбросом.
List<_Ev> _score(_Song s, String text) {
  const letters = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11};
  final note = RegExp(r'^([A-G])([b#]?)(\d)$');
  final out = <_Ev>[];
  final bars = text.split('|');
  if (bars.length != s.bars) {
    throw StateError('В мелодии ${bars.length} тактов вместо ${s.bars}');
  }
  for (var bar = 0; bar < bars.length; bar++) {
    var beat = 0.0;
    for (final token in bars[bar].trim().split(RegExp(r'\s+'))) {
      final [name, len] = token.split(':');
      final dur = double.parse(len);
      if (name != '-') {
        final m = note.firstMatch(name)!;
        final accidental = switch (m[2]) {
          'b' => -1,
          '#' => 1,
          _ => 0,
        };
        final midi = 12 * (int.parse(m[3]!) + 1) + letters[m[1]]! + accidental;
        final vel = beat == 0
            ? 1.0
            : beat == beat.roundToDouble()
            ? 0.8
            : 0.65;
        out.add(
          _Ev(
            bar * s.beatsPerBar + beat,
            midi,
            vel * (0.94 + 0.06 * s.rng.nextDouble()),
          )..dur = dur,
        );
      }
      beat += dur;
    }
    if (beat != s.beatsPerBar) {
      throw StateError('Такт ${bar + 1}: $beat долей вместо ${s.beatsPerBar}');
    }
  }
  return out;
}

double _hz(num midi) => 440 * math.pow(2, (midi - 69) / 12).toDouble();

// ── Инструменты ──────────────────────────────────────────────────────────────

/// Пэд на все аккорды: каждый голос держится весь аккорд (+[overlap] с, чтобы
/// смена аккорда была плавным перетеканием, а не провалом).
void _layPad(
  _Song s, {
  required Float64List table,
  required double amp,
  double attack = 1.5,
  double release = 2.5,
  double detune = 7,
  int voices = 3,
  double wobble = 0.1,
  double wobbleRate = 0.12,
  double overlap = 0.3,
}) {
  for (var c = 0; c < s.chords.length; c++) {
    final start = s.sec(c * s.chordBeats);
    final hold = s.sec(s.chordBeats) + overlap;
    for (final m in s.chords[c].pad) {
      // Самые низкие голоса тише — чтобы низ не гудел.
      final a = m < 45 ? amp * 0.7 : amp;
      _padNote(
        s,
        s.pad,
        start,
        hold,
        _hz(m),
        a,
        table: table,
        attack: attack,
        release: release,
        detune: detune,
        voices: voices,
        wobble: wobble,
        wobbleRate: wobbleRate,
      );
    }
  }
}

/// Бас на основной тон каждого аккорда — мягкий, без атаки.
void _layBass(
  _Song s, {
  required double amp,
  double attack = 0.5,
  double release = 1.5,
}) {
  for (var c = 0; c < s.chords.length; c++) {
    final start = s.sec(c * s.chordBeats);
    final hold = s.sec(s.chordBeats) + 0.2;
    final w = 2 * math.pi * _hz(s.chords[c].bass);
    s.add(s.bass, start, hold + release, (t) {
      final env = _swell(t, attack, hold, release);
      return (math.sin(w * t) +
              0.2 * math.sin(2 * w * t) +
              0.06 * math.sin(3 * w * t)) *
          env *
          amp;
    });
  }
}

/// Огибающая «плавно вошёл — держится — плавно ушёл» (косинусные склоны).
double _swell(double t, double attack, double hold, double release) {
  final a = math.min(attack, hold);
  var env = t < a ? 0.5 - 0.5 * math.cos(math.pi * t / a) : 1.0;
  if (t > hold) {
    env *= 0.5 + 0.5 * math.cos(math.pi * math.min(1.0, (t - hold) / release));
  }
  return env;
}

/// Нота пэда: [voices] слегка расстроенных (±[detune] центов) осцилляторов по
/// волновой таблице со случайными фазами — «хоровое» биение, плюс медленное
/// дыхание громкости глубиной [wobble] (у каждой ноты свой темп и фаза).
void _padNote(
  _Song s,
  Float64List bus,
  double start,
  double hold,
  double freq,
  double amp, {
  required Float64List table,
  double attack = 1.5,
  double release = 2.5,
  double detune = 7,
  int voices = 3,
  double wobble = 0.1,
  double wobbleRate = 0.12,
}) {
  final phase = Float64List(voices);
  final inc = Float64List(voices);
  for (var v = 0; v < voices; v++) {
    phase[v] = s.rng.nextDouble();
    final cents = voices == 1 ? 0.0 : detune * (2 * v / (voices - 1) - 1);
    inc[v] = freq * math.pow(2, cents / 1200) / kSampleRate;
  }
  final lfoRate = wobbleRate * (0.7 + 0.6 * s.rng.nextDouble());
  final lfoPhase = s.rng.nextDouble() * 2 * math.pi;
  s.add(bus, start, hold + release, (t) {
    var v = 0.0;
    for (var k = 0; k < voices; k++) {
      v += _lookup(table, phase[k]);
      phase[k] += inc[k];
      if (phase[k] >= 1) phase[k] -= 1;
    }
    final lfo =
        1 -
        wobble * (0.5 + 0.5 * math.sin(2 * math.pi * lfoRate * t + lfoPhase));
    return v / voices * _swell(t, attack, hold, release) * lfo * amp;
  });
}

/// FM-колокольчик: синус, промодулированный синусом с частотой ×[ratio];
/// индекс модуляции быстро гаснет (яркий «дзинь» → чистый тон). Атака
/// [attack] не нулевая — без жёсткого щелчка.
void _bell(
  _Song s,
  Float64List bus,
  double start,
  double freq,
  double amp, {
  double ratio = 3.5,
  double index = 1,
  double indexDecay = 0.2,
  double decay = 1.5,
  double attack = 0.006,
}) {
  final w = 2 * math.pi * freq;
  final kEnv = math.exp(-1 / (decay * kSampleRate));
  final kIdx = math.exp(-1 / (indexDecay * kSampleRate));
  final kAtk = math.exp(-1 / (attack * kSampleRate));
  var env = 1.0, idx = index, atk = 1.0;
  s.add(bus, start, decay * 6.5, (t) {
    final v = math.sin(w * t + idx * math.sin(w * ratio * t)) * (1 - atk) * env;
    env *= kEnv;
    idx *= kIdx;
    atk *= kAtk;
    return v * amp;
  });
}

/// Щипок из синусов: [partials] — тройки (кратность, громкость, время спада);
/// у верхних обертонов спад короче, как у маримбы или калимбы.
void _pluck(
  _Song s,
  Float64List bus,
  double start,
  double freq,
  double amp,
  List<List<double>> partials, {
  double attack = 0.004,
}) {
  final ps = [
    for (final p in partials)
      if (p[0] * freq < 16000) p,
  ];
  final w = [for (final p in ps) 2 * math.pi * freq * p[0]];
  final env = Float64List.fromList([for (final p in ps) p[1]]);
  final k = [for (final p in ps) math.exp(-1 / (p[2] * kSampleRate))];
  final kAtk = math.exp(-1 / (attack * kSampleRate));
  var atk = 1.0;
  final longest = ps.map((p) => p[2]).reduce(math.max);
  s.add(bus, start, longest * 7, (t) {
    var v = 0.0;
    for (var i = 0; i < ps.length; i++) {
      v += env[i] * math.sin(w[i] * t);
      env[i] *= k[i];
    }
    v *= 1 - atk;
    atk *= kAtk;
    return v * amp;
  });
}

/// Электропиано (в духе Rhodes): FM 1:1 с гаснущим индексом — тёплое тело,
/// короткий тихий «язычок» на 7-й гармонике и лёгкое тремоло. После [hold]
/// нота глушится, как при отпускании клавиши.
void _ep(
  _Song s,
  Float64List bus,
  double start,
  double hold,
  double freq,
  double amp,
) {
  final w = 2 * math.pi * freq;
  const release = 0.45;
  s.add(bus, start, hold + release * 6, (t) {
    var env = (1 - math.exp(-t / 0.004)) * math.exp(-t / 2.2);
    if (t > hold) env *= math.exp(-(t - hold) / release);
    final index = 0.3 + math.exp(-t / 0.45);
    final body = math.sin(w * t + index * math.sin(w * t));
    final tine = 0.05 * math.exp(-t / 0.06) * math.sin(7 * w * t);
    final trem = 1 + 0.07 * math.sin(2 * math.pi * 3.1 * t);
    return (body + tine) * env * trem * amp;
  });
}

/// «Стекло» для авроры: плавная атака (нота разгорается), затем долгий спад.
/// Пара чуть расстроенных синусов даёт медленное мерцающее биение.
void _glass(
  _Song s,
  Float64List bus,
  double start,
  double freq,
  double amp, {
  double attack = 1.6,
  double decay = 2.6,
}) {
  final w = 2 * math.pi * freq;
  s.add(bus, start, attack + decay * 5.5, (t) {
    final env = t < attack
        ? 0.5 - 0.5 * math.cos(math.pi * t / attack)
        : math.exp(-(t - attack) / decay);
    final v =
        math.sin(w * t) +
        0.55 * math.sin(w * 1.0025 * t + 1.3) +
        0.22 * math.sin(2 * w * t + 0.7) +
        0.08 * math.sin(3 * w * t);
    return v * env * amp / 1.85;
  });
}

/// Бубенцы: короткий шорох — белый шум через полосовой фильтр (5–8 кГц) и
/// три высоких негармонических «звяка» чуть дольше. Связка звенит вразнобой:
/// [hits] микроударов в пределах [spread] с.
void _jingle(
  _Song s,
  Float64List bus,
  double start,
  double amp, {
  int hits = 3,
  double spread = 0.03,
}) {
  final rng = math.Random(s.rng.nextInt(1 << 30));
  final at = [
    for (var h = 0; h < hits; h++) h == 0 ? 0.0 : spread * rng.nextDouble(),
  ];
  final level = [
    for (var h = 0; h < hits; h++) h == 0 ? 1.0 : 0.3 + 0.5 * rng.nextDouble(),
  ];
  final ring = [
    for (var k = 0; k < 3; k++) 2 * math.pi * (3600 + 4200 * rng.nextDouble()),
  ];
  // Полосовой биквад (RBJ, пик 0 дБ), добротность ~1,4.
  final w0 = 2 * math.pi * (5000 + 3000 * rng.nextDouble()) / kSampleRate;
  final alpha = math.sin(w0) / (2 * 1.4);
  final a0 = 1 + alpha;
  final b0 = alpha / a0;
  final a1 = -2 * math.cos(w0) / a0;
  final a2 = (1 - alpha) / a0;
  var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0;
  s.add(bus, start, spread + 0.4, (t) {
    var rattle = 0.0, tone = 0.0;
    for (var h = 0; h < hits; h++) {
      final dt = t - at[h];
      if (dt < 0) continue;
      rattle += level[h] * math.exp(-dt / 0.02);
      tone += level[h] * math.exp(-dt / 0.06);
    }
    final x = rng.nextDouble() * 2 - 1;
    final y = b0 * (x - x2) - a1 * y1 - a2 * y2;
    x2 = x1;
    x1 = x;
    y2 = y1;
    y1 = y;
    var bells = 0.0;
    for (final w in ring) {
      bells += math.sin(w * t);
    }
    return (y * rattle + 0.06 * bells * tone) * amp;
  });
}

// ── Волновые таблицы ─────────────────────────────────────────────────────────

const int _kTableSize = 2048;

/// Один период волны из гармоник с амплитудами [harmonics] (1-я, 2-я, …),
/// нормированный к ±1. Мало гармоник с быстрым спадом — «тёплый» мягкий звук.
Float64List _table(List<double> harmonics) {
  final t = Float64List(_kTableSize + 1);
  var peak = 0.0;
  for (var i = 0; i < _kTableSize; i++) {
    final x = 2 * math.pi * i / _kTableSize;
    var v = 0.0;
    for (var h = 0; h < harmonics.length; h++) {
      v += harmonics[h] * math.sin((h + 1) * x);
    }
    t[i] = v;
    peak = math.max(peak, v.abs());
  }
  for (var i = 0; i < _kTableSize; i++) {
    t[i] /= peak;
  }
  t[_kTableSize] = t[0]; // страж для интерполяции
  return t;
}

double _lookup(Float64List table, double phase) {
  final x = phase * _kTableSize;
  final i = x.toInt();
  return table[i] + (table[i + 1] - table[i]) * (x - i);
}

// ── Сведение и эффекты (всё по кругу) ────────────────────────────────────────

/// Сведение: мелодия и «воздух» идут в эхо; пэд (частично), мелодия и эхо — в
/// реверб; сверху мягкий ФНЧ мастера и срез постоянной составляющей.
_Song _mix(
  _Song s, {
  required double echoBeats,
  required double echoFeedback,
  required double echoWet,
  required double room,
  required double damp,
  required double reverbWet,
  required double padSend,
  required double lowpass,
}) {
  final n = s.n;
  final melody = Float64List(n);
  for (var i = 0; i < n; i++) {
    melody[i] = s.lead[i] + s.air[i];
  }
  final echo = _echo(melody, s.sec(echoBeats), echoFeedback);
  final send = Float64List(n);
  for (var i = 0; i < n; i++) {
    send[i] = s.pad[i] * padSend + melody[i] + echo[i] * echoWet;
  }
  final wet = _reverb(send, room: room, damp: damp);
  final out = Float64List(n);
  for (var i = 0; i < n; i++) {
    out[i] =
        s.pad[i] +
        s.bass[i] +
        melody[i] +
        echo[i] * echoWet +
        wet[i] * reverbWet;
  }
  return s..master = _tone(out, lowpass);
}

/// Прогнать фильтр с памятью [tick] по петле дважды и вернуть второй проход.
/// Первый проход «разогревает» состояние хвостом конца петли, так что эхо и
/// реверб из конца звучат и в начале, — это установившийся отклик на
/// бесконечно повторяемую петлю (хвосты гаснут за секунды, петля — 40+ с).
Float64List _circular(Float64List x, double Function(double v) tick) {
  for (var i = 0; i < x.length; i++) {
    tick(x[i]);
  }
  final y = Float64List(x.length);
  for (var i = 0; i < x.length; i++) {
    y[i] = tick(x[i]);
  }
  return y;
}

/// Эхо с обратной связью (только «мокрый» сигнал); в петле обратной связи
/// однополюсный ФНЧ — каждый повтор чуть глуше предыдущего.
Float64List _echo(
  Float64List x,
  double delaySec,
  double feedback, {
  double damp = 0.35,
}) {
  final d = (delaySec * kSampleRate).round();
  final buf = Float64List(d);
  var pos = 0;
  var low = 0.0;
  return _circular(x, (v) {
    final out = buf[pos];
    low += (out - low) * (1 - damp);
    buf[pos] = v + low * feedback;
    pos = pos + 1 == d ? 0 : pos + 1;
    return out;
  });
}

/// Моно-реверб по схеме Freeverb: 8 параллельных гребёнок с затуханием верхов
/// ([room] — обратная связь, длина хвоста; [damp] — глушение) и 4
/// последовательных всепропускающих фильтра для плотности.
Float64List _reverb(
  Float64List x, {
  required double room,
  required double damp,
}) {
  const combLens = [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617];
  const allpassLens = [556, 441, 341, 225];
  final combs = [for (final l in combLens) Float64List(l)];
  final combPos = List<int>.filled(combLens.length, 0);
  final combLow = Float64List(combLens.length);
  final allpasses = [for (final l in allpassLens) Float64List(l)];
  final allpassPos = List<int>.filled(allpassLens.length, 0);
  return _circular(x, (v) {
    final input = v * 0.125;
    var out = 0.0;
    for (var c = 0; c < combs.length; c++) {
      final buf = combs[c];
      final p = combPos[c];
      final y = buf[p];
      combLow[c] = y * (1 - damp) + combLow[c] * damp;
      buf[p] = input + combLow[c] * room;
      combPos[c] = p + 1 == buf.length ? 0 : p + 1;
      out += y;
    }
    for (var a = 0; a < allpasses.length; a++) {
      final buf = allpasses[a];
      final p = allpassPos[a];
      final b = buf[p];
      buf[p] = out + b * 0.5;
      out = b - out;
      allpassPos[a] = p + 1 == buf.length ? 0 : p + 1;
    }
    return out;
  });
}

/// Тон мастера: два однополюсных ФНЧ на [cutoff] (мягкий завал верхов,
/// ~12 дБ/окт) и ФВЧ на 20 Гц против постоянной составляющей.
Float64List _tone(Float64List x, double cutoff) {
  final a = 1 - math.exp(-2 * math.pi * cutoff / kSampleRate);
  const r = 1 - 2 * math.pi * 20 / kSampleRate;
  var l1 = 0.0, l2 = 0.0, xPrev = 0.0, yPrev = 0.0;
  return _circular(x, (v) {
    l1 += (v - l1) * a;
    l2 += (l1 - l2) * a;
    final y = l2 - xPrev + r * yPrev;
    xPrev = l2;
    yPrev = y;
    return y;
  });
}

/// Привести петлю к целевому RMS, но не выше потолка пиков.
Float64List _normalize(Float64List x) {
  var sum = 0.0, peak = 0.0;
  for (final v in x) {
    sum += v * v;
    peak = math.max(peak, v.abs());
  }
  final rms = math.sqrt(sum / x.length);
  final gain = math.min(
    _fromDb(kTargetRmsDb) / rms,
    _fromDb(kPeakCeilingDb) / peak,
  );
  for (var i = 0; i < x.length; i++) {
    x[i] *= gain;
  }
  return x;
}

double _fromDb(double db) => math.pow(10, db / 20).toDouble();
double _toDb(double v) => 20 * math.log(math.max(v, 1e-12)) / math.ln10;

// ── Проверка петли ───────────────────────────────────────────────────────────

/// Пик, RMS и проверка стыка: скачок sample[L-1] → sample[0] (и вторая
/// разность — излом) сравниваются с распределением тех же величин по всей
/// петле; плюс громкость первых и последних полсекунды — нет ли провала.
class _Stats {
  _Stats._(
    this.seconds,
    this.peakDb,
    this.rmsDb,
    this.rmsAbove150Db,
    this.jump,
    this.diffMedian,
    this.diffP99,
    this.bend,
    this.bendP99,
    this.headDb,
    this.tailDb,
  );

  factory _Stats.of(Float64List x) {
    final n = x.length;
    var peak = 0.0, sum = 0.0;
    final d1 = Float64List(n);
    final d2 = Float64List(n);
    for (var i = 0; i < n; i++) {
      final v = x[i];
      final p = x[(i - 1 + n) % n];
      final pp = x[(i - 2 + n) % n];
      peak = math.max(peak, v.abs());
      sum += v * v;
      d1[i] = (v - p).abs();
      d2[i] = (v - 2 * p + pp).abs();
    }
    final jump = d1[0];
    final bend = math.max(d2[0], d2[1]);
    final s1 = Float64List.fromList(d1.sublist(2))..sort();
    final s2 = Float64List.fromList(d2.sublist(2))..sort();

    // Грубая оценка «на динамике телефона»: RMS выше ~150 Гц.
    final a = math.exp(-2 * math.pi * 150 / kSampleRate);
    var hp = 0.0, prev = 0.0, sumHi = 0.0;
    for (var i = 0; i < n; i++) {
      hp = a * (hp + x[i] - prev);
      prev = x[i];
      sumHi += hp * hp;
    }

    double rmsOf(int from, int to) {
      var e = 0.0;
      for (var i = from; i < to; i++) {
        e += x[i] * x[i];
      }
      return math.sqrt(e / (to - from));
    }

    const half = kSampleRate ~/ 2;
    return _Stats._(
      n / kSampleRate,
      _toDb(peak),
      _toDb(math.sqrt(sum / n)),
      _toDb(math.sqrt(sumHi / n)),
      jump,
      s1[s1.length ~/ 2],
      s1[(s1.length * 0.99).floor()],
      bend,
      s2[(s2.length * 0.99).floor()],
      _toDb(rmsOf(0, half)),
      _toDb(rmsOf(n - half, n)),
    );
  }

  final double seconds, peakDb, rmsDb, rmsAbove150Db;
  final double jump, diffMedian, diffP99, bend, bendP99, headDb, tailDb;

  bool get seamless =>
      jump <= diffP99 && bend <= bendP99 && headDb > rmsDb - 12;

  String describe(String id, _Song song) {
    String f(double v, [int d = 1]) => v.toStringAsFixed(d);
    String e(double v) => v.toStringAsExponential(2);
    return '${id.padRight(7)} ${f(song.realBpm, 2)} BPM, '
        '${song.bars}×${song.beatsPerBar}, ${f(seconds, 2)} с | пик ${f(peakDb)} дБFS, '
        'RMS ${f(rmsDb)} дБFS (выше 150 Гц ${f(rmsAbove150Db)}) | '
        'стык: скачок ${e(jump)} (соседние: медиана ${e(diffMedian)}, '
        'p99 ${e(diffP99)}), излом ${e(bend)} (p99 ${e(bendP99)}) | '
        'RMS первых/последних 0,5 с ${f(headDb)}/${f(tailDb)} дБ'
        '${seamless ? '' : '  ← ПРОВЕРИТЬ'}';
  }
}

// ── Файлы ────────────────────────────────────────────────────────────────────

/// WAV → AAC в контейнере .m4a системным afconvert (macOS); если его нет —
/// ffmpeg с аппаратным кодеком aac_at.
void _toAac(String wav, String m4a) {
  ProcessResult r;
  try {
    r = Process.runSync('afconvert', [
      '-f', 'm4af', '-d', 'aac', '-b', '$kAacBitrate', '-q', '127', //
      wav, m4a,
    ]);
  } on ProcessException {
    r = Process.runSync('ffmpeg', [
      '-y', '-loglevel', 'error', '-i', wav, //
      '-c:a', 'aac_at', '-b:a', '$kAacBitrate', m4a,
    ]);
  }
  if (r.exitCode != 0) {
    throw StateError('Не удалось закодировать $wav → $m4a:\n${r.stderr}');
  }
  _clearMp4Times(m4a);
}

/// Кодер пишет в заголовки MP4 (mvhd/tkhd/mdhd) время создания файла —
/// обнуляем его, чтобы повторный запуск давал побайтно тот же .m4a и git не
/// видел изменений там, где их нет.
void _clearMp4Times(String path) {
  final file = File(path);
  final b = file.readAsBytesSync();
  final d = ByteData.sublistView(b);
  void walk(int from, int to) {
    var o = from;
    while (o + 8 <= to) {
      var size = d.getUint32(o);
      if (size == 1) size = d.getUint64(o + 8);
      if (size == 0) size = to - o;
      if (size < 8 || o + size > to) return;
      final type = String.fromCharCodes(b, o + 4, o + 8);
      if (type == 'moov' || type == 'trak' || type == 'mdia') {
        walk(o + 8, o + size);
      } else if (type == 'mvhd' || type == 'tkhd' || type == 'mdhd') {
        // version 0: два 32-битных времени, version 1 — два 64-битных.
        final timesLen = b[o + 8] == 1 ? 16 : 8;
        b.fillRange(o + 12, o + 12 + timesLen, 0);
      }
      o += size;
    }
  }

  walk(0, b.length);
  file.writeAsBytesSync(b);
}

/// Кодирует моно 16-бит PCM WAV (как в tool/gen_sfx.dart).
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
