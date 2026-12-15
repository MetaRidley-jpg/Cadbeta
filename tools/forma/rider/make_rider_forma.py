"""T's rider as a low-poly Forma model, placed on the pixel grid of T's render.

T (2026-12-09): "Use forma 3d to try to replicate my image as closely as possible
even using it as a texture to make sure it's an exact match".

Every part is given in CUT-OUT PIXELS (art/skate/rider_cutout.png, 570 x 1022):
x = image x, y = image y (down), d = depth (+ = toward the viewer), all in px.
Forma is Z-up: X = (px - CX) / U, Z = (H - py) / U, Y = -d / U (Forma's front
view looks from -Y, so the viewer side is -Y).
Run: python3 tools/forma/rider/make_rider_forma.py > tools/forma/rider/rider.forma
"""
import json, math, os, sys
CX, H, U = 285.0, 1022.0, 100.0
# FIT: per-part offsets from fit_rider.py ([dx px, dy px, sx, sy]); rider_fit.json beside this file
_FIT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "rider_fit.json")
OV = json.load(open(sys.argv[1] if len(sys.argv) > 1 else _FIT)) if (len(sys.argv) > 1 or os.path.exists(_FIT)) else {}
# parts added after the fit borrow a fitted part's offsets (the sock + bare foot sit on the leg)
ALIAS = {"sock_l": "leg_l", "sock_r": "leg_r", "foot_l": "leg_l", "foot_r": "leg_r",
         "thigh_l": "leg_l", "thigh_r": "leg_r", "shoulder_l": "arm_l", "shoulder_r": "arm_r"}
def ov(name):
    # [dx, dy, sx, sy, dd, sd]: image-plane move + scale (front fit), depth move + scale (side fit)
    o = list(OV.get(ALIAS.get(name, name), []))
    return o + [0.0, 0.0, 1.0, 1.0, 0.0, 1.0][len(o):]
SEG = 8          # low poly: 8 sides on round parts (the render is faceted)
# TRIANGLE BUDGET (audit 2026-12-14: 3,240 tris, over the 3,000 for one phone character):
# Forma's sphere() has ~12 rings whatever segs is. A round part is now a REVOLVE with RINGS
# latitude rings (30 deg steps at 5); limbs are 8-sided tubes (Forma's default is 12).
RINGS = 5
LIMB_SEG = 8

def P(x, y, d=0.0):
    return "(%.3f, %.3f, %.3f)" % ((x - CX) / U, -d / U, (H - y) / U)

def ball(rings):
    # a unit low-poly sphere: poles + `rings` latitude rings, equal steps (revolve around Z)
    import math
    n = rings + 1
    return "revolve([%s]" % ", ".join("(%.4f, %.4f)" % (abs(math.cos(math.pi * (i / n - 0.5))), math.sin(math.pi * (i / n - 0.5)))
                                     for i in range(n + 1))

def ell(name, x, y, rx, ry, rd, col, d=0.0, segs=SEG, rot=None, rings=RINGS):
    o = ov(name); x += o[0]; y += o[1]; rx *= o[2]; ry *= o[3]; rd *= (o[2] + o[3]) * 0.5 * o[5]; d += o[4]
    r = "| rot(%.1f, %.1f, %.1f) " % rot if rot else ""
    return '%s = %s, segs=%d) | scale(%.3f, %.3f, %.3f) %s| move%s\n  | mat("%s", color=%s)' % (
        name, ball(rings), segs, rx / U, rd / U, ry / U, r, P(x, y, d), col[0], col[1])

def limb_pts(name, pts):
    # the fitted limb points: dx, dy move the whole limb; sy tilts the far end out (+) / in (-); dd = depth
    o = ov(name); n = len(pts)
    return [(p[0] + o[0] + (o[3] - 1.0) * 100.0 * i / max(n - 1, 1) * (1 if p[0] > CX else -1), p[1] + o[1], p[2] + o[4]) for i, p in enumerate(pts)]

