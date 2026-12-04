#!/usr/bin/env python3
"""TITLE LOGO placeholder (DfShell, docs/shell.md). T's art slot: replace art/ui/title_logo.png
with T's own logo (any size; 1 logo px = 1 world px, drawn at 3x on a 720-tall screen).

Built from our own pixel font (art/ui/pixel_font.png + .fnt): "CADAVIRE" with each font pixel a
4x4 block, filled in chunky horizontal bands (sunset: cream, yellow, orange, magenta), a 1 px
INK outline and a hard drop shadow, sheared for speed. "DOGFIGHT" under it at 2x in cyan bands.
Run: python3 tools/ui/make_title_logo.py
"""
from PIL import Image
import os, re

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONT_PNG = os.path.join(ROOT, "art/ui/pixel_font.png")
FONT_FNT = os.path.join(ROOT, "art/ui/pixel_font.fnt")
OUT = os.path.join(ROOT, "art/ui/title_logo.png")

INK = (18, 16, 26, 255)
SHADOW = (60, 20, 70, 255)
SUNSET = [(255, 246, 208), (255, 225, 74), (255, 154, 46), (242, 106, 27), (255, 90, 200), (176, 48, 150)]
COOL = [(230, 255, 255), (57, 243, 255), (47, 140, 255), (40, 70, 200)]


def load_font():
    img = Image.open(FONT_PNG).convert("RGBA")
    chars = {}
    for line in open(FONT_FNT):
        if not line.startswith("char "):
            continue
        d = dict(re.findall(r"(\w+)=(-?\d+)", line))
        chars[chr(int(d["id"]))] = {k: int(v) for k, v in d.items()}
    return img, chars


def text_mask(text, img, chars):
    """A 2D list of 0/1: the text in font pixels (rows 0..8)."""
    w = sum(chars[c]["xadvance"] for c in text)
    h = 9
    m = [[0] * w for _ in range(h)]
    x = 0
    for c in text:
        ch = chars[c]
        for yy in range(ch["height"]):
            for xx in range(ch["width"]):
                if img.getpixel((ch["x"] + xx, ch["y"] + yy))[3] > 128:
                    m[ch["yoffset"] + yy][x + ch["xoffset"] + xx] = 1
        x += ch["xadvance"]
    return m


def render(mask, scale, bands, shear):
    """Each font px -> scale x scale logo px; bands by row; shear: px of slant per logo row."""
    rows = len(mask)
    # find used rows (ink) to spread the bands over the letter body only
    used = [r for r in range(rows) if any(mask[r])]
    top, bot = used[0], used[-1]
    H = rows * scale
    W = len(mask[0]) * scale + int(H * shear) + 2
    body = [[None] * W for _ in range(H)]
    for y in range(H):
        fy = y // scale
        off = int((rows - 1 - fy) * scale * shear)     # whole font rows step over: blocks stay square
        if fy < top or fy > bot:
            continue
        t = (y - top * scale) / max(1, (bot - top + 1) * scale)
        col = bands[min(len(bands) - 1, int(t * len(bands)))]
        for x in range(len(mask[0]) * scale):
            fx = x // scale
            if mask[fy][fx]:
                # a 1 px light edge where the glyph's top is open (chunky, not flat)
                c = col
                if y % scale == 0 and (fy == 0 or not mask[fy - 1][fx]):
                    c = tuple(min(255, v + 60) for v in col)
                body[y][x + off] = c
    return body, W, H


def compose(parts, pad=4, gap=4):
    W = max(p[1] for p in parts) + pad * 2 + 4
    H = sum(p[2] for p in parts) + gap * (len(parts) - 1) + pad * 2 + 4
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    y0 = pad
    layers = []
    for body, w, h in parts:
        x0 = (W - w) // 2
        layers.append((body, x0, y0, w, h))
        y0 += h + gap
    px = out.load()
    filled = set()
    for body, x0, y0, w, h in layers:
        for y in range(h):
            for x in range(w):
                if body[y][x] is not None:
                    filled.add((x0 + x, y0 + y))
    # the hard shadow (down-right 3 px), then the 1 px INK outline, then the body
    for (x, y) in filled:
        for d in range(1, 4):
            if (x + d, y + d) not in filled and 0 <= x + d < W and 0 <= y + d < H:
                px[x + d, y + d] = SHADOW
    for (x, y) in filled:
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (1, -1), (-1, 1)):
            q = (x + dx, y + dy)
            if q not in filled and 0 <= q[0] < W and 0 <= q[1] < H:
                px[q] = INK
    for body, x0, y0, w, h in layers:
        for y in range(h):
            for x in range(w):
                c = body[y][x]
                if c is not None:
                    px[x0 + x, y0 + y] = c + (255,)
    return out


def main():
    img, chars = load_font()
    big = render(text_mask("CADAVIRE", img, chars), 4, SUNSET, 0.25)
    sub = render(text_mask("DOGFIGHT", img, chars), 2, COOL, 0.5)
    logo = compose([big, sub])
    logo.save(OUT)
    print("wrote", OUT, logo.size)


if __name__ == "__main__":
    main()
