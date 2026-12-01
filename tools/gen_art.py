#!/usr/bin/env python3
"""Kervanya vektör görselleri: SVG olarak çizilir, rsvg-convert ile PNG'ye çevrilir.
AI görselleri gelene kadar eksik görselleri tutarlı bir stille doldurur.
Kullanım: python3 tools/gen_art.py [grup ...]   (grup yoksa hepsi)
Stil: koyu kahve dış çizgi (#3a2318), düz renk + bir gölge + bir parlama, ışık sol üstten."""
import os, subprocess, sys, math, random

OUT = "assets/art"
OL = "#3a2318"


def render(svg_body, rel, size, vb=256, w=None, h=None):
    w = w or size
    h = h or size
    vbw = vb if isinstance(vb, (int, float)) else vb[0]
    vbh = vb if isinstance(vb, (int, float)) else vb[1]
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {vbw} {vbh}" '
           f'stroke-linejoin="round" stroke-linecap="round">{svg_body}</svg>')
    path = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".svg"
    open(tmp, "w").write(svg)
    subprocess.run(["rsvg-convert", "-w", str(w), "-h", str(h), "-o", path, tmp], check=True)
    os.remove(tmp)
    print(f"{rel:40s} {w}x{h}")


def shadow(cx=128, cy=214, rx=78, ry=16, a=0.28):
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="#3a2318" opacity="{a}"/>'


def S(w=6):
    return f'stroke="{OL}" stroke-width="{w}"'


