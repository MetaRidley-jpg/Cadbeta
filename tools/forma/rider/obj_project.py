"""Paint the Forma rider from 4 pictures (front = T's render, right / back / left = T's Meshy views).

python3 tools/forma/rider/obj_project.py IN.obj CUTOUT.png VIEWS_DIR OUT_DIR [--forma=rider.forma]
- --forma: the .forma file IN.obj came from (default: rider.forma beside this script). Its "# CURL"
  and "# SEAT" lines place the drill-curl bands and the black seat (make_rider_forma.py writes them).
- IN.obj: Forma `eval --scene --out` (Z-up, units = cut-out px / 100, viewer at -Y; make_rider_forma.py).
- Each face takes the picture whose camera it faces most (front, right, back, left). Faces that point
  within ~70 deg of the front always take T's render (FRONT_MIN): from the front it IS T's picture.
- The front picture sits on the model's pixel grid (exact). Each other view is placed by its outline:
  its height (tuft tip to soles) = the model's height, its outline centred on the model's outline
  seen from that side.
- One atlas texture (the 4 cut-outs side by side, colours bled past each outline so an edge face
  shows its part colour, never background). Unshaded in the game: the pictures carry the light.
- OUT_DIR/rider.obj (+ .mtl, rider_tex.png): Y-up, front = +Z, feet at y 0, RIDER_H m tall, flat normals.
- The model is 7 merged solids. Hair, socks, bare feet and the skull buckle (T's sheet) are not projected: flat
  shaded swatches + small pixel decals in a strip at the atlas' right edge.
- Prints the front outline IoU and writes OUT_DIR/../fit.png is NOT written (scratch: pass --fit PATH).
"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw

CX, H, U = 285.0, 1022.0, 100.0
RIDER_H = 1.75
ATLAS_H = 1024
LIMB_PROJ = 0.72                 # a limb face within ~44 deg of the front / back shows that picture
BACK_MIN = 0.5                   # the body's back faces within 60 deg show T's Meshy back view
FRONT_MIN = 0.5                  # cos of the widest angle that still shows T's front picture (60 deg)
# Every other face is ONE flat colour: the median of its best view under the face, snapped to the
# render's palette, then shaded by its normal (T 2026-12-09 "This model is all fucked up but it's
# really close": projected side / back views streaked, smeared and carried the viewer's smooth light).
BLEED = 48                       # px the edge colours grow past each outline

args = [a for a in sys.argv[1:] if not a.startswith("--")]
fit_out = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--fit=")), "")
# the drill-curl axes ("# CURL" lines written by make_rider_forma.py): --forma=PATH, else rider.forma here
forma_path = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--forma=")),
                  os.path.join(os.path.dirname(os.path.abspath(__file__)), "rider.forma"))
src, cut_path, views_dir, out = args
os.makedirs(out, exist_ok=True)

# --- the OBJ ---
verts, faces, part = [], [], ""
for ln in open(src):
    t = ln.split()
    if not t: continue
    if t[0] == "o": part = t[1]
    elif t[0] == "v": verts.append(tuple(float(a) for a in t[1:4]))
    elif t[0] == "f": faces.append((part, [int(a.split("/")[0]) - 1 for a in t[1:]]))
V = np.array(verts)

# --- PAINT: parts T's pictures do not show (T 2026-12-09 "Fix design details", from T's sheet) ---
# These parts are NOT projected. Each face gets one flat colour, shaded by its normal and baked into
# a swatch (the game material is unshaded). "decal" parts also put a small pixel picture on their
# front face(s). Colours are sampled from T's render so they sit in its palette.
def _sample(img, box, test):
    a = np.asarray(img.convert("RGBA").crop(box)).astype(np.float32)
    m = (a[:, :, 3] > 0) & test(a)
    return np.median(a[m][:, :3], 0) if m.any() else np.array([200.0, 200.0, 200.0])

def skull_decal():
    # T's belt buckle design: a round white skull, two round black eyes, a zig-zag of teeth
    g = ["............",
         "...XXXXXX...",
         "..XwwwwwwX..",
         ".XwwwwwwwwX.",
         ".XwXXwwXXwX.",
         ".XwXXwwXXwX.",
         ".XwwwwwwwwX.",
         "..XwwXXwwX..",
         "..XwXwwXwX..",
         "...XwXXwX...",
         "....XXXX....",
         "............"]
    return [[{"X": (20, 18, 24), "w": (240, 240, 236), ".": (34, 30, 40)}[c] for c in row] for row in g]

def toes_decal(base):
    # bare toes: 5 toes split by dark lines in the lower part of the foot's front face
    dk = tuple(int(c * 0.5) for c in base)
    rows = []
    for y in range(8):
        rows.append([dk if (y >= 3 and x in (3, 6, 9, 12)) or y == 7 else base for x in range(15)])
    return rows

EDGE_TRIM = 3                    # px trimmed off each view's outline first: the viewer's dark fringe

def bleed(img, trim=0):
    a = np.asarray(img.convert("RGBA")).astype(np.float32)
    rgb, filled = a[:, :, :3].copy(), a[:, :, 3] > 0
    for _ in range(trim):                     # erode: the outline pixels are a dark antialias fringe
        filled = filled & np.roll(filled, 1, 0) & np.roll(filled, -1, 0) & np.roll(filled, 1, 1) & np.roll(filled, -1, 1)
    for _ in range(BLEED):
        acc = np.zeros_like(rgb); cnt = np.zeros(filled.shape, np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sh = np.roll(np.roll(filled, dy, 0), dx, 1); sc = np.roll(np.roll(rgb, dy, 0), dx, 1)
            acc += sc * sh[:, :, None]; cnt += sh
        new = (~filled) & (cnt > 0)
        rgb[new] = acc[new] / cnt[new][:, None]; filled |= new
    rgb[~filled] = rgb[filled].mean(0)
    return Image.fromarray(rgb.clip(0, 255).astype(np.uint8), "RGB")

# --- views: name -> (image, model axis for screen x as (axis index, sign), camera direction) ---
# Forma: X right (her left), Y away from the viewer, Z up. Normal n faces a camera at dir d if n.d < 0... use
# "look" = the direction FROM the model TO the camera.
VIEWS = [("front", cut_path, (0, 1.0), np.array([0.0, -1.0, 0.0])),
         ("right", os.path.join(views_dir, "view_right.png"), (1, -1.0), np.array([-1.0, 0.0, 0.0])),
         ("back", os.path.join(views_dir, "view_back.png"), (0, -1.0), np.array([0.0, 1.0, 0.0])),
         ("left", os.path.join(views_dir, "view_left.png"), (1, 1.0), np.array([1.0, 0.0, 0.0]))]
zmin, zmax = V[:, 2].min(), V[:, 2].max()
tiles, maps, x_at, raws = [], {}, 0, {}
FRONT_TRIM = 2                   # px trimmed off T's render outline: its anti-alias fringe (grey, white)
for name, path, (ax, sg), look in VIEWS:
    img = Image.open(path).convert("RGBA")
    if name == "front":
        # the cut-out kept small pockets of the render's grey background (under the chin): drop
        # grey pixels (low saturation, value 66-104) so the bleed fills them from the skin round them
        fa = np.asarray(img).copy(); c = fa[:, :, :3].astype(int)
        grey = (c.max(2) - c.min(2) < 10) & (c.max(2) >= 66) & (c.max(2) <= 104)
        fa[grey, 3] = 0; img = Image.fromarray(fa, "RGBA")
    if name == "front":
        # exact: the model is built on this picture's pixel grid
        k = ATLAS_H / img.height
        maps[name] = (x_at, k, lambda p, k=k: ((p[0] * U + CX) * k, (H - p[2] * U) * k))
    else:
        al = np.asarray(img)[:, :, 3] > 0
        ys, xs = np.where(al)
        vh = ys.max() - ys.min() + 1
        k = ATLAS_H / img.height
        s = vh * k / (zmax - zmin)                  # atlas px per model unit (height match)
        hx = V[:, ax] * sg                          # the model's screen-x coordinate for this view
        m_c = (hx.min() + hx.max()) * 0.5
        v_c = (xs.min() + xs.max()) * 0.5 * k
        v_bot = (ys.max() + 1) * k
        maps[name] = (x_at, k, lambda p, s=s, ax=ax, sg=sg, m_c=m_c, v_c=v_c, v_bot=v_bot:
                      ((p[ax] * sg - m_c) * s + v_c, v_bot - (p[2] - zmin) * s))
    big = img.resize((int(round(img.width * ATLAS_H / img.height)), ATLAS_H), Image.LANCZOS)
    tile = bleed(big, FRONT_TRIM if name == "front" else EDGE_TRIM)
    raws[name] = np.asarray(big).astype(np.float32)
    tiles.append(tile); x_at += tile.width
_front = Image.open(cut_path)
HAIR_C = _sample(_front, (20, 100, 190, 200), lambda a: (a[:, :, 0] > a[:, :, 1] + 70) & (a[:, :, 0] > 180))
SKIN_C = _sample(_front, (220, 680, 270, 760), lambda a: (a[:, :, 1] > a[:, :, 0] + 40))
PURP_C = _sample(_front, (200, 840, 270, 900), lambda a: (a[:, :, 2] > a[:, :, 1] + 60))
BLAK_C = _sample(_front, (300, 420, 380, 450), lambda a: a[:, :, :3].max(2) < 80)
PATCH_C = _sample(_front, (380, 230, 420, 270), lambda a: (a[:, :, 2] > a[:, :, 1] + 60))
PALETTE = [HAIR_C, SKIN_C, PURP_C, BLAK_C]
# the colours each part may take (a hair lock over the shoulder must not paint the torso pink)
ALLOWED = {"hair": [HAIR_C], "bangs": [HAIR_C], "lock": [HAIR_C], "tuft": [HAIR_C],
           "body": [PURP_C, SKIN_C, BLAK_C], "head": [SKIN_C, HAIR_C],
           "leg": [SKIN_C]}   # T's sheet: bare teal legs (the socks and feet are PAINT, not bands)
def snap(rgb, nm):
    # nearest allowed colour by CHROMA (the views carry their own light), black by darkness
    allow = next((v for k, v in ALLOWED.items() if nm.startswith(k)), [SKIN_C, PURP_C])
    if len(allow) == 1: return allow[0]
    rgb = np.asarray(rgb, np.float32)
    if rgb.max() < 70 and any(a is BLAK_C for a in allow): return BLAK_C
    c = rgb / max(rgb.sum(), 1.0)
    return min([a for a in allow if a is not BLAK_C], key=lambda q: float(((q / q.sum()) - c) @ ((q / q.sum()) - c)))
def face_pixels(name, pts2):
    # the view's own pixels under the face (outline pixels only, no bleed)
    a = raws[name]; hh, ww = a.shape[:2]
    xs = [p[0] for p in pts2]; ys = [p[1] for p in pts2]
    x0, x1 = int(max(min(xs), 0)), int(min(max(xs) + 1, ww)); y0, y1 = int(max(min(ys), 0)), int(min(max(ys) + 1, hh))
    if x1 - x0 < 1 or y1 - y0 < 1: return None
    m = Image.new("L", (x1 - x0, y1 - y0), 0)
    ImageDraw.Draw(m).polygon([(x - x0, y - y0) for x, y in pts2], fill=255)
    sub = a[y0:y1, x0:x1]; sel = (np.asarray(m) > 0) & (sub[:, :, 3] > 200)
    return sub[sel][:, :3] if sel.any() else None

# FACETS: the boolean union splits flat surfaces into thin triangles; one colour per triangle gave
# spikes. Triangles of one solid that share an edge and lie flat together (normals within ~5 deg)
# are one FACET and get one colour (low-poly rule: merge coplanar faces).
def _normal(idx):
    P = V[idx]; nn = np.zeros(3)
    for i in range(len(P)):
        c, d = P[i], P[(i + 1) % len(P)]
        nn += np.array([(c[1] - d[1]) * (c[2] + d[2]), (c[2] - d[2]) * (c[0] + d[0]), (c[0] - d[0]) * (c[1] + d[1])])
    return nn / (np.linalg.norm(nn) + 1e-9)
NRM = [_normal(idx) for _, idx in faces]
_par = list(range(len(faces)))
def _find(a):
    while _par[a] != a:
        _par[a] = _par[_par[a]]; a = _par[a]
    return a
_edge = {}
for fi, (nm, idx) in enumerate(faces):
    for i in range(len(idx)):
        e = (nm,) + tuple(sorted((idx[i], idx[(i + 1) % len(idx)])))
        if e in _edge:
            fj = _edge[e]
            if float(NRM[fi] @ NRM[fj]) > 0.996: _par[_find(fi)] = _find(fj)
        else:
            _edge[e] = fi
FACET = [_find(i) for i in range(len(faces))]
# QUAD PAIRS (fix 2026-12-14): a loft quad of the body is 2 triangles that do not lie flat together.
# When its normal sits near FRONT_MIN, one triangle took T's picture and the other a flat colour: a long
# SPIKE down the torso's side (T's circled hip had one). Body triangles that share an edge, lie within
# ~25 deg and both sit near FRONT_MIN decide TOGETHER, by their mean front score.
PAIR_BAND, PAIR_DOT = 0.2, 0.9
_FRONT_N = np.array([0.0, -1.0, 0.0])
_pp = list(range(len(faces)))
def _pfind(a):
    while _pp[a] != a:
        _pp[a] = _pp[_pp[a]]; a = _pp[a]
    return a
_near = [nm == "body" and abs(float(NRM[i] @ _FRONT_N) - 0.5) < PAIR_BAND for i, (nm, _) in enumerate(faces)]
_pedge = {}
for fi, (nm, idx) in enumerate(faces):
    if not _near[fi]: continue
    for i in range(len(idx)):
        e = tuple(sorted((idx[i], idx[(i + 1) % len(idx)])))
        fj = _pedge.get(e)
        if fj is None: _pedge[e] = fi
        elif float(NRM[fi] @ NRM[fj]) > PAIR_DOT: _pp[_pfind(fi)] = _pfind(fj)
_psum = {}
for fi in range(len(faces)):
    if _near[fi]:
        r = _pfind(fi); a = _psum.get(r, [0.0, 0]); a[0] += float(NRM[fi] @ _FRONT_N); a[1] += 1; _psum[r] = a
def front_score(fi, sc):
    """the front score that decides picture vs flat: a near-threshold body triangle uses its pair's mean"""
    if not _near[fi]: return sc
    a = _psum[_pfind(fi)]
    return a[0] / a[1]
