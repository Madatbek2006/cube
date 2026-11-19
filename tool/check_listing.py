#!/usr/bin/env python3
"""Check Google Play listing texts in store/listing/<lang>.md against Play limits.

Each file has four `## ` sections in this order: title, short description,
full description, release notes ("What's new"). Prints the length of every
field and exits non-zero if any is over its limit or empty.
"""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
FIELDS = [('title', 30), ('short', 80), ('full', 4000), ('notes', 500)]


def sections(text):
    parts = text.split('\n## ')[1:]
    return [p.split('\n', 1)[1].strip() if '\n' in p else '' for p in parts]


def main():
    ok = True
    for path in sorted((ROOT / 'store/listing').glob('*.md')):
        values = sections(path.read_text(encoding='utf-8'))
        if len(values) != len(FIELDS):
            print(f'{path.name}: expected {len(FIELDS)} sections, got {len(values)}')
            ok = False
            continue
        report = []
        for (name, limit), value in zip(FIELDS, values):
            bad = not value or len(value) > limit
            ok &= not bad
            report.append(f'{name} {len(value)}/{limit}{"  <-- !" if bad else ""}')
        print(f'{path.name}: ' + ', '.join(report))
    sys.exit(0 if ok else 1)


if __name__ == '__main__':
    main()