def limb(name, pts, r, col, segs=LIMB_SEG, cut_y=()):
    o = ov(name)
    pts = limb_pts(name, pts)            # sx = radius
    for cy in cut_y:                     # an extra ring at image height cy (a paint edge: the shorts' hem)
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            if (a[1] - cy) * (b[1] - cy) < 0:
                t = (cy - a[1]) / (b[1] - a[1])
                pts.insert(i + 1, tuple(a[k] + (b[k] - a[k]) * t for k in range(3))); break
    r *= o[2]
    return '%s = tube([%s], r=%.3f, segs=%d)\n  | mat("%s", color=%s)' % (
        name, ", ".join(P(*p) for p in pts), r / U, segs, col[0], col[1])

def boxp(name, x, y, w, h, dep, col, d=0.0, rot=None):
    o = ov(name); x += o[0]; y += o[1]; w *= o[2]; h *= o[3]; dep *= o[5]; d += o[4]
    r = "| rot(%.1f, %.1f, %.1f) " % rot if rot else ""
    return '%s = box(%.3f, %.3f, %.3f) %s| move%s\n  | mat("%s", color=%s)' % (
        name, w / U, dep / U, h / U, r, P(x, y, d), col[0], col[1])

def fist(name, x, y, w, h, dep, col, d=0.0, rot=(0, 0, 0), inner=1):
    # POLISH 2026-12-14 (swarm: "the fists are big plain boxes"): a CHAMFERED block (T's render: the
    # fist reads as a hexagon from the front: big bevels on every edge) + a THUMB block on the inner
    # front corner (inner = +1: the thumb sits toward +x in the image, -1: toward -x).
    o = ov(name); x += o[0]; y += o[1]; w *= o[2]; h *= o[3]; dep *= o[5]; d += o[4]
    r = "| rot(%.1f, %.1f, %.1f) " % rot
    tw, th, td = w * 0.30, h * 0.42, dep * 0.40
    tx, ty, tdd = x + inner * w * 0.36, y + h * 0.16, d + dep * 0.36
    return ('%s = box(%.3f, %.3f, %.3f) | bevel("all", %.3f) %s| move%s\n  | mat("%s", color=%s)\n'
            '_thumb_%s = box(%.3f, %.3f, %.3f) | bevel("all", %.3f) %s| move%s\n  | mat("%s", color=%s)') % (
        name, w / U, dep / U, h / U, min(w, h, dep) * FIST_BEVEL / U, r, P(x, y, d), col[0], col[1],
        name[-1], tw / U, td / U, th / U, min(tw, th, td) * 0.25 / U, r, P(tx, ty, tdd), col[0], col[1])

def foot(name, x, y, w, h, L, col, d=0.0, toe_out=0.0):
    # POLISH 2026-12-14 (swarm: "fix any box look at the toe end"): a bare foot as a 3-level LOFT
    # (8 corners a level): the sole outline (heel corners cut, the ball widest, the toe end tapered),
    # the same outline up to the toe height, then the instep slopes up to the ankle (the heel half).
    o = ov(name); x += o[0]; y += o[1]; w *= o[2]; h *= o[3]; L *= o[5]; d += o[4]
    sole = [(-0.30, -0.50), (0.30, -0.50), (0.50, -0.30), (0.50, 0.22), (0.34, 0.50), (-0.34, 0.50), (-0.50, 0.22), (-0.50, -0.30)]
    top = [(-0.30, -0.50), (0.30, -0.50), (0.46, -0.30), (0.46, 0.02), (0.32, 0.12), (-0.32, 0.12), (-0.46, 0.02), (-0.46, -0.30)]
    lv = [(-0.5, sole), (-0.5 + FOOT_TOE_H, sole), (0.5, top)]
    # Forma Y = -d: the toes (+ outline y) point at the viewer (-Y)
    body = ", ".join("(%.4f, [%s])" % (zz * h / U, ", ".join("(%.4f, %.4f)" % (px * w / U, -py * L / U) for px, py in pts))
                     for zz, pts in lv)
    return '%s = loft([%s], segs=8) | rot(0.0, 0.0, %.1f) | move%s\n  | mat("%s", color=%s)' % (
        name, body, toe_out, P(x, y, d), col[0], col[1])

