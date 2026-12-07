"""Scene kit: Cold War stories (first use: Stanislav Petrov, 26 Sept 1983). Registers into scenes.EXTRA.
Generic look only: a green-phosphor wall map, a round radar scope, a plain satellite. No real insignia."""
import math
from PIL import Image
import scenes
from scenes import Cam, W, H, INK, hexc, hsh, person, EXTRA
from scenes_diner import bands, fill, text_w

PH = hexc("#5cff7a")          # phosphor green
PH_D = hexc("#0a2a16")
PH_M = hexc("#1e6a34")
RED = hexc("#ff3a2e")
RED_D = hexc("#5a0e0a")
AMBER = hexc("#ffb43a")


def lt(a, t):
    return a.get("_t", t)


def flash_on(a, t, rate=3.0):
    return a.get("alarm") and int(lt(a, t) * rate * 2) % 2 == 0


def red_wash(img, k=0.22):
    img.paste(Image.blend(img, Image.new("RGB", (W, H), RED), k))


# ---------------------------------------------------------------- map with missile arcs
NAM = [(-80, -70), (-62, -92), (-40, -96), (-22, -84), (-26, -66), (-40, -52), (-52, -40), (-60, -52), (-76, -58)]
EUR = [(4, -88), (20, -104), (50, -110), (78, -100), (84, -80), (70, -62), (46, -56), (30, -48), (14, -58),
       (6, -72)]
US_BASES = [(-58, -70), (-48, -64), (-40, -76), (-54, -58), (-44, -84)]
TARGET = (44, -82)


def world_map(c, x0, y0, x1, y1):
    c.rect(x0, y0, x1, y1, PH_D, INK)
    for gx in range(int(x0) + 12, int(x1), 16):
        c.rect(gx, y0 + 2, gx, y1 - 2, hexc("#103a20"))
    for gy in range(int(y0) + 12, int(y1), 16):
        c.rect(x0 + 2, gy, x1 - 2, gy, hexc("#103a20"))
    c.poly(NAM, PH_M, PH)
    c.poly(EUR, PH_M, PH)


def missiles(c, a, t, n, start=0.0):
    """n arcs from US bases toward the target; each one draws itself in over 2 s."""
    for i in range(n):
        k = max(0.0, min(1.0, (lt(a, t) - start - i * 0.25) / 2.0))
        if k <= 0:
            continue
        sx, sy = US_BASES[i % len(US_BASES)]
        pts = []
        steps = 18
        for j in range(int(steps * k) + 1):
            s = j / steps
            x = sx + (TARGET[0] - sx) * s
            y = sy + (TARGET[1] - sy) * s - 34 * math.sin(math.pi * s)
            pts.append((x, y))
        for j in range(0, len(pts) - 1, 2):
            c.line([pts[j], pts[j + 1]], RED, 1)
        if pts:
            hx, hy = pts[-1]
            c.rect(hx - 1.5, hy - 1.5, hx + 1.5, hy + 1.5, hexc("#ffffff"))


def missile_count(a, t):
    """steps [[time, n], ...] -> missiles shown now."""
    n = 0
    for at, k in a.get("steps", [[0, 1]]):
        if lt(a, t) >= at:
            n = k
    return n


def banner(c, a, t, y=-136, text="LAUNCH"):
    on = flash_on(a, t)
    c.rect(-62, y, 62, y + 20, RED if on else RED_D, INK)
    text_w(c, text, 0, y + 4, 2, hexc("#ffffff") if on else hexc("#a83a30"))


