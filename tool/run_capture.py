#!/usr/bin/env python3
"""Run any capture tool with the temporary app-source patches from tiny3d_compat.py.

Usage: python3 tool/run_capture.py tool/preview_ui.dart
"""
import sys

sys.dont_write_bytecode = True  # no __pycache__ in the repo
from tiny3d_compat import flutter_test, patched_sources  # noqa: E402


if __name__ == '__main__':
    with patched_sources():
        flutter_test(sys.argv[1])
