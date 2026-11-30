"""KO badge v3 (T: "That k is fucked up look at jet grind radios logo"). GRAFFITI style traits,
not a copy of any logo: FAT letters that bounce (each at its own angle and height), a heavy black
outline, a 3D BLOCK shadow down-right, a HARD two-tone split inside (no gradient), white shine
ticks, arrow tips. Keeps T's palette at x1 (red / orange / black). Masks -> art/ui/ko3_*.png.
Run: python3 tools/ui/make_ko_logo_v3.py"""
from PIL import Image, ImageDraw, ImageFilter, ImageChops
import os
W, H = 102, 66
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "art", "ui")

def mask(w=W, h=H):
    return Image.new("L", (w, h), 0)
def grow(m, n):
    for _ in range(n):
        m = m.filter(ImageFilter.MaxFilter(3))
    return m
def shrink(m, n):
    for _ in range(n):
        m = m.filter(ImageFilter.MinFilter(3))
    return m
def place(letter, angle, dx, dy):
    r = letter.rotate(angle, resample=Image.NEAREST, expand=False)
    out = mask()
    out.paste(r, (dx, dy))
    return out

# K: a fat stem + two fat arms with ARROW tips, a deep notch between them
K = mask(48, 52); d = ImageDraw.Draw(K)
d.polygon([(6, 6), (20, 4), (21, 48), (5, 48)], fill=255)                     # fat stem
d.polygon([(18, 22), (34, 2), (46, 0), (40, 12), (26, 30)], fill=255)          # upper arm -> arrow tip up-right
d.polygon([(20, 24), (28, 20), (44, 44), (46, 50), (32, 48)], fill=255)        # lower leg -> arrow tip down-right
# O: fat, chunky, a little triangle lean (T's O), a small tilted counter
O = mask(50, 52); d2 = ImageDraw.Draw(O)
d2.polygon([(6, 18), (16, 4), (36, 2), (47, 14), (46, 34), (34, 48), (14, 48), (4, 36)], fill=255)
d2.polygon([(17, 20), (23, 12), (33, 13), (36, 24), (31, 35), (20, 35), (16, 28)], fill=0)

k_m = place(K, 6, 4, 6)          # leans back a little, sits low
o_m = place(O, -8, 46, 2)        # leans forward, sits high: the bounce
shape = ImageChops.lighter(k_m, o_m)
# T: "clean up": close then open (3x3) removes 1 px jags and pin holes before the layers are cut
shape = shrink(grow(shape, 1), 1)
shape = grow(shrink(shape, 1), 1)

# 3D block shadow: the shape stepped down-right 4 px
block = mask()
for i in range(1, 5):
    block = ImageChops.lighter(block, ImageChops.offset(shape, i, i))
block = ImageChops.subtract(block, shape)
# heavy black outline round shape + block
# T: "And colored outlines": an inner ring in the tier colour + a thin outer black ring
body = ImageChops.lighter(shape, block)
outline_in = ImageChops.subtract(grow(body, 2), body)
outline = ImageChops.subtract(grow(body, 3), grow(body, 2))
# hard two-tone split: the lower part of each letter takes the accent colour (a slanted cut)
cut = mask(); dc = ImageDraw.Draw(cut)
dc.polygon([(0, 40), (W, 30), (W, H), (0, H)], fill=255)
lower = ImageChops.multiply(shrink(shape, 1), cut)
upper = ImageChops.subtract(shape, lower)
# T: "remove the line through it and gradient across the top black white to band colors":
# no seam on the split; the TOP of each letter steps black -> white -> a light band -> the colour
# (hard 2 px steps measured down from each letter's top edge, so it follows the bounce)
def top_band(a, b):
    near_a = ImageChops.subtract(shape, ImageChops.offset(shape, 0, a)) if a > 0 else mask()
    near_b = ImageChops.subtract(shape, ImageChops.offset(shape, 0, b))
    return ImageChops.multiply(ImageChops.subtract(near_b, near_a), upper)
top0 = top_band(0, 1)          # T: "Turn down the gradient": thinner steps (1 / 1 / 2 px)
top1 = top_band(1, 2)
top2 = top_band(2, 4)
upper = ImageChops.subtract(ImageChops.subtract(ImageChops.subtract(upper, top0), top1), top2)
# white shine ticks (top-left of each letter)
shine = mask(); dsh = ImageDraw.Draw(shine)
for (x0, y0, x1, y1) in [(12, 15, 12, 21), (60, 11, 64, 9)]:
    dsh.line([(x0, y0), (x1, y1)], fill=255, width=1)
shine = ImageChops.multiply(shine, shrink(shape, 2))

def save(m, name):
    img = Image.new("RGBA", m.size, (255, 255, 255, 0))
    img.putalpha(m.point(lambda v: 255 if v > 127 else 0))
    img.save(os.path.join(OUT, name))
save(block, "ko3_block.png")
save(outline, "ko3_outline.png")
save(outline_in, "ko3_outline_in.png")
save(upper, "ko3_fill.png")
save(lower, "ko3_lower.png")
save(top0, "ko3_top0.png")
save(top1, "ko3_top1.png")
save(top2, "ko3_top2.png")
if os.path.exists(os.path.join(OUT, "ko3_seam.png")):
    os.remove(os.path.join(OUT, "ko3_seam.png"))
    if os.path.exists(os.path.join(OUT, "ko3_seam.png.import")):
        os.remove(os.path.join(OUT, "ko3_seam.png.import"))
save(shine, "ko3_shine.png")

def render(col_fill, col_low, bg):
    im = Image.new("RGBA", (W, H), bg + (255,))
    def mix(a, b, t):
        return tuple(int(x + (y - x) * t) for x, y in zip(a, b))
    deep = mix(col_fill, (0, 0, 0), 0.78)             # no pure black (T): a deep shade of the colour
    block = mix(col_fill, (0, 0, 0), 0.55)
    for name, col in [("block", block), ("outline", deep), ("outline_in", col_low), ("fill", col_fill), ("lower", col_low),
            ("top0", mix(col_fill, deep, 0.5)), ("top1", mix(col_fill, (255, 255, 255), 0.55)), ("top2", mix(col_fill, (255, 255, 255), 0.25)), ("shine", mix(col_fill, (255, 255, 255), 0.7))]:
        m = Image.open(os.path.join(OUT, "ko3_%s.png" % name)).split()[3]
        im.paste(Image.new("RGBA", (W, H), col + (255,)), (0, 0), m)
    return im
a = render((226, 52, 40), (240, 138, 36), (240, 240, 240))
b = render((255, 200, 61), (255, 246, 200), (60, 130, 230))
c = render((57, 200, 255), (224, 248, 255), (60, 130, 230))
sheet = Image.new("RGBA", (W * 15 + 40, H * 5), (255, 255, 255, 255))
for i, im in enumerate([a, b, c]):
    sheet.paste(im.resize((W * 5, H * 5), Image.NEAREST), (i * (W * 5 + 20), 0))
sheet.save("/tmp/claude-0/ko_v3.png")
print("ok")
