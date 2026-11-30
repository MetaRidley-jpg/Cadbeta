"""Scene kit: space (first use: No Man's Sky comeback). Original art only: generic ships, planets, astronaut.
Registers into scenes.EXTRA."""
import math
import pixfont
import scenes
from scenes import Cam, W, H, INK, hexc, hsh, person, EXTRA
from scenes_diner import fill, text_w

SPACE = hexc("#0a0a1a")
PLANET_COLS = [("#e0784a", "#a84a30", "#f2b07a"), ("#4ab0a0", "#2a7068", "#8ae0c8"), ("#c8a0e0", "#7a5aa0", "#ecd0ff"),
               ("#e8d060", "#a88a30", "#fff0a0"), ("#6a8ae0", "#3a50a0", "#a8c0ff"), ("#e05a7a", "#a03050", "#ffa0b8")]


def lt(a, t):
    return a.get("_t", t)


def stars(c, t, n=80, drift=6):
    for i in range(n):
        x = (-200 + 400 * hsh(i, 81) - t * drift * (0.3 + hsh(i, 82))) % 400 - 200 + c.cx
        y = -340 + 680 * hsh(i, 83)
        b = hsh(i, 84)
        col = hexc("#ffffff") if b > 0.85 else hexc("#9aa8d8") if b > 0.5 else hexc("#4a5280")
        if b > 0.93 and int(t * 4 + i) % 5 == 0:
            col = hexc("#ffe8a0")
        c.rect(x, y, x + 1, y + 1, col)


def planet(c, x, y, r, k, ring=False):
    base, dark, lite = (hexc(v) for v in PLANET_COLS[k % len(PLANET_COLS)])
    c.ell(x, y, r, r, dark, INK)
    c.ell(x - r * 0.15, y - r * 0.15, r * 0.82, r * 0.82, base, None)
    for j in range(3):  # banded stripes
        yy = y - r * 0.5 + j * r * 0.45
        w = math.sqrt(max(0.0, r * r - (yy - y) ** 2)) * 0.8
        c.rect(x - w, yy, x + w * 0.6, yy + max(1, r * 0.08), dark)
    c.ell(x - r * 0.4, y - r * 0.4, r * 0.22, r * 0.18, lite, None)
    if ring:
        c.d.arc([c.p(x - r * 1.7, y - r * 0.4), c.p(x + r * 1.7, y + r * 0.4)], 0, 180, fill=lite,
                width=max(1, round(1.5 * c.z)))


def ship(c, x, y, s, col, t):
    body = [(-14, -3), (6, -5), (16, 0), (6, 5), (-14, 3), (-18, 0)]
    c.poly([(x + px * s, y + py * s) for px, py in body], hexc(col))
    c.poly([(x - 6 * s, y - 4 * s), (x + 2 * s, y - 4 * s), (x - 4 * s, y - 12 * s), (x - 10 * s, y - 12 * s)],
           hexc(col))
    c.poly([(x - 6 * s, y + 4 * s), (x + 2 * s, y + 4 * s), (x - 4 * s, y + 12 * s), (x - 10 * s, y + 12 * s)],
           hexc(col))
    c.rect(x + 2 * s, y - 2 * s, x + 8 * s, y, hexc("#9fd8e8"))
    fl = 4 + 3 * (int(t * 20) % 2)
    c.poly([(x - 18 * s, y - 2 * s), (x - (18 + fl) * s, y), (x - 18 * s, y + 2 * s)], hexc("#ffb040"), None)


def space(img, a, t, u, cam, pal):
    fill(img, SPACE)
    c = Cam(img, *cam)
    lt_ = lt(a, t)
    stars(c, t)
    planet(c, 40, 80, 90, a.get("pk", 0), ring=False)
    planet(c, -70, -150, 26, a.get("pk", 0) + 2, ring=True)
    for i in range(a.get("ships", 1)):
        x = -100 + 200 * ((lt_ * 0.18 + 0.15 * i) % 1.2) - 20
        y = -60 + 30 * i + 6 * math.sin(lt_ * 2 + i)
        ship(c, x, y, 1.6 if a.get("ships", 1) == 1 else 1.1,
             ["#d8d8e0", "#e0784a", "#4ab0a0", "#e8d060"][i % 4], lt_)