# ---------------------------------------------------------------- koleksiyon
def items():
    I = {}
    # Kilim: rulo halı
    I["kilim"] = shadow() + f'''
<rect x="40" y="96" width="150" height="96" rx="10" fill="#c8453a" {S()}/>
<rect x="40" y="96" width="150" height="20" fill="#e0a93b" stroke="none"/>
<rect x="40" y="172" width="150" height="20" fill="#e0a93b" stroke="none"/>
<path d="M60 144 l18 -22 l18 22 l-18 22 z M114 144 l18 -22 l18 22 l-18 22 z" fill="#2fa39a" {S(4)}/>
<path d="M78 144 l18 -14 l18 14 l-18 14z" fill="#fff1c9" {S(3)}/>
<rect x="40" y="96" width="150" height="96" rx="10" fill="none" {S()}/>
<ellipse cx="190" cy="144" rx="30" ry="48" fill="#a63a2f" {S()}/>
<path d="M190 144 m-6 0 a6 9 0 1 1 12 0 a14 22 0 1 1 -28 0 a22 34 0 1 1 44 0" fill="none" stroke="#e0a93b" stroke-width="5"/>
<path d="M44 192 l-6 14 M60 192 l-4 14 M76 192 l-3 14 M92 192 l-2 14 M108 192 v14 M124 192 v14 M140 192 v14 M156 192 l2 14 M172 192 l3 14" stroke="#e0a93b" stroke-width="4"/>
<path d="M50 104 h110" stroke="#fff" stroke-width="4" opacity=".45"/>'''
    # İznik çinisi
    I["tile"] = shadow(rx=70) + f'''
<g transform="rotate(-8 128 128)">
<rect x="56" y="56" width="144" height="144" rx="12" fill="#f4efe4" {S()}/>
<rect x="68" y="68" width="120" height="120" rx="6" fill="none" stroke="#2c6bb3" stroke-width="6"/>
<path d="M128 170 C 128 140, 128 120, 128 100" stroke="#2f8a5a" stroke-width="6" fill="none"/>
<path d="M128 150 C 110 140, 100 150, 96 160 M128 150 C 146 140, 156 150, 160 160" stroke="#2f8a5a" stroke-width="6" fill="none"/>
<path d="M128 112 C 106 104, 104 82, 112 74 C 118 86, 124 90, 128 90 C 132 90, 138 86, 144 74 C 152 82, 150 104, 128 112 z" fill="#d23a3a" {S(4)}/>
<path d="M128 112 C 122 98, 124 86, 128 78 C 132 86, 134 98, 128 112z" fill="#2c6bb3" {S(3)}/>
<circle cx="78" cy="78" r="6" fill="#2fa39a"/><circle cx="178" cy="78" r="6" fill="#2fa39a"/>
<circle cx="78" cy="178" r="6" fill="#2fa39a"/><circle cx="178" cy="178" r="6" fill="#2fa39a"/>
<path d="M66 64 h80" stroke="#fff" stroke-width="5" opacity=".7"/>
</g>'''
    # Bakır ibrik
    I["copper"] = shadow(rx=62) + f'''
<path d="M84 110 C 60 70, 40 64, 30 70" fill="none" stroke="{OL}" stroke-width="14"/>
<path d="M84 110 C 60 70, 40 64, 30 70" fill="none" stroke="#c9733a" stroke-width="7"/>
<path d="M166 96 C 206 96, 210 150, 168 160" fill="none" stroke="{OL}" stroke-width="16"/>
<path d="M166 96 C 206 96, 210 150, 168 160" fill="none" stroke="#c9733a" stroke-width="8"/>
<path d="M104 60 h48 l-6 26 C 190 110, 192 196, 128 206 C 64 196, 66 110, 110 86 z" fill="#c9733a" {S()}/>
<path d="M150 98 C 176 120, 178 180, 140 198 C 168 170, 166 120, 150 98z" fill="#9a4f22" opacity=".8"/>
<path d="M100 60 h56 v-10 a28 10 0 0 0 -56 0z" fill="#b5652f" {S(5)}/>
<circle cx="128" cy="38" r="8" fill="#e0a93b" {S(4)}/>
<path d="M90 120 C 84 140, 86 160, 94 176" stroke="#ffd7a6" stroke-width="7" fill="none" opacity=".8"/>
<path d="M80 140 h96" stroke="#9a4f22" stroke-width="4" opacity=".7"/>'''
    # İpek ruloları
    I["silk"] = shadow(rx=84) + f'''
<g><rect x="40" y="120" width="140" height="56" rx="8" fill="#7d4bb3" {S()}/>
<ellipse cx="180" cy="148" rx="16" ry="28" fill="#5d338a" {S()}/>
<path d="M50 132 h110" stroke="#c9a6ef" stroke-width="6" opacity=".8"/></g>
<g><rect x="70" y="72" width="140" height="56" rx="8" fill="#e0a93b" {S()}/>
<ellipse cx="210" cy="100" rx="16" ry="28" fill="#b88420" {S()}/>
<path d="M80 84 h110" stroke="#fff1c9" stroke-width="6" opacity=".9"/></g>
<path d="M118 66 v116" stroke="#2fa39a" stroke-width="12"/>
<path d="M118 66 v116" stroke="{OL}" stroke-width="2" fill="none" opacity=".0"/>
<path d="M118 180 c -20 10, -30 24, -26 34 M118 180 c 20 10, 30 24, 26 34" stroke="#2fa39a" stroke-width="9" fill="none"/>
<circle cx="118" cy="180" r="10" fill="#2fa39a" {S(4)}/>'''
    # Çay çuvalı
    I["tea"] = shadow(rx=70) + f'''
<path d="M70 200 C 52 150, 64 96, 92 80 L 164 80 C 192 96, 204 150, 186 200 z" fill="#d9b98a" {S()}/>
<path d="M164 84 C 188 104, 196 160, 182 198 L 162 198 C 176 160, 172 110, 156 86z" fill="#b8956a" opacity=".85"/>
<path d="M92 80 C 100 64, 110 58, 128 58 C 146 58, 156 64, 164 80" fill="#5a8a3a" {S(5)}/>
<path d="M88 80 C 110 92, 146 92, 168 80" fill="none" stroke="#7a5230" stroke-width="7"/>
<ellipse cx="108" cy="58" rx="12" ry="7" fill="#4f9a3d" {S(3)} transform="rotate(-30 108 58)"/>
<ellipse cx="146" cy="54" rx="12" ry="7" fill="#6db84f" {S(3)} transform="rotate(25 146 54)"/>
<ellipse cx="200" cy="200" rx="12" ry="6" fill="#4f9a3d" {S(3)} transform="rotate(20 200 200)"/>
<ellipse cx="52" cy="206" rx="11" ry="6" fill="#6db84f" {S(3)} transform="rotate(-15 52 206)"/>
<path d="M88 120 c 0 30, 4 50, 12 70" stroke="#fff3dc" stroke-width="6" fill="none" opacity=".7"/>'''
    # Porselen vazo
    I["porcelain"] = shadow(rx=56) + f'''
<path d="M108 46 h40 v18 C 190 90, 196 170, 156 204 h-56 C 60 170, 66 90, 108 64z" fill="#f6f7fb" {S()}/>
<path d="M108 46 h40" stroke="{OL}" stroke-width="6"/>
<rect x="102" y="38" width="52" height="14" rx="5" fill="#2c5fa8" {S(4)}/>
<path d="M86 104 C 110 116, 146 116, 170 104" stroke="#2c5fa8" stroke-width="6" fill="none"/>
<path d="M90 176 C 114 186, 142 186, 166 176" stroke="#2c5fa8" stroke-width="6" fill="none"/>
<path d="M128 124 c -16 10, -16 30, 0 40 c 16 -10, 16 -30, 0 -40z" fill="#2c5fa8"/>
<path d="M104 144 c 6 -14, 14 -10, 24 0 c 10 -10, 18 -14, 24 0" stroke="#2c5fa8" stroke-width="5" fill="none"/>
<path d="M156 90 C 180 120, 176 170, 150 196 C 168 160, 168 120, 152 92z" fill="#cdd5e6" opacity=".8"/>
<path d="M94 100 C 86 124, 88 150, 98 170" stroke="#fff" stroke-width="7" fill="none"/>'''
    # Safran kasesi
    sp = "".join(f'<path d="M{x} {y} q {d} -14 {d*2} -22" stroke="#d6281f" stroke-width="5" fill="none"/>'
                 for x, y, d in [(78, 128, 4), (92, 126, -3), (104, 124, 5), (118, 122, -4), (130, 122, 3),
                                 (142, 124, -5), (156, 126, 4), (168, 128, -3), (110, 132, 6), (150, 132, -6)])
    I["saffron"] = shadow(rx=88) + f'''
<ellipse cx="128" cy="128" rx="88" ry="26" fill="#c2381f" {S()}/>
{sp}
<path d="M40 128 C 44 186, 212 186, 216 128 C 200 148, 56 148, 40 128z" fill="#a8743e" {S()}/>
<path d="M40 128 C 44 186, 212 186, 216 128" fill="none" {S()}/>
<path d="M160 160 C 190 150, 206 140, 212 132 C 206 160, 186 176, 150 180z" fill="#7d5128" opacity=".7"/>
<path d="M58 146 C 74 162, 96 168, 112 170" stroke="#d8a76a" stroke-width="6" fill="none"/>'''
    # Kaya tuzu
    I["salt"] = shadow(rx=80) + f'''
<path d="M54 160 L 70 92 L 132 66 L 190 90 L 204 156 L 150 196 L 88 194 z" fill="#f2b6b6" {S()}/>
<path d="M132 66 L 128 130 L 54 160 M128 130 L 204 156 M128 130 L 150 196" fill="none" stroke="#c98484" stroke-width="4"/>
<path d="M128 130 L 204 156 L 150 196 z" fill="#d99595" opacity=".9"/>
<path d="M70 92 L 132 66 L 128 130 z" fill="#ffd6d6"/>
<path d="M54 160 L 70 92 L 132 66 L 190 90 L 204 156 L 150 196 L 88 194 z" fill="none" {S()}/>
<path d="M184 70 l10 -24 l10 24 l-10 8z" fill="#fff0f0" {S(4)}/>
<path d="M44 196 l8 -16 l8 16 l-8 6z" fill="#fff0f0" {S(4)}/>
<path d="M84 98 l30 -14" stroke="#fff" stroke-width="5" opacity=".9"/>'''
    # Kehribar
    def gem(cx, cy, r, c1, c2):
        return (f'<path d="M{cx-r} {cy} C {cx-r} {cy-r*1.1}, {cx+r} {cy-r*1.2}, {cx+r} {cy} C {cx+r} {cy+r}, {cx-r} {cy+r}, {cx-r} {cy}z" fill="{c1}" {S(5)}/>'
                f'<path d="M{cx+r*0.2} {cy+r*0.6} C {cx+r*0.8} {cy+r*0.4}, {cx+r*0.9} {cy}, {cx+r*0.8} {cy-r*0.3}" stroke="{c2}" stroke-width="6" fill="none"/>'
                f'<ellipse cx="{cx-r*0.35}" cy="{cy-r*0.35}" rx="{r*0.25}" ry="{r*0.15}" fill="#fff" opacity=".85"/>')
    I["amber"] = shadow(rx=84) + \
        gem(96, 160, 40, "#f0a12a", "#b86c12") + gem(164, 156, 34, "#f6b93b", "#c47a14") + gem(128, 110, 44, "#ffb52e", "#c47a14")
    # Baharat
    I["spice"] = f'''<ellipse cx="128" cy="168" rx="108" ry="40" fill="#e7d9bd" {S()}/>
<path d="M30 176 c 20 14, 60 22, 98 22" stroke="#cbb88f" stroke-width="5" fill="none"/>
<path d="M44 168 C 52 120, 92 114, 100 168 z" fill="#d1462f" {S()}/>
<path d="M156 168 C 164 120, 204 114, 212 168 z" fill="#8a5a2b" {S()}/>
<path d="M92 180 C 102 118, 154 112, 164 180 z" fill="#e8b12a" {S()}/>
<path d="M60 140 c 6 -8, 14 -10, 20 -8" stroke="#ff9a7f" stroke-width="5" fill="none"/>
<path d="M112 136 c 6 -8, 16 -10, 24 -8" stroke="#fff0a6" stroke-width="5" fill="none"/>
<path d="M172 140 c 6 -8, 14 -10, 20 -8" stroke="#c49563" stroke-width="5" fill="none"/>'''
    # Lapis
    flecks = "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#ffd34d"/>' for x, y, r in
                     [(96, 120, 4), (140, 100, 3), (160, 150, 5), (110, 170, 3), (130, 140, 3), (178, 124, 3), (86, 152, 3)])
    I["lapis"] = shadow(rx=82) + f'''
<path d="M50 150 L 76 86 L 140 64 L 196 98 L 206 160 L 150 198 L 84 192 z" fill="#2747a8" {S()}/>
<path d="M140 64 L 136 134 L 206 160 L 150 198 z" fill="#1c3384"/>
<path d="M76 86 L 140 64 L 136 134 z" fill="#3a63cc"/>
<path d="M50 150 L 76 86 L 140 64 L 196 98 L 206 160 L 150 198 L 84 192 z" fill="none" {S()}/>
{flecks}<path d="M88 94 l34 -14" stroke="#9ab6ff" stroke-width="5"/>'''
    # Gümüş
    def coin(cx, cy):
        return (f'<ellipse cx="{cx}" cy="{cy+6}" rx="34" ry="14" fill="#8d96a3" {S(5)}/>'
                f'<ellipse cx="{cx}" cy="{cy}" rx="34" ry="14" fill="#dfe5ec" {S(5)}/>'
                f'<ellipse cx="{cx}" cy="{cy}" rx="20" ry="7" fill="none" stroke="#9aa4b1" stroke-width="3"/>')
    I["silver"] = shadow(rx=90) + coin(80, 182) + coin(110, 170) + coin(96, 156) + f'''
<ellipse cx="172" cy="150" rx="46" ry="30" fill="none" stroke="{OL}" stroke-width="18"/>
<ellipse cx="172" cy="150" rx="46" ry="30" fill="none" stroke="#c9d1db" stroke-width="10"/>
<path d="M136 136 C 150 122, 176 118, 196 126" stroke="#fff" stroke-width="4" fill="none"/>
<circle cx="172" cy="120" r="9" fill="#2fa39a" {S(4)}/>'''
    for k, v in I.items():
        render(v, f"collection/{k}.png", 256)