def sock(name, pts, r, col):
    # the SOCK as a LOFT (polish 2026-12-14: a wide sock tube down to the sole read as a boot over a
    # small foot): the cuff radius to the shin, then it narrows to the ANKLE (ANKLE_K) so the bare
    # foot flares out of it (T's sheet). pts = (x, y, d) px, top first; d is the final depth.
    o = ov(name); r *= o[2]; n = len(pts)
    lv = []
    for i, (x, y, d) in enumerate(pts):
        x += o[0] + (o[3] - 1.0) * 100.0 * i / max(n - 1, 1) * (1 if x > CX else -1)
        rr = r * (ANKLE_K if i >= n - 2 else 1.0)
        lv.append(((H - y - o[1]) / U, [((x - CX + rr * math.cos(a)) / U, (-d - rr * math.sin(a)) / U)
                                         for a in [k * 2 * math.pi / 8 + math.pi / 8 for k in range(8)]]))
    lv.reverse()                      # loft levels go up
    return '%s = loft([%s], segs=8)\n  | mat("%s", color=%s)' % (name, ", ".join(
        "(%.4f, [%s])" % (z, ", ".join("(%.4f, %.4f)" % q for q in ring)) for z, ring in lv), col[0], col[1])

# limb points in cut-out px ("l" / "r" = the IMAGE side, as every part name here: "l" = image left =
# HER RIGHT). Arms: shoulder -> elbow area -> wrist (x, y, d); legs: hip, thigh, knee, shin, ankle (x, y).
ARM_PTS = {"l": [(225, 405, 0), (195, 470, 5), (165, 545, 10), (150, 585, 10)],
           "r": [(395, 405, 0), (425, 470, 5), (450, 545, 10), (465, 590, 10)]}
FIST = {"l": (145, 618, 112, 118, 100), "r": (472, 628, 110, 118, 100)}       # x, y, w, h, depth
LEG_PTS = {"l": [(275, 640), (262, 730), (250, 800), (240, 880), (237, 975)],
           "r": [(375, 640), (372, 730), (370, 800), (371, 880), (372, 975)]}
FOOT = {"l": (236, 994, 90, 54, 142, 6), "r": (374, 994, 88, 54, 142, -6)}      # x, y, w, h, length, toe-out deg
FOOT_FWD = 36                     # px the foot centre sits in front of the ankle

SHORTS_HEM = 662                  # her right thigh's purple patch ends here (T's picture): a tube ring on it
ANKLE_K = 0.68                    # the ankle radius / the sock radius
FIST_BEVEL = 0.22                 # bevel width / the fist's smallest side
FOOT_TOE_H = 0.40                 # the toe end's height / the foot's height (the instep slopes above it)
# LEG DEPTH (polish 2026-12-14): both legs on ONE depth profile (hip, thigh, knee, shin, ankle, px,
# + = toward the viewer) under the torso's centre (d +31): the fit had the right leg 16 px forward and
# the left at 0. The knee sits a little forward (a soft, natural stance; the rig bends from here).
LEG_D = (14.0, 20.0, 22.0, 16.0, 10.0)

# flat colours sampled from T's render (the texture covers the front; these show
# where the projection is not used and in Forma's own preview)
HAIR = ("hair", "(0.93, 0.42, 0.68)")
SKIN = ("skin", "(0.50, 0.85, 0.78)")
PURP = ("purple", "(0.55, 0.30, 0.85)")
BLAK = ("black", "(0.14, 0.13, 0.16)")
BOOT = ("boot", "(0.56, 0.33, 0.86)")

