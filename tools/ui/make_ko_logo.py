"""T's KO badge (sketch IMG_5769, 2026-11-30): jagged slanted K + O, black outline, a fill,
an inner accent line, black speed slashes, and a small "x" + digits. Writes 1-bit-style masks
(white on transparent) to art/ui/; the game tints them per combo tier (DfKoBadge).
Run: python3 tools/ui/make_ko_logo.py"""
from PIL import Image, ImageDraw, ImageFilter, ImageChops
import os
W, H = 86, 52
TOP = 8                       # room for the speed slashes above the letters
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "art", "ui")
SL = 0.28                     # italic slant: x shift per px up

def sk(pts, x0=0, y0=TOP):
    return [(x0 + x + (44 - y) * SL, y0 + y) for x, y in pts]

def mask():
    return Image.new("L", (W, H), 0)

fill = mask(); d = ImageDraw.Draw(fill)
# K: stem + a sharp upper arm + a lower leg (wedges, like T's slashes)
d.polygon(sk([(4, 6), (13, 4), (12, 40), (3, 40)]), fill=255)                 # stem (tapers at the top)
d.polygon(sk([(11, 22), (27, 3), (33, 3), (16, 28)]), fill=255)               # upper arm
d.polygon(sk([(13, 22), (19, 19), (31, 40), (22, 40)]), fill=255)             # lower leg
# O: an angular ring (T's O leans like a triangle: keep that lean, but close it into a ring)
outer = sk([(36, 9), (46, 3), (60, 5), (64, 18), (60, 34), (48, 41), (37, 38), (33, 24)])
inner = sk([(42, 14), (49, 10), (56, 12), (57, 22), (54, 31), (46, 34), (41, 31), (40, 22)])
d.polygon(outer, fill=255)
d.polygon(inner, fill=0)

def grow(m, n):
    for _ in range(n):
        m = m.filter(ImageFilter.MaxFilter(3))
    return m
def shrink(m, n):
    for _ in range(n):
        m = m.filter(ImageFilter.MinFilter(3))
    return m

outline = ImageChops.subtract(grow(fill, 2), fill)
core = shrink(fill, 2)
inner_line = ImageChops.subtract(core, shrink(core, 1))           # T's orange line inside the letters
fill_only = ImageChops.subtract(fill, inner_line)

sl = mask(); ds = ImageDraw.Draw(sl)                               # T's black speed slashes above
for (x0, y0, x1, y1, w) in [(10, 7, 24, 2, 3), (32, 6, 52, 1, 3), (62, 9, 80, 3, 3)]:
    ds.line([(x0, y0), (x1, y1)], fill=255, width=w)
sl = ImageChops.subtract(sl, grow(fill, 2))

def save(m, name, scale_preview=False):
    img = Image.new("RGBA", m.size, (255, 255, 255, 0))
    img.putalpha(m.point(lambda v: 255 if v > 127 else 0))
    img.save(os.path.join(OUT, name))

save(fill_only, "ko_fill.png")
save(inner_line, "ko_inner.png")
save(outline, "ko_outline.png")
save(sl, "ko_slash.png")

# tiny pixel font: "x" + 0-9, 5x7 each, 1 px gap -> a strip
G = {
 "x": ["00000","00000","10001","01010","00100","01010","10001"],
 "0": ["01110","10001","10011","10101","11001","10001","01110"],
 "1": ["00100","01100","00100","00100","00100","00100","01110"],
 "2": ["01110","10001","00001","00110","01000","10000","11111"],
 "3": ["11110","00001","00001","01110","00001","00001","11110"],
 "4": ["00010","00110","01010","10010","11111","00010","00010"],
 "5": ["11111","10000","11110","00001","00001","10001","01110"],
 "6": ["00110","01000","10000","11110","10001","10001","01110"],
 "7": ["11111","00001","00010","00100","01000","01000","01000"],
 "8": ["01110","10001","10001","01110","10001","10001","01110"],
 "9": ["01110","10001","10001","01111","00001","00010","01100"],
}
order = "x0123456789"
strip = mask(); px = strip.load()
strip = Image.new("L", (len(order) * 6, 7), 0); px = strip.load()
for i, ch in enumerate(order):
    for y, row in enumerate(G[ch]):
        for x, c in enumerate(row):
            if c == "1":
                px[i * 6 + x, y] = 255
save(strip, "ko_digits.png")

# preview for review: x1 colours, 6x
prev = Image.new("RGBA", (W, H), (240, 240, 240, 255))
for name, col in [("ko_slash.png", (20, 16, 20)), ("ko_outline.png", (20, 16, 20)), ("ko_fill.png", (226, 52, 40)), ("ko_inner.png", (240, 138, 36))]:
    m = Image.open(os.path.join(OUT, name)).split()[3]
    prev.paste(Image.new("RGBA", (W, H), col + (255,)), (0, 0), m)
prev.resize((W * 6, H * 6), Image.NEAREST).save("/tmp/claude-0/ko_preview.png")
print("ok")
