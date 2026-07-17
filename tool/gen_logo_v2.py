#!/usr/bin/env python3
"""Cubeway — набор «премиальных» вариантов логотипа (SVG → PNG через rsvg-convert).

Ключевая идея бренда: глянцевый «конфетный» изокуб + фирменная стрелка запуска
(механика tap-away). Пишем SVG в assets/icon/variants2/<name>.svg и собираем
контактный лист variants2/_sheet.svg для быстрого выбора.

Все id в defs суффиксируются uid варианта — чтобы вложить варианты в один
контактный лист без коллизий.
"""
import os

S = 1024

# ── Цвет ──────────────────────────────────────────────────────────────────────

def _hx(c):
    c = c.lstrip('#'); return tuple(int(c[i:i+2], 16) for i in (0, 2, 4))
def _rgb(t):
    return '#%02X%02X%02X' % tuple(max(0, min(255, round(v))) for v in t)
def mix(a, b, k):
    A, B = _hx(a), _hx(b); return _rgb(tuple(A[i] + (B[i] - A[i]) * k for i in range(3)))
def light(c, k): return mix(c, '#FFFFFF', k)
def dark(c, k):  return mix(c, '#000000', k)

# Конфетная палитра игры (из cube_visuals.dart).
CORAL  = '#FF5A5F'
ORANGE = '#FF9F2E'
GOLD   = '#FFD34E'
GREEN  = '#57CE6B'
BLUE   = '#3BB4F6'
PURPLE = '#7A6CF0'
PINK   = '#F067C2'
TEAL   = '#2FD6C3'

def poly(pts): return " ".join(f"{x:.2f},{y:.2f}" for x, y in pts)

# Блок-стрелка вверх (локальные координаты, центр ~0,0).
ARROW = [(0, -150), (102, -22), (46, -22), (46, 146), (-46, 146), (-46, -22), (-102, -22)]
def arrow_pts(cx, cy, k): return [(cx + x*k, cy + y*k) for x, y in ARROW]
def arrow_svg(cx, cy, k):
    return (f'<polygon points="{poly(arrow_pts(cx, cy+12*k, k))}" fill="#000000" opacity="0.20" '
            f'stroke="#000000" stroke-opacity="0.20" stroke-width="{16*k:.2f}" stroke-linejoin="round"/>'
            f'<polygon points="{poly(arrow_pts(cx, cy, k))}" fill="#FFFFFF" '
            f'stroke="#FFFFFF" stroke-width="{16*k:.2f}" stroke-linejoin="round"/>')

# ── Общие defs ────────────────────────────────────────────────────────────────

def soft_filter(uid, dev=16):
    return f'<filter id="soft{uid}" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="{dev}"/></filter>'

def bg_radial(uid, c0, c1, cx=0.5, cy=0.42, r=0.78):
    return (f'<radialGradient id="bg{uid}" cx="{cx}" cy="{cy}" r="{r}">'
            f'<stop offset="0" stop-color="{c0}"/><stop offset="1" stop-color="{c1}"/></radialGradient>',
            f'<rect width="{S}" height="{S}" fill="url(#bg{uid})"/>')

# ── Изокуб ────────────────────────────────────────────────────────────────────

def cube_defs(uid, base):
    return f'''
      <linearGradient id="ct{uid}" x1="0" y1="0" x2="0.35" y2="1">
        <stop offset="0" stop-color="{light(base,0.48)}"/><stop offset="1" stop-color="{light(base,0.26)}"/></linearGradient>
      <linearGradient id="cl{uid}" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="{light(base,0.08)}"/><stop offset="1" stop-color="{dark(base,0.12)}"/></linearGradient>
      <linearGradient id="cr{uid}" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="{dark(base,0.16)}"/><stop offset="1" stop-color="{dark(base,0.36)}"/></linearGradient>
      <linearGradient id="gl{uid}" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.55"/>
        <stop offset="0.7" stop-color="#FFFFFF" stop-opacity="0"/></linearGradient>'''

