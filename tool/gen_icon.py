#!/usr/bin/env python3
"""Иконка приложения Cubeway — вариант «flat минимал».

Полупрозрачная скруглённая плитка + жирная белая стрелка на фиолетово-розовом
градиенте. Рисуем в SVG, растеризуем через rsvg-convert в 1024x1024 PNG.
Три ассета для flutter_launcher_icons:
  assets/icon/icon.png        — фон + плитка + стрелка (iOS и legacy Android)
  assets/icon/background.png  — только градиент (Android adaptive background)
  assets/icon/foreground.png  — плитка + стрелка на прозрачном (adaptive foreground)

Запуск: python3 tool/gen_icon.py   (затем rsvg-convert — см. соседние команды)
"""
import os

S = 1024
BG0, BG1 = "#7C4DFF", "#FF5CA8"   # диагональный градиент фона


def arrow_pts(cx, cy, k):
    P = [(0, -150), (102, -22), (46, -22), (46, 146),
         (-46, 146), (-46, -22), (-102, -22)]
    return " ".join(f"{cx + x*k:.1f},{cy + y*k:.1f}" for x, y in P)


DEFS = f'''
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="{BG0}"/><stop offset="1" stop-color="{BG1}"/>
    </linearGradient>
    <linearGradient id="tile" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.22"/>
      <stop offset="1" stop-color="#FFFFFF" stop-opacity="0.06"/>
    </linearGradient>
    <filter id="soft" x="-60%" y="-60%" width="220%" height="220%">
      <feGaussianBlur stdDeviation="16"/>
    </filter>
  </defs>'''


def logo(scale):
    """Плитка + стрелка, отмасштабированные вокруг центра холста."""
    W, R = 560, 128
    x = (S - W) / 2
    return f'''
  <g transform="translate({S/2},{S/2}) scale({scale}) translate({-S/2},{-S/2})">
    <ellipse cx="{S/2}" cy="{x + W + 8}" rx="220" ry="34" fill="#2A0B45" opacity="0.22" filter="url(#soft)"/>
    <rect x="{x}" y="{x}" width="{W}" height="{W}" rx="{R}" fill="url(#tile)"
          stroke="#FFFFFF" stroke-opacity="0.5" stroke-width="6"/>
    <polygon points="{arrow_pts(S/2, S/2 + 14, 1.28)}" fill="#000000" opacity="0.16"
             stroke="#000000" stroke-opacity="0.16" stroke-width="18" stroke-linejoin="round"/>
    <polygon points="{arrow_pts(S/2, S/2, 1.28)}" fill="#FFFFFF"
             stroke="#FFFFFF" stroke-width="18" stroke-linejoin="round"/>
  </g>'''


def svg(body):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" '
            f'viewBox="0 0 {S} {S}">{DEFS}{body}</svg>')


def main():
    os.makedirs('assets/icon', exist_ok=True)
    bg = f'<rect width="{S}" height="{S}" fill="url(#bg)"/>'
    open('assets/icon/icon.svg', 'w').write(svg(bg + logo(1.0)))
    open('assets/icon/background.svg', 'w').write(svg(bg))
    # Foreground крупнее (launcher-icons добавляет 16% inset).
    open('assets/icon/foreground.svg', 'w').write(svg(logo(1.34)))
    print('SVG иконки (flat) сгенерированы в assets/icon/')


if __name__ == '__main__':
    main()
