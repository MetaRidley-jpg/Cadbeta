"""KO badge, version 2 (T: "Do another one" / "Closer to my style"). Closer to T's sketch:
a crown-notched K with a long blade leg, the O as a leaning TRIANGLE loop, a BROKEN black outline
offset down-right (T's black strokes sit beside the colour, not round it), red scribble HATCH,
an orange inner contour. Same mask layout as v1 (art/ui/ko2_*.png), tinted in game.
Run: python3 tools/ui/make_ko_logo_v2.py"""
from PIL import Image, ImageDraw, ImageFilter, ImageChops
import os
W, H = 90, 58
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "art", "ui")

def mask():
    return Image.new("L", (W, H), 0)
def grow(m, n):
    for _ in range(n):
        m = m.filter(ImageFilter.MaxFilter(3))
    return m
def shrink(m, n):
    for _ in range(n):
        m = m.filter(ImageFilter.MinFilter(3))
    return m

shape = mask(); d = ImageDraw.Draw(shape)
# K (T: a tall stem, a V-notch crown at the top, a long blade leg down to the right)
d.polygon([(8, 10), (15, 6), (18, 50), (6, 52)], fill=255)                  # stem, leaning
d.polygon([(13, 30), (20, 6), (25, 9), (22, 30)], fill=255)                  # crown spike 1
d.polygon([(15, 32), (38, 6), (44, 8), (21, 38)], fill=255)                  # crown spike 2 (the long upper arm)
d.polygon([(17, 30), (24, 27), (46, 50), (38, 53)], fill=255)                # blade leg
# O (T: a leaning triangle loop, apex up-right, a tail out of the bottom right)
d.polygon([(44, 24), (80, 6), (86, 44), (60, 46), (52, 40)], fill=255)
d.polygon([(56, 30), (76, 18), (78, 38), (63, 39)], fill=0)                  # the hole

hole_fix = mask(); dh = ImageDraw.Draw(hole_fix)
dh.polygon([(56, 30), (76, 18), (78, 38), (63, 39)], fill=255)

# black: a BROKEN outline, offset 2 px down-right (T's strokes sit beside the shape)
ring = ImageChops.subtract(grow(shape, 2), shape)
off = ImageChops.offset(ring, 2, 2)
gaps = mask(); dg = ImageDraw.Draw(gaps)
for (x, y, r) in [(30, 4, 5), (60, 10, 4), (88, 26, 4), (10, 40, 3), (50, 54, 4), (70, 34, 3)]:
    dg.ellipse([x - r, y - r, x + r, y + r], fill=255)
ink = ImageChops.subtract(ImageChops.lighter(ring, off), gaps)
ink = ImageChops.subtract(ink, shape)

# red: scribble hatch (diagonal strokes) inside the shape: full fill + darker hatch lines
hatch = mask(); dt = ImageDraw.Draw(hatch)
for k in range(-60, 120, 4):
    dt.line([(k, H), (k + 40, 0)], fill=255, width=1)
hatch = ImageChops.multiply(hatch, shrink(shape, 1))
core = shrink(shape, 2)
inner = ImageChops.subtract(core, shrink(core, 1))                          # orange contour
fill = ImageChops.subtract(ImageChops.subtract(shape, inner), hatch)

# speed slashes (T's loose black strokes up top)
sl = mask(); ds = ImageDraw.Draw(sl)
for (x0, y0, x1, y1) in [(18, 3, 34, 0), (40, 4, 62, 0), (66, 3, 84, 0)]:
    ds.line([(x0, y0), (x1, y1)], fill=255, width=2)
sl = ImageChops.subtract(sl, grow(shape, 1))

def save(m, name):
    img = Image.new("RGBA", m.size, (255, 255, 255, 0))
    img.putalpha(m.point(lambda v: 255 if v > 127 else 0))
    img.save(os.path.join(OUT, name))
save(fill, "ko2_fill.png")
save(hatch, "ko2_hatch.png")
save(inner, "ko2_inner.png")
save(ink, "ko2_outline.png")
save(sl, "ko2_slash.png")

def render(prefix, w, h, layers):
    im = Image.new("RGBA", (w, h), (240, 240, 240, 255))
    for name, col in layers:
        p = os.path.join(OUT, prefix + name)
        if os.path.exists(p):
            m = Image.open(p).split()[3]
            im.paste(Image.new("RGBA", (w, h), col + (255,)), (0, 0), m)
    return im
red, dred, orange, black = (226, 52, 40), (170, 26, 30), (240, 138, 36), (20, 16, 20)
v2 = render("ko2_", W, H, [("slash.png", black), ("outline.png", black), ("fill.png", red), ("hatch.png", dred), ("inner.png", orange)])
v1 = render("ko_", 86, 52, [("slash.png", black), ("outline.png", black), ("fill.png", red), ("inner.png", orange)])
sheet = Image.new("RGBA", (86 * 5 + W * 5 + 40, H * 5), (255, 255, 255, 255))
sheet.paste(v1.resize((86 * 5, 52 * 5), Image.NEAREST), (0, 0))
sheet.paste(v2.resize((W * 5, H * 5), Image.NEAREST), (86 * 5 + 40, 0))
sheet.save("/tmp/claude-0/ko_v1_v2.png")
print("ok")