# TORSO RINGS (y, cx, half-width LEFT, half-width RIGHT, half-depth, depth move), px, image left / right;
# the first ring is the bottom of the loft. The depth move (+ = toward the viewer) shifts a ring's centre.
# FIX 2026-12-14 (T circled 3 faults on the front view; the old rings were (655, 330, 118, 118, 70),
# (600, 333, 124, 124, 72), (530, 325, 70, 70, 52), (470, 318, 92, 92, 58), (400, 308, 102, 102, 56),
# (375, 305, 70, 70, 40)). The torso was a LAMP SHADE:
# - its top was a yoke as wide as the shoulders: T's purple SLEEVE was projected onto a flat torso box
#   over her right arm (fault 1). Now the image-LEFT half-widths stop at T's armpit line (375: 266,
#   400: 272, 470: 277), so the shoulder ball + upper arm carry the outline and the sleeve paint. The
#   image-RIGHT side keeps the old edge (408): narrower, its front-side faces turned to the side and
#   took the bikini cup's black in the 45 deg view.
# - its bottom hung under the crotch 236 px wide, past the hips: T's purple THIGH (fault 2) and the hip
#   skin + briefs band + the arm's skin (fault 3) were projected onto a flat skirt. Now the hips ring
#   (600) is T's hip line (222..414) and the loft ENDS at the crotch (652), narrower than the hips and set
#   back (it covers the thigh tops behind, stays near the thighs' front and fills the V gap between the
#   two thigh tubes' tops). The thighs carry the outline below 600 (and the shorts paint).
_TK = 0.9827                      # the fit's x scale on the torso (rider_fit.json "torso" sx)
TORSO_RINGS = [(652, 318, 80 / _TK, 80 / _TK, 46, -12), (600, 319, 96 / _TK, 96 / _TK, 60, -4),
               (530, 325, 70, 70, 52, 0), (470, 318, 41 / _TK, 92, 58, 0), (400, 308, 36 / _TK, 102, 56, 0),
               (375, 305, 39 / _TK, 70, 40, 0)]

SEAT_ON = False                   # the HIPS seat (2026-12-14) read as a black oval on her seat (T): off; leg_l moved forward instead
HIPS = (300, 628, 80, 38, 52, -20)   # x, y, rx, ry (height), rd (depth), d: px (covers the thigh tops)
CURL_R = 42                       # roll radius, px (the rows are 78 px apart: a small overlap)
CURL_STEP = (6, 10)               # px each lower roll steps back, at its root and at its outer end
BUCKLE = (322, 566, 0.0)          # x, y px; d set below from the torso front at that height
_t = ov("torso")
def _torso_front(y):
    # the torso loft's front depth (px, + = toward the viewer) at image height y, from TORSO_RINGS
    rr = sorted((r[0], r[4] * _t[5] + r[5]) for r in TORSO_RINGS)
    for (y0, f0), (y1, f1) in zip(rr, rr[1:]):
        if y0 <= y <= y1: return _t[4] + f0 + (f1 - f0) * (y - y0) / (y1 - y0)
    return _t[4] + (rr[0][1] if y < rr[0][0] else rr[-1][1])
# the buckle's centre sits 4 px in front of the torso's front (its back face 2 px under the surface)
BUCKLE = (BUCKLE[0] + _t[0], BUCKLE[1], _torso_front(BUCKLE[1]) + 4.0)

