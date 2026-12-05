#!/usr/bin/env python3
"""Self-test for obj_to_stack.py (no Forma needed: it writes its own OBJ files).
Run: python3 tools/forma/test_obj_to_stack.py   -> prints N passed, 0 failed (exit 1 on a failure)."""
import json
import os
import subprocess
import sys
import tempfile

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
CONV = os.path.join(HERE, "obj_to_stack.py")
ok = 0
bad = 0


def check(c, msg):
    global ok, bad
    if c:
        ok += 1
    else:
        bad += 1
        print("FAIL:", msg)


def box(name, x0, y0, z0, x1, y1, z1, base):
    v = [(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
    i = lambda x, y, z: base + 1 + x * 4 + y * 2 + z
    f = [(i(0, 0, 0), i(0, 1, 0), i(1, 1, 0), i(1, 0, 0)), (i(0, 0, 1), i(1, 0, 1), i(1, 1, 1), i(0, 1, 1)),
         (i(0, 0, 0), i(1, 0, 0), i(1, 0, 1), i(0, 0, 1)), (i(0, 1, 0), i(0, 1, 1), i(1, 1, 1), i(1, 1, 0)),
         (i(0, 0, 0), i(0, 0, 1), i(0, 1, 1), i(0, 1, 0)), (i(1, 0, 0), i(1, 1, 0), i(1, 1, 1), i(1, 0, 1))]
    s = "o %s\n" % name + "".join("v %g %g %g\n" % p for p in v) + "".join("f %d %d %d %d\n" % q for q in f)
    return s, base + 8


def run(obj_text, forma_text, px, extra=()):
    d = tempfile.mkdtemp()
    open(os.path.join(d, "m.obj"), "w").write(obj_text)
    open(os.path.join(d, "m.forma"), "w").write(forma_text)
    out = os.path.join(d, "m")
    r = subprocess.run([sys.executable, CONV, os.path.join(d, "m.obj"), os.path.join(d, "m.forma"), out, "--px", str(px), *extra],
                       capture_output=True, text=True)
    check(r.returncode == 0, "converter runs: " + r.stderr[-300:])
    im = Image.open(out + ".png").convert("RGBA")
    meta = json.load(open(out + ".json"))
    return im, meta


# 1) a 10 x 10 x 10 cube at 10 px: 10 slices of ~11 x 11 px, nearly all solid
t, _ = box("cube", -5, -5, 0, 5, 5, 10, 0)
im, meta = run(t, 'cube = box(10, 10, 10)\n  | mat("c", color=(0.5, 0.5, 0.5))\n', 10)
n = meta["slices"]
w = im.width // n
check(n == 10, "cube: 10 slices (%d)" % n)
check(w == im.height == 10, "cube: 10 x 10 slices (%dx%d)" % (w, im.height))
solid = sum(1 for p in im.get_flattened_data() if p[3] > 0)
check(solid == 1000, "cube: exactly 1000 solid voxels, not 1 voxel too fat (%d)" % solid)
# the top slice is lit (a top face), the slices below are darker (sides)
top = im.crop(((n - 1) * w, 0, n * w, im.height)).getpixel((w // 2, im.height // 2))
mid = im.crop((0, 0, w, im.height)).getpixel((0 if im.crop((0, 0, w, im.height)).getpixel((0, w // 2))[3] else 1, w // 2))
check(top[0] > mid[0], "cube: top face lighter than a low side (%s vs %s)" % (top[:3], mid[:3]))
check(top[0] <= 255 and abs(top[0] - top[1]) <= 1, "cube: grey stays grey (%s)" % (top[:3],))

# 2) orientation: a body + a NOSE at +X (front) + a FIN at -Y (the pilot's right)
t1, b = box("body", -6, -2, 0, 6, 2, 3, 0)
t2, b = box("nose", 6, -1, 0, 10, 1, 3, b)
t3, b = box("fin", -2, -8, 0, 2, -2, 1, b)
im, meta = run(t1 + t2 + t3, 'body = box(1,1,1)\n  | mat("b", color=(0.2, 0.4, 0.9))\nnose = box(1,1,1)\n  | mat("n", color=(0.9, 0.2, 0.2))\nfin = box(1,1,1)\n  | mat("f", color=(0.2, 0.9, 0.2))\n', 20)
n = meta["slices"]
w = im.width // n
s0 = im.crop((0, 0, w, im.height))
reds = [(x, y) for y in range(s0.height) for x in range(s0.width) if s0.getpixel((x, y))[3] and s0.getpixel((x, y))[0] > s0.getpixel((x, y))[1] + 40 and s0.getpixel((x, y))[0] > s0.getpixel((x, y))[2] + 40]
greens = [(x, y) for y in range(s0.height) for x in range(s0.width) if s0.getpixel((x, y))[3] and s0.getpixel((x, y))[1] > s0.getpixel((x, y))[0] + 40 and s0.getpixel((x, y))[1] > s0.getpixel((x, y))[2] + 40]
check(len(reds) > 0 and min(p[1] for p in reds) > s0.height * 0.6, "the nose (+X, front) is at the image BOTTOM (DfSprites: front = row h-1)")
blues = [(x, y) for y in range(s0.height) for x in range(s0.width) if s0.getpixel((x, y))[3] and s0.getpixel((x, y))[2] > s0.getpixel((x, y))[0] + 40]
mean_x = lambda pts: sum(p[0] for p in pts) / max(1, len(pts))
check(len(greens) > 0 and len(blues) > 0 and mean_x(greens) + 3 < mean_x(blues), "the fin (-Y, the pilot's right) is LEFT of the body in the image")
check(s0.height > w, "the long axis (X) runs down the image (%dx%d)" % (w, s0.height))
# part colours come from the .forma mat() blocks
check(len(reds) > 3 and len(greens) > 3, "part colours read from mat(..., color=)")

# 2b) a DETAIL inside a big part wins the voxels both cover (the smaller part wins a tie), even
# when its name sorts first ("a_big" would win on name order)
t1, b = box("a_big", -6, -6, 0, 6, 6, 6, 0)
t2, b = box("z_dot", 4, -1, 4, 6.5, 1, 6.5, b)
im, meta = run(t1 + t2, 'a_big = box(1,1,1)\n  | mat("b", color=(0.2, 0.4, 0.9))\nz_dot = box(1,1,1)\n  | mat("d", color=(0.9, 0.2, 0.2))\n', 12)
n = meta["slices"]
w = im.width // n
topsl = im.crop(((n - 1) * w, 0, n * w, im.height))
red_top = [1 for y in range(topsl.height) for x in range(topsl.width) if topsl.getpixel((x, y))[3] and topsl.getpixel((x, y))[0] > topsl.getpixel((x, y))[2] + 40]
check(len(red_top) >= 2, "a small detail part paints over the big part it sits in (%d px)" % len(red_top))

# 2c) KEEP SMALL PARTS: a 1-unit dot that straddles 4 voxels (25 % each, under --fill 0.3) stays
t1, b = box("plate", -8, -8, 0, 8, 8, 2, 0)
t2, b = box("dot", -0.5, -0.5, 2, 0.5, 0.5, 2.7, b)
im, meta = run(t1 + t2, 'plate = box(1,1,1)\n  | mat("p", color=(0.3, 0.3, 0.3))\ndot = box(1,1,1)\n  | mat("d", color=(1.0, 0.85, 0.0), emissive=(1, 1, 0))\n', 16)
dots = [1 for p in im.get_flattened_data() if p[3] and p[:3] == (255, 217, 0)]
check(len(dots) >= 1, "a 1-unit detail between voxels is kept, not lost (%d px)" % len(dots))

# 3) a thin slab (1 voxel) stays solid with the default fill and reads as a TOP, not a dark side
t, _ = box("wing", -10, -10, 0, 10, 10, 0.9, 0)
im, meta = run(t, 'wing = box(1,1,1)\n  | mat("w", color=(0.6, 0.6, 0.6))\n', 20)
check(meta["slices"] == 1, "slab: 1 slice (%d)" % meta["slices"])
px = im.getpixel((im.width // 2, im.height // 2))
check(px[3] == 255 and px[0] >= 150, "slab: solid and lit like a top (%s)" % (px,))

# 4) emissive parts stay flat (no shading)
t, _ = box("lamp", -3, -3, 0, 3, 3, 6, 0)
im, meta = run(t, 'lamp = box(1,1,1)\n  | mat("l", color=(1.0, 0.5, 0.0), emissive=(1, 0.5, 0))\n', 6)
cols = set(p[:3] for p in im.get_flattened_data() if p[3] > 0)
check(cols == {(255, 128, 0)}, "emissive: one flat colour (%s)" % sorted(cols)[:3])

# 5) STYLIZED NORMALS (default): a fixed key light on the model (front-left-top). On a grey cube the
# front side (+X, image bottom row) is lighter than the back side (-X, image top row), and the cube
# has only a few flat tones (bands, no gradient). --light up keeps the old heading-free tones.
t, _ = box("cube", -5, -5, 0, 5, 5, 10, 0)
src = 'cube = box(10, 10, 10)\n  | mat("c", color=(0.5, 0.5, 0.5))\n'
im, meta = run(t, src, 10, ("--shade", "0"))
w = im.width // meta["slices"]
mid = im.crop((5 * w, 0, 6 * w, im.height))
front = mid.getpixel((w // 2, im.height - 1))
back = mid.getpixel((w // 2, 0))
check(front[0] > back[0], "stylized: the key light makes the front side lighter than the back (%s vs %s)" % (front[:3], back[:3]))
tones = set(p[:3] for p in im.get_flattened_data() if p[3] > 0)
check(len(tones) <= 5, "stylized: flat bands, at most 5 tones on a cube (%d)" % len(tones))
im, meta = run(t, src, 10, ("--shade", "0", "--light", "up"))
mid = im.crop((5 * w, 0, 6 * w, im.height))
check(mid.getpixel((w // 2, im.height - 1)) == mid.getpixel((w // 2, 0)), "--light up: front and back sides match (no key light)")

print("%d passed, %d failed" % (ok, bad))
sys.exit(1 if bad else 0)