# ---------------------------------------------------------------- deve (tam üstten)
def camel_svg(walk=False):
    lo = 10 if walk else -10
    legs = "".join(f'<ellipse cx="{x}" cy="{y + (lo if i % 2 == 0 else -lo)}" rx="9" ry="14" fill="#b9874a" {S(4)}/>'
                   for i, (x, y) in enumerate([(78, 100), (178, 100), (82, 182), (174, 182)]))
    return shadow(128, 150, 62, 92, 0.18) + legs + f'''
<path d="M128 22 C 112 22, 106 34, 108 46 L 114 78 L 142 78 L 148 46 C 150 34, 144 22, 128 22z" fill="#d7a462" {S()}/>
<ellipse cx="116" cy="26" rx="6" ry="9" fill="#c08b4a" {S(4)}/><ellipse cx="140" cy="26" rx="6" ry="9" fill="#c08b4a" {S(4)}/>
<path d="M128 214 c 0 10, -4 16, -8 18" stroke="{OL}" stroke-width="6" fill="none"/>
<ellipse cx="128" cy="140" rx="54" ry="82" fill="#d7a462" {S()}/>
<path d="M162 80 C 186 110, 186 180, 156 212 C 172 170, 172 110, 154 82z" fill="#b9874a" opacity=".8"/>
<rect x="84" y="102" width="88" height="80" rx="14" fill="#c8453a" {S(5)}/>
<path d="M84 122 h88 M84 162 h88" stroke="#e0a93b" stroke-width="6"/>
<path d="M104 142 l12 -12 l12 12 l-12 12z M128 142 l12 -12 l12 12 l-12 12z" fill="#2fa39a" {S(3)}/>
<rect x="56" y="110" width="30" height="58" rx="10" fill="#8a5a2b" {S(5)}/>
<rect x="170" y="110" width="30" height="58" rx="10" fill="#8a5a2b" {S(5)}/>
<path d="M62 124 h18 M176 124 h18" stroke="#e0a93b" stroke-width="5"/>
<ellipse cx="128" cy="96" rx="22" ry="16" fill="#e2b77a" {S(4)}/>
<path d="M112 44 C 116 36, 124 32, 132 32" stroke="#f3d3a2" stroke-width="5" fill="none"/>'''


def camels():
    render(camel_svg(False), "caravan/camel_top.png", 256)
    render(camel_svg(True), "caravan/camel_top_walk.png", 256)


# ---------------------------------------------------------------- kasaba binaları (3/4 görünüm)
SAND = "#e9d6b0"
ADOBE = "#e2b77a"
ADOBE_D = "#c4935a"
STONE = "#cbb79a"
STONE_D = "#a8937a"


def block(x, y, w, h, d, front, side_top, roof=None, sw=5):
    """3/4 kutu: ön yüz (x,y,w,h), üst yüz d derinliğinde yukarı doğru."""
    top = roof or side_top
    return (f'<path d="M{x} {y} L{x+d*0.4} {y-d} L{x+w+d*0.4} {y-d} L{x+w} {y}z" fill="{top}" {S(sw)}/>'
            f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{front}" {S(sw)}/>'
            f'<path d="M{x+w} {y} L{x+w+d*0.4} {y-d} L{x+w+d*0.4} {y-d+h} L{x+w} {y+h}z" fill="{ADOBE_D if front==ADOBE else STONE_D}" {S(sw)}/>')


def door(cx, by, w=20, h=30, col="#7a4a26"):
    return f'<path d="M{cx-w/2} {by} v-{h-w/2} a{w/2} {w/2} 0 0 1 {w} 0 v{h-w/2}z" fill="{col}" {S(4)}/>'


def window(cx, cy, w=12, h=16):
    return f'<path d="M{cx-w/2} {cy+h/2} v-{h-w/2} a{w/2} {w/2} 0 0 1 {w} 0 v{h-w/2}z" fill="#3a2a40" {S(3)}/>'


def camel_side(x, y, s=1.0):
    return (f'<g transform="translate({x} {y}) scale({s})">'
            f'<path d="M-24 0 v20 M-14 0 v20 M14 0 v20 M24 0 v20" stroke="{OL}" stroke-width="6"/>'
            f'<path d="M-24 0 v18 M-14 0 v18 M14 0 v18 M24 0 v18" stroke="#c08b4a" stroke-width="3"/>'
            f'<path d="M-30 4 C -30 -14, -18 -26, -6 -16 C 4 -30, 22 -24, 26 -6 L 34 -26 C 36 -34, 46 -36, 50 -30 L 52 -22 L 42 -20 L 34 2 C 24 10, -20 12, -30 4z" fill="#d7a462" {S(4)}/>'
            f'<rect x="-14" y="-16" width="26" height="10" rx="3" fill="#c8453a" {S(3)}/></g>')


def tree(x, y, s=1.0):
    return (f'<g transform="translate({x} {y}) scale({s})">'
            f'<path d="M-3 0 C -2 -20, 2 -36, 0 -50" stroke="{OL}" stroke-width="9" fill="none"/>'
            f'<path d="M-3 0 C -2 -20, 2 -36, 0 -50" stroke="#8a5a2b" stroke-width="5" fill="none"/>'
            f'<path d="M0 -50 c -10 -6, -24 -2, -30 8 c 10 -4, 20 -4, 30 -8z M0 -50 c 10 -6, 24 -2, 30 8 c -10 -4, -20 -4, -30 -8z '
            f'M0 -50 c -6 -10, -20 -14, -28 -10 c 10 2, 20 6, 28 10z M0 -50 c 6 -10, 20 -14, 28 -10 c -10 2, -20 6, -28 10z" fill="#4caf7a" {S(3)}/></g>')


def rubble():
    return (f'<path d="M60 196 l14 -10 l12 8 z M170 200 l10 -12 l14 10z M110 206 l8 -8 l10 8z" fill="{STONE}" {S(4)}/>'
            f'<rect x="78" y="160" width="100" height="36" fill="none" stroke="#a8937a" stroke-width="5" stroke-dasharray="14 10"/>')


def ahir(lv):
    g = shadow(128, 214, 96, 18)
    if lv == 0:
        return g + rubble() + (f'<path d="M50 190 v-34 M80 190 v-34 M190 190 v-34 M50 168 h30 M190 168 h-20" stroke="{OL}" stroke-width="8"/>'
                               f'<path d="M50 190 v-34 M80 190 v-34 M190 190 v-34 M50 168 h30 M190 168 h-20" stroke="#a87444" stroke-width="4"/>'
                               f'<ellipse cx="140" cy="194" rx="22" ry="10" fill="#e8c65a" {S(4)}/>')
    if lv == 1:
        return g + (f'<path d="M64 200 v-60 h128 v60z" fill="#b07a46" {S()}/>'
                    f'<path d="M70 150 v46 M90 150 v46 M110 150 v46 M150 150 v46 M170 150 v46" stroke="#8a5a2b" stroke-width="4"/>'
                    f'<path d="M52 146 L 128 104 L 204 146z" fill="#e8c65a" {S()}/>'
                    f'<path d="M70 140 l58 -30 M100 140 l40 -22" stroke="#c9a23a" stroke-width="4"/>'
                    + door(128, 200, 30, 38, "#5a3a20") + camel_side(196, 196, 0.8))
    if lv == 2:
        return g + (block(44, 130, 150, 70, 26, ADOBE, "#d9a85c")
                    + f'<path d="M36 132 L 70 96 L 202 96 L 210 132z" fill="#c8653a" {S()}/>'
                    + door(90, 200, 28, 40, "#5a3a20") + door(146, 200, 28, 40, "#5a3a20")
                    + f'<rect x="20" y="184" width="40" height="16" rx="4" fill="#8c7b6b" {S(4)}/><rect x="24" y="186" width="32" height="6" fill="#4f9fd6"/>'
                    + camel_side(214, 198, 0.75) + camel_side(54, 214, 0.7))
    return g + (block(30, 126, 196, 76, 30, STONE, "#d8c6a8")
                + f'<path d="M26 128 L 64 90 L 230 90 L 232 128z" fill="#2fa39a" {S()}/>'
                + "".join(door(x, 202, 30, 46, "#4a2e18") for x in (70, 128, 186))
                + f'<path d="M30 140 h196" stroke="#c8453a" stroke-width="8"/><path d="M30 140 h196" stroke="#e0a93b" stroke-width="3" stroke-dasharray="10 8"/>'
                + camel_side(40, 212, 0.65) + camel_side(214, 214, 0.65) + camel_side(128, 226, 0.6))