parts = [
    "# T's rider (generated by make_rider_forma.py; edit the generator, not this file)",
    # head + face (the face plate is flat-ish: the texture carries the eyes + grin)
    ell("head", 322, 262, 112, 100, 95, SKIN),
    # hair: a cap over the head, the bangs, the antenna tuft
    ell("hair_cap", 312, 150, 150, 105, 118, HAIR, d=-12, rings=7),   # the biggest round part: 7 rings
    boxp("bangs", 318, 205, 214, 70, 52, HAIR, d=46),
    'tuft = cone(%.3f, 0.0, %.3f, segs=4) | move%s\n  | mat("hair", color=%s)' % (22 / U, 52 / U, P(282, 48, 0), HAIR[1]),
    # side locks down past the cheeks
    ell("lock_l", 232, 285, 42, 80, 45, HAIR, d=10),
    ell("lock_r", 432, 280, 42, 80, 45, HAIR, d=10),
    # DRILL CURLS (T's sheet, 2026-12-09 "Fix design details"): 3 stacked rolls each side,
    # from the temple out + back, shorter going down, a small hooked tip under the last one
    # ROLLS READ FROM BEHIND (audit 2026-12-14: "one pink blob" in the chase view): each lower roll
    # steps back (CURL_STEP px), the rolls overlap less (CURL_R), and obj_project.py paints each
    # roll in 3 flat bands round its own axis (light top, mid, dark underside), read from the
    # "# CURL" lines below. Octagon tubes with a vertex on top: a V-notch between rolls.
] + [limb("drill_%s%d" % (sd, k + 1), [(xi, y, -10 - CURL_STEP[0] * k), (xo, y, -80 - CURL_STEP[1] * k)], CURL_R, HAIR)
     for sd, rows in (("l", [(222, 130, 62), (226, 208, 78), (230, 286, 100)]),
                      ("r", [(398, 110, 528), (394, 188, 512), (390, 266, 494)]))
     for k, (xi, y, xo) in [(k, (r[0], r[1], r[2])) for k, r in enumerate(rows)]] + [
    limb("tip_l", [(104, 318, -80 - 2 * CURL_STEP[1]), (100, 352, -76 - 2 * CURL_STEP[1]), (112, 380, -70 - 2 * CURL_STEP[1]), (128, 372, -66 - 2 * CURL_STEP[1])], 11, HAIR, segs=6),
    limb("tip_r", [(490, 298, -80 - 2 * CURL_STEP[1]), (494, 332, -76 - 2 * CURL_STEP[1]), (482, 360, -70 - 2 * CURL_STEP[1]), (466, 352, -66 - 2 * CURL_STEP[1])], 11, HAIR, segs=6),
    # neck + body
    limb("neck", [(305, 330, 0), (305, 400, 0)], 36, SKIN),
    'torso = loft([%s], segs=8)\n  | mat("purple", color=%s)' % (", ".join(
        "(%.3f, [%s])" % ((H - y) / U, ", ".join("(%.3f, %.3f)" % ((cx - CX + (hr if math.cos(a) > 0 else hl) * math.cos(a)) / U,
                                                        (hd * ov("torso")[5] * math.sin(a) - ov("torso")[4] - dc) / U)
            for a in [k * 2 * math.pi / 8 for k in range(8)]))
        for (y, cx, hl, hr, hd, dc) in [(527 + (r[0] - 527) * ov("torso")[3] + ov("torso")[1], r[1] + ov("torso")[0],
                                         r[2] * ov("torso")[2], r[3] * ov("torso")[2], r[4], r[5]) for r in TORSO_RINGS]), PURP[1]),
    # HIPS (audit 2026-12-14: two thin skin slivers where the body meets the thighs): the fitted left
    # leg sits 35 px behind the torso, so its top poked out of the torso's back. A SEAT volume (T's
    # sheet side view: a round seat in black briefs) covers the thigh tops; obj_project.py paints its
    # faces outside the torso flat black (the "# SEAT" line below), its front faces keep T's picture.
    *([ell("hips", HIPS[0], HIPS[1], HIPS[2], HIPS[3], HIPS[4], PURP, d=HIPS[5])] if SEAT_ON else []),
    # chest volume (the bikini top sits on it)
    # (fix 2026-12-14: 348 / 62 wide = T's bikini top, 286..410; 340 / 72 poked out of the narrower torso's
    # side as thin spikes by the armpit)
    ell("chest", 348, 432, 62, 36, 40, BLAK, d=38),
    # arms: shoulder -> elbow -> wrist, then a big faceted fist
    # SHOULDERS join the arms to the body (T 2026-12-09 "the body isn't even connected")
    ell("shoulder_l", 228, 418, 44, 42, 44, SKIN),
    ell("shoulder_r", 392, 418, 44, 42, 44, SKIN),
    limb("arm_l", ARM_PTS["l"], 36, SKIN),
    fist("fist_l", *FIST["l"], SKIN, d=10, rot=(0, 12, 0), inner=1),
    limb("arm_r", ARM_PTS["r"], 36, SKIN),
    fist("fist_r", *FIST["r"], SKIN, d=10, rot=(0, -14, 0), inner=-1),
    # legs: hip -> knee -> ankle; T's sheet: bare feet, purple SOCKS from under the knee to the ankle
    # THIGHS: thick, starting inside the hips (T's Meshy back: the legs flow out of the hips)
    # (each depth below is LEG_D minus the part's fitted depth move, so both legs end on LEG_D)
    ell("thigh_l", 272, 708, 48, 84, 46, SKIN, d=LEG_D[1] - ov("leg_l")[4]),
    ell("thigh_r", 378, 708, 47, 84, 45, SKIN, d=LEG_D[1] - ov("leg_r")[4]),
] + [limb("leg_" + sd, [(px, py, LEG_D[i] - ov("leg_" + sd)[4]) for i, (px, py) in enumerate(pts)], rr, SKIN,
           cut_y=(SHORTS_HEM,) if sd == "l" else ())
     # the skin tube ends just inside the sock top (the sock below is its own tapered solid)
     for sd, pts, rr in (("l", LEG_PTS["l"][:3] + [(248, 822)], 48),
                         ("r", LEG_PTS["r"][:3] + [(370, 822)], 46))] + [
    sock("sock_" + sd, pts, rr, BOOT) for sd, pts, rr in (
        ("l", [(250, 805, LEG_D[2]), (240, 880, LEG_D[3]), (238, 935, LEG_D[4]), (237, 978, LEG_D[4])], 53),
        ("r", [(370, 805, LEG_D[2]), (371, 880, LEG_D[3]), (372, 935, LEG_D[4]), (372, 978, LEG_D[4])], 51))] + [
    # bare feet, toes forward (the toes are painted by obj_project.py); the heel 36 px behind the ankle
    foot("foot_l", *FOOT["l"][:5], SKIN, d=LEG_D[4] + FOOT_FWD - ov("leg_l")[4], toe_out=FOOT["l"][5]),
    foot("foot_r", *FOOT["r"][:5], BOOT, d=LEG_D[4] + FOOT_FWD - ov("leg_r")[4], toe_out=FOOT["r"][5]),
    # the SKULL BELT BUCKLE (T's sheet) on the front of the briefs (painted by obj_project.py)
    boxp("buckle", BUCKLE[0], BUCKLE[1], 46, 40, 12, ("buckle", "(0.92, 0.92, 0.90)"), d=BUCKLE[2]),
]
# CONDENSE (T 2026-12-09 "you made holes in the model clearly review basic skills and condense"):
# ~30 loose primitives cut into each other and left notches, seams and gaps that read as holes.
# Each primitive is now a local part (_name) and the model is 7 SOLIDS made by boolean union:
# one closed shell each, no inner faces, no gaps (low-poly rules: large shapes, every face earns its place).
GROUPS = [("hair", ["hair_cap", "bangs", "tuft", "lock_l", "lock_r", "drill_l1", "drill_l2", "drill_l3",
                    "drill_r1", "drill_r2", "drill_r3", "tip_l", "tip_r"], HAIR),
          ("head", ["head", "neck"], SKIN),
          ("body", ["torso", "chest"] + (["hips"] if SEAT_ON else []), PURP),
          ("arm_l", ["arm_l", "shoulder_l", "fist_l", "thumb_l"], SKIN), ("arm_r", ["arm_r", "shoulder_r", "fist_r", "thumb_r"], SKIN),
          ("leg_l", ["leg_l", "thigh_l", "sock_l", "foot_l"], SKIN), ("leg_r", ["leg_r", "thigh_r", "sock_r", "foot_r"], SKIN)]
