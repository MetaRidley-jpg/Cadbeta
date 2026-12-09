"""Fit the Forma rider's FRONT SILHOUETTE to T's cut-out (coordinate descent on per-part offsets).

python3 tools/forma/rider/fit_rider.py FORMA_CLI_JS [sweeps]
- FORMA_CLI_JS: path to forma-3d's bin/forma.mjs (installed OUTSIDE the repo: Forma is GPL, a tool only).
- Each part may move (dx, dy px) and scale (sx, sy) inside BOUNDS; a step is kept only if the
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
BOUNDS = {0: (-45, 45), 1: (-45, 45), 2: (0.65, 1.35), 3: (0.65, 1.35)}
PARTS = ["head", "hair_cap", "bangs", "lock_l", "lock_r", "bun_l", "bun_l2", "curl_l", "bun_r", "bun_r2", "curl_r",
         "neck", "torso", "chest", "arm_l", "fist_l", "arm_r", "fist_r", "leg_l", "leg_r", "boot_l", "foot_l", "boot_r", "foot_r", "tuft"]
TMP = tempfile.mkdtemp(prefix="riderfit_")

def score(ov, tag):
    j = os.path.join(TMP, tag + ".json"); f = os.path.join(TMP, tag + ".forma"); o = os.path.join(TMP, tag + ".obj")
    json.dump(ov, open(j, "w"))
    src = subprocess.run([sys.executable, os.path.join(HERE, "make_rider_forma.py"), j], capture_output=True, text=True).stdout
    open(f, "w").write(src)
    r = subprocess.run(["node", CLI, "eval", "--scene", "--out", o, f], capture_output=True, text=True)
    if r.returncode != 0 or not os.path.exists(o):
        return -1.0
    verts, polys = [], []
    for ln in open(o):
        t = ln.split()
        if not t: continue
        if t[0] == "v": verts.append((float(t[1]), float(t[3])))
        elif t[0] == "f": polys.append([int(a.split("/")[0]) - 1 for a in t[1:]])
    m = Image.new("L", (W, Hh), 0); dr = ImageDraw.Draw(m)
    for p in polys:
        dr.polygon([(verts[i][0] * U + CX, H - verts[i][1] * U) for i in p], fill=255)
    mod = np.asarray(m) > 0
    inter = (mod & cut).sum(); red = (mod & ~cut).sum(); blue = (cut & ~mod).sum()
    return inter / (inter + red + 1.5 * blue)

fit_path = os.path.join(HERE, "rider_fit.json")
ov = json.load(open(fit_path)) if os.path.exists(fit_path) else {}
best = score(ov, "base"); print("start %.4f" % best, flush=True)
steps = [12.0, 12.0, 0.08, 0.08]
pool = ThreadPoolExecutor(8)
for sw in range(SWEEPS):
    for part in PARTS:
        cands = []
        for k in range(4):
            for sgn in (-1, 1):
                c = json.loads(json.dumps(ov)); v = c.setdefault(part, [0.0, 0.0, 1.0, 1.0])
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
