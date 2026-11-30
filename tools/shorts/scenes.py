"""Pixel-art scenes for shorts, drawn by code at 180x320 and scaled up 6x (nearest).
Every shape goes through a camera (cx, cy, zoom), so zooms stay on the pixel grid.
Rules (T): chunky banded skies with a dither row between bands, no smooth gradients,
hard 1 px outlines, a small palette per mood."""
import math
import numpy as np
from PIL import Image, ImageDraw
import pixfont

W, H = 180, 320


def hexc(s):
    s = s.lstrip("#")
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))


PAL = {
    "day":    {"sky": ["#2b4c8c", "#3561a3", "#4277b8", "#5590c9", "#6eaad6", "#8cc3e0", "#b0dbe8"],
               "cloud": ["#f4f7f2", "#c9d7e0", "#97aec4"], "sea": ["#1d3d6b", "#24507f", "#2e6290", "#3b77a3"],
               "land": ["#4f6b35", "#62803f", "#7a8f4a", "#8e7b4e"]},
    "dusk":   {"sky": ["#2a1f4a", "#4a2a5e", "#77356a", "#a8486a", "#d2665f", "#ef9160", "#f8c27a"],
               "cloud": ["#ffd9a8", "#e59a86", "#9a5a78"], "sea": ["#3a2a52", "#5a3560", "#7a4466", "#a45a66"],
               "land": ["#3e2f45", "#54384e", "#6d4552", "#7a5648"]},
    "memory": {"sky": ["#2e2218", "#45332a", "#5e463a", "#7a5d4a", "#97775d", "#b49473", "#cfb28c"],
               "cloud": ["#efdcbc", "#cdb08a", "#9a7c5e"], "sea": ["#3a2c22", "#4d3a2c", "#624b38", "#7a5e46"],
               "land": ["#4a3a2a", "#5c4934", "#6e5a40", "#806a4c"]},
    "dark":   {"sky": ["#0b0f1e", "#111833", "#18224a", "#212e5c", "#2c3c6e", "#384c80", "#465d90"],
               "cloud": ["#5a6a90", "#3d4a70", "#2a3456"], "sea": ["#0a1020", "#101a30", "#16243e", "#1d2e4c"],
               "land": ["#121a22", "#18222a", "#1f2a30", "#263236"]},
}
for p in PAL.values():
    for k in list(p):
        p[k] = [hexc(c) for c in p[k]]

INK = hexc("#141218")
_sky_cache = {}


def sky(pal, bands=None):
    key = (id(pal), bands)
    if key not in _sky_cache:
        cols = pal["sky"]
        nb = len(cols)
        a = np.zeros((H, W, 3), np.uint8)
        bh = H / nb
        yy, xx = np.mgrid[0:H, 0:W]
        for i, c in enumerate(cols):
            a[int(i * bh):int((i + 1) * bh)] = c
        for i in range(1, nb):  # 2-row checker dither at each band edge
            y0 = int(i * bh)
            for y in (y0 - 1, y0):
                m = (xx[y] + y) % 2 == 0
                a[y][m] = cols[i - 1] if y == y0 else cols[i]
        _sky_cache[key] = a
    return Image.fromarray(_sky_cache[key].copy())


class Cam:
    def __init__(self, img, cx, cy, z):
        self.img, self.cx, self.cy, self.z = img, cx, cy, z
        self.d = ImageDraw.Draw(img)

    def p(self, x, y):
        return (round((x - self.cx) * self.z + W / 2), round((y - self.cy) * self.z + H / 2))

    def poly(self, pts, fill, ol=INK):
        q = [self.p(x, y) for x, y in pts]
        self.d.polygon(q, fill=fill, outline=ol)

    def ell(self, x, y, rx, ry, fill, ol=INK):
        a, b = self.p(x - rx, y - ry), self.p(x + rx, y + ry)
        if b[0] < a[0] or b[1] < a[1]:
            return
        self.d.ellipse([a, b], fill=fill, outline=ol)

    def rect(self, x0, y0, x1, y1, fill, ol=None):
        a, b = self.p(x0, y0), self.p(x1, y1)
        self.d.rectangle([a, (max(a[0], b[0] - 1), max(a[1], b[1] - 1))], fill=fill, outline=ol)

    def line(self, pts, fill, w=1.0):
        self.d.line([self.p(x, y) for x, y in pts], fill=fill, width=max(1, round(w * self.z)))

    def ring(self, x, y, r, fill, w=1.0):
        a, b = self.p(x - r, y - r), self.p(x + r, y + r)
        self.d.ellipse([a, b], outline=fill, width=max(1, round(w * self.z)))


