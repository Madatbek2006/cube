"""Temporary app-source patches for capturing the real game in widget tests.

Captures are silent: audio players have no platform in tests, so the game's
sound preload is switched off. Optionally the engine view stops its own ticker
so a capture can step the game frame by frame. Patches live only inside the
with-block; the original bytes of app source and the lockfile are restored
afterwards.
"""
from contextlib import contextmanager
import os
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / 'lib/game/tap_away_game.dart'
SCREEN = ROOT / 'lib/ui/game_screen.dart'
LOCK = ROOT / 'pubspec.lock'


@contextmanager
def patched_sources(manual_engine_ticks=False):
    """manual_engine_ticks: the engine view stops its own ticker so a capture
    can step the game frame by frame while UI animations keep running."""
    originals = {p: p.read_bytes() for p in (GAME, SCREEN, LOCK)}
    try:
        GAME.write_text(
            GAME.read_text().replace('unawaited(Sfx.preload());', '// Silent capture.'))
        if manual_engine_ticks:
            text = SCREEN.read_text().replace(
                'Engine3DView(engine: game),',
                'TickerMode(enabled: false, child: Engine3DView(engine: game)),')
            SCREEN.write_text(text)
        yield
    finally:
        for path, content in originals.items():
            path.write_bytes(content)


def flutter_test(path, **extra_env):
    flutter = shutil.which('flutter')
    if flutter is None:
        raise RuntimeError('Flutter is required to capture the game.')
    env = dict(os.environ, FLUTTER_ROOT=str(Path(flutter).resolve().parents[1]), **extra_env)
    subprocess.run([flutter, 'test', path], cwd=ROOT, env=env, check=True)