def bunker(img, a, t, u, cam, pal):
    """Wide shot: wall map, LAUNCH banner, officer seen from behind at the console."""
    bands(img, [hexc(x) for x in ("#141a16", "#1a221c", "#202a22", "#263228", "#202a22", "#161c18")])
    c = Cam(img, *cam)
    world_map(c, -84, -118, 84, -10)
    if a.get("alarm"):
        missiles(c, a, t, missile_count(a, t))
        banner(c, a, t)
    for i in range(9):                                                   # status lamps under the map
        on = hsh(i + int(lt(a, t) * 2), 9) > 0.5
        col = (RED if a.get("alarm") and i % 3 == 0 else PH) if on else hexc("#2a3a2e")
        c.rect(-76 + i * 18, -2, -68 + i * 18, 4, col, INK)
    c.rect(-100, 80, 100, 200, hexc("#3a463c"), INK)                     # console
    c.rect(-100, 80, 100, 86, hexc("#55634f"))
    for i in range(16):
        on = hsh(i * 3 + int(lt(a, t) * 3), 4) > 0.55
        c.rect(-86 + (i % 8) * 22, 96 + (i // 8) * 14, -78 + (i % 8) * 22, 102 + (i // 8) * 14,
               AMBER if on else hexc("#5a4a2a"), INK)
    # officer, back view
    jk = hexc("#46523e")
    c.poly([(-50, 160), (-44, 76), (-20, 62), (20, 62), (44, 76), (50, 160)], jk)
    c.rect(-8, 48, 8, 64, hexc("#b88a6a"))
    c.ell(0, 30, 22, 26, hexc("#3a2a20"))
    c.ell(-22, 34, 4, 6, hexc("#c8946e"))
    c.ell(22, 34, 4, 6, hexc("#c8946e"))
    if flash_on(a, t):
        red_wash(img)


def warmap(img, a, t, u, cam, pal):
    """Close on the wall map: arcs, a big count, LAUNCH banner."""
    fill(img, hexc("#0c120e"))
    c = Cam(img, *cam)
    world_map(c, -88, -118, 88, 10)
    n = missile_count(a, t)
    missiles(c, a, t, n)
    banner(c, a, t, y=-148)
    text_w(c, "MISSILES", 0, 64, 1, PH)                                 # below the caption row
    c.rect(-24, 74, 24, 104, hexc("#000000"), PH)
    text_w(c, str(n), 0, 78, 3, RED if n else PH)
    if flash_on(a, t):
        red_wash(img, 0.14)


def scope(img, a, t, u, cam, pal):
    """Ground radar: a sweep that finds nothing."""
    fill(img, hexc("#101410"))
    c = Cam(img, *cam)
    c.rect(-80, -120, 80, 60, hexc("#2e3a30"), INK)
    c.ell(0, -30, 70, 70, PH_D, INK)
    for r in (22, 44, 66):
        c.ring(0, -30, r, hexc("#145a2a"), 1)
    c.line([(-68, -30), (68, -30)], hexc("#145a2a"), 1)
    c.line([(0, -98), (0, 38)], hexc("#145a2a"), 1)
    ang = lt(a, t) * 3.2
    for k in range(6):                                                   # fading trail
        aa = ang - k * 0.09
        col = tuple(int(v * (1 - k / 7)) for v in PH)
        c.line([(0, -30), (66 * math.cos(aa), -30 + 66 * math.sin(aa))], col, 1.4 if k == 0 else 1)
    text_w(c, a.get("label", "GROUND RADAR"), 0, -116, 1, PH)
    if lt(a, t) > a.get("delay", 1.0):
        text_w(c, a.get("text", "NO TARGETS"), 0, 66, 2, PH, outline=INK)


def sat(img, a, t, u, cam, pal):
    """Space: sun on high cloud, the glint reads as a launch to the satellite."""
    fill(img, hexc("#05060c"))
    c = Cam(img, *cam)
    for i in range(50):
        c.rect(-90 + 180 * hsh(i, 1), -160 + 320 * hsh(i, 2), -89 + 180 * hsh(i, 1), -159 + 320 * hsh(i, 2),
               hexc("#c8c8d8") if hsh(i, 3) > 0.6 else hexc("#5a5a70"))
    c.ell(-60, -116, 18, 18, hexc("#fff2a8"), hexc("#ffd84a"))          # sun
    c.ell(0, 330, 260, 260, hexc("#1e4a8a"), INK)                        # earth limb
    c.ell(0, 334, 252, 252, hexc("#2a5e9e"), None)
    for i in range(7):
        x = -80 + 26 * i
        y = 88 + 6 * math.sin(i * 1.7)
        c.ell(x, y, 12, 5, hexc("#e8eef4"), None)
    gx, gy = a.get("glint", (28, 92))
    k = lt(a, t)
    if k > 0.5:                                                          # sunlight down to the cloud
        c.line([(-60, -116), (gx, gy)], hexc("#ffe27a"), 1)
    if k > 1.0 and int(k * 6) % 2 == 0:
        c.ell(gx, gy, 6, 6, hexc("#ffffff"), None)
        c.rect(gx - 12, gy - 0.5, gx + 12, gy + 0.5, hexc("#ffffff"))
        c.rect(gx - 0.5, gy - 12, gx + 0.5, gy + 12, hexc("#ffffff"))
    sx, sy = 52, -60                                                     # satellite
    if k > 1.4:
        for j in range(0, 10, 2):
            s0, s1 = j / 10, (j + 1) / 10
            c.line([(gx + (sx - gx) * s0, gy + (sy - gy) * s0), (gx + (sx - gx) * s1, gy + (sy - gy) * s1)], RED, 1)
    c.rect(sx - 30, sy - 4, sx - 10, sy + 4, hexc("#2a4a9a"), INK)
    c.rect(sx + 10, sy - 4, sx + 30, sy + 4, hexc("#2a4a9a"), INK)
    c.rect(sx - 8, sy - 8, sx + 8, sy + 8, hexc("#c8c0a8"), INK)
    c.ell(sx - 4, sy + 10, 4, 3, hexc("#3a3a40"))
    if k > 1.8:
        text_w(c, a.get("text", "LAUNCH?"), sx - 22, sy - 30, 2, RED, outline=INK)


def duty(img, a, t, u, cam, pal):
    """Portrait of the duty officer in the bunker; red wash while the alarm runs."""
    bands(img, [hexc(x) for x in ("#141a16", "#1a221c", "#202a22", "#263228", "#202a22", "#161c18")])
    c = Cam(img, *cam)
    for i in range(-4, 5):                                               # wall panels
        c.rect(i * 44 - 2, -200, i * 44, 60, hexc("#121814"))
    lamp = RED if flash_on(a, t) else (RED_D if a.get("alarm") else hexc("#2a3a2e"))
    c.ell(-60, -90, 10, 10, lamp, INK)
    person(c, a.get("who", "petrov"), t, 0, 0, a.get("expr", "neutral"), gaze=tuple(a.get("gaze", (0, 0))),
           talk=a.get("talk", False))
    if a.get("phone"):
        c.poly([(40, 10), (56, 4), (62, 40), (46, 46)], hexc("#202020"))
    if flash_on(a, t):
        red_wash(img, 0.18)


def clock(img, a, t, u, cam, pal):
    """Digital wall clock running fast: minutes pass."""
    fill(img, hexc("#101410"))
    c = Cam(img, *cam)
    c.rect(-70, -70, 70, -10, hexc("#2a2a2a"), INK)
    c.rect(-62, -62, 62, -18, hexc("#1a0604"))
    s = int(a.get("from", 0) + lt(a, t) * a.get("rate", 40))
    text_w(c, "%02d:%02d" % (s // 60 % 60, s % 60), 0, -52, 3, RED)
    text_w(c, a.get("label", "AFTER ALARM"), 0, 4, 1, PH)


EXTRA.update({"bunker": bunker, "warmap": warmap, "scope": scope, "sat": sat, "duty": duty, "clock": clock})

scenes.PEOPLE.update({
    "petrov":     dict(skin="#e9b896", hair="#3a2a20", jacket="#46523e", collar="#d8d0b0"),
    "petrov_old": dict(skin="#e4b08e", hair="#c4c4c4", jacket="#3a3e48", tie="#5a2a2a", old=True),
})