def han(lv):
    g = shadow(128, 214, 96, 18)
    if lv == 0:
        return g + rubble() + f'<path d="M84 196 h88 v-14 h-88z" fill="{STONE}" {S()}/><path d="M96 182 v-16 h20 v16 M140 182 v-10 h16 v10" fill="{STONE}" {S(4)}/>'
    if lv == 1:
        return g + (block(70, 100, 110, 100, 22, ADOBE, "#d8b07a") + window(100, 130) + window(150, 130)
                    + door(125, 200, 26, 40) + f'<path d="M150 160 v14" stroke="{OL}" stroke-width="3"/>'
                    + f'<rect x="144" y="172" width="12" height="16" rx="3" fill="#ffd34d" {S(3)}/>')
    if lv == 2:
        return g + (block(50, 96, 150, 104, 24, ADOBE, "#d8b07a") + window(80, 120) + window(126, 120) + window(172, 120)
                    + f'<rect x="44" y="138" width="162" height="10" fill="#8a5a2b" {S(4)}/>'
                    + "".join(f'<path d="M{x} 148 v14" stroke="#8a5a2b" stroke-width="4"/>' for x in (60, 100, 150, 190))
                    + f'<rect x="64" y="150" width="30" height="26" fill="#c8453a" {S(3)}/><path d="M68 158 h22 M68 166 h22" stroke="#e0a93b" stroke-width="3"/>'
                    + door(126, 200, 30, 42)
                    + f'<ellipse cx="190" cy="200" rx="18" ry="7" fill="#8a5a2b" {S(4)}/><circle cx="184" cy="194" r="4" fill="#fff"/>')
    return g + (block(26, 104, 204, 98, 28, STONE, "#d8c6a8")
                + f'<path d="M26 104 h204" stroke="#2fa39a" stroke-width="10"/>'
                + f'<path d="M96 202 v-56 a32 32 0 0 1 64 0 v56z" fill="#e2c9a0" {S()}/>'
                + f'<path d="M104 202 v-52 a24 24 0 0 1 48 0 v52z" fill="#4a2e18" {S(4)}/>'
                + "".join(window(x, 140) for x in (50, 74, 182, 206))
                + "".join(f'<rect x="{x-6}" y="166" width="12" height="18" rx="4" fill="#ffd34d" {S(3)}/>' for x in (64, 192))
                + f'<path d="M86 94 a 20 18 0 0 1 40 0z M130 94 a 20 18 0 0 1 40 0z" fill="#2fa39a" {S(4)}/>')


def cesme(lv):
    g = shadow(128, 214, 90, 18)
    if lv == 0:
        return g + f'<path d="M64 190 h128 l-8 -24 h-112z" fill="{STONE}" {S()}/><path d="M78 168 l20 20 M150 170 l-10 16" stroke="{OL}" stroke-width="3"/><path d="M120 166 v-26 h18 v26" fill="{STONE_D}" {S(4)}/>'
    basin = f'<path d="M50 200 h156 l-10 -30 h-136z" fill="{STONE}" {S()}/><path d="M64 176 h128" stroke="#4f9fd6" stroke-width="10"/>'
    if lv == 1:
        return g + basin + (f'<rect x="96" y="96" width="64" height="76" fill="{STONE}" {S()}/>'
                            f'<path d="M104 104 h48 v28 a24 20 0 0 0 -48 0z" fill="{STONE_D}" {S(4)}/>'
                            f'<path d="M128 140 v12 h10" stroke="#c9a23a" stroke-width="6" fill="none"/><path d="M138 156 v16" stroke="#4f9fd6" stroke-width="5"/>')
    if lv == 2:
        return g + basin + (f'<rect x="80" y="96" width="96" height="76" fill="{STONE}" {S()}/>'
                            f'<path d="M80 96 a48 40 0 0 1 96 0z" fill="#2fa39a" {S()}/>'
                            f'<path d="M88 112 h80" stroke="#2c6bb3" stroke-width="6"/>'
                            + "".join(f'<path d="M{x} 140 v12 h10" stroke="#c9a23a" stroke-width="6" fill="none"/><path d="M{x+10} 156 v16" stroke="#4f9fd6" stroke-width="5"/>' for x in (100, 140)))
    return g + basin + (f'<path d="M24 92 L 128 60 L 232 92 L 220 102 H 36z" fill="#c8653a" {S()}/>'
                        f'<rect x="56" y="100" width="144" height="72" fill="{STONE}" {S()}/>'
                        f'<rect x="64" y="108" width="128" height="22" fill="#2c6bb3" {S(4)}/>'
                        + "".join(f'<path d="M{x} 114 l6 6 l-6 6 l-6 -6z" fill="#fff" />' for x in range(76, 190, 16))
                        + "".join(f'<path d="M{x} 140 v12 h10" stroke="#c9a23a" stroke-width="6" fill="none"/><path d="M{x+10} 156 v16" stroke="#4f9fd6" stroke-width="5"/>' for x in (80, 120, 160))
                        + tree(36, 200, 0.8) + tree(220, 200, 0.8))


def atolye(lv):
    g = shadow(128, 214, 96, 18)
    bench = f'<rect x="70" y="176" width="70" height="12" fill="#a87444" {S(4)}/><path d="M76 188 v14 M134 188 v14" stroke="{OL}" stroke-width="6"/>'
    if lv == 0:
        return g + rubble() + bench + f'<path d="M90 176 l12 -18 M110 176 l18 -6" stroke="#8c7b6b" stroke-width="6"/>'
    if lv == 1:
        return g + (f'<path d="M60 200 v-66 h120 v66z" fill="#b07a46" {S()}/>'
                    f'<path d="M48 140 L 70 108 H 192 L 192 140z" fill="#c8653a" {S()}/>'
                    f'<path d="M80 150 l20 20 M140 150 v26 M160 150 l-10 24" stroke="{OL}" stroke-width="5"/>'
                    + door(110, 200, 26, 36, "#5a3a20") + f'<rect x="184" y="170" width="40" height="30" fill="#a87444" {S(4)}/>')
    if lv == 2:
        return g + (block(40, 120, 130, 80, 24, ADOBE, "#d8b07a") + door(80, 200, 28, 40)
                    + f'<rect x="110" y="132" width="44" height="40" fill="#c8453a" {S(4)}/><path d="M114 142 h36 M114 152 h36 M114 162 h36" stroke="#e0a93b" stroke-width="3"/>'
                    + f'<path d="M178 200 c -6 -20, 2 -30, 14 -30 c 12 0, 20 10, 14 30z" fill="#c9733a" {S(4)}/>'
                    + f'<path d="M206 202 c -4 -14, 2 -22, 10 -22 c 8 0, 14 8, 10 22z" fill="#c9733a" {S(4)}/>')
    return g + (block(30, 116, 150, 86, 26, ADOBE, "#d8b07a")
                + f'<path d="M180 120 L 236 120 L 230 104 L 186 104z" fill="#2fa39a" {S(4)}/>'
                + f'<path d="M184 120 v80 M232 120 v80" stroke="{OL}" stroke-width="5"/>'
                + f'<rect x="192" y="130" width="34" height="56" fill="#c8453a" {S(4)}/><path d="M196 144 h26 M196 158 h26 M196 172 h26" stroke="#e0a93b" stroke-width="3"/>'
                + door(70, 202, 28, 42)
                + f'<path d="M110 202 v-40 a24 24 0 0 1 48 0 v40z" fill="#a8937a" {S()}/><path d="M122 202 v-26 a12 12 0 0 1 24 0 v26z" fill="#ff8a3a" {S(3)}/>'
                + f'<path d="M134 128 c -6 -10, 6 -16, 0 -26 c -6 -10, 6 -14, 0 -22" stroke="#cfc6bd" stroke-width="7" fill="none" opacity=".8"/>')


def buildings():
    for name, fn in [("ahir", ahir), ("han", han), ("cesme", cesme), ("atolye", atolye)]:
        for lv in range(4):
            render(fn(lv), f"town/{name}_{lv}.png", 512)


