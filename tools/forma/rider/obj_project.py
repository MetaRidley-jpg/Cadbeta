"""Project T's render onto the Forma rider (front planar UVs) and write a Godot-ready OBJ.

python3 tools/forma/rider/obj_project.py IN.obj CUTOUT.png OUT_DIR
- IN.obj: Forma `eval --scene --out` (Z-up, model units = cut-out px / 100, see make_rider_forma.py).
- Every face takes T's picture by FRONT PROJECTION (u, v = the face's own x, height on the image):
  seen from the front the model shows T's picture pixel for pixel. Back and side faces take the
  picture only while they face the viewer.
  Faces turned more than ~70 deg from the viewer take their part's flat colour instead
  (PALETTE, lit): the back never shows the front through the body, and sides do not streak.
- The texture is the cut-out with its colours BLED out past the edge, so a face a little past the
  outline shows the part's colour, never grey.
- OUT_DIR/rider.obj (+ .mtl, rider_tex.png): Y-up, front = +Z, feet at y 0, height RIDER_H m.
- OUT_DIR/fit.png: the front silhouette vs the picture (white both, red model only, blue picture only).
Prints the silhouette IoU (1.0 = the same outline).
"""
import sys, os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

CX, H, U = 285.0, 1022.0, 100.0
RIDER_H = 1.75
# side / back colours (sampled from T's render); a face that turns more than ~70 deg
# from the viewer takes these, so the back never shows the front through the body
PALETTE = {"hair": (0.93, 0.42, 0.68), "skin": (0.50, 0.85, 0.78), "purple": (0.55, 0.30, 0.85),
           "black": (0.16, 0.14, 0.18), "boot": (0.56, 0.33, 0.86)}
FRONT_MIN = 0.34                 # cos of the widest angle that still shows the picture (70 deg)
def colour_of(part):
    for pre, c in (("hair", "hair"), ("bun", "hair"), ("curl", "hair"), ("lock", "hair"), ("bangs", "hair"),
                   ("tuft", "hair"), ("torso", "purple"), ("chest", "black"), ("boot", "boot"), ("foot", "boot")):
        if part.startswith(pre):
            return c
    return "skin"

src, cut_path, out = sys.argv[1], sys.argv[2], sys.argv[3]
os.makedirs(out, exist_ok=True)
cut = Image.open(cut_path).convert("RGBA")
W, Hh = cut.size
assert abs(Hh - H) < 2, "the cut-out size changed: update CX / H in both scripts"

# --- parse the OBJ (o / v / f, polygons) ---
verts, faces, part = [], [], ""
for ln in open(src):
    t = ln.split()
    if not t:
        continue
    if t[0] == "o":
        part = t[1]
    elif t[0] == "v":
        verts.append(tuple(float(a) for a in t[1:4]))
    elif t[0] == "f":
        faces.append((part, [int(a.split("/")[0]) - 1 for a in t[1:]]))
V = np.array(verts)

def to_px(p):
    return (p[0] * U + CX, H - p[2] * U)

# --- the bled texture ---
a = np.asarray(cut).astype(np.float32)
rgb, al = a[:, :, :3].copy(), a[:, :, 3] > 0
filled = al.copy()
for _ in range(60):                       # grow the edge colours outward 60 px
    if filled.all():
        break
    acc = np.zeros_like(rgb); cnt = np.zeros(al.shape, np.float32)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        sh = np.roll(np.roll(filled, dy, 0), dx, 1)
        sc = np.roll(np.roll(rgb, dy, 0), dx, 1)
        acc += sc * sh[:, :, None]; cnt += sh
    new = (~filled) & (cnt > 0)
    rgb[new] = acc[new] / cnt[new][:, None]
    filled |= new
Image.fromarray(rgb.clip(0, 255).astype(np.uint8), "RGB").save(os.path.join(out, "rider_tex.png"))

# --- write the OBJ (Y-up, front +Z), the MTL ---
zmin = V[:, 2].min()
k = RIDER_H / ((V[:, 2].max() - zmin))
def g(p):  # Forma (X, Y, Z) Z-up, viewer at -Y  ->  Godot (x, y, z) Y-up, viewer at +Z
    return ((p[0]) * k, (p[2] - zmin) * k, -p[1] * k)

lines = ["# T's rider: Forma model + T's picture by front projection (obj_project.py)", "mtllib rider.mtl"]
for p in V:
    lines.append("v %.5f %.5f %.5f" % g(p))
for p in V:
    px, py = to_px(p)
    lines.append("vt %.5f %.5f" % (px / W, 1.0 - py / Hh))
tex_f, groups = [], {}
normals = []
for nm, idx in faces:
    pts = V[idx]
    n = np.zeros(3)
    for i in range(len(pts)):                   # Newell normal
        c, d = pts[i], pts[(i + 1) % len(pts)]
        n += np.array([(c[1] - d[1]) * (c[2] + d[2]), (c[2] - d[2]) * (c[0] + d[0]), (c[0] - d[0]) * (c[1] + d[1])])
    n /= (np.linalg.norm(n) + 1e-9)
    normals.append(n)
    if -n[1] >= FRONT_MIN:                       # faces the viewer: T's picture
        tex_f.append((len(normals), idx))
    else:                                        # side / back: the part's flat colour, lit
        groups.setdefault("hair" if nm == "head" else colour_of(nm), []).append((len(normals), idx))   # the head's back = hair
for n in normals:                               # FLAT shading: one normal per face (low-poly rule)
    lines.append("vn %.4f %.4f %.4f" % (n[0], n[2], -n[1]))
lines.append("usemtl rider_tex")
for ni, idx in tex_f:
    lines.append("f " + " ".join("%d/%d/%d" % (i + 1, i + 1, ni) for i in idx))
for cname in sorted(groups):
    lines.append("usemtl rider_" + cname)
    for ni, idx in groups[cname]:
        lines.append("f " + " ".join("%d/%d/%d" % (i + 1, i + 1, ni) for i in idx))
open(os.path.join(out, "rider.obj"), "w").write("\n".join(lines) + "\n")
open(os.path.join(out, "rider.mtl"), "w").write("newmtl rider_tex\nKd 1 1 1\nmap_Kd rider_tex.png\n" + "".join(
    "\nnewmtl rider_%s\nKd %.3f %.3f %.3f\n" % (c, *PALETTE[c]) for c in sorted(groups)))

# --- silhouette fit ---
m = Image.new("L", (W, Hh), 0); dr = ImageDraw.Draw(m)
for nm, idx in faces:
    dr.polygon([to_px(V[i]) for i in idx], fill=255)
mod = np.asarray(m) > 0
iou = (mod & al).sum() / max((mod | al).sum(), 1)
fit = np.zeros((Hh, W, 3), np.uint8)
fit[mod & al] = (235, 235, 235); fit[mod & ~al] = (230, 40, 40); fit[al & ~mod] = (40, 90, 230)
Image.fromarray(fit).save(os.path.join(out, "fit.png"))
print("faces %d (side/back %d)  verts %d  IoU %.3f  model-only %d px  picture-only %d px" % (
    len(faces), sum(len(g) for g in groups.values()), len(V), iou, (mod & ~al).sum(), (al & ~mod).sum()))
