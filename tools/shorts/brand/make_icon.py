#!/usr/bin/env python3
"""Channel icon: pixel detective with a domino mask and a magnifying glass.
Drawn at 100x100, scaled 8x nearest -> 800x800 (YouTube profile picture size; shown as a circle).
Run: python3 tools/shorts/brand/make_icon.py  ->  tools/shorts/brand/icon_800.png (+ icon_100.png)"""
import os
from PIL import Image, ImageDraw

S = 100
HERE = os.path.dirname(os.path.abspath(__file__))


def hx(s):
    s = s.lstrip("#")
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))


INK = hx("#141218")
SKY = [hx(c) for c in ("#2a1f4a", "#4a2a5e", "#77356a", "#a8486a", "#d2665f", "#ef9160", "#f8c27a")]
HAT, HAT_L, HAT_D = hx("#3a3442"), hx("#55505e"), hx("#26222c")
BAND = hx("#b8302a")
SKIN, SKIN_D = hx("#e9b48a"), hx("#c48e68")
COAT, COAT_L, COAT_D = hx("#c49a5a"), hx("#dcb676"), hx("#8e6a3a")
MASK = hx("#18161e")
BRASS, BRASS_L, BRASS_D = hx("#d8a83a"), hx("#f2d27a"), hx("#8a6420")
GLASS = hx("#9fd8e8")


def make():
    im = Image.new("RGB", (S, S), SKY[0])
    d = ImageDraw.Draw(im)
    # banded dusk sky with a checker dither row at each band edge
    bh = S / len(SKY)
    for i, c in enumerate(SKY):
        d.rectangle([0, int(i * bh), S, int((i + 1) * bh)], fill=c)
        if i:
            y = int(i * bh)
            for x in range(0, S, 2):
                d.point((x + (y % 2), y), fill=SKY[i - 1])
    # noir city skyline behind the shoulders, a few lit windows
    city = hx("#2a1f3a")
    for x0, x1, top in ((0, 12, 58), (12, 22, 66), (22, 30, 52), (70, 80, 56), (80, 90, 64), (90, 100, 50)):
        d.rectangle([x0, top, x1, S], fill=city)
        for wy in range(top + 4, S, 6):
            for wx in range(x0 + 2, x1 - 1, 4):
                if (wx * 7 + wy * 3) % 5 == 0:
                    d.rectangle([wx, wy, wx + 1, wy + 1], fill=hx("#f2c94c"))
    for sx, sy in ((10, 8), (24, 4), (80, 10), (92, 20), (6, 22)):
        d.point((sx, sy), fill=hx("#f6e8c8"))

    # trench coat: shoulders, raised collar
    d.polygon([(10, 100), (16, 80), (32, 70), (68, 70), (84, 80), (90, 100)], fill=COAT, outline=INK)
    d.polygon([(66, 72), (84, 80), (90, 100), (70, 100)], fill=COAT_D)
    d.polygon([(32, 70), (42, 72), (36, 92), (26, 78)], fill=COAT_L, outline=INK)     # left lapel
    d.polygon([(68, 70), (58, 72), (64, 92), (74, 78)], fill=COAT_L, outline=INK)     # right lapel
    d.polygon([(42, 72), (50, 84), (58, 72)], fill=hx("#efe6cf"), outline=INK)         # shirt
    d.polygon([(48, 76), (52, 76), (53, 88), (50, 91), (47, 88)], fill=BAND)          # tie
    # neck in shadow under a dark scarf, then a blank full-face mask: no eyes, no mouth
    d.rectangle([44, 62, 56, 72], fill=hx("#2a2430"))
    d.polygon([(38, 66), (62, 66), (66, 72), (34, 72)], fill=hx("#2a2430"), outline=INK)
    M0, M1, M2 = hx("#f4eee2"), hx("#d6ccb8"), hx("#a99d88")
    d.ellipse([34, 30, 66, 68], fill=M1, outline=INK)                                   # mid tone
    d.ellipse([35, 31, 61, 65], fill=M0)                                                 # lit left side
    d.chord([34, 30, 66, 68], 300, 60, fill=M1)                                          # right band back to mid
    d.chord([34, 30, 66, 68], 320, 40, fill=M2)                                          # deep right edge
    d.ellipse([34, 30, 66, 68], outline=INK)
    for y in range(36, 64, 2):                                                           # dither between lit and mid
        d.point((58 + (y // 2) % 2, y), fill=M1)
    d.chord([34, 30, 66, 68], 200, 340, fill=M2)                                         # brim shadow
    d.rectangle([35, 39, 65, 41], fill=M2)
    for x in range(36, 64, 2):
        d.point((x, 42), fill=M2)
    d.ellipse([34, 30, 66, 68], outline=INK)
    d.rectangle([40, 45, 43, 47], fill=hx("#ffffff"))                                    # glint
    d.point((44, 44), fill=hx("#ffffff"))
    # fedora: brim, crown with pinch, red band, highlight
    d.polygon([(22, 34), (78, 34), (82, 37), (70, 39), (30, 39), (18, 37)], fill=HAT_D, outline=INK)
    d.polygon([(32, 34), (34, 18), (42, 12), (50, 15), (58, 12), (66, 18), (68, 34)], fill=HAT, outline=INK)
    d.polygon([(42, 12), (50, 15), (58, 12), (55, 20), (45, 20)], fill=HAT_D)          # pinch
    d.rectangle([33, 28, 67, 33], fill=BAND)
    d.line([(36, 18), (36, 27)], fill=HAT_L)
    d.line([(37, 16), (40, 14)], fill=HAT_L)

    # magnifying glass, held up in front, lens over the lower right
    d.line([(88, 98), (76, 82)], fill=INK, width=6)                                     # handle outline
    d.line([(88, 98), (76, 82)], fill=hx("#5a3a26"), width=4)
    d.ellipse([72, 84, 84, 96], fill=SKIN, outline=INK)                                 # gloved-less hand
    d.ellipse([58, 58, 92, 92], fill=INK)                                               # rim outline
    d.ellipse([60, 60, 90, 90], fill=BRASS)
    d.ellipse([63, 63, 87, 87], fill=GLASS)
    # lens contents: a magnified piece of the coat + checker glint
    d.ellipse([65, 65, 85, 85], fill=hx("#b4e4f0"))
    d.arc([60, 60, 90, 90], 200, 290, fill=BRASS_L, width=2)
    d.arc([60, 60, 90, 90], 20, 110, fill=BRASS_D, width=2)
    d.polygon([(67, 70), (71, 66), (74, 66), (68, 72)], fill=hx("#ffffff"))             # glint
    d.rectangle([77, 78, 79, 80], fill=hx("#ffffff"))
    return im


if __name__ == "__main__":
    im = make()
    im.save(os.path.join(HERE, "icon_100.png"))
    big = im.resize((800, 800), Image.NEAREST)
    big.save(os.path.join(HERE, "icon_800.png"))
    # circle preview (how YouTube shows it)
    m = Image.new("L", big.size, 0)
    ImageDraw.Draw(m).ellipse([0, 0, 799, 799], fill=255)
    prev = Image.new("RGB", big.size, (24, 24, 28))
    prev.paste(big, (0, 0), m)
    prev.save(os.path.join(HERE, "icon_circle_preview.png"))
    print("wrote icon_800.png, icon_100.png, icon_circle_preview.png")