# ---------------------------------------------------------------- tahta ve yolculuk nesneleri
def boulder(cx, cy, r, col="#a8937a", dark="#857360", light="#cbb79a"):
    return (f'<path d="M{cx-r} {cy+r*0.4} C {cx-r*1.05} {cy-r*0.5}, {cx-r*0.3} {cy-r*1.05}, {cx+r*0.2} {cy-r*0.95} '
            f'C {cx+r*0.9} {cy-r*0.85}, {cx+r*1.1} {cy}, {cx+r*0.9} {cy+r*0.45} C {cx+r*0.5} {cy+r*0.8}, {cx-r*0.6} {cy+r*0.8}, {cx-r} {cy+r*0.4}z" fill="{col}" {S()}/>'
            f'<path d="M{cx+r*0.2} {cy+r*0.7} C {cx+r*0.7} {cy+r*0.5}, {cx+r*0.95} {cy+r*0.2}, {cx+r*0.9} {cy-r*0.2} C {cx+r*0.6} {cy+r*0.2}, {cx+r*0.3} {cy+r*0.4}, {cx-r*0.2} {cy+r*0.5}z" fill="{dark}"/>'
            f'<path d="M{cx-r*0.6} {cy-r*0.2} C {cx-r*0.5} {cy-r*0.6}, {cx-r*0.1} {cy-r*0.8}, {cx+r*0.2} {cy-r*0.75}" stroke="{light}" stroke-width="{max(4, r*0.14)}" fill="none"/>')


def palm(x, y, s=1.0):
    fronds = [(-64, 18, "#3f9a63"), (64, 18, "#3f9a63"), (-50, -26, "#4caf7a"), (52, -26, "#4caf7a"), (-10, -50, "#5cc08a"), (20, 30, "#368a57")]
    return (f'<g transform="translate({x} {y}) scale({s})">'
            f'<path d="M0 0 C 4 -40, -6 -80, 6 -120" stroke="{OL}" stroke-width="16" fill="none"/>'
            f'<path d="M0 0 C 4 -40, -6 -80, 6 -120" stroke="#9a6a3a" stroke-width="10" fill="none"/>'
            + "".join(f'<path d="M-5 {-y0} h10" stroke="#7a4e28" stroke-width="3"/>' for y0 in range(16, 116, 16))
            + "".join(f'<ellipse cx="{6+math.cos(math.radians(an))*34}" cy="{-120+math.sin(math.radians(an))*34}" rx="40" ry="13" '
                      f'transform="rotate({an} {6+math.cos(math.radians(an))*34} {-120+math.sin(math.radians(an))*34})" fill="{c}" {S(4)}/>'
                      for an, c in [(200, "#3f9a63"), (-20, "#3f9a63"), (235, "#4caf7a"), (-55, "#4caf7a"), (270, "#5cc08a"), (160, "#368a57"), (20, "#368a57")])
            + f'<circle cx="0" cy="-118" r="7" fill="#8a5a2b" {S(3)}/><circle cx="14" cy="-116" r="7" fill="#8a5a2b" {S(3)}/></g>')


def props():
    render(shadow(128, 196, 92, 18) + boulder(100, 150, 56) + boulder(170, 166, 40, "#9c8771") + boulder(70, 188, 28, "#b5a088")
           + '<path d="M196 196 c 4 -12, 8 -16, 14 -18 M204 198 c 2 -8, 6 -12, 12 -12" stroke="#5a8a3a" stroke-width="5" fill="none"/>',
           "tiles/rock_obj.png", 256)
    oasis = (shadow(128, 186, 104, 22, 0.2)
             + f'<ellipse cx="128" cy="166" rx="96" ry="44" fill="{STONE}" {S()}/>'
             + '<ellipse cx="128" cy="162" rx="80" ry="34" fill="#2fa39a"/>'
             + '<ellipse cx="128" cy="160" rx="72" ry="28" fill="#4fb6c9"/>'
             + '<path d="M84 150 q 14 -6, 28 0 M140 166 q 14 -6, 28 0" stroke="#fff" stroke-width="5" fill="none" opacity=".8"/>'
             + f'<ellipse cx="128" cy="166" rx="96" ry="44" fill="none" {S()}/>'
             + palm(52, 170, 0.62) + palm(194, 160, 0.72)
             + '<path d="M96 208 c 4 -10, 8 -14, 12 -16 M160 210 c 2 -8, 6 -12, 12 -12" stroke="#4caf7a" stroke-width="6" fill="none"/>')
    render(oasis, "hubs/oasis.png", 256)
    render(shadow(128, 226, 60, 12) + palm(122, 226, 1.15), "journey/palm.png", 256)
    skin = (shadow(128, 206, 56, 12)
            + f'<path d="M78 120 C 70 80, 100 64, 128 66 C 156 64, 186 80, 178 120 C 192 170, 168 204, 128 204 C 88 204, 64 170, 78 120z" fill="#a8693a" {S()}/>'
            + '<path d="M160 90 C 186 120, 186 180, 150 198 C 170 160, 172 120, 156 94z" fill="#7d4a24" opacity=".8"/>'
            + '<path d="M90 110 C 84 130, 86 160, 98 180" stroke="#d29a62" stroke-width="7" fill="none"/>'
            + '<path d="M78 120 C 110 132, 146 132, 178 120" stroke="#5a3418" stroke-width="5" fill="none" stroke-dasharray="8 6"/>'
            + f'<rect x="110" y="40" width="36" height="30" rx="6" fill="#2fa39a" {S(5)}/>'
            + '<path d="M118 46 h20" stroke="#8fe0d6" stroke-width="4"/>'
            + f'<path d="M96 70 C 70 60, 60 80, 66 100" stroke="{OL}" stroke-width="10" fill="none"/>'
            + '<path d="M96 70 C 70 60, 60 80, 66 100" stroke="#c98d55" stroke-width="5" fill="none"/>'
            + f'<path d="M128 150 c -10 14, -10 24, 0 28 c 10 -4, 10 -14, 0 -28z" fill="#4f9fd6" {S(3)}/>')
    render(skin, "journey/water.png", 128)


# ---------------------------------------------------------------- sahne arka planları (1080x1920)
def _dune(y, amp, col, seed, w=1080, h=1920, k=3):
    rng = random.Random(seed)
    pts = []
    n = 12
    ph = [rng.uniform(0, 6.28) for _ in range(k)]
    fr = [rng.uniform(0.6, 1.8) * (i + 1) for i in range(k)]
    for i in range(n + 1):
        x = w * i / n
        yy = y + sum(amp / (j + 1) * math.sin(x / w * 6.28 * fr[j] / 2 + ph[j]) for j in range(k))
        pts.append((x, yy))
    d = f"M0 {h} L0 {pts[0][1]:.0f} "
    for i in range(1, len(pts)):
        (x0, y0), (x1, y1) = pts[i - 1], pts[i]
        d += f"Q {x0 + (x1 - x0) / 2:.0f} {y0:.0f} {x1:.0f} {y1:.0f} "
    d += f"L{w} {h}z"
    return f'<path d="{d}" fill="{col}"/>'


def _caravan_sil(x, y, s, col):
    one = ('<path d="M-30 4 C -30 -14, -18 -26, -6 -16 C 4 -30, 22 -24, 26 -6 L 34 -26 C 36 -34, 46 -36, 50 -30 L 52 -22 '
           'L 42 -20 L 34 2 C 24 10, -20 12, -30 4z M-24 2 v22 M-14 2 v22 M14 2 v22 M24 2 v22" fill="{c}" stroke="{c}" stroke-width="5"/>').format(c=col)
    return "".join(f'<g transform="translate({x + i * 95 * s} {y}) scale({s})">{one}</g>' for i in range(4))


def _palm_sil(x, y, s, col):
    fr = "".join(f'<ellipse cx="{math.cos(math.radians(a)) * 34}" cy="{-120 + math.sin(math.radians(a)) * 34}" rx="44" ry="11" '
                 f'transform="rotate({a} {math.cos(math.radians(a)) * 34} {-120 + math.sin(math.radians(a)) * 34})" fill="{col}"/>'
                 for a in (200, -20, 235, -55, 270, 160, 20))
    return (f'<g transform="translate({x} {y}) scale({s})"><path d="M0 0 C 6 -40, -8 -80, 0 -120" stroke="{col}" stroke-width="12" fill="none"/>'
            f'{fr}</g>')


def _city_sil(x, y, s, col):
    return (f'<g transform="translate({x} {y}) scale({s})" fill="{col}">'
            '<rect x="-160" y="-60" width="320" height="60"/><rect x="-120" y="-110" width="80" height="60"/>'
            '<path d="M-110 -110 a30 30 0 0 1 60 0z"/><rect x="40" y="-100" width="90" height="50"/>'
            '<path d="M45 -100 a40 36 0 0 1 80 0z"/><rect x="-20" y="-190" width="16" height="140"/>'
            '<path d="M-24 -190 l12 -26 l12 26z"/><rect x="-200" y="-40" width="60" height="40"/><rect x="150" y="-36" width="70" height="36"/></g>')