def cube(cx, cy, s, base, uid, arrow=False, ak=0.30):
    """Скруглённый изокуб с центром (cx,cy) и «радиусом» s. Свет: верх ярче,
    левая грань средняя, правая тёмная. Стрелка (если есть) — на левой грани."""
    dx, dy = 0.8660254*s, 0.5*s
    E=(cx,cy-s); F=(cx+dx,cy-dy); H=(cx-dx,cy-dy)
    B=(cx+dx,cy+dy); C=(cx,cy+s); D=(cx-dx,cy+dy); G=(cx,cy)
    TOP=[E,F,G,H]; RIGHT=[F,B,C,G]; LEFT=[H,G,C,D]
    rw = s*0.11
    out  = f'<polygon points="{poly(TOP)}"   fill="url(#ct{uid})" stroke="{light(base,0.34)}" stroke-width="{rw:.2f}" stroke-linejoin="round"/>'
    out += f'<polygon points="{poly(RIGHT)}" fill="url(#cr{uid})" stroke="{dark(base,0.24)}"  stroke-width="{rw:.2f}" stroke-linejoin="round"/>'
    out += f'<polygon points="{poly(LEFT)}"  fill="url(#cl{uid})" stroke="{base}"             stroke-width="{rw:.2f}" stroke-linejoin="round"/>'
    # глянец на верхней грани
    out += f'<polygon points="{poly([E,F,G,H])}" fill="url(#gl{uid})" opacity="0.6"/>'
    # рим-лайт по верхним рёбрам
    out += (f'<polyline points="{poly([F,E,H])}" fill="none" stroke="{light(base,0.6)}" '
            f'stroke-width="{s*0.028:.2f}" stroke-linecap="round" stroke-linejoin="round" opacity="0.75"/>')
    # тонкий тёмный шов между левой и правой гранью — добавляет объём
    out += f'<line x1="{G[0]}" y1="{G[1]}" x2="{C[0]}" y2="{C[1]}" stroke="{dark(base,0.4)}" stroke-width="{s*0.012:.2f}" opacity="0.5"/>'
    if arrow:
        ax, ay = (H[0]-G[0])/100, (H[1]-G[1])/100
        bx, by = (C[0]-G[0])/100, (C[1]-G[1])/100
        out += f'<g transform="matrix({ax:.4f},{ay:.4f},{bx:.4f},{by:.4f},{cx},{cy})">{arrow_svg(50,50,ak)}</g>'
    return out

def shadow(cx, cy, rx, ry, uid, op=0.22):
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="#0A2A4A" opacity="{op}" filter="url(#soft{uid})"/>'

def wrap(defs, body):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" '
            f'viewBox="0 0 {S} {S}">{defs}{body}</svg>')

# ── Варианты ──────────────────────────────────────────────────────────────────

def v_hero(base, bg, name, uid=None, ak=0.34):
    uid = uid or name
    dg, bgrect = bg_radial(uid, *bg)
    defs = f'<defs>{dg}{soft_filter(uid)}{cube_defs(uid, base)}</defs>'
    s = 250; cx, cy = S/2, S/2 - 8
    body = bgrect
    body += shadow(cx, cy + s + 40, s*1.02, s*0.20, uid, 0.26)
    body += cube(cx, cy, s, base, uid, arrow=True, ak=ak)
    return name, defs, body

# Стрелка поменьше (было 0.34).
def v_coral():  return v_hero(CORAL,  ('#79ABE6', '#3E639C'), 'coral', ak=0.26)
def v_blue():   return v_hero(BLUE,   ('#FFE6C6', '#F2B171'), 'blue')
def v_purple(): return v_hero(PURPLE, ('#FFE6A8', '#F2B94A'), 'purple')

def v_stack(name='stack'):
    uid = name
    dg, bgrect = bg_radial(uid, '#EEF4FF', '#C6DAF4', cy=0.4, r=0.85)
    defs = (f'<defs>{dg}{soft_filter(uid)}'
            f'{cube_defs(uid+"a", TEAL)}{cube_defs(uid+"b", GOLD)}{cube_defs(uid+"c", CORAL)}</defs>')
    s = 150; dx, dy = 0.8660254*s, 0.5*s
    cx, cy = S/2, S/2 - 20
    body = bgrect
    body += shadow(cx, cy + 250, 260, 48, uid, 0.18)
    body += cube(cx - dx, cy + dy + 24, s, TEAL, uid+'a')          # низ слева — бирюза
    body += cube(cx + dx, cy + dy + 24, s, GOLD, uid+'b')          # низ справа — золото
    body += cube(cx,      cy - 8,       s, CORAL, uid+'c', arrow=True, ak=0.40)  # верх — коралл, стрелка
    return name, defs, body