def planets(img, a, t, u, cam, pal):
    """Planets multiplying: 18 quintillion."""
    fill(img, SPACE)
    c = Cam(img, *cam)
    stars(c, t)
    n = int(3 + (u ** 1.5) * 150)
    for i in range(n):
        r = max(1.5, 22 * (0.94 ** i))
        x = -150 + 300 * hsh(i, 91)
        y = -300 + 600 * hsh(i, 92)
        if r > 3:
            planet(c, x, y, r, i)
        else:
            c.ell(x, y, r, r, hexc(PLANET_COLS[i % 6][0]), None)


def astronaut(c, x, y, s, t, look=0):
    suit, suit_d = hexc("#e8e4dc"), hexc("#a8a4a0")
    c.rect(x - 14 * s, y - 2 * s, x - 4 * s, y + 30 * s, suit, INK)       # legs
    c.rect(x + 4 * s, y - 2 * s, x + 14 * s, y + 30 * s, suit, INK)
    c.rect(x - 18 * s, y - 36 * s, x + 18 * s, y + 2 * s, suit, INK)      # torso
    c.rect(x + 18 * s, y - 32 * s, x + 26 * s, y - 6 * s, suit_d, INK)    # pack
    c.rect(x - 8 * s, y - 28 * s, x + 6 * s, y - 18 * s, hexc("#e0784a"))
    c.ell(x, y - 50 * s, 16 * s, 16 * s, suit, INK)                        # helmet
    c.ell(x - 3 * s + look * s, y - 50 * s, 11 * s, 9 * s, hexc("#2a3a5a"), INK)
    c.rect(x - 9 * s + look * s, y - 55 * s, x - 5 * s + look * s, y - 53 * s, hexc("#9fd8e8"))


def surface(img, a, t, u, cam, pal):
    """An empty alien world, one explorer."""
    fill(img, hexc("#1a1030"))
    c = Cam(img, *cam)
    stars(c, t, 50, 2)
    k = a.get("pk", 3)
    base, dark, lite = (hexc(v) for v in PLANET_COLS[k])
    planet(c, 70, -170, 40, k + 1, ring=True)
    c.rect(-400, 60, 400, 400, dark)
    for i in range(-10, 11):
        h = 20 + 30 * hsh(i, 5)
        c.poly([(i * 40 - 30, 60), (i * 40, 60 - h), (i * 40 + 30, 60)], dark)
    c.rect(-400, 90, 400, 400, base)
    for i in range(30):
        c.rect(-200 + 400 * hsh(i, 7), 100 + 200 * hsh(i, 8), -196 + 400 * hsh(i, 7), 102 + 200 * hsh(i, 8), lite)
    astronaut(c, -10 + lt(a, t) * 4, 120, 1.4, t, look=int(2 * math.sin(lt(a, t) * 1.3)))
    if a.get("tumbleweed"):
        x = 160 - (lt(a, t) * 70) % 360
        c.ring(x, 150 - abs(math.sin(lt(a, t) * 5)) * 10, 7, hexc("#8a6a3a"), 1.5)


def station(img, a, t, u, cam, pal):
    fill(img, SPACE)
    c = Cam(img, *cam)
    lt_ = lt(a, t)
    stars(c, t)
    planet(c, -60, 170, 70, 4)
    ang = lt_ * 0.4
    for k in range(6):  # spokes + ring segments
        a0 = ang + k * math.pi / 3
        x, y = 70 * math.cos(a0), 70 * math.sin(a0) * 0.55
        c.line([(0, 0), (x, y - 20)], hexc("#8a90a0"), 3)
        c.rect(x - 12, y - 28, x + 12, y - 12, hexc("#c8ccd8"), INK)
        c.rect(x - 8, y - 24, x - 4, y - 20, hexc("#f2c94c"))
    c.ell(0, -20, 26, 26, hexc("#d8dce8"), INK)
    c.ell(0, -20, 14, 14, hexc("#5a6a8a"), INK)
    c.rect(-4, -60, 4, -46, hexc("#8a90a0"))
    if int(lt_ * 2) % 2:
        c.rect(-2, -64, 2, -60, hexc("#ff5448"))
    if a.get("owned"):
        text_w(c, "YOURS", 0, 70, 2, hexc("#5cff7a"), outline=INK)


