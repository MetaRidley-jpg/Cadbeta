"""Scene kit: gaming stories (first use: Tetris / Alexey Pajitnov). Registers into scenes.EXTRA.
Original look-alike art only: a generic grey handheld, text-mode blocks, no logos or copied sprites."""
import math
from PIL import Image
import pixfont
import scenes
from scenes import Cam, W, H, INK, hexc, hsh, person, EXTRA
from scenes_diner import bands, fill, text_w

GREEN = hexc("#5cff7a")
DGREEN = hexc("#0c2a14")
LCD = [hexc(x) for x in ("#0f380f", "#306230", "#8bac0f", "#9bbc0f")]
SNOW = hexc("#eef2f6")
SOVRED = hexc("#b8262a")


def lt(a, t):
    return a.get("_t", t)


# ---------------------------------------------------------------- falling-block toy (shared by CRT + handheld)
PIECES = [[(0, 0), (1, 0), (2, 0), (3, 0)], [(0, 0), (1, 0), (0, 1), (1, 1)], [(0, 0), (1, 0), (2, 0), (1, 1)],
          [(0, 0), (0, 1), (1, 1), (2, 1)], [(1, 0), (2, 0), (0, 1), (1, 1)]]


def well_state(t, cols=10, rows=16, seed=0):
    """Deterministic fake game: stack rows at the bottom, one piece falling, row clear flash."""
    fill_rows = 4 + int(t / 2.4) % 5
    grid = {}
    for r in range(rows - fill_rows, rows):
        for cc in range(cols):
            if hsh(r * 31 + cc, seed + 3) > 0.22:
                grid[(cc, r)] = 1 + int(hsh(r * 7 + cc, seed + 5) * 4)
    clear = (t % 2.4) > 2.1
    if clear:
        for cc in range(cols):
            grid[(cc, rows - 1)] = 9
    k = int(t / 2.4)
    p = PIECES[k % len(PIECES)]
    py = int(((t % 2.4) / 2.1) * (rows - fill_rows - 2))
    px = 3 + int(hsh(k, seed + 9) * 4)
    for dx, dy in p:
        grid[(px + dx, py + dy)] = 5
    return grid