def v_launch(name='launch'):
    uid = name
    dg, bgrect = bg_radial(uid, '#7CB0EC', '#3A63A8', cy=0.5, r=0.82)
    defs = (f'<defs>{dg}{soft_filter(uid)}'
            f'{cube_defs(uid+"a", TEAL)}{cube_defs(uid+"b", GOLD)}{cube_defs(uid+"c", CORAL)}'
            f'<linearGradient id="streak{uid}" x1="0" y1="1" x2="0" y2="0">'
            f'<stop offset="0" stop-color="#FFFFFF" stop-opacity="0"/>'
            f'<stop offset="1" stop-color="#FFFFFF" stop-opacity="0.5"/></linearGradient></defs>')
    s = 150; dx, dy = 0.8660254*s, 0.5*s
    cx, cy = S/2, S/2 + 70
    body = bgrect
    body += shadow(cx, cy + 250, 265, 48, uid, 0.20)
    # база: два кубика в лунке (между ними пустое место — откуда вылетел третий)
    body += cube(cx - dx, cy + dy, s, TEAL, uid+'a')
    body += cube(cx + dx, cy + dy, s, GOLD, uid+'b')
    # трейл-стрики вверх из лунки
    launch_y = cy - 320
    for off in (-42, 0, 42):
        body += (f'<rect x="{cx+off-11}" y="{launch_y+150}" width="22" height="200" rx="11" '
                 f'fill="url(#streak{uid})" opacity="0.85"/>')
    # взлетающий кубик со стрелкой — крупнее и выше
    body += shadow(cx, launch_y + s + 26, s*0.92, s*0.16, uid, 0.18)
    body += cube(cx, launch_y, s*1.06, CORAL, uid+'c', arrow=True, ak=0.40)
    return name, defs, body

def v_emblem(name='emblem'):
    uid = name
    defs = (f'<defs>'
            f'<linearGradient id="bg{uid}" x1="0" y1="0" x2="1" y2="1">'
            f'<stop offset="0" stop-color="#FF6B5A"/><stop offset="0.5" stop-color="#FF4D9D"/>'
            f'<stop offset="1" stop-color="#7A6CF0"/></linearGradient>'
            f'{soft_filter(uid)}{cube_defs(uid, "#FFFFFF")}'
            # белый куб: переопределяем грани в оттенках белого для читаемого эмблемного вида
            f'<linearGradient id="ct{uid}" x1="0" y1="0" x2="0.35" y2="1">'
            f'<stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#F0F3FF"/></linearGradient>'
            f'<linearGradient id="cl{uid}" x1="0" y1="0" x2="0" y2="1">'
            f'<stop offset="0" stop-color="#E7ECFA"/><stop offset="1" stop-color="#D3DBF2"/></linearGradient>'
            f'<linearGradient id="cr{uid}" x1="0" y1="0" x2="0" y2="1">'
            f'<stop offset="0" stop-color="#C3CEEC"/><stop offset="1" stop-color="#A9B7DF"/></linearGradient></defs>')
    body = f'<rect width="{S}" height="{S}" fill="url(#bg{uid})"/>'
    s = 232; cx, cy = S/2, S/2 - 4
    body += shadow(cx, cy + s + 30, s*0.98, s*0.18, uid, 0.24)
    # у белого куба стрелку рисуем цветной (кораллом), иначе бы слилась
    dx, dy = 0.8660254*s, 0.5*s
    E=(cx,cy-s); F=(cx+dx,cy-dy); H=(cx-dx,cy-dy)
    B=(cx+dx,cy+dy); C=(cx,cy+s); D=(cx-dx,cy+dy); G=(cx,cy)
    body += f'<polygon points="{poly([E,F,G,H])}" fill="url(#ct{uid})" stroke="#FFFFFF" stroke-width="{s*0.11:.2f}" stroke-linejoin="round"/>'
    body += f'<polygon points="{poly([F,B,C,G])}" fill="url(#cr{uid})" stroke="#B7C3E8" stroke-width="{s*0.11:.2f}" stroke-linejoin="round"/>'
    body += f'<polygon points="{poly([H,G,C,D])}" fill="url(#cl{uid})" stroke="#DCE3F6" stroke-width="{s*0.11:.2f}" stroke-linejoin="round"/>'
    ax, ay = (H[0]-G[0])/100, (H[1]-G[1])/100
    bx, by = (C[0]-G[0])/100, (C[1]-G[1])/100
    arrow_col = (f'<polygon points="{poly(arrow_pts(50,50,0.34))}" fill="#FF4D7D" '
                 f'stroke="#FF4D7D" stroke-width="{16*0.34:.2f}" stroke-linejoin="round"/>')
    body += f'<g transform="matrix({ax:.4f},{ay:.4f},{bx:.4f},{by:.4f},{cx},{cy})">{arrow_col}</g>'
    return name, defs, body

