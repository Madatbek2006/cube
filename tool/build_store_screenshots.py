#!/usr/bin/env python3
"""Render Google Play screenshots (phone and Play Games on PC) from the real game screens.

Runs tool/render_store_screenshots.dart with the temporary compatibility
patches from tiny3d_compat.py; app source is restored afterwards.
"""
import sys

sys.dont_write_bytecode = True  # no __pycache__ in the repo
from tiny3d_compat import flutter_test, patched_sources  # noqa: E402


if __name__ == '__main__':
    with patched_sources():
        flutter_test('tool/render_store_screenshots.dart')