def tf(pts, ox, oy, sc=1.0, ang=0.0, flip=False):
    ca, sa = math.cos(ang), math.sin(ang)
    out = []
    for x, y in pts:
        if flip:
            x = -x
        out.append((ox + (x * ca - y * sa) * sc, oy + (x * sa + y * ca) * sc))
    return out


def hsh(i, k=0):
    return ((i * 73856093 ^ k * 19349663) % 1000) / 1000.0


# ---------------------------------------------------------------- environment
def clouds(c, pal, t, speed=40, layer=0, y0=-120, y1=60, count=7, scale=1.0):
    col = pal["cloud"]
    span = 520
    for i in range(count):
        bx = hsh(i, layer + 1) * span
        x = (bx - t * speed * (0.6 + 0.4 * layer)) % span - span / 2 + c.cx
        y = y0 + (y1 - y0) * hsh(i, layer + 7)
        s = (0.6 + 0.8 * hsh(i, layer + 3)) * scale * (0.7 + 0.3 * layer)
        cloud(c, x, y, s, col)


def cloud(c, x, y, s, col):
    puffs = [(-14, 0, 10), (-3, -6, 12), (10, -3, 10), (20, 1, 7), (-24, 3, 6)]
    for px, py, r in puffs:  # shadow layer
        c.ell(x + px * s, y + (py + 3) * s, r * s, r * s * 0.8, col[2], None)
    for px, py, r in puffs:
        c.ell(x + px * s, y + py * s, r * s, r * s * 0.8, col[1], None)
    for px, py, r in puffs[:3]:
        c.ell(x + (px - 2) * s, y + (py - 3) * s, r * s * 0.7, r * s * 0.55, col[0], None)
    c.rect(x - 30 * s, y + 4 * s, x + 28 * s, y + 9 * s, col[2])  # flat banded bottom


def sea(c, pal, t, top=60):
    cols = pal["sea"]
    for i, col in enumerate(cols):
        c.rect(c.cx - 400, top + i * 14, c.cx + 400, top + 400, col)
    for i in range(40):  # glints moving left
        x = (hsh(i, 5) * 400 - t * 30 * (1 + hsh(i, 6))) % 400 - 200 + c.cx
        y = top + 4 + hsh(i, 8) * 120
        c.rect(x, y, x + 3 + 4 * hsh(i, 9), y + 1, pal["cloud"][1])


def coast(c, pal, t, top=70, guns=True, speed=30):
    land, seac = pal["land"], pal["sea"]
    c.rect(c.cx - 400, top, c.cx + 400, top + 400, land[0])
    off = (t * speed) % 40
    for i in range(-12, 12):  # field patches
        x = i * 40 - off + c.cx
        for j in range(4):
            col = land[(i + j) % 4]
            c.rect(x + 2, top + 4 + j * 16, x + 36, top + 16 + j * 16, col)
    shore = top + 70
    pts = [(c.cx - 400, shore)]
    for i in range(-20, 21):
        pts.append((c.cx + i * 20 - off, shore + 6 * math.sin(i * 1.7)))
    pts += [(c.cx + 400, shore), (c.cx + 400, shore + 300), (c.cx - 400, shore + 300)]
    c.poly(pts, seac[1], None)
    if guns:
        for i in range(4):
            gx = c.cx - 60 + i * 38 - off
            gy = top + 30 + (i % 2) * 18
            c.ell(gx, gy, 6, 3, land[3], INK)
            c.line([(gx, gy), (gx + 5, gy - 9)], INK, 2)


# ---------------------------------------------------------------- aircraft
OD = [hexc(x) for x in ("#5c6a3c", "#78874e", "#3e4829", "#9fb0a6")]   # base, light, shadow, glass
GR = [hexc(x) for x in ("#7c8794", "#a2aebb", "#58616d", "#e2b83c")]   # base, light, shadow, yellow