def crt(img, a, t, u, cam, pal):
    """Soviet text-mode terminal: blocks drawn as [] pairs, well walls <! !>."""
    fill(img, hexc("#2a2622"))
    c = Cam(img, *cam)
    c.rect(-86, -120, 86, 60, hexc("#c9bfa8"), INK)                     # case
    c.rect(-76, -110, 76, 46, hexc("#1a1a18"))
    c.rect(-70, -104, 70, 40, hexc("#04140a"))
    for y in range(-104, 40, 3):                                         # scanlines
        c.rect(-70, y, 70, y, hexc("#06200f"))
    lt_ = lt(a, t)
    g = well_state(lt_ + 3, 10, 16)
    cw, ch = 9, 8.4
    x0, y0 = -48, -100
    for r in range(16):
        text_w(c, "<!", x0 - 14, y0 + r * ch, 1, GREEN, center=False)
        text_w(c, "!>", x0 + 10 * cw + 2, y0 + r * ch, 1, GREEN, center=False)
        for cc in range(10):
            v = g.get((cc, r))
            if v:
                col = hexc("#e8ffe8") if v == 9 else GREEN
                text_w(c, "[]", x0 + cc * cw, y0 + r * ch, 1, col, center=False)
            else:
                c.rect(x0 + cc * cw + 4, y0 + r * ch + 5, x0 + cc * cw + 5, y0 + r * ch + 6, hexc("#1f6a33"))
    c.rect(-60, 60, 60, 80, hexc("#a89e88"), INK)                         # stand
    c.rect(-110, 80, 110, 140, hexc("#b8ae98"), INK)                      # keyboard
    for k in range(24):
        c.rect(-102 + (k % 12) * 17, 88 + (k // 12) * 18, -90 + (k % 12) * 17, 100 + (k // 12) * 18,
               hexc("#e6dcc6"), INK)


def lab(img, a, t, u, cam, pal):
    """Computing centre: Alexey at the terminal, coworkers crowding in."""
    bands(img, [hexc(x) for x in ("#4a5a5c", "#52645f", "#5c6e66", "#66786c", "#5c6e66", "#3a4644")])
    c = Cam(img, *cam)
    c.rect(-400, -220, 400, -120, hexc("#7a8a86"))
    for i in range(-5, 6):                                               # window + snow
        c.rect(i * 70 - 30, -210, i * 70 + 30, -130, hexc("#9ab0c0"), INK)
    for i in range(40):
        ph = (lt(a, t) * 0.25 + hsh(i, 2)) % 1
        c.rect(-300 + 600 * hsh(i, 1), -210 + 80 * ph, -299 + 600 * hsh(i, 1), -209 + 80 * ph, SNOW)
    n = a.get("crowd", 0)
    crowd = ["coworker1", "coworker2", "coworker3"][:n]
    xs = [-150, 150, -60][:n]
    for i, (w, x) in enumerate(zip(crowd, xs)):
        person(c, w, t + i, x, -20, "wide" if a.get("hooked") else "neutral", gaze=(2 if x < 0 else -2, 2))
    person(c, "alexey", t, 0, 30, a.get("expr", "neutral"), gaze=(0, 3))
    c.rect(-160, 150, 160, 400, hexc("#6a5038"))                          # desk
    c.rect(-160, 150, 160, 158, hexc("#8a6a48"))
    c.rect(-70, 60, 70, 152, hexc("#c9bfa8"), INK)                        # terminal, back view
    c.rect(-50, 70, 50, 140, hexc("#b0a690"))
    glow = 0.5 + 0.5 * math.sin(lt(a, t) * 6)
    c.rect(-74, 56, 74, 58, (40 + int(60 * glow), 200, 90))


def moscow(img, a, t, u, cam, pal):
    bands(img, [hexc(x) for x in ("#1a2040", "#232a50", "#2e3660", "#3a4270", "#4a4f78", "#5a5a80", "#6a6488")])
    c = Cam(img, *cam)
    c.rect(-400, 90, 400, 400, SNOW)
    for k, (x, w, h) in enumerate([(-120, 50, 120), (-40, 70, 170), (60, 46, 110), (130, 60, 140)]):
        c.rect(x - w / 2, 90 - h, x + w / 2, 90, hexc("#7a3a34"), INK)
        for j in range(int(h / 30)):
            for i in range(int(w / 16)):
                on = hsh(k * 50 + j * 7 + i, 4) > 0.5
                c.rect(x - w / 2 + 5 + i * 16, 90 - h + 10 + j * 30, x - w / 2 + 11 + i * 16, 90 - h + 20 + j * 30,
                       hexc("#f2d27a") if on else hexc("#3a1a18"))
        dome = [hexc("#d8b040"), hexc("#3a8a5a"), hexc("#c8402a"), hexc("#3a6ab0")][k]
        c.ell(x, 90 - h - 10, w * 0.32, 16, dome)
        c.poly([(x - 3, 90 - h - 24), (x + 3, 90 - h - 24), (x, 90 - h - 40)], dome)
    c.poly([(-6, -110), (6, -110), (2, -96), (-2, -96)], SOVRED)             # red star on the tall tower
    for i in range(70):
        ph = (lt(a, t) * 0.3 + hsh(i, 6)) % 1
        x = -200 + 400 * hsh(i, 5) + 10 * math.sin(lt(a, t) + i)
        c.rect(x, -200 + 330 * ph, x + 1, -199 + 330 * ph, SNOW)


def stamp_text(img, text, cx, cy, sc, ang, col, k):
    """Rubber stamp that slams in: k 0..1 (big + faint -> landed)."""
    if k <= 0:
        return
    while sc > 1 and pixfont.text_width(text, sc) + 24 > W:
        sc -= 1
    tw = pixfont.text_width(text, sc) + 10
    th = 7 * sc + 10
    s = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    pixfont.draw_text(s, text, 5, 5, sc, color=col, outline=None, shadow=False)
    from PIL import ImageDraw
    ImageDraw.Draw(s).rectangle([0, 0, tw - 1, th - 1], outline=col, width=2)
    land = min(1.0, k * 3)
    big = 1 + 1.5 * (1 - land)
    s = s.resize((int(tw * big), int(th * big)), Image.NEAREST).rotate(ang, Image.NEAREST, expand=True)
    alpha = s.split()[3].point(lambda v: int(v * (0.4 + 0.6 * land)))
    img.paste(s, (int(cx - s.width / 2), int(cy - s.height / 2)), alpha)


def stamp(img, a, t, u, cam, pal):
    fill(img, hexc("#3a2e26"))
    c = Cam(img, *cam)
    c.rect(-72, -98, 70, 102, hexc("#efe6cf"), INK)
    text_w(c, a.get("head", "TETRIS"), 0, -86, 2, INK)
    for j in range(12):
        c.rect(-60, -60 + j * 10, -60 + 110 * (0.5 + 0.5 * hsh(j, 3)), -58 + j * 10, hexc("#a89a80"))
    stamp_text(img, a.get("text", "PROPERTY OF THE STATE"), W // 2, H // 2 + 10, a.get("sc", 2), 12, SOVRED,
               (lt(a, t) - a.get("delay", 0.4)) * 2)


def tug(img, a, t, u, cam, pal):
    """The rights war: three claimants pull a floppy disk."""
    bands(img, [hexc(x) for x in ("#1e1a2a", "#262036", "#2e2842", "#262036", "#1e1a2a")])
    c = Cam(img, *cam)
    lt_ = lt(a, t)
    jx = 6 * math.sin(lt_ * 7)
    jy = 4 * math.sin(lt_ * 5.3)
    names = a.get("names", ["ATARI", "NINTENDO", "MAXWELL"])
    ends = [(-70, -120), (70, -120), (0, 140)]
    for i, (nm, (ex, ey)) in enumerate(zip(names, ends)):
        shown = lt_ > i * 0.5
        if not shown:
            continue
        c.line([(jx, jy), (ex, ey)], hexc("#c9a66a"), 2.5)
        col = [hexc("#c84a3a"), hexc("#d8d8d8"), hexc("#3a6ab0")][i]
        w = pixfont.text_width(nm, 1) / c.z / 2 + 8
        c.rect(ex - w, ey - 12, ex + w, ey + 12, col, INK)
        text_w(c, nm, ex, ey - 4, 1, INK if i == 1 else hexc("#ffffff"))
    c.rect(jx - 26, jy - 28, jx + 26, jy + 26, hexc("#2a2a30"), INK)       # floppy
    c.rect(jx - 14, jy - 28, jx + 12, jy - 12, hexc("#a8acb4"))
    c.rect(jx - 18, jy + 2, jx + 18, jy + 22, hexc("#efe6cf"))
    text_w(c, "TETRIS", jx, jy + 9, 1, INK)


def handheld(img, a, t, u, cam, pal):
    bands(img, [hexc(x) for x in ("#2a3a6a", "#334476", "#3c4e82", "#46588e", "#3c4e82")])
    c = Cam(img, *cam)
    n = a.get("n", 1)
    for k in range(n):
        x = 0 if n == 1 else -150 + 300 * hsh(k, 1)
        y = 0 if n == 1 else -220 + 440 * hsh(k, 2) + (lt(a, t) * 80 * (0.5 + hsh(k, 3))) % 300 - 150
        s = 1.0 if n == 1 else 0.35
        device(c, x, y, s, lt(a, t) + k)


def device(c, x, y, s, t):
    c.rect(x - 62 * s, y - 100 * s, x + 62 * s, y + 104 * s, hexc("#c4c2bc"), INK)
    c.rect(x - 62 * s, y + 90 * s, x + 62 * s, y + 104 * s, hexc("#a8a6a0"))
    c.rect(x - 50 * s, y - 88 * s, x + 50 * s, y - 4 * s, hexc("#5a5a66"))
    c.rect(x - 38 * s, y - 80 * s, x + 38 * s, y - 12 * s, LCD[3])
    if s > 0.5:
        g = well_state(t, 10, 12, seed=4)
        cs = 6.8
        for (cc, r), v in g.items():
            if 0 <= r < 10:
                col = LCD[0] if v != 9 else LCD[2]
                c.rect(x - 34 + cc * cs, y - 78 + r * cs, x - 34 + cc * cs + cs - 1, y - 78 + r * cs + cs - 1, col)
    c.rect(x - 44 * s, y + 24 * s, x - 34 * s, y + 54 * s, hexc("#2a2a30"))      # d-pad
    c.rect(x - 54 * s, y + 34 * s, x - 24 * s, y + 44 * s, hexc("#2a2a30"))
    for bx, by in ((26, 30), (42, 22)):
        c.ell(x + bx * s, y + by * s, 7 * s, 7 * s, hexc("#8a2a4a"))


def card(img, a, t, u, cam, pal):
    fill(img, hexc(a.get("bg", "#0c0c10")))
    c = Cam(img, *cam)
    lines = a.get("big", ["$0"])
    sc = a.get("scale", 6)
    for j, ln in enumerate(lines):
        text_w(c, ln, 0, -40 + j * (sc * 9 + 6) - (len(lines) - 1) * sc * 4, sc / c.z, hexc(a.get("col", "#f2c94c")),
               outline=INK)
    if a.get("small"):
        text_w(c, a["small"], 0, 90, 1.0 / c.z * 2, hexc("#c8c8d0"))


def flag(img, a, t, u, cam, pal):
    bands(img, [hexc(x) for x in ("#3a3a48", "#4a4a58", "#5a5a68", "#6a6a76", "#7a7a84", "#8a8a92")])
    c = Cam(img, *cam)
    c.rect(-400, 120, 400, 400, SNOW)
    c.rect(-60, -200, -54, 120, hexc("#8a8a90"), INK)
    k = min(1.0, u * 1.1)
    fy = -190 + 230 * k ** 1.5
    for i in range(14):
        wave = 3 * math.sin(lt(a, t) * 4 - i * 0.6)
        c.rect(-54 + i * 7, fy + wave, -47 + i * 7, fy + 60 + wave, SOVRED)
    for i in range(50):
        ph = (lt(a, t) * 0.35 + hsh(i, 6)) % 1
        x = -200 + 400 * hsh(i, 5)
        c.rect(x, -200 + 330 * ph, x + 1, -199 + 330 * ph, SNOW)


def plane(img, a, t, u, cam, pal):
    img.paste(scenes.sky(scenes.PAL[a.get("pal", "day")]))
    c = Cam(img, *cam)
    scenes.clouds(c, scenes.PAL[a.get("pal", "day")], t, speed=60, layer=0, y0=-180, y1=120, count=7)
    x = -120 + 240 * u
    y = 20 - 40 * u
    body = [(-50, -4), (40, -6), (54, 0), (40, 6), (-50, 4), (-60, -14), (-50, -14)]
    c.poly([(px + x, py + y) for px, py in body], hexc("#e8e8ec"))
    c.poly([(x - 10, y), (x + 14, y), (x - 6, y + 22), (x - 18, y + 22)], hexc("#b8bcc4"))
    for i in range(6):
        c.rect(x - 30 + i * 10, y - 3, x - 26 + i * 10, y, hexc("#3a5a8a"))
    c.rect(x - 60, y - 14, x - 50, y - 4, a.get("tail", hexc("#c8302a")))


def cinema(img, a, t, u, cam, pal):
    """A movie screen with an invented scene, then a FICTION stamp."""
    fill(img, hexc("#0a0808"))
    c = Cam(img, *cam)
    c.rect(-90, -150, 90, 30, hexc("#1c1a1e"))
    for i in range(6):
        c.rect(-90, -150 + i * 30, -80, -140 + i * 30, hexc("#3a3a40"))
        c.rect(80, -150 + i * 30, 90, -140 + i * 30, hexc("#3a3a40"))
    c.rect(-78, -144, 78, 24, hexc("#2a3442"))
    lt_ = lt(a, t)
    mode = a.get("show", "chase")
    if mode == "chase":
        off = (lt_ * 160) % 40
        c.rect(-78, -20, 78, 24, hexc("#3a3a40"))
        for i in range(6):
            c.rect(-80 + i * 40 - off, 0, -64 + i * 40 - off, 3, hexc("#e8e4c8"))
        for k, (cx_, col) in enumerate([(30, hexc("#d8d0c0")), (-30, hexc("#202024"))]):
            bx = cx_ + 4 * math.sin(lt_ * 9 + k)
            c.rect(bx - 22, -22, bx + 22, -8, col, INK)
            c.rect(bx - 12, -32, bx + 10, -22, col, INK)
            c.ell(bx - 14, -6, 5, 5, INK)
            c.ell(bx + 14, -6, 5, 5, INK)
        c.rect(-78, -144, 78, -110, hexc("#ff6a3a") if int(lt_ * 6) % 2 else hexc("#2a3442"))
    else:
        c.ell(0, -70, 22, 26, hexc("#141418"))
        c.poly([(-26, -90), (26, -90), (20, -104), (-20, -104)], hexc("#141418"))
        c.poly([(-40, 24), (-30, -40), (30, -40), (40, 24)], hexc("#141418"))
        for s_ in (-1, 1):
            c.rect(s_ * 9 - 3, -76, s_ * 9 + 3, -72, hexc("#ff3a3a"))
    for i in range(5):                                                   # audience heads
        c.ell(-120 + i * 60, 150, 26, 30, hexc("#141418"))
    stamp_text(img, a.get("text", "NEVER HAPPENED"), W // 2, H // 2 - 50, 2, -10, hexc("#ff4a3a"),
               (lt_ - a.get("delay", 1.0)) * 2)


def duo_people(img, a, t, u, cam, pal):
    img.paste(scenes.sky(scenes.PAL[a.get("pal", "day")]))
    c = Cam(img, *cam)
    scenes.clouds(c, scenes.PAL[a.get("pal", "day")], t, speed=12, layer=0, y0=-180, y1=40, count=5, scale=0.9)
    who = a.get("who", ["alexey_old", "henk"])
    for i, w in enumerate(who):
        person(c, w, t + i * 1.3, -66 + 132 * i, 10, a.get("expr", "smile"))
    if a.get("shake_hands"):
        k = min(1.0, u * 2)
        c.ell(0, 130 - 20 * k, 14, 10, hexc("#e8b48c"))


EXTRA.update({"crt": crt, "lab": lab, "moscow": moscow, "stamp": stamp, "tug": tug, "handheld": handheld,
              "card": card, "flag": flag, "plane": plane, "cinema": cinema, "duo_people": duo_people})

scenes.PEOPLE.update({
    "alexey":     dict(skin="#ecc0a0", hair="#3a2a20", mustache="#3a2a20", jacket="#5a6a7a", collar="#d8d8d0"),
    "alexey_old": dict(skin="#e8b896", hair="#9a9a9a", mustache="#8a8a8a", glasses=True, jacket="#3a4a5a",
                       collar="#d8d8d0"),
    "henk":       dict(skin="#efc4a0", hair="#d8d4cc", glasses=True, jacket="#2a2a30", collar="#e8e4da"),
    "coworker1":  dict(skin="#f0c8a4", hair="#7a5a3a", jacket="#6a5a4a", collar="#e8e4da"),
    "coworker2":  dict(skin="#e9bc98", hair="#2a2220", glasses=True, jacket="#4a5a4a", collar="#e8e4da"),
    "coworker3":  dict(skin="#f2ccaa", hair="#c8a060", jacket="#7a4a4a", collar="#e8e4da"),
})