def _stars(n, h, seed):
    rng = random.Random(seed)
    return "".join(f'<circle cx="{rng.uniform(0, 1080):.0f}" cy="{rng.uniform(0, h):.0f}" r="{rng.uniform(1.2, 3.2):.1f}" '
                   f'fill="#fff6dc" opacity="{rng.uniform(0.25, 0.8):.2f}"/>' for _ in range(n))


def _sky(stops, horizon, sun=None):
    st = "".join(f'<stop offset="{o}" stop-color="{c}"/>' for o, c in stops)
    out = f'<defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">{st}</linearGradient>'
    out += '<radialGradient id="glow"><stop offset="0" stop-color="#ffd27a" stop-opacity=".75"/><stop offset="1" stop-color="#ffd27a" stop-opacity="0"/></radialGradient></defs>'
    out += f'<rect width="1080" height="1920" fill="url(#sky)"/>'
    if sun:
        x, y, r = sun
        out += f'<circle cx="{x}" cy="{y}" r="{r * 4}" fill="url(#glow)"/><circle cx="{x}" cy="{y}" r="{r}" fill="#ffe6a8"/>'
    return out


def backgrounds():
    # Menü: alacakaranlıkta çöl, uzakta kervan, kenarlarda palmiyeler
    menu = (_sky([(0, "#1d2440"), (0.32, "#5a3b52"), (0.5, "#c46a45"), (0.6, "#f0a85a")], 0.6, (760, 1100, 90))
            + _stars(70, 700, 1)
            + _city_sil(280, 1150, 1.1, "#6b3a3a")
            + _dune(1150, 60, "#b8693f", 2) + _caravan_sil(520, 1180, 0.9, "#5a2e22")
            + _dune(1300, 80, "#c98448", 3) + _dune(1480, 90, "#a9653a", 4) + _dune(1680, 70, "#7d4529", 5)
            + _palm_sil(60, 1620, 2.4, "#3c2016") + _palm_sil(1010, 1700, 2.0, "#3c2016"))
    render(menu, "ui/bg_menu.png", 1080, vb=(1080, 1920), w=1080, h=1920)
    # Kasaba: gün batımı, ufukta kubbeler
    town = (_sky([(0, "#2a2f55"), (0.35, "#7a4a5c"), (0.55, "#e0884f"), (0.62, "#f6c070")], 0.6, (300, 1080, 70))
            + _city_sil(760, 1170, 1.6, "#7a4436") + _city_sil(260, 1190, 1.0, "#8c4e3a")
            + _dune(1190, 40, "#c98448", 6) + _dune(1380, 60, "#b06e40", 7) + _dune(1620, 60, "#8a4f30", 8)
            + _palm_sil(980, 1600, 2.2, "#3c2016"))
    render(town, "ui/bg_town.png", 1080, vb=(1080, 1920), w=1080, h=1920)
    # Bulmaca: tepeden kum; kenarlarda palmiye yaprakları, düşük kontrast
    rng = random.Random(9)
    ripples = "".join(f'<path d="M{-50} {y} q 270 {rng.uniform(-40, 40):.0f} 540 0 t 540 0 t 540 0" stroke="#b9895a" stroke-width="5" fill="none" opacity=".35"/>'
                      for y in range(60, 1920, 70))
    leaves = "".join(f'<g transform="translate({x} {y}) rotate({a})">' + "".join(
        f'<ellipse cx="{math.cos(math.radians(b)) * 90}" cy="{math.sin(math.radians(b)) * 90}" rx="120" ry="26" '
        f'transform="rotate({b} {math.cos(math.radians(b)) * 90} {math.sin(math.radians(b)) * 90})" fill="#2f6b45" opacity=".9"/>'
        for b in (0, 50, 100, 150, 200, 250, 300)) + '</g>' for x, y, a in [(-30, -20, 10), (1110, 1950, 30), (1120, 260, 0), (-40, 1700, 20)])
    puzzle = (f'<defs><radialGradient id="vig" cx=".5" cy=".45" r=".75"><stop offset=".55" stop-color="#000" stop-opacity="0"/>'
              f'<stop offset="1" stop-color="#1a0c04" stop-opacity=".75"/></radialGradient></defs>'
              '<rect width="1080" height="1920" fill="#c99a62"/>' + ripples
              + "".join(f'<ellipse cx="{rng.uniform(0, 1080):.0f}" cy="{rng.uniform(0, 1920):.0f}" rx="{rng.uniform(120, 260):.0f}" ry="{rng.uniform(60, 120):.0f}" fill="#a87443" opacity=".25"/>' for _ in range(14))
              + leaves + '<rect width="1080" height="1920" fill="url(#vig)"/>')
    render(puzzle, "ui/bg_puzzle.png", 1080, vb=(1080, 1920), w=1080, h=1920)
    # Genel ekranlar: koyu gece mavisi-mor, ufukta hafif dunlar (yazı okunur kalsın)
    plain = (_sky([(0, "#1b1d33"), (0.55, "#3b2a3a"), (0.8, "#5a3428"), (1, "#3a2016")], 0.8)
             + _stars(90, 1100, 3) + _dune(1560, 50, "#4a2a1e", 10) + _dune(1720, 50, "#3a2016", 11))
    render(plain, "ui/bg_plain.png", 1080, vb=(1080, 1920), w=1080, h=1920)


# ---------------------------------------------------------------- arayüz parçaları (9 parçalı dokular)
def _btn_svg(top, base, edge, pressed=False):
    lift = 4 if pressed else 14
    return (f'<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/>'
            f'<stop offset="1" stop-color="{base}"/></linearGradient></defs>'
            f'<rect x="4" y="{18 - lift + 4}" width="232" height="{108 - (14 - lift)}" rx="38" fill="{edge}" stroke="{OL}" stroke-width="5"/>'
            f'<rect x="4" y="{18 - lift + (14 - lift) * 0 + (lift - 14) + 4 if False else (4 if not pressed else 14)}" width="232" height="96" rx="38" fill="url(#g)" stroke="{OL}" stroke-width="5"/>'
            f'<path d="M40 {(4 if not pressed else 14) + 16} h160" stroke="#fff" stroke-width="10" opacity=".35"/>')