def b17(c, ox, oy, sc=1.0, ang=0.0, t=0.0, dmg=1, holes=True):
    T = lambda pts: tf(pts, ox, oy, sc, ang)
    c.poly(T([(-47, 1), (-37, -1), (-31, 1), (-44, 3)]), OD[2])                       # far stabilizer
    c.poly(T([(-44, -2), (-40, -25), (-33, -25), (-29, -15), (-10, -7), (-38, -3)]), OD[0])  # fin
    c.poly(T([(-41, -21), (-34, -21), (-31, -14), (-38, -4)]), OD[1], None)
    fus = [(-47, -1), (-30, -5), (-5, -7), (22, -8), (36, -7), (44, -4), (47, 0), (45, 3), (30, 5),
           (-10, 5), (-30, 4), (-47, 1)]
    c.poly(T(fus), OD[0])
    c.poly(T([(-30, -4), (-5, -6), (22, -7), (36, -6), (41, -3), (-28, -2)]), OD[1], None)
    c.poly(T([(-28, 3), (30, 4), (44, 2), (45, 3), (30, 5), (-10, 5), (-30, 4)]), OD[2], None)
    c.poly(T(fus), None)
    # wing + engines
    c.poly(T([(-4, 0), (18, -1), (26, 0), (24, 2), (-4, 2)]), OD[2])
    for k, (ex, ey) in enumerate([(19, 1), (27, 2)]):
        c.poly(T([(ex - 10, ey - 2), (ex + 2, ey - 3), (ex + 4, ey), (ex + 2, ey + 3), (ex - 10, ey + 2)]), OD[0])
        if dmg and k == 0:
            c.poly(T([(ex + 5, ey - 7), (ex + 6, ey - 7), (ex + 6, ey + 7), (ex + 5, ey + 7)]), INK, None)  # stopped prop
            c.poly(T([(ex + 4, ey - 1), (ex + 9, ey - 2), (ex + 9, ey + 1), (ex + 4, ey + 1)]), INK, None)
        else:
            ph = int(t * 30) % 2
            c.poly(T([(ex + 5, ey - 7 + ph), (ex + 6, ey - 7 + ph), (ex + 6, ey + 7 - ph), (ex + 5, ey + 7 - ph)]),
                   hexc("#c9cdc4"), None)
    # cockpit windows, turrets
    c.poly(T([(30, -7), (33, -9), (38, -8), (39, -6)]), OD[3])
    c.poly(T([(24, -8), (26, -11), (30, -11), (31, -8)]), OD[3])
    c.ell(*T([(-4, 6)])[0], 3 * sc, 2.5 * sc, OD[2])                                      # ball turret
    c.rect(*T([(-22, -3)])[0], *T([(-17, 0)])[0], INK)                                   # waist window
    # nose
    if dmg:
        c.poly(T([(40, -5), (44, -6), (46, -3), (45, -1), (47, 1), (44, 3), (41, 2), (42, -1)]), INK)
        c.poly(T([(43, -4), (45, -3), (44, -1)]), hexc("#e24a33"), None)
    else:
        c.poly(T([(40, -5), (45, -4), (47, 0), (45, 3), (41, 3)]), OD[3])
    # tail turret (empty = dark)
    c.poly(T([(-50, -2), (-46, -3), (-46, 2), (-50, 1)]), INK if dmg else OD[3])
    # star insignia
    sx, sy = T([(-12, 0)])[0]
    c.ell(sx, sy, 3.5 * sc, 3.5 * sc, hexc("#2d4a8a"))
    c.poly(tf([(0, -3), (1, -1), (3, -1), (1.5, 0.5), (2, 3), (0, 1.5), (-2, 3), (-1.5, 0.5), (-3, -1), (-1, -1)],
              sx, sy, sc), hexc("#f2f2ea"), None)
    if dmg and holes:
        for i in range(9):
            hx = -30 + 55 * hsh(i, 21)
            hy = -5 + 9 * hsh(i, 22)
            c.ell(*T([(hx, hy)])[0], 0.9 * sc, 0.9 * sc, INK, None)
        for i in range(6):  # torn fin
            c.ell(*T([(-38 + 5 * hsh(i, 31), -20 + 14 * hsh(i, 32))])[0], 1.1 * sc, 1.1 * sc, INK, None)


def smoke(c, ex, ey, t, sc=1.0, rate=14, life=1.6, drift=60, col=None):
    """Smoke from a point that moves with the plane: puffs trail left (backwards)."""
    cols = col or [hexc("#3a3a3e"), hexc("#68686c"), hexc("#9a9a9c")]
    nb = int(life * rate)
    base = int(t * rate)
    for i in range(nb):
        k = base - i
        age = t - k / rate
        if age < 0:
            continue
        x = ex - drift * age * sc
        y = ey - 16 * age * sc + (hsh(k, 41) - 0.5) * 4 * sc * age
        r = (1.5 + 5 * age) * sc
        ci = min(2, int(age / life * 3))
        c.ell(x, y, r, r * 0.8, cols[ci], None)


