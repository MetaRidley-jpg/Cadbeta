"""Fit the Forma rider's FRONT SILHOUETTE to T's cut-out (coordinate descent on per-part offsets).

python3 tools/forma/rider/fit_rider.py FORMA_CLI_JS [sweeps]
- FORMA_CLI_JS: path to forma-3d's bin/forma.mjs (installed OUTSIDE the repo: Forma is GPL, a tool only).
- Each part may move (dx, dy px), scale (sx, sy), move in depth (dd px) and scale in depth (sd) inside BOUNDS; a step is kept only if the
  score improves. Score = overlap / (overlap + model-only + 1.5 x picture-only): a picture pixel
  the model misses costs more (it is lost from the projection) than a model pixel past the outline
  (that shows the bled edge colour).
- Writes rider_fit.json beside this file (make_rider_forma.py reads it).
"""
import json, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
CLI = sys.argv[1]
SWEEPS = int(sys.argv[2]) if len(sys.argv) > 2 else 3
CX, H, U = 285.0, 1022.0, 100.0
cut = np.asarray(Image.open(os.path.join(ROOT, "art/skate/rider_cutout.png")))[:, :, 3] > 0
Hh, W = cut.shape
# SIDE views from T's Meshy turnaround (cut_views.py): their outlines fit the DEPTH of each part.
# (model axis for screen x, sign): right = -Y, left = +Y (as in obj_project.py)
SIDES = []
for nm, ax, sg in (("right", 1, -1.0), ("left", 1, 1.0)):
    pth = os.path.join(ROOT, "art/skate/rider_views/view_%s.png" % nm)
    if os.path.exists(pth):
        SIDES.append((np.asarray(Image.open(pth))[:, :, 3] > 0, ax, sg))
W_FRONT, W_SIDE = 0.6, 0.2       # score weights: T's front picture counts most
BOUNDS = {0: (-45, 45), 1: (-45, 45), 2: (0.65, 1.35), 3: (0.65, 1.35), 4: (-70, 70), 5: (0.6, 1.5)}
# T's sheet parts (drill curls, tips, socks, bare feet, buckle; 2026-12-09) are NOT fitted: they follow
# T's design, not the render's outline (the render has buns + boots). Socks + feet follow their leg.
PARTS = ["head", "hair_cap", "bangs", "lock_l", "lock_r",
         "neck", "torso", "chest", "arm_l", "fist_l", "arm_r", "fist_r", "leg_l", "leg_r", "tuft"]
TMP = tempfile.mkdtemp(prefix="riderfit_")

def score(ov, tag):
    j = os.path.join(TMP, tag + ".json"); f = os.path.join(TMP, tag + ".forma"); o = os.path.join(TMP, tag + ".obj")
    json.dump(ov, open(j, "w"))
    src = subprocess.run([sys.executable, os.path.join(HERE, "make_rider_forma.py"), j], capture_output=True, text=True).stdout
    open(f, "w").write(src)
    r = subprocess.run(["node", CLI, "eval", "--scene", "--out", o, f], capture_output=True, text=True)
    if r.returncode != 0 or not os.path.exists(o):
        return -1.0
    verts, polys, verts3 = [], [], []
    for ln in open(o):
        t = ln.split()
        if not t: continue
        if t[0] == "v": verts.append((float(t[1]), float(t[3]))); verts3.append((float(t[1]), float(t[2]), float(t[3])))
        elif t[0] == "f": polys.append([int(a.split("/")[0]) - 1 for a in t[1:]])
    m = Image.new("L", (W, Hh), 0); dr = ImageDraw.Draw(m)
    for p in polys:
        dr.polygon([(verts[i][0] * U + CX, H - verts[i][1] * U) for i in p], fill=255)
    mod = np.asarray(m) > 0
    sc = W_FRONT * _s(mod, cut)
    if SIDES:
        V3 = np.array(verts3)
        zmin, zmax = V3[:, 2].min(), V3[:, 2].max()
        for msk, ax, sg in SIDES:
            ys, xs = np.where(msk)
            k = (ys.max() - ys.min() + 1) / (zmax - zmin)
            hx = V3[:, ax] * sg; m_c = (hx.min() + hx.max()) * 0.5
            v_c = (xs.min() + xs.max()) * 0.5; v_bot = ys.max() + 1
            mm = Image.new("L", (msk.shape[1], msk.shape[0]), 0); dd = ImageDraw.Draw(mm)
            for p in polys:
                dd.polygon([((hx[i] - m_c) * k + v_c, v_bot - (V3[i, 2] - zmin) * k) for i in p], fill=255)
            sc += W_SIDE * _s(np.asarray(mm) > 0, msk)
        return sc
    return sc / W_FRONT

def _s(mod, ref):
    inter = (mod & ref).sum(); red = (mod & ~ref).sum(); blue = (ref & ~mod).sum()
    return inter / (inter + red + 1.5 * blue)

fit_path = os.path.join(HERE, "rider_fit.json")
ov = json.load(open(fit_path)) if os.path.exists(fit_path) else {}
best = score(ov, "base"); print("start %.4f" % best, flush=True)
steps = [6.0, 6.0, 0.04, 0.04, 16.0, 0.1]      # the front is fitted already: small image-plane steps
pool = ThreadPoolExecutor(8)
for sw in range(SWEEPS):
    for part in PARTS:
        cands = []
        for k in range(6):
            for sgn in (-1, 1):
                c = json.loads(json.dumps(ov)); v = c.setdefault(part, [0.0, 0.0, 1.0, 1.0])
                v += [0.0, 0.0, 1.0, 1.0, 0.0, 1.0][len(v):]
                lo, hi = BOUNDS[k]; nv = min(max(v[k] + sgn * steps[k], lo), hi)
                if nv == v[k]: continue
                v[k] = round(nv, 4); cands.append(c)
        res = list(pool.map(lambda a: score(a[1], "c%d" % a[0]), enumerate(cands)))
        if res and max(res) > best + 1e-5:
            i = int(np.argmax(res)); best = res[i]; ov = cands[i]
            print("sweep %d %-9s -> %.4f %s" % (sw, part, best, ov[part]), flush=True)
    steps = [s * 0.6 for s in steps]
    json.dump(ov, open(fit_path, "w"), indent=1)
print("final %.4f" % best)