def counter(img, a, t, u, cam, pal):
    """Free updates stacking up: a number counts to `to`."""
    fill(img, hexc("#0c0c18"))
    c = Cam(img, *cam)
    stars(c, t, 40, 2)
    to = a.get("to", 40)
    k = min(1.0, lt(a, t) / max(0.3, a.get("count_time", 2.0)))
    n = int(1 + (to - 1) * (k ** 1.6))
    for i in range(n):
        col_ = i % 8
        row = i // 8
        x = -84 + col_ * 24
        y = 120 - row * 22
        c.rect(x, y, x + 20, y + 18, hexc(PLANET_COLS[i % 6][0]), INK)
        c.rect(x + 3, y + 3, x + 9, y + 6, hexc(PLANET_COLS[i % 6][2]))
    text_w(c, str(n), 0, -130, 6, hexc("#f2c94c"), outline=INK)
    text_w(c, a.get("label", "FREE UPDATES"), 0, -66, 2, hexc("#5cff7a"), outline=INK)


def reviews(img, a, t, u, cam, pal):
    fill(img, hexc("#101820"))
    c = Cam(img, *cam)
    k = min(1.0, lt(a, t) / 1.4)
    bars = a.get("bars", [0.25, 0.35, 0.55, 0.8, 0.97])
    labels = a.get("labels", ["16", "18", "20", "22", "26"])
    for i, (b, lab) in enumerate(zip(bars, labels)):
        x = -80 + i * 34
        h = 200 * b * min(1.0, k * 1.3 - i * 0.08)
        if h > 0:
            col = hexc("#e05a4a") if b < 0.4 else hexc("#e8d060") if b < 0.7 else hexc("#5cd06a")
            c.rect(x, 110 - h, x + 24, 110, col, INK)
        text_w(c, lab, x + 12, 118, 1, hexc("#a8b0c0"))
    if k >= 1:
        text_w(c, a.get("big", "97%"), 0, -150, 5, hexc("#5cff7a"), outline=INK)


def studio(img, a, t, u, cam, pal):
    """Small dev studio at night: monitors with code, the team's backs."""
    fill(img, hexc("#14141e"))
    c = Cam(img, *cam)
    lt_ = lt(a, t)
    c.rect(-400, -220, 400, -120, hexc("#1c2240"))
    for i in range(20):
        c.rect(-200 + 400 * hsh(i, 3), -210 + 80 * hsh(i, 4), -199 + 400 * hsh(i, 3), -209 + 80 * hsh(i, 4),
               hexc("#c9d4f0"))
    for k, x in enumerate((-110, 0, 110)):
        c.rect(x - 46, -100, x + 46, -30, hexc("#2a2a34"), INK)
        c.rect(x - 40, -94, x + 40, -36, hexc("#0c1a24"))
        for j in range(6):
            w = 20 + 50 * hsh(j + k * 9 + int(lt_ * 3), 7)
            c.rect(x - 36, -90 + j * 9, x - 36 + w, -88 + j * 9,
                   [hexc("#5cff7a"), hexc("#8ad0ff"), hexc("#f2c94c")][(j + k) % 3])
        c.ell(x, 20, 30, 34, hexc("#0a0a10"))
        c.poly([(x - 44, 140), (x - 34, 46), (x + 34, 46), (x + 44, 140)], hexc("#0a0a10"))
    c.rect(-400, 140, 400, 400, hexc("#3a2e26"))
    c.rect(-400, 140, 400, 146, hexc("#5a4a3a"))
    for k in range(5):  # coffee cups pile up
        c.rect(-150 + k * 14, 124, -140 + k * 14, 140, hexc("#f3ead2"), INK)


EXTRA.update({"space": space, "planets": planets, "surface": surface, "station": station, "counter": counter,
              "reviews": reviews, "studio": studio})

scenes.PEOPLE.update({
    "sean": dict(skin="#efc4a0", hair="#2a2220", beard="#3a2e28", jacket="#2a3440", collar="#e8e4da"),
})