def ui_parts():
    for name, top, base, edge in [("primary", "#f08a4f", "#c8653a", "#7a3418"),
                                  ("secondary", "#4cc0b4", "#2a8f86", "#155a54"),
                                  ("gold", "#ffd36e", "#e0a93b", "#8a5a16"),
                                  ("disabled", "#857a70", "#655c54", "#3e3833")]:
        render(_btn_svg(top, base, edge), f"ui/btn_{name}.png", 240, vb=(240, 124), w=240, h=124)
        render(_btn_svg(top, base, edge, True), f"ui/btn_{name}_pressed.png", 240, vb=(240, 124), w=240, h=124)
    panel = ('<defs><linearGradient id="p" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#4b3426"/>'
             '<stop offset="1" stop-color="#2e2018"/></linearGradient></defs>'
             f'<rect x="6" y="10" width="228" height="228" rx="34" fill="#140b06" opacity=".45"/>'
             f'<rect x="4" y="4" width="228" height="228" rx="34" fill="url(#p)" stroke="{OL}" stroke-width="5"/>'
             '<rect x="14" y="14" width="208" height="208" rx="26" fill="none" stroke="#c9963f" stroke-width="3" opacity=".75"/>'
             '<path d="M40 22 h156" stroke="#fff" stroke-width="4" opacity=".08"/>')
    render(panel, "ui/panel_card.png", 240, vb=(240, 240), w=240, h=240)
    # Açık (parşömen) kart: sonuç ve diyalog pencereleri
    paper = ('<defs><linearGradient id="q" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fbefd2"/>'
             '<stop offset="1" stop-color="#ead3a4"/></linearGradient></defs>'
             f'<rect x="6" y="12" width="228" height="226" rx="34" fill="#140b06" opacity=".45"/>'
             f'<rect x="4" y="4" width="228" height="228" rx="34" fill="url(#q)" stroke="{OL}" stroke-width="5"/>'
             '<rect x="16" y="16" width="204" height="204" rx="24" fill="none" stroke="#c8653a" stroke-width="3" stroke-dasharray="10 7" opacity=".6"/>')
    render(paper, "ui/panel_paper.png", 240, vb=(240, 240), w=240, h=240)
    # Başlık kurdelesi
    ribbon = (f'<path d="M10 30 h40 v60 h-40 l18 -30z" fill="#8f3a22" stroke="{OL}" stroke-width="5"/>'
              f'<path d="M470 30 h-40 v60 h40 l-18 -30z" fill="#8f3a22" stroke="{OL}" stroke-width="5"/>'
              f'<rect x="40" y="10" width="400" height="72" rx="10" fill="#c8453a" stroke="{OL}" stroke-width="5"/>'
              '<path d="M56 24 h368" stroke="#fff" stroke-width="5" opacity=".3"/>'
              '<path d="M50 72 h380" stroke="#e0a93b" stroke-width="4" stroke-dasharray="12 8"/>')
    render(ribbon, "ui/ribbon.png", 480, vb=(480, 100), w=480, h=100)
    # Hamle simgesi: kum saati
    hg = (f'<path d="M70 30 h116 M70 226 h116" stroke="{OL}" stroke-width="22"/>'
          '<path d="M70 30 h116 M70 226 h116" stroke="#a8693a" stroke-width="12"/>'
          f'<path d="M84 40 C 84 100, 120 112, 120 128 C 120 144, 84 156, 84 216 h88 C 172 156, 136 144, 136 128 C 136 112, 172 100, 172 40z" fill="#dff3f6" {S(8)}/>'
          '<path d="M100 70 h56 C 150 100, 132 112, 128 124 C 124 112, 106 100, 100 70z" fill="#e0a93b"/>'
          '<path d="M128 140 v40 M96 210 C 104 180, 152 180, 160 210z" fill="#e0a93b" stroke="#e0a93b" stroke-width="6"/>'
          '<path d="M96 56 C 96 80, 104 92, 110 98" stroke="#fff" stroke-width="7" fill="none" opacity=".8"/>')
    render(hg, "ui/moves.png", 128)


# ---------------------------------------------------------------- menü ikonları (256x256, saydam)
def icons():
    I = {}
    I["ic_town"] = (shadow(128, 216, 90, 14)
        + f'<rect x="40" y="110" width="80" height="96" fill="{ADOBE}" {S()}/><path d="M30 114 L80 70 L130 114z" fill="#c8653a" {S()}/>'
        + f'<rect x="120" y="90" width="96" height="116" fill="{STONE}" {S()}/><path d="M120 90 a48 40 0 0 1 96 0z" fill="#2fa39a" {S()}/>'
        + door(80, 206, 26, 40) + door(168, 206, 30, 50, "#4a2e18") + window(150, 130) + window(188, 130))
    I["ic_quests"] = (shadow(128, 220, 80, 12)
        + f'<path d="M64 52 h120 c 14 0, 14 30, 0 30 h-8 v120 c 0 14, -10 20, -22 20 h-100 c 14 0, 14 -30, 0 -30 h-4 v-110z" fill="#f3e2bf" {S()}/>'
        + f'<path d="M64 52 c -14 0, -14 30, 0 30 h20" fill="#e2c38c" {S()}/>'
        + "".join(f'<path d="M96 {y} h64" stroke="#a8693a" stroke-width="8"/>' for y in (104, 130, 156))
        + f'<path d="M150 170 l14 16 l30 -40" stroke="#2f9a5a" stroke-width="14" fill="none"/>')
    rays = "".join(f'<path d="M{128 + math.cos(a) * 70:.0f} {118 + math.sin(a) * 70:.0f} L{128 + math.cos(a) * 98:.0f} {118 + math.sin(a) * 98:.0f}" stroke="#e0a93b" stroke-width="12"/>'
                   for a in [k * math.pi / 4 for k in range(8)])
    I["ic_daily"] = (rays + f'<circle cx="128" cy="118" r="58" fill="#ffd36e" {S()}/>'
        + f'<rect x="88" y="100" width="80" height="70" rx="10" fill="#fff6e6" {S(5)}/><rect x="88" y="100" width="80" height="20" fill="#c8453a" {S(5)}/>'
        + '<text x="128" y="160" font-family="DejaVu Sans" font-weight="bold" font-size="36" text-anchor="middle" fill="#3a2318">1</text>')
    I["ic_trophy"] = (shadow(128, 222, 70, 12)
        + f'<path d="M78 60 h100 v40 c 0 40, -22 64, -50 64 c -28 0, -50 -24, -50 -64z" fill="#ffd36e" {S()}/>'
        + f'<path d="M78 74 h-26 c -4 36, 14 52, 34 56 M178 74 h26 c 4 36, -14 52, -34 56" stroke="{OL}" stroke-width="14" fill="none"/>'
        + '<path d="M78 74 h-26 c -4 36, 14 52, 34 56 M178 74 h26 c 4 36, -14 52, -34 56" stroke="#e0a93b" stroke-width="7" fill="none"/>'
        + f'<rect x="116" y="162" width="24" height="26" fill="#e0a93b" {S(5)}/><rect x="86" y="186" width="84" height="26" rx="6" fill="#a8693a" {S()}/>'
        + '<path d="M98 76 c 0 30, 8 50, 22 60" stroke="#fff" stroke-width="8" fill="none" opacity=".7"/>')
    I["ic_chest"] = (shadow(128, 218, 96, 14)
        + f'<path d="M40 110 c 0 -50, 176 -50, 176 0z" fill="#a8693a" {S()}/>'
        + f'<rect x="40" y="110" width="176" height="96" rx="8" fill="#8a5a2b" {S()}/>'
        + f'<path d="M40 110 h176 M88 66 v140 M168 66 v140" stroke="#e0a93b" stroke-width="10"/>'
        + f'<rect x="114" y="120" width="28" height="34" rx="5" fill="#ffd36e" {S(5)}/><circle cx="128" cy="134" r="5" fill="{OL}"/>'
        + '<path d="M60 92 c 20 -26, 60 -34, 100 -30" stroke="#d29a62" stroke-width="7" fill="none"/>')
    teeth = "".join(f'<rect x="116" y="34" width="24" height="40" rx="5" fill="#9aa4b1" {S(5)} transform="rotate({k * 45} 128 128)"/>' for k in range(8))
    I["ic_gear"] = (teeth + f'<circle cx="128" cy="128" r="70" fill="#b9c2cc" {S()}/><circle cx="128" cy="128" r="28" fill="#5c6670" {S()}/>'
        + '<path d="M84 110 c 6 -20, 22 -32, 40 -36" stroke="#fff" stroke-width="8" fill="none" opacity=".7"/>')
    I["ic_play"] = f'<path d="M84 52 L200 128 L84 204z" fill="#fff6e6" {S(10)}/>'
    I["ic_lock"] = (f'<path d="M84 116 v-26 c 0 -60, 88 -60, 88 0 v26" stroke="{OL}" stroke-width="26" fill="none"/>'
        + '<path d="M84 116 v-26 c 0 -60, 88 -60, 88 0 v26" stroke="#b9c2cc" stroke-width="14" fill="none"/>'
        + f'<rect x="62" y="112" width="132" height="100" rx="16" fill="#e0a93b" {S()}/><circle cx="128" cy="152" r="12" fill="{OL}"/><rect x="122" y="156" width="12" height="28" fill="{OL}"/>')
    # Yarış: iki dalgalanan bayrak (kırmızı ve turkuaz), çapraz direk
    def flag(x, ang, col):
        return (f'<g transform="rotate({ang} {x} 220)"><path d="M{x} 220 V40" stroke="{OL}" stroke-width="14"/>'
                f'<path d="M{x} 220 V40" stroke="#a8693a" stroke-width="7"/>'
                f'<path d="M{x} 44 c 30 -14, 50 14, 86 0 v58 c -36 14, -56 -14, -86 0z" fill="{col}" {S(6)}/>'
                f'<path d="M{x+14} 60 c 20 -6, 34 6, 56 0" stroke="#fff" stroke-width="5" fill="none" opacity=".6"/></g>')
    I["ic_race"] = shadow(128, 226, 70, 10) + flag(96, -14, "#c8453a") + f'<g transform="scale(-1 1) translate(-256 0)">{flag(96, -14, "#2fa39a")}</g>'
    # Güçlendirmeler: kazma ve pusula
    I["b_pickaxe"] = (shadow(128, 226, 70, 10)
        + f'<path d="M70 214 L178 84" stroke="{OL}" stroke-width="26"/><path d="M70 214 L178 84" stroke="#a8693a" stroke-width="15"/>'
        + f'<path d="M110 50 C 160 30, 214 50, 236 92 C 210 74, 180 66, 160 70 L 186 100 L 168 114 L 138 84 C 120 86, 96 96, 74 112 C 82 84, 92 64, 110 50z" fill="#b9c2cc" {S()}/>'
        + '<path d="M118 62 C 150 48, 186 52, 210 70" stroke="#fff" stroke-width="7" fill="none" opacity=".7"/>')
    ticks = "".join(f'<path d="M{128 + math.cos(a) * 70:.0f} {128 + math.sin(a) * 70:.0f} L{128 + math.cos(a) * 82:.0f} {128 + math.sin(a) * 82:.0f}" stroke="{OL}" stroke-width="6"/>' for a in [k * math.pi / 4 for k in range(8)])
    I["b_compass"] = (shadow(128, 226, 70, 10)
        + f'<circle cx="128" cy="128" r="96" fill="#c9963f" {S()}/><circle cx="128" cy="128" r="80" fill="#fff6e6" {S(5)}/>' + ticks
        + f'<path d="M128 56 L150 128 L128 200 L106 128z" fill="#c8453a" {S(5)}/><path d="M128 128 L150 128 L128 200 L106 128z" fill="#2fa39a" stroke="{OL}" stroke-width="5"/>'
        + f'<circle cx="128" cy="128" r="10" fill="#ffd36e" {S(4)}/><circle cx="128" cy="26" r="12" fill="#c9963f" {S(5)}/>')
    # Kervan mührü: kırmızı balmumu, ortada altın yıldız
    blob = "M128 30 C 170 26, 214 52, 222 96 C 236 140, 214 196, 170 218 C 128 236, 76 226, 50 196 C 22 162, 24 104, 52 70 C 72 44, 100 32, 128 30z"
    star = " ".join(f"{128 + math.cos(-math.pi / 2 + k * math.pi / 5) * (56 if k % 2 == 0 else 24):.0f},{128 + math.sin(-math.pi / 2 + k * math.pi / 5) * (56 if k % 2 == 0 else 24):.0f}" for k in range(10))
    I["seal"] = (shadow(128, 226, 70, 10) + f'<path d="{blob}" fill="#b8322a" {S()}/>'
        + '<circle cx="128" cy="128" r="74" fill="none" stroke="#8a2018" stroke-width="8"/>'
        + f'<polygon points="{star}" fill="#ffd36e" {S(5)}/>'
        + '<path d="M70 86 c 12 -20, 30 -30, 50 -34" stroke="#ff8a7a" stroke-width="8" fill="none" opacity=".7"/>')
    for k, v in I.items():
        render(v, f"ui/{k}.png", 128)