def bf109(c, ox, oy, sc=1.0, ang=0.0, t=0.0, salute=0.0, flip=False):
    T = lambda pts: tf(pts, ox, oy, sc, ang, flip)
    c.poly(T([(-22, -1), (-20, -11), (-15, -11), (-11, -3)]), GR[0])
    c.poly(T([(-21, 1), (-13, 0), (-10, 2), (-20, 3)]), GR[2])
    fus = [(-23, -1), (-10, -4), (8, -5), (14, -4), (20, -3), (24, 0), (20, 3), (8, 4), (-10, 2), (-23, 1)]
    c.poly(T(fus), GR[0])
    c.poly(T([(-10, -3), (8, -4), (19, -2), (-9, -1)]), GR[1], None)
    c.poly(T([(-9, 1), (8, 3), (20, 3), (8, 4), (-10, 2)]), GR[2], None)
    c.poly(T([(15, -4), (20, -3), (24, 0), (20, 3), (15, 3)]), GR[3], None)               # yellow nose
    c.poly(T(fus), None)
    c.poly(T([(23, -1), (26, 0), (23, 1)]), hexc("#e8e6dc"))                              # spinner
    ph = int(t * 30) % 2
    c.poly(T([(26, -8 + ph), (27, -8 + ph), (27, 8 - ph), (26, 8 - ph)]), hexc("#c9cdc4"), None)
    c.poly(T([(-2, 2), (12, 1), (15, 3), (-2, 4)]), GR[2])                                 # wing
    c.poly(T([(1, -5), (3, -9), (11, -9), (13, -5)]), OD[3])                               # canopy
    c.poly(T([(6, -9), (7, -9), (7, -5), (6, -5)]), INK, None)
    hx, hy = T([(9, -7)])[0]
    c.ell(hx, hy, 1.8 * sc, 1.8 * sc, hexc("#5a3a22"), None)                              # pilot head
    if salute > 0:
        ax, ay = T([(10.5, -7 - 1.5 * salute)])[0]
        c.ell(ax, ay, 0.9 * sc, 0.9 * sc, hexc("#e9b48a"), None)
    cx, cy = T([(-6, 0)])[0]                                                               # cross
    c.poly(tf([(-3, -0.8), (3, -0.8), (3, 0.8), (-3, 0.8)], cx, cy, sc, ang), hexc("#f2f2ea"), None)
    c.poly(tf([(-0.8, -3), (0.8, -3), (0.8, 3), (-0.8, 3)], cx, cy, sc, ang), hexc("#f2f2ea"), None)
    c.poly(tf([(-2.2, -0.4), (2.2, -0.4), (2.2, 0.4), (-2.2, 0.4)], cx, cy, sc, ang), INK, None)
    c.poly(tf([(-0.4, -2.2), (0.4, -2.2), (0.4, 2.2), (-0.4, 2.2)], cx, cy, sc, ang), INK, None)


# ---------------------------------------------------------------- people
PEOPLE = {
    "stigler":     dict(skin="#e9b48a", helmet="#5a3a22", goggles=True, jacket="#3a2a1e", collar="#2a1e16"),
    "brown":       dict(skin="#f0c09a", helmet="#7a5634", headset=True, jacket="#6b4a2b", collar="#e8dcc0",
                        young=True),
    "commander":   dict(skin="#d9a580", cap="#4b5056", jacket="#5c6268", collar="#d8b84a", stern=True),
    "old_brown":   dict(skin="#e8b896", hair="#c9c9c9", glasses=True, jacket="#2d3a55", tie="#a83232", old=True),
    "jensen":      dict(skin="#e8b48c", hair="#3a3a3e", glasses=True, jacket="#1e1c20", collar="#2e2b30",
                        leather=True),
    "teen_jensen": dict(skin="#efc29c", hair="#141216", jacket="#ece8de", collar="#c9c2b2", apron="#3c6e9a",
                        young=True),
    "old_stigler": dict(skin="#e2ab88", hair="#ececec", jacket="#5b5048", tie="#2f4f6a", old=True),
}