import re
out = []
for ln in parts:
    m = re.match(r"^([a-z_0-9]+) = ", ln)
    if m and m.group(1) != "buckle":
        ln = "_" + ln
    out.append(ln)
for g, names, col in GROUPS:
    out.append('%s = _%s %s\n  | mat("%s", color=%s)' % (g, names[0], " ".join("| add(_%s)" % n for n in names[1:]), col[0], col[1]))
# the roll axes for obj_project.py (its curl bands): "# CURL name x0 y0 z0 x1 y1 z1 r" (Forma units)
for ln in parts:
    m = re.match(r"^(drill_[lr]\d) = tube\(\[\(([^)]*)\), \(([^)]*)\)\], r=([0-9.]+)", ln)
    if m:
        out.append("# CURL %s %s %s %s" % (m.group(1), m.group(2).replace(",", ""), m.group(3).replace(",", ""), m.group(4)))
# the seat for obj_project.py (painted as the briefs): "# SEAT cx cy cz rx ry rz" (Forma units)
if SEAT_ON: out.append("# SEAT %.3f %.3f %.3f %.3f %.3f %.3f" % ((HIPS[0] - CX) / U, -HIPS[5] / U, (H - HIPS[1]) / U,
                                                   HIPS[2] / U, HIPS[4] / U, HIPS[3] / U))
