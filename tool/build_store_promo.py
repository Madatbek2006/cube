#!/usr/bin/env python3
"""Render Cubeway promo videos for Google Play (phone 9:16, Play Games on PC 16:9).

Captures the real game with tool/render_store_promo.dart (temporary patches from
tiny3d_compat.py; app source is restored afterwards), then mixes the game's own
sounds at the recorded events and writes store/video/cubeway_promo_{phone,pc}.mp4.
"""
from array import array
import json
import shutil
import subprocess
import sys
import wave

sys.dont_write_bytecode = True  # no __pycache__ in the repo
from tiny3d_compat import ROOT, flutter_test, patched_sources  # noqa: E402

BUILD = ROOT / 'build/store_video'
OUT = ROOT / 'store/video'
RATE = 44100


def mix_audio(events, duration, path):
    samples = [0] * round(duration * RATE)
    for event in events:
        with wave.open(str(ROOT / 'assets/audio' / (event['sound'] + '.wav'))) as source:
            assert source.getframerate() == RATE
            assert source.getnchannels() == 1 and source.getsampwidth() == 2
            audio = array('h', source.readframes(source.getnframes()))
        if sys.byteorder != 'little':
            audio.byteswap()
        offset = round(event['time'] * RATE)
        for index, value in enumerate(audio[:max(0, len(samples) - offset)]):
            samples[offset + index] += value
    # Peak at -3 dBFS: YouTube only turns loud videos down, never quiet ones up.
    peak = max(1, max(abs(value) for value in samples))
    gain = 0.708 * 32767 / peak
    pcm = array('h', (max(-32768, min(32767, round(value * gain))) for value in samples))
    if sys.byteorder != 'little':
        pcm.byteswap()
    with wave.open(str(path), 'wb') as target:
        target.setparams((1, 2, RATE, len(samples), 'NONE', 'not compressed'))
        target.writeframes(pcm.tobytes())


def finish(name, ffmpeg):
    meta = json.loads((BUILD / f'promo_{name}_events.json').read_text())
    wav = BUILD / f'promo_{name}_audio.wav'
    mix_audio(meta['events'], meta['duration'], wav)
    out = OUT / f'cubeway_promo_{name}.mp4'
    subprocess.run([
        ffmpeg, '-y', '-hide_banner', '-loglevel', 'error',
        '-i', str(BUILD / f'promo_{name}_silent.mp4'), '-i', str(wav),
        '-map', '0:v', '-map', '1:a', '-c:v', 'copy',
        '-c:a', 'aac', '-b:a', '160k', '-ar', '48000', '-ac', '2',
        '-shortest', '-movflags', '+faststart', str(out),
    ], check=True)
    # Contact sheet for a quick look (not for upload).
    subprocess.run([
        ffmpeg, '-y', '-hide_banner', '-loglevel', 'error', '-i', str(out),
        '-vf', 'fps=1/2.5,scale=-2:320,tile=5x2', '-frames:v', '1',
        str(BUILD / f'promo_{name}_sheet.jpg'),
    ], check=True)
    print(out)


if __name__ == '__main__':
    ffmpeg = shutil.which('ffmpeg')
    if ffmpeg is None:
        raise RuntimeError('ffmpeg is required to encode the videos.')
    if '--finish-only' not in sys.argv:  # re-mix audio without re-capturing frames
        with patched_sources(manual_engine_ticks=True):
            flutter_test('tool/render_store_promo.dart', FFMPEG=ffmpeg)
    for name in ('phone', 'pc'):
        finish(name, ffmpeg)