def person(c, who, t, ox=0.0, oy=0.0, expr="neutral", salute=0.0, gaze=(0, 0), talk=False):
    P = {k: (hexc(v) if isinstance(v, str) else v) for k, v in PEOPLE[who].items()}
    skin = P["skin"]
    shade = tuple(int(v * 0.78) for v in skin)
    jk = P["jacket"]
    jks = tuple(int(v * 0.72) for v in jk)
    # body
    c.poly([(ox - 78, oy + 320), (ox - 62, oy + 62), (ox - 30, oy + 44), (ox + 30, oy + 44), (ox + 62, oy + 62),
            (ox + 78, oy + 320)], jk)
    c.poly([(ox + 20, oy + 48), (ox + 62, oy + 62), (ox + 78, oy + 320), (ox + 30, oy + 320)], jks, None)
    c.rect(ox - 12, oy + 30, ox + 12, oy + 50, shade)                                    # neck
    if P.get("tie"):
        c.poly([(ox - 16, oy + 46), (ox, oy + 62), (ox + 16, oy + 46), (ox + 10, oy + 120), (ox - 10, oy + 120)],
               hexc("#e8e8e0"))
        c.poly([(ox - 4, oy + 50), (ox + 4, oy + 50), (ox + 6, oy + 100), (ox, oy + 108), (ox - 6, oy + 100)], P["tie"])
        c.poly([(ox - 16, oy + 46), (ox - 4, oy + 90), (ox - 30, oy + 48)], jks)
        c.poly([(ox + 16, oy + 46), (ox + 4, oy + 90), (ox + 30, oy + 48)], jks)
    else:
        for s in (-1, 1):
            c.poly([(ox + s * 10, oy + 42), (ox + s * 40, oy + 52), (ox + s * 22, oy + 76)], P["collar"])
    if P.get("apron"):
        c.poly([(ox - 40, oy + 120), (ox + 40, oy + 120), (ox + 44, oy + 320), (ox - 44, oy + 320)], P["apron"])
        c.rect(ox - 62, oy + 116, ox + 62, oy + 122, P["apron"])
    if P.get("leather"):
        c.line([(ox - 50, oy + 80), (ox - 58, oy + 200)], hexc("#5a5660"), 2)
        c.line([(ox + 22, oy + 70), (ox + 26, oy + 200)], hexc("#3a373e"), 2)
    # head
    c.ell(ox, oy, 35, 41, shade)
    c.ell(ox - 3, oy - 3, 32, 38, skin, None)
    c.ell(ox - 35, oy + 4, 6, 9, shade)
    c.ell(ox + 35, oy + 4, 6, 9, shade)
    if P.get("hair") and not P.get("old"):
        hc = P["hair"]
        c.poly([(ox - 36, oy + 2), (ox - 34, oy - 30), (ox - 14, oy - 46), (ox + 16, oy - 46), (ox + 34, oy - 32),
                (ox + 37, oy + 0), (ox + 30, oy - 16), (ox + 10, oy - 24), (ox - 4, oy - 20), (ox - 24, oy - 26),
                (ox - 30, oy - 12)], hc)
        c.poly([(ox - 14, oy - 46), (ox + 16, oy - 46), (ox + 4, oy - 40), (ox - 10, oy - 38)],
               tuple(min(255, int(v * 1.6) + 20) for v in hc), None)
    elif P.get("old"):
        c.poly([(ox - 34, oy - 6), (ox - 30, oy - 32), (ox - 10, oy - 44), (ox + 14, oy - 44), (ox + 32, oy - 30),
                (ox + 35, oy - 4), (ox + 28, oy - 22), (ox + 6, oy - 30), (ox - 22, oy - 24)], P["hair"])
        for s in (-1, 1):
            c.line([(ox + s * 24, oy + 10), (ox + s * 18, oy + 12)], shade, 1)
            c.line([(ox + s * 28, oy - 2), (ox + s * 31, oy + 6)], shade, 1)
    elif P.get("cap"):
        c.poly([(ox - 38, oy - 18), (ox - 30, oy - 46), (ox + 30, oy - 46), (ox + 40, oy - 18)], P["cap"])
        c.poly([(ox - 36, oy - 18), (ox + 38, oy - 18), (ox + 28, oy - 10), (ox - 30, oy - 10)], INK)
        c.rect(ox - 30, oy - 24, ox + 32, oy - 19, P["collar"])
        c.ell(ox + 1, oy - 34, 4, 4, hexc("#c8c8c0"))
    else:
        h = P["helmet"]
        hs = tuple(int(v * 0.75) for v in h)
        c.poly([(ox - 38, oy + 22), (ox - 39, oy - 12), (ox - 28, oy - 38), (ox, oy - 47), (ox + 28, oy - 38),
                (ox + 39, oy - 12), (ox + 38, oy + 22), (ox + 28, oy + 24), (ox + 27, oy - 14), (ox, oy - 22),
                (ox - 27, oy - 14), (ox - 28, oy + 24)], h)
        c.poly([(ox + 28, oy - 38), (ox + 39, oy - 12), (ox + 38, oy + 22), (ox + 31, oy + 22), (ox + 30, oy - 14)],
               hs, None)
        c.line([(ox, oy - 46), (ox, oy - 23)], hs, 1)
        if P.get("goggles"):
            c.rect(ox - 30, oy - 32, ox + 30, oy - 26, hexc("#2a2420"))
            for s in (-1, 1):
                c.ell(ox + s * 13, oy - 29, 9, 7, hexc("#b0b6b0"))
                c.ell(ox + s * 13, oy - 29, 6, 4, hexc("#7fb8c8"), None)
                c.rect(ox + s * 13 - 3, oy - 32, ox + s * 13, oy - 30, hexc("#e6f4f6"))
        if P.get("headset"):
            for s in (-1, 1):
                c.ell(ox + s * 37, oy + 6, 8, 10, hexc("#2c2a28"))
    # face
    blink = (t % 3.3) < 0.12
    ey = oy + 2
    for s in (-1, 1):
        exx = ox + s * 13 - 2
        big = 1.25 if expr == "wide" else 1.0
        if blink:
            c.line([(exx - 6, ey), (exx + 6, ey)], INK, 2)
        else:
            c.ell(exx, ey, 6 * big, 7 * big, hexc("#f6f4ee"))
            c.rect(exx - 1.5 + gaze[0], ey - 2 + gaze[1], exx + 2.5 + gaze[0], ey + 3 + gaze[1], INK)
        # brows
        tilt = {"stern": 4, "sad": -4, "wide": -1, "smile": 0, "neutral": 0}.get(expr, 0)
        by = ey - 12 - (4 if expr == "wide" else 0)
        c.poly([(exx - 8, by - s * 0), (exx + 8, by), (exx + 8, by + 3), (exx - 8, by + 3)] if tilt == 0 else
               [(exx - 8 * s, by - tilt * 0.5), (exx + 8 * s, by + tilt * 0.5), (exx + 8 * s, by + 3 + tilt * 0.5),
                (exx - 8 * s, by + 3 - tilt * 0.5)], INK, None)
        if P.get("glasses"):
            c.ring(exx, ey, 9, hexc("#3a3a3a"), 1.4)
    c.poly([(ox - 2, oy + 6), (ox + 4, oy + 16), (ox - 2, oy + 17)], shade, None)            # nose
    if P.get("beard"):
        c.poly([(ox - 30, oy + 8), (ox - 24, oy + 34), (ox - 8, oy + 44), (ox + 8, oy + 44), (ox + 24, oy + 34),
                (ox + 30, oy + 8), (ox + 20, oy + 22), (ox - 20, oy + 22)], P["beard"])
    if P.get("mustache"):
        c.poly([(ox - 14, oy + 19), (ox + 12, oy + 19), (ox + 15, oy + 24), (ox - 17, oy + 24)], P["mustache"])
    for s in (-1, 1):
        c.rect(ox + s * 20 - 4, oy + 14, ox + s * 20 + 3, oy + 17, hexc("#e8907a"))       # blush
    my = oy + 26
    open_ = talk and int(t * 9) % 2 == 0
    if expr == "smile":
        c.poly([(ox - 12, my - 2), (ox + 10, my - 2), (ox + 4, my + 5), (ox - 6, my + 5)], hexc("#6a2a2a"))
        c.rect(ox - 8, my - 2, ox + 7, my, hexc("#f6f4ee"))
    elif expr == "sad":
        c.line([(ox - 9, my + 3), (ox - 2, my), (ox + 6, my + 3)], INK, 2)
    elif open_ or expr == "wide":
        c.ell(ox - 1, my + 1, 5, 4, hexc("#4a1c1c"))
    else:
        c.line([(ox - 9, my), (ox + 7, my)], INK, 2)
    if salute > 0:  # right arm: shoulder -> elbow -> hand at the brow
        e = 1 - (1 - min(1.0, salute)) ** 3
        sx, sy = ox - 56, oy + 72
        ex, ey2 = ox - 70 + 4 * e, oy + 150 - 130 * e
        hx, hy = ox - 70 + 38 * e, oy + 200 - 244 * e
        sl = jks
        c.poly([(sx - 14, sy), (sx + 12, sy), (ex + 10, ey2), (ex - 10, ey2)], jk)
        c.ell(ex, ey2, 11, 11, jk)
        c.poly([(ex - 10, ey2), (ex + 10, ey2), (hx + 6, hy + 8), (hx - 6, hy + 4)], sl)
        c.poly([(hx - 6, hy + 6), (hx - 2, hy - 6), (hx + 22, hy - 12), (hx + 26, hy - 6), (hx + 8, hy + 8)], skin)
        c.line([(hx + 2, hy - 2), (hx + 22, hy - 8)], shade, 1)