# LIMB BANDS: an arm / a leg gets one colour per 40 px height band all round, front included
# (the sheet's patches wrap the limb; projected limb fronts smeared at the edges: T "Fix textures").
for fi, (nm, idx) in enumerate(faces):
    if nm.startswith(("arm", "leg")):
        # front half / back half: the references differ front to back (T's Meshy back: purple thigh backs)
        FACET[fi] = ("band", nm, int(V[idx][:, 2].mean() * U // 40), bool(NRM[fi][1] > 0.0))
_members = {}
for fi, r in enumerate(FACET): _members.setdefault(r, []).append(fi)
_fcol = {}
def facet_colour(fi):
    r = FACET[fi]
    if r in _fcol: return _fcol[r]
    mem = _members[r]
    px = []
    pref = None
    if isinstance(r, tuple) and r[0] == "band":
        pref = 2 if r[3] else 0          # a back half reads T's Meshy back view, a front half T's render
    for m in mem:          # each face samples its view (a band wraps round the limb)
        sc = [float(NRM[m] @ v[3]) for v in VIEWS]
        order = ([pref] if pref is not None else []) + [int(v) for v in np.argsort(sc)[::-1][:2]]
        for vi in order:
            name = VIEWS[vi][0]; f = maps[name][2]
            q = face_pixels(name, [f(V[i]) for i in faces[m][1]])
            if q is not None and len(q) >= 1:
                px.append(q); break
    col = np.median(np.concatenate(px), 0) if px and sum(len(q) for q in px) >= 3 else None
    _fcol[r] = col
    return col
# The model is 7 merged SOLIDS (make_rider_forma.py GROUPS), so paint goes by solid + height:
# hair = flat hair everywhere; a leg = skin above SOCK_Z, sock purple down to FOOT_Z, the bare foot
# below (her right foot skin, her left foot purple, toes on the front); the buckle = the skull.
SOCK_Z = (H - 805.0) / U         # sock top (under the knee), Forma z
FOOT_Z = (H - 966.0) / U         # foot top
SOCK_TOL, FOOT_TOL = 0.15, 0.08  # the caps tilt with the leg (a face of the sock / foot tops out under these)
PAINT = {"foot_l": ("decal", SKIN_C, toes_decal(tuple(int(c) for c in SKIN_C))),
         "foot_r": ("decal", PURP_C, toes_decal(tuple(int(c) for c in PURP_C))),
         "buckle": ("decal", np.array([34.0, 30.0, 40.0]), skull_decal())}
FRONT = np.array([0.0, -1.0, 0.0])
def paint_of(nm, idx, n):
    """-> (kind, colour, decal key) or None (= T's pictures: front projection / snapped colour)"""
    zt = V[idx][:, 2].max()        # by the face's TOP: a face that reaches above a cap is not under it
    if nm == "hair":
        kb = curl_band(V[idx].mean(0), n)
        if kb is not None:
            return ("band_flat", tuple(int(c) for c in np.clip(HAIR_C * kb, 0, 255)), None)
        return ("flat", HAIR_C, ("mirror",))
    if nm == "buckle": return ("decal", PAINT["buckle"][1], "buckle")
    # the seat's faces outside the torso = the briefs (T's sheet side view); front faces keep T's picture
    if nm == "body" and float(n @ FRONT) < FRONT_MIN and on_seat(idx, n): return ("flat", BLAK_C, ("mirror",))
    if nm.startswith("leg"):
        if zt < FOOT_Z + FOOT_TOL:
            key = "foot_" + nm[-1]
            return ("decal" if float(n @ FRONT) > 0.7 else "flat", PAINT[key][1], key)
        if zt < SOCK_Z + SOCK_TOL: return ("flat", PURP_C, None)
    if nm.startswith(("leg", "arm")): return ("band", None, None)
    return None
# decal frame = the front faces of the whole decal region (a merged face is split in triangles)
_dbox = {}
for _nm, _idx in faces:
    _P = V[_idx]; _c = _P.mean(0)
    _n = np.cross(_P[1] - _P[0], _P[2] - _P[0]); _n /= (np.linalg.norm(_n) + 1e-9)
    if float(_n @ FRONT) <= 0.7: continue
    _k = "buckle" if _nm == "buckle" else ("foot_" + _nm[-1] if _nm.startswith("leg") and _P[:, 2].max() < FOOT_Z + FOOT_TOL else None)
    if _k is None: continue
    b = _dbox.get(_k, [1e9, -1e9, 1e9, -1e9])
    _dbox[_k] = [min(b[0], _P[:, 0].min()), max(b[1], _P[:, 0].max()), min(b[2], _P[:, 2].min()), max(b[3], _P[:, 2].max())]
LIGHT = np.array([-0.35, -0.6, 0.72]); LIGHT /= np.linalg.norm(LIGHT)
# CURL BANDS (audit 2026-12-14: from behind, the chase camera's view, the curls read as ONE pink
# blob: every back face took the same dark step of the front light). Each drill roll is painted in
# 3 flat bands round its OWN axis, the same from every side: light top, mid, dark underside. The dark
# underside of one roll sits on the light top of the next: the rolls read as separate, like the
# outlined rolls on T's sheet. The rest of the hair is lit from the front AND mirrored to the back.
CURLS = []
if os.path.exists(forma_path):
    for ln in open(forma_path):
        if ln.startswith("# CURL "):
            t = ln.split()
            CURLS.append((t[2], np.array([float(a) for a in t[3:6]]), np.array([float(a) for a in t[6:9]]), float(t[9])))
SEAT = None                      # the hips seat (make_rider_forma.py HIPS): its faces are the black briefs
if os.path.exists(forma_path):
    for ln in open(forma_path):
        if ln.startswith("# SEAT "):
            t = [float(a) for a in ln.split()[2:8]]; SEAT = (np.array(t[:3]), np.array(t[3:]))
def on_seat(idx, n):
    # every corner on the seat's low-poly shell (inscribed: 0.85..1.02 of its radius) + the normal agrees
    if SEAT is None: return False
    q = (V[idx] - SEAT[0]) / SEAT[1]; rr = np.linalg.norm(q, axis=1)
    if rr.max() > 1.02 or rr.min() < 0.85: return False
    g = q.mean(0) / SEAT[1]; g /= (np.linalg.norm(g) + 1e-9)
    return float(n @ g) > 0.7
CURL_REACH = 1.15                # a hair face within this many radii of a roll's axis is that roll's
CURL_UP = (0.55, -0.2)           # a side facet's up past [0] = the light top band, under [1] = the dark underside
CURL_K = (1.12, 0.92, 0.66)      # light top, mid, dark underside (x the hair colour; flat, no light)
def curl_band(c, n):
    """-> the band colour factor for a hair face at centroid c with normal n, or None (not a roll)"""
    best = None
    for nm_c, a, b, r in CURLS:
        ab = b - a; t = float((c - a) @ ab) / float(ab @ ab)
        if t < 0.0: continue
        dd = float(np.linalg.norm(c - (a + ab * min(t, 1.0))))
        if dd <= r * CURL_REACH and (best is None or dd < best[0]):
            best = (dd, ab / np.linalg.norm(ab))
    if best is None: return None
    ax = best[1]; npp = n - ax * float(n @ ax); ln = float(np.linalg.norm(npp))
    if ln < 0.5: return CURL_K[1]                    # the roll's end cap
    up = float(npp[2]) / ln
    return CURL_K[0] if up > CURL_UP[0] else (CURL_K[2] if up < CURL_UP[1] else CURL_K[1])
# SHORTS (fix 2026-12-14, T circled a "purple skirt flap" on her right hip): the purple patch on her
# right thigh (T's picture + sheet) is now painted on the THIGH, not on a torso skirt. Its front faces
# show T's picture; every other face of the bands above the hem (py) is purple all round (a leg band
# snapped to skin cut the patch off at the thigh's sides). The generator's "leg_l" = image left = HER right.
SHORTS = ("leg_l", 662.0)
# SLEEVE (fix 2026-12-14, T circled "a flat purple block over the shoulder"): the torso top is now as
# narrow as T's picture between the arms, so her right shoulder ball + upper arm carry the sleeve: every
# FRONT-half arm face above the cuff (py) is the sleeve purple, lit by its facet like the rest of the arm
# (flat steps); the back half keeps its band from T's Meshy back view (purple sleeves there too). Its colour and the shorts' come from T's picture (the PURP_C swatch is the darker sock).
SLEEVE = ("arm_l", 466.0)
SLEEVE_C = _sample(_front, (214, 412, 262, 452), lambda a: (a[:, :, 2] > a[:, :, 1] + 60))
SHORTS_C = _sample(_front, (226, 596, 300, 650), lambda a: (a[:, :, 2] > a[:, :, 1] + 60))
NECK = (309.0, 44.0)              # the neck tube's x centre + reach, px (make_rider_forma.py "neck" + its fit)
NAPE_Z = (H - 345.0) / U          # head-group faces under this (the neck) are never painted as hair
BRIDGE_MIN = 0.17                # a flat face within ~80 deg of a picture's camera bridges to that picture
_vcol = {}
def facet_view_colour(fi, vi):
    """the median colour of ONE view's pixels under a whole facet (None: too few pixels)"""
    r = (FACET[fi], vi)
    if r in _vcol: return _vcol[r]
    name = VIEWS[vi][0]; f = maps[name][2]; px = []
    for m in _members[FACET[fi]]:
        q = face_pixels(name, [f(V[i]) for i in faces[m][1]])
        if q is not None: px.append(q)
    col = np.median(np.concatenate(px), 0) if px and sum(len(q) for q in px) >= 6 else None
    _vcol[r] = col
    return col
LUMA = np.array([0.3, 0.59, 0.11])
def match_light(base, col):
    # the palette colour at the picture's brightness, in the same 0.08 steps as shade() (chunky)
    k = float(np.asarray(col, np.float32) @ LUMA) / max(float(np.asarray(base, np.float32) @ LUMA), 1.0)
    k = round(min(max(k, 0.64), 1.2) / 0.08) * 0.08
    return tuple(int(c) for c in np.clip(np.asarray(base) * k, 0, 255))
def shade(rgb, n):
    # flat facet light, 4 steps (chunky, like the facets in T's render)
    k = 0.72 + 0.4 * max(0.0, float(n @ LIGHT))
    k = round(k / 0.08) * 0.08
    return tuple(int(c) for c in np.clip(np.asarray(rgb) * k, 0, 255))

# the paint strip: decals first, then 4x4 swatch cells
PW = 64
strip = Image.new("RGB", (PW, ATLAS_H), (0, 0, 0))
decal_at, yy = {}, 0
for k, v in PAINT.items():
    if v[0] != "decal": continue
    g = v[2]; gh, gw = len(g), len(g[0]); sc = 4
    for y in range(gh):
        for x in range(gw):
            for a in range(sc):
                for b in range(sc):
                    strip.putpixel((x * sc + b, yy + y * sc + a), g[y][x])
    decal_at[k] = (yy, gw * sc, gh * sc); yy += gh * sc + 4
swatch_y0, swatches = yy, {}
def swatch(rgb):
    if rgb not in swatches:
        i = len(swatches); cx, cy = (i % (PW // 4)) * 4, swatch_y0 + (i // (PW // 4)) * 4
        for a in range(4):
            for b in range(4):
                strip.putpixel((cx + b, cy + a), rgb)
        swatches[rgb] = (cx + 2, cy + 2)
    return swatches[rgb]
x_paint = x_at; x_at += PW
atlas = Image.new("RGB", (x_at, ATLAS_H))
xx = 0
for t in tiles:
    atlas.paste(t, (xx, 0)); xx += t.width
AW = atlas.width

# --- faces -> views ---
lines = ["# T's rider: Forma model painted from T's render (front) + T's Meshy views (obj_project.py)",
         "mtllib rider.mtl"]
zk = RIDER_H / (zmax - zmin)
for p in V:
    lines.append("v %.5f %.5f %.5f" % (p[0] * zk, (p[2] - zmin) * zk, -p[1] * zk))
vts, fl, vns, count = [], [], [], {}
for _fi, (nm, idx) in enumerate(faces):
    pts = V[idx]; n = np.zeros(3)
    for i in range(len(pts)):
        c, d = pts[i], pts[(i + 1) % len(pts)]
        n += np.array([(c[1] - d[1]) * (c[2] + d[2]), (c[2] - d[2]) * (c[0] + d[0]), (c[0] - d[0]) * (c[1] + d[1])])
    n /= (np.linalg.norm(n) + 1e-9)
    pt = paint_of(nm, idx, n)
    if pt is not None and pt[0] == "band":
        # a limb face that looks straight at a picture shows it exactly (clean patch edges, no
        # saw-tooth): T's render on the front, T's Meshy back view on the back. Others: the band.
        sc4 = [float(n @ v[3]) for v in VIEWS]
        pv = 0 if sc4[0] >= LIMB_PROJ else (2 if sc4[2] >= LIMB_PROJ else None)
        if nm.startswith("arm"): pv = None   # the arms do not line up with the pictures: bands only
        if nm.startswith("leg") and pv == 2: pv = None   # the Meshy back legs sit off ours: purple spikes
        if pv is not None:
            name = VIEWS[pv][0]; count["limb_" + name] = count.get("limb_" + name, 0) + 1
            x0, k, f = maps[name]
            vns.append(n); corner = []
            for i in idx:
                px, py = f(V[i])
                vts.append(((x0 + px) / AW, 1.0 - py / ATLAS_H))
                corner.append("%d/%d/%d" % (i + 1, len(vts), len(vns)))
            fl.append("f " + " ".join(corner))
            continue
        # LIMBS: one flat colour per height band all round, from T's render + Meshy views, snapped
        col = facet_colour(_fi)
        pt = ("flat", snap(col, nm) if col is not None else SKIN_C, None)
        if nm == SHORTS[0] and int(V[idx][:, 2].mean() * U // 40) * 40 >= H - SHORTS[1] - 1:
            pt = ("flat", SHORTS_C, None)       # her right thigh's purple patch, all round
        if nm == SLEEVE[0] and V[idx][:, 2].mean() > (H - SLEEVE[1]) / U and not FACET[_fi][3]:
            pt = ("flat", SLEEVE_C, None)       # her right sleeve (the back half keeps the Meshy back's purple)
    if pt is not None:
        vns.append(n); corner = []
        key = pt[2]
        if pt[0] == "decal" and float(n @ FRONT) > 0.7 and key in _dbox:
            # the decal on the region's front, fitted to its x / z extent
            x0f, x1f, z0f, z1f = _dbox[key]
            dy, dw, dh = decal_at[key]
            for i in idx:
                u = (V[i][0] - x0f) / max(x1f - x0f, 1e-6); w = (z1f - V[i][2]) / max(z1f - z0f, 1e-6)
                px = x_paint + 0.5 + u * (dw - 1.0); py = dy + 0.5 + w * (dh - 1.0)
                vts.append((px / AW, 1.0 - py / ATLAS_H)); corner.append("%d/%d/%d" % (i + 1, len(vts), len(vns)))
            count["decal"] = count.get("decal", 0) + 1
        else:
            if pt[0] == "band_flat":
                sx, sy = swatch(pt[1])                   # a curl band: flat, no light
            elif pt[2] == ("mirror",):
                sx, sy = swatch(shade(pt[1], n * np.array([1.0, -1.0, 1.0]) if n[1] > 0.0 else n))   # back = lit like the front
            else:
                sx, sy = swatch(shade(pt[1], n))
            for i in idx:
                vts.append(((x_paint + sx) / AW, 1.0 - sy / ATLAS_H)); corner.append("%d/%d/%d" % (i + 1, len(vts), len(vns)))
            count["paint"] = count.get("paint", 0) + 1
        fl.append("f " + " ".join(corner))
        continue
    scores = [float(n @ v[3]) for v in VIEWS]
    if nm == "body" and scores[2] >= BACK_MIN:
        # the BACK of the body shows T's Meshy back view (straps, patches), like the front shows his render
        name = "back"; count[name] = count.get(name, 0) + 1
        x0, k, f = maps[name]
        vns.append(n); corner = []
        for i in idx:
            px, py = f(V[i])
            vts.append(((x0 + px) / AW, 1.0 - py / ATLAS_H))
            corner.append("%d/%d/%d" % (i + 1, len(vts), len(vns)))
        fl.append("f " + " ".join(corner))
        continue
    if front_score(_fi, scores[0]) < FRONT_MIN:
        # flat palette colour from the best view (the 2nd best if the face falls outside it)
        col = facet_colour(_fi)
        # SEAM BRIDGE (polish 2026-12-14: hard seams at 45 / 135 / 225 / 315 deg where a picture face
        # meets a flat face): a face that still half-faces a PICTURE (front, or the body's back) takes
        # that picture's own colour under it (hue snapped to the palette) and its BRIGHTNESS, so it
        # continues the picture's patches and light instead of a darker step of LIGHT.
        bridge = None
        if nm in ("body", "head") and scores[0] >= BRIDGE_MIN: bridge = 0
        elif nm == "body" and scores[2] >= BRIDGE_MIN: bridge = 2
        if bridge is not None:
            bc = facet_view_colour(_fi, bridge)
            if bc is not None: col = bc
        part_def = {"head": SKIN_C, "arm": SKIN_C, "leg": SKIN_C, "body": PURP_C}
        base = snap(col, nm) if col is not None else next((v for k, v in part_def.items() if nm.startswith(k)), SKIN_C)
        # the back of the head is hair, but not the NECK under it (fix 2026-12-14: the neck's back
        # side read as a pink strip beside the neck once the torso top was narrowed)
        if nm.startswith("head") and scores[2] > 0.2 and V[idx][:, 2].min() > NAPE_Z: base = HAIR_C
        if nm.startswith("head") and V[idx][:, 2].max() < NAPE_Z and np.abs(V[idx][:, 0] * U + CX - NECK[0]).max() <= NECK[1]:
            base = SKIN_C                    # the neck tube (the side views have hair over it)
        vns.append(n); corner = []
        if bridge is not None and col is not None and base is not HAIR_C:
            sx, sy = swatch(match_light(base, col))
        elif nm in ("body", "head"):
            # SIDE FACES of the body / head: lit as if they faced the LIGHT's side and the front (both
            # flanks the same step): her left flank took the darkest step (0.72) next to T's bright
            # picture and read as a dark seam at 45 / 315 deg
            n2 = np.array([-abs(n[0]), -abs(n[1]), n[2]])
            sx, sy = swatch(shade(base, n2))
        else:
            sx, sy = swatch(shade(base, n))
        for i in idx:
            vts.append(((x_paint + sx) / AW, 1.0 - sy / ATLAS_H)); corner.append("%d/%d/%d" % (i + 1, len(vts), len(vns)))
        fl.append("f " + " ".join(corner)); count["flat"] = count.get("flat", 0) + 1
        continue
    vi = 0
    name = VIEWS[vi][0]; count[name] = count.get(name, 0) + 1
    x0, k, f = maps[name]
    vns.append(n)
    corner = []
    for i in idx:
        px, py = f(V[i])
        vts.append(((x0 + px) / AW, 1.0 - py / ATLAS_H))
        corner.append("%d/%d/%d" % (i + 1, len(vts), len(vns)))
    fl.append("f " + " ".join(corner))
atlas.paste(strip, (x_paint, 0))
atlas.save(os.path.join(out, "rider_tex.png"))
for u, v in vts:
    lines.append("vt %.5f %.5f" % (u, v))
for n in vns:
    lines.append("vn %.4f %.4f %.4f" % (n[0], n[2], -n[1]))
lines.append("usemtl rider_tex")
lines += fl
open(os.path.join(out, "rider.obj"), "w").write("\n".join(lines) + "\n")
open(os.path.join(out, "rider.mtl"), "w").write("newmtl rider_tex\nKd 1 1 1\nmap_Kd rider_tex.png\n")

# --- front outline fit ---
cut = Image.open(cut_path); W, Hh = cut.size
al = np.asarray(cut)[:, :, 3] > 0
m = Image.new("L", (W, Hh), 0); dr = ImageDraw.Draw(m)
for nm, idx in faces:
    dr.polygon([(V[i][0] * U + CX, H - V[i][2] * U) for i in idx], fill=255)
mod = np.asarray(m) > 0
iou = (mod & al).sum() / max((mod | al).sum(), 1)
if fit_out:
    fit = np.zeros((Hh, W, 3), np.uint8)
    fit[mod & al] = (235, 235, 235); fit[mod & ~al] = (230, 40, 40); fit[al & ~mod] = (40, 90, 230)
    Image.fromarray(fit).save(fit_out)
print("faces %d by view %s  atlas %dx%d  front IoU %.3f" % (len(faces), count, AW, ATLAS_H, iou))

# --- RIG (polish 2026-12-14: the swarm's temporary universal skeleton) ---
# make_rider_forma.py writes "# JOINT name parent group x y z tx ty tz" lines (Forma units). Here they
# go to the game OBJ's space (the same transform as the "v" lines above) and OUT_DIR/rider_rig.json is
# written: joints (pivot + tail + parent), the region rule of each bone, and a RIGID skin: one joint
# per OBJ vertex ("vertex_joint", in the OBJ's "v" order), so a skinner needs no guessing.
import json
J_LINES = []
if os.path.exists(forma_path):
    for ln in open(forma_path):
        if ln.startswith("# JOINT "):
            t = ln.split()
            J_LINES.append((t[2], t[3], t[4], np.array([float(a) for a in t[5:8]]), np.array([float(a) for a in t[8:11]])))
def to_obj(p):
    return np.array([p[0] * zk, (p[2] - zmin) * zk, -p[1] * zk])
if J_LINES:
    order = [j[0] for j in J_LINES]
    jt = {j[0]: {"pos": to_obj(j[3]), "tail": to_obj(j[4]), "parent": None if j[1] == "-" else j[1], "group": j[2]} for j in J_LINES}
    # each solid (make_rider_forma.py GROUPS) and the joints that may own its vertices
    GROUP_JOINTS = {"hair": ["head"], "buckle": ["hips"], "head": ["neck", "head"], "body": ["hips", "spine", "chest"]}
    for nmj, j in jt.items():
        for g in j["group"].split("+"):
            if g.startswith(("arm", "leg")): GROUP_JOINTS.setdefault(g, []).append(nmj)
    vgroup = [None] * len(V)
    for nm, idx in faces:
        for i in idx: vgroup[i] = nm
    def seg_d(p, a, b):
        ab = b - a; t = min(max(float((p - a) @ ab) / max(float(ab @ ab), 1e-12), 0.0), 1.0)
        return float(np.linalg.norm(p - (a + ab * t)))
    VO = np.array([to_obj(p) for p in V])
    vj = []
    for i, p in enumerate(VO):
        g = vgroup[i]; cand = GROUP_JOINTS.get(g, order)
        if g in ("head", "body"):
            # a stack: the highest joint whose pivot is under the vertex (spine / neck splits)
            pick = cand[0]
            for c in cand:
                if p[1] >= jt[c]["pos"][1]: pick = c
        elif g.startswith("leg") and p[1] < jt[cand[-1]]["pos"][1]:
            pick = cand[-1]                          # under the ankle pivot = the foot (the heel too)
        else:
            pick = min(cand, key=lambda c: seg_d(p, jt[c]["pos"], jt[c]["tail"]))
        vj.append(order.index(pick))
    RULE = {"hair": "every hair vertex", "buckle": "every buckle vertex",
            "head": "head-group vertices at or above this joint's y (lower ones = neck)",
            "body": "body-group vertices between this joint's y and the next spine joint's y (hips takes all below spine)"}
    rig = {"what": "Rider rig joints for art/skate/rider3d/rider.obj (tools/forma/rider: make_rider_forma.py writes them, obj_project.py converts)",
           "space": "the OBJ's own vertex space, before any scene transform",
           "units": "metres (the model is %.2f m tall, feet at y 0)" % RIDER_H,
           "axes": "Y up, +Z = her front (she faces +Z), +X = HER LEFT (the cut-out picture's right side)",
           "sides": "joint names are anatomical (_l = her left = +X). The OBJ groups 'arm_l' / 'leg_l' of the generator are the IMAGE-left parts = HER RIGHT: shoulder_r owns group arm_l",
           "groups": "the 8 rigid solids (one closed shell each, never welded to another): hair, head (+ neck), body (torso + chest), arm_l, arm_r, leg_l, leg_r (with sock + foot), buckle",
           "skin": "vertex_joint[i] = index in joint_order of the ONE joint that moves OBJ vertex i (0-based 'v' order). Rule: limbs = the nearest bone segment (pivot -> tail) inside the vertex's own group, a leg vertex under the ankle pivot = the ankle (foot); body / head = by height; hair -> head; buckle -> hips. Godot splits vertices on import: match by position (5 decimals)",
           "joint_order": order,
           "joints": {n: {"pos": [round(float(c), 4) for c in jt[n]["pos"]], "tail": [round(float(c), 4) for c in jt[n]["tail"]],
                          "parent": jt[n]["parent"], "group": jt[n]["group"],
                          "region": RULE.get(jt[n]["group"].split("+")[0], "vertices of group '%s' nearest to this bone's segment (pivot -> tail)" % jt[n]["group"])}
                      for n in order},
           "vertex_count": len(V),
           "vertex_joint": vj}
    if "head" in rig["joints"]: rig["joints"]["head"]["region"] = "head-group vertices at or above this joint's y + every hair vertex"
    with open(os.path.join(out, "rider_rig.json"), "w") as fh:
        # readable joints, the long vertex list on one line
        head = json.dumps({k: v for k, v in rig.items() if k != "vertex_joint"}, indent=1)
        fh.write(head[:head.rindex("}")].rstrip() + ',\n "vertex_joint": [' + ",".join(str(a) for a in vj) + "]\n}\n")
    cnt = {n: vj.count(k) for k, n in enumerate(order)}
    print("rig: %d joints, vertices per joint %s" % (len(order), cnt))
