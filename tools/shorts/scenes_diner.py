"""Scene kit: the diner story (Jensen Huang / Denny's, Nov 2026). Registers into scenes.EXTRA.
No real logos: the sign is plain pixel text (nominative use in a news story)."""
import math
from PIL import Image
import pixfont
from scenes import Cam, W, H, INK, hexc, hsh, person, diner_bg, EXTRA

RED = hexc("#c8302a")
YEL = hexc("#f2c94c")
CREAM = hexc("#f3ead2")
STEEL = [hexc(x) for x in ("#8c96a0", "#b8c2cc", "#5e6670")]
BRASS = [hexc(x) for x in ("#b8913a", "#e2c06a", "#7a5e22")]
WOOD = [hexc(x) for x in ("#5a3a26", "#6e4a30", "#4a2e1e")]


def fill(img, col):
    img.paste(col, (0, 0, W, H))


def bands(img, cols):
    bh = H / len(cols)
    for i, c in enumerate(cols):
        img.paste(c, (0, int(i * bh), W, int((i + 1) * bh) + 1))


def text_w(c, s, x, y, scale, col, center=True, outline=None):
    px, py = c.p(x, y)
    sc = max(1, round(scale * c.z))
    if center:
        px -= pixfont.text_width(s, sc) // 2
    pixfont.draw_text(c.img, s, px, py, sc, color=col, outline=outline, shadow=bool(outline))


# ---------------------------------------------------------------- scenes
def diner_ext(img, a, t, u, cam, pal):
    bands(img, [hexc(x) for x in ("#0b0f1e", "#111833", "#18224a", "#212e5c", "#2c3c6e", "#1a1a24", "#141418")])
    c = Cam(img, *cam)
    for i in range(30):  # stars
        if (t * 2 + hsh(i, 3) * 6) % 6 > 0.3:
            c.rect(-140 + 280 * hsh(i, 1), -190 + 140 * hsh(i, 2), -139 + 280 * hsh(i, 1), -189 + 140 * hsh(i, 2),
                   hexc("#c9d4f0"))
    c.rect(-400, 90, 400, 400, hexc("#202026"))                      # parking lot
    for i in range(-4, 5):
        c.rect(i * 40, 120, i * 40 + 3, 150, hexc("#d8d8c8"))
    c.poly([(-120, 90), (-120, -10), (-130, -10), (-100, -40), (100, -40), (130, -10), (120, -10), (120, 90)],
           hexc("#d9b37a"))                                         # building
    c.rect(-120, -10, 120, 0, RED)
    lit = 1 if a.get("dark") is None else 0
    for k in range(4):
        x = -108 + k * 56
        c.rect(x, 12, x + 46, 70, hexc("#f6d98a") if lit else hexc("#2a2c3a"), INK)
        c.rect(x, 40, x + 46, 42, hexc("#8a5a2a"))
    # sign pole + box
    c.rect(-4, -120, 4, -40, hexc("#3a3a40"))
    flick = a.get("flicker") and (int(t * 12) % 7 == 0)
    box = hexc("#f2c94c") if not flick else hexc("#7a6a3a")
    c.rect(-70, -170, 70, -120, box, INK)
    c.rect(-64, -164, 64, -126, hexc("#ffe08a") if not flick else hexc("#8a7a4a"))
    text_w(c, a.get("sign", "DENNY'S"), 0, -157, 2, RED if not flick else hexc("#6a2a2a"))
    if a.get("dark"):
        tint = Image.new("RGB", (W, H), hexc("#0a0a20"))
        img.paste(Image.blend(img, tint, 0.45))


def booth(img, a, t, u, cam, pal):
    c = Cam(img, *cam)
    diner_bg(c, t)
    plaque(c, 150, -30, a.get("plaque", "on"), t, small=True)
    who = a.get("who", ["teen_jensen", "friend1", "friend2"])
    xs = {1: [0], 2: [-60, 60], 3: [-130, 0, 130]}[len(who)]
    for i, (w, x) in enumerate(zip(who, xs)):
        if w:
            person(c, w, t + i * 0.7, x, 10, a.get("expr", "neutral"), talk=a.get("talk") == i)
    c.poly([(-400, 150), (400, 150), (400, 400), (-400, 400)], hexc("#d9d2c0"))     # table
    c.rect(-400, 150, 400, 158, hexc("#f0ead8"))
    c.rect(-400, 158, 400, 164, hexc("#9a927e"))
    for x in (-150, 40, 160):
        mug(c, x, 160, t)
    napkin(c, -40, 196, t, a.get("sketch", 0) * min(1.0, u * 1.6))


