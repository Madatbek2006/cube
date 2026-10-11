"""Create the Cubeway Google Play preview from real Flutter frames.

Run: python3 tool/build_store_video.py
Requires the project's Flutter SDK, cached dependencies and ffmpeg.
All temporary compatibility changes to app source and lockfile are restored.
"""
from array import array
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import wave

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'store' / 'video'


def finish_video():
    rate = 44100
    samples = [0] * (30 * rate)
    events = json.loads((OUT / 'sound_events.json').read_text())
    for event in events:
        with wave.open(str(ROOT / 'assets' / 'audio' / (event['sound'] + '.wav'))) as source:
            assert source.getframerate() == rate
            assert source.getnchannels() == 1 and source.getsampwidth() == 2
            audio = array('h', source.readframes(source.getnframes()))
            if sys.byteorder != 'little':
                audio.byteswap()
        offset = round(event['time'] * rate)
        for index, value in enumerate(audio):
            if offset + index < len(samples):
                samples[offset + index] += round(value * 0.8)
    pcm = array('h', (max(-32768, min(32767, value)) for value in samples))
    if sys.byteorder != 'little':
        pcm.byteswap()
    with wave.open(str(OUT / 'game_audio.wav'), 'wb') as target:
        target.setparams((1, 2, rate, len(samples), 'NONE', 'not compressed'))
        target.writeframes(pcm.tobytes())
    # Shorten the victory hold while preserving all other gameplay clips.
    filters = (
        '[0:v]split=2[v0][v1];'
        '[v0]trim=start=0:end=10,setpts=PTS-STARTPTS[va];'
        '[v1]trim=start=13:end=30,setpts=PTS-STARTPTS[vb];'
        '[1:a]asplit=2[a0][a1];'
        '[a0]atrim=start=0:end=10,asetpts=PTS-STARTPTS[aa];'
        '[a1]atrim=start=13:end=30,asetpts=PTS-STARTPTS[ab];'
        '[va][aa][vb][ab]concat=n=2:v=1:a=1[v][a]'
    )
    subprocess.run([
        'ffmpeg', '-y', '-hide_banner', '-loglevel', 'error',
        '-i', str(OUT / 'cubeway_gameplay_silent.mp4'),
        '-i', str(OUT / 'game_audio.wav'), '-filter_complex', filters,
        '-map', '[v]', '-map', '[a]', '-c:v', 'libx264', '-preset', 'medium',
        '-crf', '18', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '160k',
        '-ar', '48000', '-ac', '2', '-movflags', '+faststart',
        str(OUT / 'Cubeway_Google_Play.mp4'),
    ], check=True)
    subprocess.run([
        'ffmpeg', '-y', '-hide_banner', '-loglevel', 'error',
        '-i', str(OUT / 'Cubeway_Google_Play.mp4'), '-vf',
        'fps=1/3,scale=216:384,tile=5x2', '-frames:v', '1',
        str(OUT / 'preview_contact_sheet.jpg'),
    ], check=True)


def capture():
    game = ROOT / 'lib/game/tap_away_game.dart'
    screen = ROOT / 'lib/ui/game_screen.dart'
    lock = ROOT / 'pubspec.lock'
    originals = {p: p.read_bytes() for p in (game, screen, lock)}
    try:
        text = game.read_text()
        # The local tiny3d revision added Engine3D.theme; avoid its name clash.
        text = text.replace('CubeTheme get theme =>', 'CubeTheme get cubeTheme =>')
        text = text.replace('=> theme.palette', '=> cubeTheme.palette')
        text = text.replace('color: theme.fogColor', 'color: cubeTheme.fogColor')
        text = text.replace('unawaited(Sfx.preload());', '// Audio is mixed offline for capture.')
        text = text.replace('final List<CubeEntity> _cubes = [];',
            'final List<CubeEntity> _cubes = [];\n  List<CubeEntity> get videoCubes => _cubes;')
        game.write_text(text)
        text = screen.read_text().replace('game.theme', 'game.cubeTheme')
        text = text.replace('Engine3DView(engine: game),',
            'TickerMode(enabled: false, child: Engine3DView(engine: game)),')
        screen.write_text(text)
        env = dict(os.environ)
        flutter = shutil.which('flutter')
        if flutter is None:
            raise RuntimeError('Flutter is required to capture the game.')
        env['FLUTTER_ROOT'] = str(Path(flutter).resolve().parents[1])
        subprocess.run([flutter, 'pub', 'get', '--offline'], cwd=ROOT, env=env, check=True)
        subprocess.run([flutter, 'test', '--no-pub', '--reporter', 'expanded',
            'tool/render_store_video.dart'], cwd=ROOT, env=env, check=True)
    finally:
        for path, content in originals.items():
            path.write_bytes(content)


if __name__ == '__main__':
    if '--finish-only' not in sys.argv:
        capture()
    finish_video()
    print(OUT / 'Cubeway_Google_Play.mp4')
