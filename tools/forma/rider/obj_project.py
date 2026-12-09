"""Paint the Forma rider from 4 pictures (front = T's render, right / back / left = T's Meshy views).

python3 tools/forma/rider/obj_project.py IN.obj CUTOUT.png VIEWS_DIR OUT_DIR
- IN.obj: Forma `eval --scene --out` (Z-up, units = cut-out px / 100, viewer at -Y; make_rider_forma.py).
- Each face takes the picture whose camera it faces most (front, right, back, left). Faces that point
  within ~70 deg of the front always take T's render (FRONT_MIN): from the front it IS T's picture.
- The front picture sits on the model's pixel grid (exact). Each other view is placed by its outline:
  its height (tuft tip to soles) = the model's height, its outline centred on the model's outline
  seen from that side.
- One atlas texture (the 4 cut-outs side by side, colours bled past each outline so an edge face
  shows its part colour, never background). Unshaded in the game: the pictures carry the light.
- OUT_DIR/rider.obj (+ .mtl, rider_tex.png): Y-up, front = +Z, feet at y 0, RIDER_H m tall, flat normals.
- Prints the front outline IoU and writes OUT_DIR/../fit.png is NOT written (scratch: pass --fit PATH).
"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw

CX, H, U = 285.0, 1022.0, 100.0
RIDER_H = 1.75
ATLAS_H = 1024
FRONT_MIN = 0.34                 # cos of the widest angle that still shows T's front picture (70 deg)
BLEED = 48                       # px the edge colours grow past each outline

args = [a for a in sys.argv[1:] if not a.startswith("--")]
fit_out = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--fit=")), "")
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
tiles, maps, x_at = [], {}, 0
for name, path, (ax, sg), look in VIEWS:
    img = Image.open(path).convert("RGBA")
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
    tile = bleed(img.resize((int(round(img.width * ATLAS_H / img.height)), ATLAS_H), Image.LANCZOS),
                 0 if name == "front" else EDGE_TRIM)
    tiles.append(tile); x_at += tile.width
atlas = Image.new("RGB", (x_at, ATLAS_H))
xx = 0
for t in tiles:
    atlas.paste(t, (xx, 0)); xx += t.width
atlas.save(os.path.join(out, "rider_tex.png"))
AW = atlas.width

# --- faces -> views ---
lines = ["# T's rider: Forma model painted from T's render (front) + T's Meshy views (obj_project.py)",
         "mtllib rider.mtl"]
zk = RIDER_H / (zmax - zmin)
for p in V:
    lines.append("v %.5f %.5f %.5f" % (p[0] * zk, (p[2] - zmin) * zk, -p[1] * zk))
vts, fl, vns, count = [], [], [], {}
for nm, idx in faces:
    pts = V[idx]; n = np.zeros(3)
    for i in range(len(pts)):
        c, d = pts[i], pts[(i + 1) % len(pts)]
        n += np.array([(c[1] - d[1]) * (c[2] + d[2]), (c[2] - d[2]) * (c[0] + d[0]), (c[0] - d[0]) * (c[1] + d[1])])
    n /= (np.linalg.norm(n) + 1e-9)
    scores = [float(n @ v[3]) for v in VIEWS]
    vi = 0 if scores[0] >= FRONT_MIN else int(np.argmax(scores))
    name = VIEWS[vi][0]; count[name] = count.get(name, 0) + 1
    x0, k, f = maps[name]
    vns.append(n)
    corner = []
    for i in idx:
        px, py = f(V[i])
        vts.append(((x0 + px) / AW, 1.0 - py / ATLAS_H))
        corner.append("%d/%d/%d" % (i + 1, len(vts), len(vns)))
    fl.append("f " + " ".join(corner))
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