def mug(c, x, y, t, sc=1.0):
    c.rect(x - 12 * sc, y - 18 * sc, x + 12 * sc, y + 6 * sc, CREAM, INK)
    c.ring(x + 15 * sc, y - 6 * sc, 6 * sc, CREAM, 2.5 * sc)
    c.rect(x - 10 * sc, y - 16 * sc, x + 10 * sc, y - 12 * sc, hexc("#4a2a16"))
    for k in range(2):
        ph = (t * 0.8 + k * 0.5) % 1
        c.rect(x - 4 + 8 * k + 3 * math.sin(t * 3 + k), y - 22 * sc - 30 * ph * sc,
               x - 2 + 8 * k + 3 * math.sin(t * 3 + k), y - 18 * sc - 30 * ph * sc, hexc("#e8e2d4"))


def napkin(c, x, y, t, k):
    c.poly([(x - 60, y - 26), (x + 58, y - 30), (x + 62, y + 30), (x - 56, y + 32)], hexc("#fbf8ee"))
    if k <= 0:
        return
    blue = hexc("#2a4a9a")
    pts = [(x - 30, y - 12), (x + 10, y - 12), (x + 10, y + 16), (x - 30, y + 16), (x - 30, y - 12)]
    seg = int(k * 8)
    for i in range(min(4, seg)):
        c.line([pts[i], pts[i + 1]], blue, 1.5)
    if seg > 4:
        for j in range(min(4, seg - 4)):
            yy = y - 8 + j * 7
            c.line([(x - 38, yy), (x - 30, yy)], blue, 1)
            c.line([(x + 10, yy), (x + 18, yy)], blue, 1)
    if k > 0.9:
        text_w(c, "NV", x + 38, y - 6, 1, blue)


def plaque(c, x, y, mode, t, small=False):
    s = 0.35 if small else 1.0
    if mode == "on":
        c.rect(x - 70 * s, y - 50 * s, x + 70 * s, y + 50 * s, BRASS[2], INK)
        c.rect(x - 64 * s, y - 44 * s, x + 64 * s, y + 44 * s, BRASS[0])
        c.rect(x - 64 * s, y - 44 * s, x + 64 * s, y - 38 * s, BRASS[1])
        for sx in (-58, 58):
            for sy in (-38, 38):
                c.ell(x + sx * s, y + sy * s, 2.5 * s, 2.5 * s, BRASS[1], INK)
        if not small:
            for j, ln in enumerate(["THE BOOTH THAT", "LAUNCHED A", "$1 TRILLION", "COMPANY"]):
                text_w(c, ln, x, y - 30 + j * 16, 1, hexc("#3a2a10"))
            sw = ((t * 0.9) % 1.8) - 0.4
            sx = x - 70 + sw * 140
            c.poly([(sx, y - 50), (sx + 10, y - 50), (sx - 20, y + 50), (sx - 30, y + 50)], hexc("#fff2c0"), None)
    else:
        c.rect(x - 70 * s, y - 50 * s, x + 70 * s, y + 50 * s, hexc("#7a3430"), None)   # less faded patch
        for sx in (-58, 58):
            for sy in (-38, 38):
                c.ell(x + sx * s, y + sy * s, 2.5 * s, 2.5 * s, INK, None)


def plaque_shot(img, a, t, u, cam, pal):
    c = Cam(img, *cam)
    c.rect(-400, -400, 400, 400, hexc("#6e2a24"))
    for i in range(-6, 7):
        c.rect(i * 40 - 4, -400, i * 40 - 1, 400, hexc("#5c221e"))
    plaque(c, 0, 0, a.get("mode", "on"), t)
    if a.get("mode") == "gone":
        dust = hexc("#c9a68a")
        for i in range(12):
            ph = (t * 0.5 + hsh(i, 9)) % 1
            c.rect(-60 + 120 * hsh(i, 8), -40 + 90 * ph, -59 + 120 * hsh(i, 8), -39 + 90 * ph, dust)