# RIG JOINTS for obj_project.py (polish 2026-12-14, the swarm's universal skeleton): it converts them to
# the game OBJ's space and writes rider_rig.json. "# JOINT name parent group x y z tx ty tz" (Forma
# units; t = the bone's TAIL, where the bone ends). Names are ANATOMICAL: "_l" = HER left = image
# right = the generator's "_r" parts. All points come from the same fitted parts as the geometry.
def F(x, y, d):
    return ((x - CX) / U, -d / U, (H - y) / U)
def _lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(len(a)))
def _torso_at(y):
    # the torso loft's centre x at image height y (its rings, as fitted)
    rings = sorted([(527 + (yy - 527) * ov("torso")[3] + ov("torso")[1], cx0 + ov("torso")[0]) for yy, cx0 in
                    [(r[0], r[1]) for r in TORSO_RINGS]])
    for (y0, x0), (y1, x1) in zip(rings, rings[1:]):
        if y0 <= y <= y1: return x0 + (x1 - x0) * (y - y0) / (y1 - y0)
    return rings[0][1] if y < rings[0][0] else rings[-1][1]
TD = ov("torso")[4]               # the torso's centre depth (px, + = toward the viewer)
joints = []
def J(name, parent, group, at, tail):
    joints.append("# JOINT %s %s %s %.4f %.4f %.4f %.4f %.4f %.4f" % ((name, parent, group) + F(*at) + F(*tail)))
_hip = {sd: _lerp(limb_pts("leg_" + sd, [(x, y, LEG_D[i] - ov("leg_" + sd)[4]) for i, (x, y) in enumerate(LEG_PTS[sd])])[0],
                  limb_pts("leg_" + sd, [(x, y, LEG_D[i] - ov("leg_" + sd)[4]) for i, (x, y) in enumerate(LEG_PTS[sd])])[1], 0.0)
        for sd in "lr"}
_root = ((_hip["l"][0] + _hip["r"][0]) * 0.5, 620.0, TD)
_spine = (_torso_at(545.0), 545.0, TD)
_chest = (_torso_at(465.0), 465.0, TD)
_neck = (305 + ov("neck")[0], 398.0, ov("neck")[4])
_head = (305 + ov("neck")[0], 366.0, (ov("neck")[4] + ov("head")[4]) * 0.5)
_head_top = (322 + ov("head")[0], 150.0, ov("head")[4])
J("hips", "-", "body", _root, _spine)
J("spine", "hips", "body", _spine, _chest)
J("chest", "spine", "body", _chest, _neck)
J("neck", "chest", "head", _neck, _head)
J("head", "neck", "head+hair", _head, _head_top)
for sd, side in (("l", "r"), ("r", "l")):       # generator side -> HER side
    ap = limb_pts("arm_" + sd, ARM_PTS[sd])
    so = ov("shoulder_" + sd)
    shoulder = (228 + so[0] if sd == "l" else 392 + so[0], 418 + so[1], so[4])
    wrist = ap[-1]
    elbow = _lerp(ap[1], ap[2], 0.45)            # mid-arm (the render's arm is near straight)
    fo = ov("fist_" + sd); fx, fy, fw, fh, fd = FIST[sd]
    hand_end = (fx + fo[0], fy + fo[1] + fh * fo[3] * 0.35, 10 + fo[4])
    J("shoulder_" + side, "chest", "arm_" + sd, shoulder, elbow)
    J("elbow_" + side, "shoulder_" + side, "arm_" + sd, elbow, wrist)
    J("wrist_" + side, "elbow_" + side, "arm_" + sd, wrist, hand_end)
    lp = limb_pts("leg_" + sd, [(x, y, LEG_D[i] - ov("leg_" + sd)[4]) for i, (x, y) in enumerate(LEG_PTS[sd])])
    ft = FOOT[sd]; lo = ov("leg_" + sd); import math as _m
    toe_d = LEG_D[4] + FOOT_FWD + ft[4] * lo[5] * 0.42
    toe = (ft[0] + lo[0] - _m.sin(_m.radians(ft[5])) * ft[4] * 0.42, ft[1] + lo[1] + 10, toe_d)
    J("hip_" + side, "hips", "leg_" + sd, lp[0], lp[2])
    J("knee_" + side, "hip_" + side, "leg_" + sd, lp[2], lp[4])
    J("ankle_" + side, "knee_" + side, "leg_" + sd, lp[4], toe)
out += joints
print("\n".join(out))