VARIANTS = [v_coral, v_blue, v_purple, v_stack, v_launch, v_emblem]

# ── Финальные ассеты иконки (выбран вариант «coral», стрелка ak=0.26) ─────────
# Три файла для flutter_launcher_icons:
#   assets/icon/icon.png        — фон + куб + стрелка (iOS и legacy Android, web)
#   assets/icon/background.png  — только фон-градиент (Android adaptive background)
#   assets/icon/foreground.png  — куб + стрелка на прозрачном (adaptive foreground)

ICON_BASE = CORAL
ICON_BG   = ('#79ABE6', '#3E639C')
ICON_AK   = 0.26
ICON_S    = 250

def emit_icons(out='assets/icon'):
    uid = 'ic'
    dg, bgrect = bg_radial(uid, *ICON_BG)
    cdefs = cube_defs(uid, ICON_BASE)
    cx, cy = S/2, S/2 - 8

    # icon.svg — полная композиция
    defs = f'<defs>{dg}{soft_filter(uid)}{cdefs}</defs>'
    body = (bgrect
            + shadow(cx, cy + ICON_S + 40, ICON_S*1.02, ICON_S*0.20, uid, 0.26)
            + cube(cx, cy, ICON_S, ICON_BASE, uid, arrow=True, ak=ICON_AK))
    open(f'{out}/icon.svg', 'w').write(wrap(defs, body))

    # background.svg — только градиент
    open(f'{out}/background.svg', 'w').write(wrap(f'<defs>{dg}</defs>', bgrect))

    # foreground.svg — куб на прозрачном, по центру (для adaptive)
    fdefs = f'<defs>{soft_filter(uid)}{cdefs}</defs>'
    fbody = (shadow(S/2, S/2 + ICON_S + 40, ICON_S*1.02, ICON_S*0.18, uid, 0.20)
             + cube(S/2, S/2, ICON_S, ICON_BASE, uid, arrow=True, ak=ICON_AK))
    open(f'{out}/foreground.svg', 'w').write(wrap(fdefs, fbody))
    print('wrote icon/background/foreground (coral, ak=%.2f)' % ICON_AK)

# ── Вывод ─────────────────────────────────────────────────────────────────────

def main():
    out = 'assets/icon/variants2'
    os.makedirs(out, exist_ok=True)
    cells = []
    for fn in VARIANTS:
        name, defs, body = fn()
        open(f'{out}/{name}.svg', 'w').write(wrap(defs, body))
        cells.append((name, defs, body))
        print('wrote', name)

    # Контактный лист 3×2 (по 512 на ячейку) + подписи.
    cols, cell = 3, 512
    rows = (len(cells) + cols - 1) // cols
    W, Hh = cols*cell, rows*(cell+56)
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{Hh}" viewBox="0 0 {W} {Hh}">',
             f'<rect width="{W}" height="{Hh}" fill="#12161C"/>']
    for i, (name, defs, body) in enumerate(cells):
        cxs = (i % cols) * cell
        cys = (i // cols) * (cell + 56)
        parts.append(f'<svg x="{cxs}" y="{cys}" width="{cell}" height="{cell}" viewBox="0 0 {S} {S}">{defs}{body}</svg>')
        parts.append(f'<text x="{cxs+cell/2}" y="{cys+cell+34}" fill="#E8EDF5" font-family="Helvetica,Arial" '
                     f'font-size="30" font-weight="600" text-anchor="middle">{i+1}. {name}</text>')
    parts.append('</svg>')
    open(f'{out}/_sheet.svg', 'w').write(''.join(parts))
    print('wrote _sheet')

if __name__ == '__main__':
    import sys
    if len(sys.argv) > 1 and sys.argv[1] == 'icons':
        emit_icons()
    else:
        main()