def sink(img, a, t, u, cam, pal):
    c = Cam(img, *cam)
    c.rect(-400, -400, 400, 400, hexc("#cfd8d2"))
    for i in range(-10, 10):                                          # tile grid
        c.rect(i * 24, -400, i * 24 + 1, 60, hexc("#aab6b0"))
    for j in range(-16, 3):
        c.rect(-400, j * 24, 400, j * 24 + 1, hexc("#aab6b0"))
    c.rect(-400, 60, 400, 400, STEEL[2])
    c.rect(-400, 60, 400, 68, STEEL[1])
    c.rect(-80, 70, 80, 150, hexc("#3a4048"), INK)                    # basin
    c.rect(-76, 96, 76, 146, hexc("#7a9ab0"))
    for i in range(18):                                               # suds
        ph = (t * 0.6 + hsh(i, 4)) % 1
        r = 4 + 6 * hsh(i, 5)
        c.ell(-70 + 140 * hsh(i, 6), 96 - 30 * ph, r, r, hexc("#f4f8fa"), hexc("#b8c8d0"))
    for k in range(7):                                                # plate stack
        y = 50 - k * 7
        c.ell(110, y, 34, 6, CREAM)
    c.rect(-30, -60, -24, 74, STEEL[0], INK)                          # faucet
    c.rect(-30, -60, 20, -54, STEEL[0], INK)
    if int(t * 10) % 2:
        c.rect(14, -54, 16, 96, hexc("#b8d8ea"))
    # hands scrubbing a plate
    sx = 8 * math.sin(t * 9)
    c.ell(-6 + sx, 70, 34, 8, CREAM)
    for s in (-1, 1):
        c.ell(-6 + sx + s * 26, 66, 10, 7, hexc("#efc29c"))
        c.poly([(-6 + sx + s * 30, 70), (-6 + sx + s * 70, 200), (-6 + sx + s * 46, 200), (-6 + sx + s * 20, 72)],
               hexc("#ece8de"))


def cups(img, a, t, u, cam, pal):
    c = Cam(img, *cam)
    diner_bg(c, t)
    n = a.get("n", 9)
    shown = min(n, int(2 + u * n * 1.4))
    wob = 0.04 * math.sin(t * 5) * (shown / n)
    for i in range(shown):
        y = 120 - i * 26
        x = math.sin(wob * i * 8) * i * 2.2
        mug(c, x, y, t + i, 1.1)
    c.ell(0, 132, 30, 7, hexc("#efc29c"))


def chart(img, a, t, u, cam, pal):
    fill(img, hexc("#0e1410"))
    c = Cam(img, *cam)
    for i in range(-5, 6):
        c.rect(-400, i * 40, 400, i * 40, hexc("#1c2a20"))
        c.rect(i * 40, -400, i * 40, 400, hexc("#1c2a20"))
    k = min(1.0, u * 1.3)
    pts = []
    for i in range(int(k * 40) + 1):
        x = -80 + i * 4
        y = 120 - 260 * (i / 40) ** 3.2 + 6 * math.sin(i * 1.7) * (i / 40)
        pts.append((x, y))
    if len(pts) > 1:
        c.line(pts, hexc("#76d55a"), 2.2)
        c.ell(*pts[-1], 4, 4, hexc("#d8ffcc"))
    if k > 0.85:
        text_w(c, "$1T", 0, -150, 3, YEL, outline=INK)