def cockpit_frame(c, pal):
    col = hexc("#26221e")
    for x0, x1 in ((-100, -66), (66, 100)):
        c.rect(x0, -200, x1, 300, col)
    c.rect(-100, -110, 100, -96, col)
    c.line([(-66, -96), (-20, -200)], col, 6)
    c.line([(66, -96), (20, -200)], col, 6)


# ---------------------------------------------------------------- props
def gunsight(c, x, y, r, t):
    col = hexc("#ff6a3c")
    c.ring(x, y, r, col, 1)
    for a in range(0, 360, 30):
        rr = r * 0.82
        c.rect(x + rr * math.cos(math.radians(a)), y + rr * math.sin(math.radians(a)),
               x + rr * math.cos(math.radians(a)) + 1.5, y + rr * math.sin(math.radians(a)) + 1.5, col)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        c.line([(x + dx * r * 0.2, y + dy * r * 0.2), (x + dx * r * 0.6, y + dy * r * 0.6)], col, 1)
    c.rect(x - 1, y - 1, x + 1, y + 1, col)


def medal(c, x, y, s, t):
    c.poly([(x - 10 * s, y - 70 * s), (x + 10 * s, y - 70 * s), (x + 10 * s, y - 34 * s), (x - 10 * s, y - 34 * s)],
           hexc("#c8303a"))
    c.rect(x - 4 * s, y - 70 * s, x + 4 * s, y - 34 * s, hexc("#f2f2ea"))
    c.rect(x - 1.5 * s, y - 70 * s, x + 1.5 * s, y - 34 * s, INK)
    arm = [(-6, 0), (6, 0), (14, 30), (-14, 30)]
    for k in range(4):
        a = k * math.pi / 2
        c.poly(tf(arm, x, y, 1.1 * s, a), hexc("#d9dde2"))
        c.poly(tf([(-4, 3), (4, 3), (10, 27), (-10, 27)], x, y, 1.1 * s, a), INK, None)
    c.ell(x, y, 7 * s, 7 * s, INK, hexc("#d9dde2"))
    sweep = ((t * 1.2) % 1.6) - 0.3
    sx = x - 40 * s + sweep * 80 * s
    c.poly([(sx, y - 40 * s), (sx + 8 * s, y - 40 * s), (sx - 20 * s, y + 40 * s), (sx - 28 * s, y + 40 * s)],
           hexc("#ffffff"), None)


