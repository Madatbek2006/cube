#!/usr/bin/env python3
"""Несколько вариантов логотипа Cubeway (SVG → PNG через rsvg-convert).

Каждый вариант рисуется чисто (без «недоделанных» углов). Складываем в
assets/icon/variants/<name>.png и собираем контактный лист для выбора.
"""
import os

S = 1024

# ── Общие помощники ──────────────────────────────────────────────────────────

def poly(pts):
    return " ".join(f"{x:.2f},{y:.2f}" for x, y in pts)

# Точки блок-стрелки вверх (локальные, центр 0,0). Масштаб ~ высота 300.
def arrow_pts(cx=0, cy=0, k=1.0):
    P = [(0,-150),(102,-22),(46,-22),(46,146),(-46,146),(-46,-22),(-102,-22)]
    return [(cx + x*k, cy + y*k) for x, y in P]

def sky_bg(c0="#5FB1FF", c1="#CFE8FF", glow=True):
    g = (f'<rect width="{S}" height="{S}" fill="url(#gGlow)"/>' if glow else '')
    return (f'<rect width="{S}" height="{S}" fill="url(#bg)"/>{g}', c0, c1)

def wrap(defs, body):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" '
            f'viewBox="0 0 {S} {S}">{defs}{body}</svg>')

def bg_defs(c0, c1):
    return f'''
    <linearGradient id="bg" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="{c0}"/><stop offset="1" stop-color="{c1}"/>
    </linearGradient>
    <radialGradient id="gGlow" cx="0.5" cy="0.42" r="0.62">
      <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.42"/>
      <stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/>
    </radialGradient>
    <filter id="soft" x="-60%" y="-60%" width="220%" height="220%">
      <feGaussianBlur stdDeviation="14"/>
    </filter>'''

def arrow_svg(cx, cy, k=1.0, extra=""):
    return f'''
    <polygon points="{poly(arrow_pts(cx, cy+11*k, k))}" fill="#000000" opacity="0.18"
             stroke="#000000" stroke-opacity="0.18" stroke-width="{14*k}" stroke-linejoin="round"/>
    <polygon points="{poly(arrow_pts(cx, cy, k))}" fill="#FFFFFF"
             stroke="#FFFFFF" stroke-width="{14*k}" stroke-linejoin="round" {extra}/>'''


# ── Вариант 1: «Chunky cube» — два скруглённых квадрата (чистый, без швов) ─────

def v_chunky(front="#FF9C79", front2="#F15A34", back="#D64A26", back2="#B23A16",
             bg=("#5FB1FF", "#CFE8FF"), arrow=True, name="1 chunky"):
    W, R = 470, 76
    D = 74
    x, y = (S - W) / 2 - D/2, (S - W) / 2 + D/2   # чуть влево-вниз, чтобы центрировать с глубиной
    defs = f'''<defs>{bg_defs(*bg)}
      <linearGradient id="cf" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0" stop-color="{front}"/><stop offset="1" stop-color="{front2}"/></linearGradient>
      <linearGradient id="cb" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0" stop-color="{back}"/><stop offset="1" stop-color="{back2}"/></linearGradient>
      <linearGradient id="gloss" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.85"/>
        <stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/></linearGradient></defs>'''
    body, c0, c1 = sky_bg(*bg)
    cx, cy = x + W/2, y + W/2
    body += f'''
    <ellipse cx="{cx}" cy="{y+W+26}" rx="215" ry="38" fill="#0B3A66" opacity="0.20" filter="url(#soft)"/>
    <rect x="{x+D}" y="{y-D}" width="{W}" height="{W}" rx="{R}" fill="url(#cb)"/>
    <rect x="{x}" y="{y}" width="{W}" height="{W}" rx="{R}" fill="url(#cf)"/>
    <rect x="{x+28}" y="{y+24}" width="{W-56}" height="150" rx="52" fill="url(#gloss)" opacity="0.5"/>'''
    if arrow:
        body += arrow_svg(cx, cy)
    return name, wrap(defs, body)


# ── Вариант 2: изометрический куб (3 грани) со стрелкой на лицевой грани ───────

def v_iso(top="#FFD0BB", left="#FF8A61", right="#E85C39",
          bg=("#5FB1FF", "#CFE8FF"), name="2 iso"):
    s = 210
    dx, dy = 0.866 * s, 0.5 * s
    # вершины (центр-передняя G в 0,0)
    E, F, H = (0, -s), (dx, -dy), (-dx, -dy)
    B, C, D = (dx, dy), (0, s), (-dx, dy)
    G = (0, 0)
    TOP = [E, F, G, H]; RIGHT = [B, C, G, F]; LEFT = [D, C, G, H]
    tx, ty = S/2, S/2 - 6
    defs = f'''<defs>{bg_defs(*bg)}
      <linearGradient id="lt" x1="0" y1="0" x2="0.4" y2="1">
        <stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="#FFC1A4"/></linearGradient>
      <linearGradient id="ll" x1="0" y1="0" x2="1" y2="0.6">
        <stop offset="0" stop-color="{left}"/><stop offset="1" stop-color="#F0713F"/></linearGradient>
      <linearGradient id="lr" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0" stop-color="{right}"/><stop offset="1" stop-color="#C94A25"/></linearGradient></defs>'''
    body, _, _ = sky_bg(*bg)
    # матрица для стрелки на ЛЕВОЙ грани (D,C,G,H): плоскость, «вверх» = к G
    # локальные x→(H-G), y→(C-G): a=Hx, b=Hy, c=Cx, d=Cy (в долях /100)
    ax, ay = (H[0]-G[0])/100, (H[1]-G[1])/100
    bx, by = (C[0]-G[0])/100, (C[1]-G[1])/100
    # центр левой грани в локальных (50,50)
    body += f'''
    <g transform="translate({tx},{ty})">
      <ellipse cx="0" cy="{s+34}" rx="205" ry="36" fill="#0B3A66" opacity="0.20" filter="url(#soft)"/>
      <polygon points="{poly(TOP)}" fill="url(#lt)" stroke="url(#lt)" stroke-width="26" stroke-linejoin="round"/>
      <polygon points="{poly(RIGHT)}" fill="url(#lr)" stroke="url(#lr)" stroke-width="26" stroke-linejoin="round"/>
      <polygon points="{poly(LEFT)}" fill="url(#ll)" stroke="url(#ll)" stroke-width="26" stroke-linejoin="round"/>
      <g transform="matrix({ax:.4f},{ay:.4f},{bx:.4f},{by:.4f},0,0)">
        {arrow_svg(50, 50, 0.28)}
      </g>
    </g>'''
    return name, wrap(defs, body)