# ---------------------------------------------------------------- zemin dokuları (kesintisiz)
def _tile_noise(n, rng, octaves):
    """Kenarları birleşen gürültü: tam sayı frekanslı sinüslerin toplamı."""
    import numpy as np
    y, x = np.mgrid[0:n, 0:n] / n * 2 * np.pi
    out = np.zeros((n, n))
    for fx, fy, amp in octaves:
        for _ in range(3):
            a, b = rng.randint(-fx, fx), rng.randint(-fy, fy)
            if a == 0 and b == 0:
                a = 1
            out += amp * np.sin(a * x + b * y + rng.uniform(0, 6.28))
    out -= out.min()
    return out / max(out.max(), 1e-6)


def _texture(rel, n, c1, c2, seed, ripple, pebbles, ripple_col, tufts=0):
    import numpy as np
    from PIL import Image, ImageDraw
    rng = random.Random(seed)
    m = _tile_noise(n, rng, [(2, 2, 1.0), (4, 4, 0.5), (8, 8, 0.25)])
    c1, c2 = np.array(c1, float), np.array(c2, float)
    img = c1 * (1 - m[..., None]) + c2 * m[..., None]
    # rüzgâr dalgaları: kenarda birleşen sinüs çizgileri
    y, x = np.mgrid[0:n, 0:n] / n * 2 * np.pi
    w = np.sin(ripple * y + 2 * np.sin(2 * x + 1.3) + 1.2 * np.sin(3 * x + y))
    band = np.clip((w - 0.88) / 0.12, 0, 1) * 0.38
    img = img * (1 - band[..., None]) + np.array(ripple_col, float) * band[..., None]

    im = Image.fromarray(np.clip(img, 0, 255).astype("uint8"), "RGB")
    big = Image.new("RGB", (n * 3, n * 3))
    for i in range(3):
        for j in range(3):
            big.paste(im, (i * n, j * n))
    d = ImageDraw.Draw(big)
    for _ in range(pebbles):
        px, py = rng.uniform(0, n), rng.uniform(0, n)
        r = rng.uniform(2, 5) * n / 512
        col = tuple(int(v * rng.uniform(0.72, 0.86)) for v in c2)
        for ox in (0, n, 2 * n):
            for oy in (0, n, 2 * n):
                d.ellipse([px + ox - r, py + oy - r * 0.75, px + ox + r, py + oy + r * 0.75], fill=col)
                d.ellipse([px + ox - r * 0.5, py + oy - r * 0.6, px + ox, py + oy - r * 0.1], fill=tuple(int(min(255, v + 30)) for v in c1))
    for _ in range(tufts):
        px, py = rng.uniform(0, n), rng.uniform(0, n)
        for ox in (0, n, 2 * n):
            for oy in (0, n, 2 * n):
                for k in range(5):
                    a = -math.pi / 2 + (k - 2) * 0.35
                    d.line([px + ox, py + oy, px + ox + math.cos(a) * 9, py + oy + math.sin(a) * 9], fill=(150, 140, 80), width=2)
    out = big.crop((n, n, 2 * n, 2 * n))
    path = os.path.join(OUT, rel)
    out.save(path, optimize=True)
    print(f"{rel:40s} {n}x{n}")


def textures():
    _texture("tiles/terrain.png", 768, (236, 219, 182), (220, 193, 150), 7, 9, 70, (205, 178, 134))
    _texture("tiles/terrain_deep.png", 768, (220, 170, 98), (200, 143, 69), 11, 6, 10, (176, 120, 56))
    _texture("journey/ground.png", 512, (234, 214, 172), (214, 186, 140), 3, 5, 40, (204, 176, 132), tufts=6)


# ---------------------------------------------------------------- ticaret malları
def trade():
    dates = "".join(f'<ellipse cx="{x}" cy="{y}" rx="22" ry="34" transform="rotate({r} {x} {y})" fill="{c}" {S(5)}/>'
                    f'<path d="M{x-8} {y-18} q 6 -8, 14 -6" stroke="#e0a070" stroke-width="5" fill="none"/>'
                    for x, y, r, c in [(96, 150, -25, "#7a3a1a"), (128, 140, 0, "#8a4422"), (160, 150, 25, "#6e3318"),
                                       (112, 176, -10, "#8a4422"), (146, 178, 12, "#7a3a1a")])
    render(shadow(128, 214, 92, 16)
           + f'<path d="M36 170 C 36 214, 220 214, 220 170 C 200 190, 56 190, 36 170z" fill="#a8693a" {S()}/>'
           + f'<ellipse cx="128" cy="170" rx="92" ry="24" fill="#c98d55" {S()}/>'
           + dates
           + f'<path d="M150 112 c 10 -30, 30 -40, 46 -40 c -6 18, -24 34, -46 40z" fill="#4caf7a" {S(4)}/>',
           "trade/hurma.png", 256)


if __name__ == "__main__":
    groups = {"items": items, "camels": camels, "textures": textures, "props": props, "backgrounds": backgrounds, "ui": ui_parts, "icons": icons, "trade": trade}
    try:
        groups.update({"buildings": buildings})
    except NameError:
        pass
    for name in (sys.argv[1:] or list(groups)):
        groups[name]()