def parachute(c, x, y, s, t, pal):
    sway = math.sin(t * 2.2) * 0.12
    cols = [hexc("#f2efe4"), hexc("#d8d0bc")]
    for k in range(6):
        a0 = math.pi + k * math.pi / 6
        a1 = a0 + math.pi / 6
        pts = [(x, y)] + [(x + 40 * s * math.cos(a), y + 26 * s * math.sin(a)) for a in np.linspace(a0, a1, 5)]
        c.poly(tf([(px - x, py - y) for px, py in pts], x, y, 1, sway), cols[k % 2], None)
    c.poly(tf([(-40 * s, 0), (40 * s, 0), (34 * s, 5 * s), (-34 * s, 5 * s)], x, y, 1, sway), cols[1])
    fx, fy = tf([(0, 46 * s)], x, y, 1, sway)[0]
    for k in range(-3, 4):
        lx, ly = tf([(k * 11 * s, 3 * s)], x, y, 1, sway)[0]
        c.line([(lx, ly), (fx, fy - 6 * s)], INK, 0.5)
    c.ell(fx, fy - 8 * s, 3 * s, 3 * s, hexc("#7a5634"))
    c.rect(fx - 3 * s, fy - 5 * s, fx + 3 * s, fy + 6 * s, hexc("#6b4a2b"))


def paper(c, x, y, t, mode, text=""):
    c.rect(x - 70, y - 95, x + 72, y + 105, hexc("#3a2e26"))
    c.rect(x - 72, y - 98, x + 70, y + 102, hexc("#efe6cf"), INK)
    if mode == "ad":
        c.rect(x - 64, y - 90, x + 62, y - 70, hexc("#2a2420"))
        for j in range(16):
            for k in range(3):
                w = 30 + 12 * hsh(j * 3 + k, 51)
                c.rect(x - 64 + k * 44, y - 62 + j * 8, x - 64 + k * 44 + w, y - 59 + j * 8, hexc("#a89a80"))
        c.rect(x - 58, y + 10, x + 56, y + 70, hexc("#fff4d8"), hexc("#c8303a"))
    else:
        for j in range(18):
            c.rect(x - 62, y - 80 + j * 10, x + 60, y - 80 + j * 10, hexc("#c9d6e8"))


# ---------------------------------------------------------------- scene registry
def scene_bg(img, pal):
    img.paste(sky(pal))