# ── Вариант 3: мини-кластер из кубиков (лицо игры) ────────────────────────────

def v_cluster(bg=("#5FB1FF", "#CFE8FF"), name="3 cluster"):
    s = 118
    dx, dy = 0.866 * s, 0.5 * s
    def cube(cx, cy, top, left, right, arrow=False):
        E, F, H = (0,-s),(dx,-dy),(-dx,-dy); B,C,D=(dx,dy),(0,s),(-dx,dy); G=(0,0)
        out = f'<g transform="translate({cx},{cy})">'
        out += f'<polygon points="{poly([E,F,G,H])}" fill="{top}" stroke="{top}" stroke-width="16" stroke-linejoin="round"/>'
        out += f'<polygon points="{poly([B,C,G,F])}" fill="{right}" stroke="{right}" stroke-width="16" stroke-linejoin="round"/>'
        out += f'<polygon points="{poly([D,C,G,H])}" fill="{left}" stroke="{left}" stroke-width="16" stroke-linejoin="round"/>'
        if arrow:
            ax,ay=(H[0]-G[0])/100,(H[1]-G[1])/100; bx,by=(C[0]-G[0])/100,(C[1]-G[1])/100
            out += f'<g transform="matrix({ax:.4f},{ay:.4f},{bx:.4f},{by:.4f},0,0)">{arrow_svg(50,52,0.34)}</g>'
        return out + '</g>'
    defs = f'<defs>{bg_defs(*bg)}</defs>'
    body, _, _ = sky_bg(*bg)
    cx, cy = S/2, S/2
    body += f'<ellipse cx="{cx}" cy="{cy+250}" rx="250" ry="46" fill="#0B3A66" opacity="0.18" filter="url(#soft)"/>'
    # нижний ряд: два кубика; сверху один со стрелкой
    body += cube(cx-dx, cy+dy+20, "#7FD4C0", "#3FB89C", "#2FA187")           # teal слева
    body += cube(cx+dx, cy+dy+20, "#FFD37A", "#F5B63C", "#E09A22")           # gold справа
    body += cube(cx, cy-6, "#FFB49A", "#FF8A61", "#E85C39", arrow=True)      # coral сверху
    return name, wrap(defs, body)


# ── Вариант 4: плоский минимал — скруглённый квадрат + стрелка ────────────────

def v_flat(name="4 flat"):
    W, R = 560, 128
    x = (S - W) / 2
    defs = f'''<defs>
      <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
        <stop offset="0" stop-color="#7C4DFF"/><stop offset="1" stop-color="#FF5CA8"/></linearGradient>
      <linearGradient id="tile" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.20"/>
        <stop offset="1" stop-color="#FFFFFF" stop-opacity="0.06"/></linearGradient>
      <filter id="soft" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="16"/></filter></defs>'''
    body = f'<rect width="{S}" height="{S}" fill="url(#bg)"/>'
    body += f'''
    <ellipse cx="{S/2}" cy="{x+W+8}" rx="220" ry="34" fill="#2A0B45" opacity="0.22" filter="url(#soft)"/>
    <rect x="{x}" y="{x}" width="{W}" height="{W}" rx="{R}" fill="url(#tile)"
          stroke="#FFFFFF" stroke-opacity="0.5" stroke-width="6"/>
    {arrow_svg(S/2, S/2, 1.28)}'''
    return name, wrap(defs, body)


# ── Вариант 5: цветовая альтернатива — синий куб на тёплом фоне ───────────────

def v_blue(name="5 blue"):
    return v_chunky(front="#7FC7FF", front2="#3D9BF0", back="#2E86D8", back2="#1E6FBE",
                    bg=("#FFE0B8", "#FFF3E0"), name=name)


VARIANTS = [v_chunky, v_iso, v_cluster, v_flat, v_blue]


def main():
    out = 'assets/icon/variants'
    os.makedirs(out, exist_ok=True)
    for fn in VARIANTS:
        name, svg = fn()
        slug = name.split(' ', 1)[1]
        open(f'{out}/{slug}.svg', 'w').write(svg)
        print('wrote', slug)


if __name__ == '__main__':
    main()