def phone(img, a, t, u, cam, pal):
    fill(img, hexc("#2a2230"))
    c = Cam(img, *cam)
    c.rect(-80, -150, 80, 170, hexc("#121216"), INK)
    c.rect(-72, -136, 72, 156, hexc("#f4f4f2"))
    c.ell(-52, -112, 12, 12, YEL)
    text_w(c, a.get("handle", "DENNYS")[0], -52, -118, 1, RED)
    text_w(c, a.get("handle", "DENNYS"), -34, -116, 1, hexc("#202024"), center=False)
    full = a.get("type", "")
    lt = a.get("_t", t)
    nch = int(len(full) * min(1, lt / max(0.01, a.get("type_time", 1.4))))
    for j, ln in enumerate(full[:nch].split("|")):
        text_w(c, ln, -62, -80 + j * 20, 2, hexc("#141418"), center=False)
    c.rect(-72, 100, 72, 101, hexc("#d0d0d0"))
    if a.get("roast"):
        for i in range(10):
            st = hsh(i, 13) * 1.2
            if lt < st * 0.5:
                continue
            ph = (lt - st * 0.5) * 0.7
            x = -60 + 120 * hsh(i, 14)
            y = 150 - 230 * ph
            col = [hexc("#f2c94c"), hexc("#ff7a5a"), hexc("#8ad0ff")][i % 3]
            c.ell(x, y, 16, 11, col, INK)
            text_w(c, ["HA", "LOL", "??"][i % 3], x, y - 4, 1, INK)
    else:
        for i in range(int(lt * 3)):
            x = 40 + 10 * math.sin(i * 2.1)
            y = 130 - ((lt * 3 - i) * 25)
            if y > -140:
                c.ell(x, y, 4, 4, hexc("#e84a5a"), None)


def news(img, a, t, u, cam, pal):
    fill(img, hexc("#14161e"))
    c = Cam(img, *cam)
    c.rect(-400, -60, 400, 60, hexc("#e8e4d8"))
    c.rect(-400, -90, 400, -60, RED)
    text_w(c, "BREAKING", 0, -82, 2, hexc("#ffffff"))
    for j, ln in enumerate(a.get("lines", [])):
        text_w(c, ln, 0, -40 + j * 30, 2, INK)
    off = (t * 60) % 300
    for k in range(3):
        c.rect(-150 + k * 120 - off + 300, 74, -60 + k * 120 - off + 300, 80, hexc("#5a5e6a"))


def board(img, a, t, u, cam, pal):
    bands(img, [hexc(x) for x in ("#1a1c22", "#22252c", "#2a2e36", "#323742", "#2a2e36", "#22252c")])
    c = Cam(img, *cam)
    c.rect(-400, -200, 400, -120, hexc("#3a5a8a"))                    # window
    for i in range(-6, 7):
        c.rect(i * 50, -200, i * 50 + 3, -120, hexc("#22252c"))
    seats = [(-110, -40), (-55, -55), (0, -62), (55, -55), (110, -40), (-150, 10), (150, 10)]
    for i, (x, y) in enumerate(seats):
        c.ell(x, y, 16, 18, hexc("#10121a"))
        c.poly([(x - 26, y + 60), (x - 20, y + 16), (x + 20, y + 16), (x + 26, y + 60)], hexc("#10121a"))
        up = max(0.0, min(1.0, (u - 0.15 - 0.08 * i) * 5))
        if up > 0:
            c.poly([(x + 18, y + 20), (x + 26, y + 20), (x + 28, y + 20 - 46 * up), (x + 20, y + 20 - 46 * up)],
                   hexc("#10121a"))
            c.ell(x + 24, y + 18 - 48 * up, 6, 6, hexc("#10121a"))
    c.poly([(-120, 30), (120, 30), (190, 220), (-190, 220)], WOOD[1])
    c.poly([(-120, 30), (120, 30), (124, 40), (-124, 40)], WOOD[0])


def matchcut(img, a, t, u, cam, pal):
    """Booth + plaque, the closing image."""
    booth(img, dict(a, who=[None, "jensen", None]), t, u, cam, pal)


EXTRA.update({"diner_ext": diner_ext, "booth": booth, "plaque": plaque_shot, "sink": sink, "cups": cups,
              "chart": chart, "phone": phone, "news": news, "board": board})

PEOPLE_EXTRA = {
    "friend1": dict(skin="#f0c8a4", hair="#6a4a2a", glasses=True, jacket="#4a6a8a", collar="#e8e4da"),
    "friend2": dict(skin="#e9bc98", hair="#8a6a4a", jacket="#6a7a4a", collar="#e8e4da"),
}
import scenes  # noqa: E402
scenes.PEOPLE.update(PEOPLE_EXTRA)