def draw_scene(name, a, t, u, cam, pal):
    """Draw scene `name` at shot time t (s), shot progress u (0..1). Returns the PIL image."""
    img = sky(pal)
    c = Cam(img, *cam)
    if name in ("bomber", "fighter_in", "escort", "peel", "gunsight", "title", "sky", "parachute", "duo"):
        if a.get("sea"):
            sea(c, pal, t, top=a.get("ground", 70))
        elif a.get("coast"):
            coast(c, pal, t, top=a.get("ground", 70))
        clouds(c, pal, t, speed=30, layer=0, y0=-140, y1=a.get("ground", 70) - 20, count=6, scale=0.8)
    if name == "bomber" or name == "fighter_in" or name == "escort" or name == "peel":
        bob = math.sin(t * 1.6) * 1.5
        if a.get("dmg", 1):
            smoke(c, 20, bob - 2, t)
        b17(c, 0, bob, 1.0, 0.0, t, dmg=a.get("dmg", 1))
        if name == "fighter_in":
            e = 1 - (1 - min(1, u * 1.25)) ** 3
            bf109(c, -150 + 140 * e, 26 + math.sin(t * 2.1) * 1.2, 0.95, 0.0, t)
        elif name == "escort":
            bf109(c, a.get("fpx", -8), a.get("fpy", 26) + math.sin(t * 2.1) * 1.2, 0.95, 0.0, t,
                  salute=a.get("wave", 0) * min(1, u * 3))
        elif name == "peel":
            e = min(1.0, u * 1.2) ** 2
            bf109(c, -8 + 160 * e, 26 + 70 * e, 0.95 - 0.4 * e, 0.55 * e, t)
    if name == "gunsight":
        bob = math.sin(t * 1.6) * 1.5
        smoke(c, a.get("bx", 0) + 20 * a.get("bs", 1.0), bob - 2, t, sc=a.get("bs", 1.0))
        b17(c, a.get("bx", 0), bob, a.get("bs", 1.0), 0.0, t, dmg=1)
        tint = Image.new("RGB", (W, H), hexc("#f8b060"))
        img2 = Image.blend(img, tint, 0.10)
        img.paste(img2)
        c = Cam(img, *cam)
        gunsight(c, 0, 0, 48, t)
        mask = Image.new("L", (W, H), 255)
        ImageDraw.Draw(mask).ellipse([c.p(-74, -74), c.p(74, 74)], fill=0)
        img.paste(hexc("#1d1a17"), (0, 0, W, H), mask)
        c = Cam(img, *cam)
        c.ring(0, 0, 74, hexc("#3a3430"), 3)
    if name == "duo":
        for i, s in enumerate((0.42, 0.42)):
            x = -50 + i * 34 + u * 30
            if i == 0:
                b17(c, x, -10 + math.sin(t) * 1, 0.42, 0, t, dmg=0, holes=False)
            else:
                bf109(c, x + 10, 6 + math.sin(t * 1.3), 0.42, 0, t)
    if name == "parachute":
        parachute(c, 0, -30 + 6 * t, 1.0, t, pal)
    if name == "medal":
        img.paste(sky(pal))
        c = Cam(img, *cam)
        medal(c, 0, 0, 1.6, t)
    if name == "portrait":
        bg = a.get("bg", "sky")
        if bg == "diner":
            diner_bg(c, t)
        else:
            clouds(c, pal, t, speed=25, layer=0, y0=-180, y1=40, count=5, scale=0.9)
        if bg == "cockpit":
            cockpit_frame(c, pal)
        sal = 0.0
        if "salute" in a:
            sal = max(0.0, (u - a["salute"]) * 4)
        person(c, a["who"], t, 0, 0, a.get("expr", "neutral"), sal, tuple(a.get("gaze", (0, 0))), a.get("talk", False))
    if name == "pair":
        clouds(c, pal, t, speed=12, layer=0, y0=-180, y1=40, count=5, scale=0.9)
        person(c, "old_brown", t, -66, 10, "smile")
        person(c, "old_stigler", t + 1.3, 66, 10, "smile")
    if name == "paper":
        img.paste(sky(PAL["memory"]))
        c = Cam(img, *cam)
        paper(c, 0, 0, t, a.get("mode", "ad"))
    if name in EXTRA:
        img = EXTRA[name](img, a, t, u, cam, pal) or img
    return img


EXTRA = {}   # name -> fn(img, a, t, u, cam, pal); story kits register here (scenes_diner.py)


def diner_bg(c, t):
    """Warm booth back + night window strip, for portraits in the diner."""
    c.rect(c.cx - 400, -400, c.cx + 400, 400, hexc("#6e2a24"))
    for i in range(-6, 7):
        c.rect(i * 40 - 4, -400, i * 40 - 1, 400, hexc("#5c221e"))
    c.rect(c.cx - 400, -170, c.cx + 400, -70, hexc("#141a33"))
    for i in range(-6, 7):
        c.rect(i * 60 - 2, -170, i * 60 + 2, -70, hexc("#2a2a30"))
    for i in range(10):
        x = -180 + 360 * hsh(i, 71)
        c.rect(x, -150 + 60 * hsh(i, 72), x + 3, -147 + 60 * hsh(i, 72), hexc("#f2c94c"))
    c.rect(c.cx - 400, -72, c.cx + 400, -64, hexc("#c9a64a"))
    c.rect(c.cx - 400, 40, c.cx + 400, 400, hexc("#a83a2e"))
    c.rect(c.cx - 400, 40, c.cx + 400, 48, hexc("#c94f3a"))


def draw_card(img, text, y=34, scale=2, color=(255, 214, 90)):
    pixfont.draw_centered(img, text, W // 2, y, scale, max_w=W - 12, color=color)
