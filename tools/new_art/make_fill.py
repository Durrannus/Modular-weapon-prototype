#!/usr/bin/env python3
"""What fills the Highlands' empty stretches (30 December, for version 173): STAND-IN pictures, drawn by code until
proper art can be made (PixelLab, 3 January 2027):
    art/fill/fill.png, fill.json     cracks in a rock face and the glow in them, the smoky crystals of a grotto, the
                                     keepers' beacon (cold, burning), a dropped pack, a thief's sack, loose stones, a
                                     dead goat and crows, ice, crates, jars, mushrooms, sleeping bats

    python3 tools/new_art/make_fill.py [--preview FILE]
The beacon's stone is cut from the approved waystone and its fire from the approved camp fire, so that both match; the
approved pictures themselves are only read. Run tools/shrink_png.py on art/fill afterwards, then Godot's --import.
"""
import json, math, os, random, sys

sys.dont_write_bytecode = True

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_den import ROOT, INK, outlined

ART = os.path.join(ROOT, "art")
DARK = [(16, 15, 22, 255), (26, 25, 34, 255), (38, 40, 50, 255)]
ROCK = [(142, 152, 160, 255), (108, 118, 126, 255), (72, 80, 90, 255), (48, 54, 64, 255)]
SMOKY = [(255, 250, 230, 255), (244, 222, 170, 255), (214, 180, 126, 255), (152, 122, 94, 255), (94, 78, 78, 255)]   # smoky quartz: honey, never orange
ICE = [(232, 246, 252, 255), (182, 216, 234, 255), (128, 170, 200, 255), (84, 118, 154, 255), (54, 74, 104, 255)]
WOOD = [(150, 116, 80, 255), (118, 86, 60, 255), (86, 62, 48, 255), (58, 42, 38, 255)]
CLAY = [(186, 142, 112, 255), (150, 106, 84, 255), (112, 76, 66, 255), (76, 52, 50, 255)]
GLOOM = [(214, 240, 226, 255), (150, 200, 190, 255), (92, 140, 142, 255), (56, 86, 96, 255)]
IRON = [(118, 116, 124, 255), (78, 76, 86, 255), (52, 50, 60, 255), (32, 30, 40, 255)]
ASH = [(150, 146, 142, 255), (112, 108, 106, 255), (76, 72, 74, 255), (44, 40, 44, 255)]
HIDE = [(178, 142, 96, 255), (146, 110, 72, 255), (108, 78, 56, 255), (74, 52, 44, 255)]
SACK = [(204, 184, 140, 255), (170, 146, 104, 255), (128, 104, 76, 255), (88, 68, 56, 255)]
FLOOR = [(134, 124, 112, 255), (98, 90, 84, 255), (62, 56, 58, 255)]                                                   # broken stone under the hill
CORD = [(214, 196, 150, 255), (150, 128, 92, 255)]
CRACKS = [11, 18, 25]
BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


def soft(w, h, col, most, power=1.6):
    """A light that fades to nothing at its edge: no step in it and no rim."""
    im = Image.new("RGBA", (w, h))
    px = im.load()
    for y in range(h):
        for x in range(w):
            r = math.hypot((x + 0.5 - w / 2) / (w / 2), (y + 0.5 - h / 2) / (h / 2))
            a = max(0.0, 1.0 - r) ** power * most
            a += (BAYER[(y % 4) * 4 + x % 4] / 16.0 - 0.5) * 0.012
            if r < 1.0 and a > 0.004:
                px[x, y] = col + (int(min(a, 1.0) * 255),)
    return im


def seam(seed):
    """Only the light in a crack: laid over it unlit, so that it shines at night and under the hill."""
    dark, lit = crack(seed, warm=False), crack(seed)
    a, b = dark.load(), lit.load()
    out = Image.new("RGBA", lit.size)
    o = out.load()
    for y in range(lit.height):
        for x in range(lit.width):
            if a[x, y] != b[x, y]:
                o[x, y] = b[x, y]
    return out


def crack(seed, h=56, warm=True):
    """A split in the face: it breaks from corner to corner as the rock itself does, open enough in one place to put an arm
    in and a hair's breadth in others. The light is far inside, where it is widest."""
    rnd = random.Random(seed)
    w, S = 40, 4
    pts, x, y, way = [], w / 2.0 + rnd.uniform(-2, 2), float(h), rnd.choice([-1, 1])
    wide = [3.4, 9.0, 7.0, 1.7, 4.8, 1.4, 2.6, 1.1, 0.9, 0.7]     # foot to top
    k = 0
    while y > 3 and k < len(wide):
        pts.append((x, y, wide[k] * rnd.uniform(0.85, 1.15)))
        step = rnd.uniform(5.0, 9.5)
        y -= step
        x = min(max(x + way * step * rnd.uniform(0.25, 0.95), 8), w - 8)
        way = -way if rnd.random() < 0.72 else way
        k += 1
    big = Image.new("L", (w * S, (h + 3) * S))
    d = ImageDraw.Draw(big)
    for (x0, y0, a), (x1, y1, b) in zip(pts, pts[1:]):
        d.polygon([((x0 - a / 2) * S, y0 * S), ((x0 + a / 2) * S, y0 * S), ((x1 + b / 2) * S, y1 * S), ((x1 - b / 2) * S, y1 * S)], fill=255)
        d.line((x0 * S, y0 * S, x1 * S, y1 * S), fill=255, width=S)
    for k in (2, 4, 6):                                       # hair cracks run off its corners
        if k < len(pts):
            x, y, _ = pts[k]
            way = rnd.choice([-1, 1])
            for n in range(rnd.randint(2, 3)):
                nx, ny = x + way * rnd.uniform(2, 4.5), y - rnd.uniform(0, 4)
                d.line((x * S, y * S, nx * S, ny * S), fill=255, width=S - 1)
                x, y = nx, ny
    cut = big.resize((w, h + 3), Image.BOX).load()
    im = Image.new("RGBA", (w, h + 3))
    px = im.load()
    split = lambda i, j: 0 <= i < w and 0 <= j < h and cut[i, j] > 96
    for j in range(h):
        for i in range(w):
            if split(i, j):
                deep = min(next((n for n in range(1, 6) if not split(i - n, j)), 6), next((n for n in range(1, 6) if not split(i + n, j)), 6))
                px[i, j] = DARK[0] if deep > 1 else DARK[1]
                if warm and deep > 1:
                    up = (h - j) / float(h)
                    lift = min(deep / 3.0, 1.0) * max(0.0, 1.0 - abs(up - 0.22) / 0.30) + (BAYER[(j % 4) * 4 + i % 4] / 16.0 - 0.5) * 0.22
                    for most, tone in ((0.80, SMOKY[1]), (0.58, SMOKY[2]), (0.36, SMOKY[3]), (0.16, SMOKY[4])):
                        if lift > most:
                            px[i, j] = tone
                            break
            elif split(i - 1, j) and split(i - 2, j):         # the far lip, where the split is open and turned to the light
                if not split(i - 1, j - 1) or not split(i, j + 1):
                    px[i, j] = ROCK[1][:3] + (150,)
            elif split(i + 1, j):                             # the near lip falls away into it
                px[i, j] = DARK[2][:3] + (150,)
            elif split(i + 2, j) and split(i + 3, j):
                px[i, j] = DARK[2][:3] + (70,)
    return im


def shaft(d, x, y, w, h, lean, tone=0):
    """One crystal: six-sided, three of its sides seen, a point on it. x, y is the middle of its foot."""
    tx, ty = x + lean, y - h
    neck = max(3, int(w * 1.1))
    l, r = -w / 2.0, w / 2.0
    a = (x + l, y); b = (x + r, y)
    at, bt = (tx + l, ty + neck), (tx + r, ty + neck * 0.8)
    m0, m1 = (x + l + w * 0.36, y + 1), (tx + l + w * 0.36, ty + neck * 1.15)
    n0, n1 = (x + l + w * 0.78, y + 1), (tx + l + w * 0.78, ty + neck * 1.05)
    tip = (tx + w * 0.08, ty)
    c = [SMOKY[min(k + tone, 4)] for k in range(5)]
    d.polygon([a, at, m1, m0], fill=c[2])
    d.polygon([m0, m1, n1, n0], fill=c[1])
    d.polygon([n0, n1, bt, b], fill=c[3])
    d.polygon([at, tip, m1], fill=c[1])
    d.polygon([m1, tip, n1], fill=c[0])
    d.polygon([n1, tip, bt], fill=c[2])
    d.line([m0, m1], fill=c[0])
    if h > 14:                                             # smoke in it, and a glint
        d.line((x + lean * 0.35 + 1, y - h * 0.35, x + lean * 0.5 + 1, y - h * 0.5), fill=c[2])
        d.point((int(tx + l + w * 0.36), int(ty + neck * 1.5)), fill=(255, 250, 232, 255))


def cluster(seed, w, h, many):
    """Crystals grown up out of the floor: no two of a height, leaning away from one another, broken stone heaped on their
    roots and thinning out into the earth round them. No slab under them and no line round their foot."""
    rnd = random.Random(seed)
    im = Image.new("RGBA", (w, h + 4))
    d = ImageDraw.Draw(im)
    foot = h - 6
    each = []
    for k in range(many):
        t = (k + rnd.uniform(0.25, 0.75)) / many * 2 - 1
        tall = (1.0 - abs(t - rnd.uniform(-0.1, 0.35)) * 0.6) * (h - 11) * rnd.uniform(0.55, 1.0)
        if k == many // 2:
            tall = h - 11.0
        each.append((max(tall, 6), w / 2 + t * (w * 0.30), rnd.choice([5, 6, 7, 8]) if many > 2 else 5, t * tall * 0.42 + rnd.uniform(-1.5, 1.5)))
    for tall, x, wide, lean in sorted(each, key=lambda e: -e[0]):
        shaft(d, x, foot + rnd.randint(-2, 1), wide, tall, lean, 1 if tall < h * 0.4 else 0)
    im = outlined(im)
    out = Image.new("RGBA", (im.width + 14, im.height + 4))
    out.alpha_composite(im, (7, 0))
    rubble(out, rnd, out.width / 2.0, foot + 2, out.width * 0.46, 4 + many * 3)
    return out


def rubble(im, rnd, cx, cy, half, many):
    """Broken stone round the foot of something, thickest at its middle: each bit two or three tones, no line round it."""
    d = ImageDraw.Draw(im)
    bits = []
    for _ in range(many):
        t = max(-1.0, min(1.0, rnd.gauss(0, 0.48)))
        bits.append((cy + rnd.uniform(-2, 4.5) * (1 - abs(t) * 0.5), cx + t * half, rnd.choice([2, 2, 3, 3, 4]) if abs(t) < 0.6 else rnd.choice([1, 2])))
    for y, x, s in sorted(bits):
        x, y = int(x), min(int(y), im.height - 2)
        if s == 1:
            d.point((x, y), fill=FLOOR[1])
            continue
        d.polygon([(x - s + 1, y), (x - s // 2, y - s + 1), (x + s // 2, y - s + 1), (x + s - 1, y)], fill=FLOOR[1])
        d.line((x - s // 2, y - s + 1, x + s // 2 - 1, y - s + 1), fill=FLOOR[0])
        d.line((x - s + 2, y, x + s - 1, y), fill=FLOOR[2])


def shards(seed):
    rnd = random.Random(seed)
    im = Image.new("RGBA", (26, 14))
    d = ImageDraw.Draw(im)
    for _ in range(6):
        x, y, s = rnd.randint(3, 20), rnd.randint(3, 10), rnd.randint(2, 4)
        way = rnd.choice([-1, 1])
        d.line((x, y + 1, x + s * way, y - 0), fill=SMOKY[3])
        d.line((x, y, x + s * way, y - 1), fill=SMOKY[1])
        im.putpixel((x, y), SMOKY[0])
        im.putpixel((min(max(x + 1, 0), 25), y + 2), (40, 32, 36, 160))
    return im


def ice_fall(seed, w=60, h=64):
    """Water frozen as it ran down the back wall: one swollen curtain, not bars. Its folds wander and join, it thins to
    nothing at its top, hangs in teeth where it never reached the floor, and has run out over the floor where it did."""
    rnd = random.Random(seed)
    im = Image.new("RGBA", (w, h))
    px = im.load()
    waves = [(rnd.uniform(0.10, 0.62), rnd.uniform(0, 6.28), rnd.uniform(0.5, 1.0), rnd.uniform(-0.05, 0.05)) for _ in range(5)]
    swell = lambda x, y: sum(m * math.sin(f * x + o + lean * y + 0.5 * math.sin(y * 0.09 + o)) for f, o, m, lean in waves)
    teeth = [(rnd.uniform(8, w - 8), rnd.uniform(5, 9), rnd.uniform(14, 26)) for _ in range(2)]
    for y in range(h):
        for x in range(w):
            side = min(x, w - 1 - x) / 11.0                    # ragged at both sides
            top = 9 + 7 * math.sin(x * 0.17 + waves[0][1]) + 4 * math.sin(x * 0.41 + waves[1][1])
            a = min(1.0, side + 0.22 * swell(x, y)) * min(1.0, max(0.0, (y - top) / 16.0))
            foot = h - 3 + 2.0 * math.sin(x * 0.3 + waves[2][1]) - max(0.0, 1 - side) * 5
            for tx, half, up in teeth:                       # a gap under it, with the ice hanging down in points
                if abs(x - tx) < half:
                    foot = min(foot, h - up + abs(((x - tx) * 1.0) % 5 - 2.5) * 3.2 + (abs(x - tx) / half) * up * 0.7)
            if y > foot or a < 0.34 + BAYER[(y % 4) * 4 + x % 4] / 16.0 * 0.12:
                continue
            turn = swell(x + 1, y) - swell(x - 1, y) + (BAYER[(y % 4) * 4 + x % 4] / 16.0 - 0.5) * 0.25
            c = ICE[0] if turn > 1.15 else (ICE[1] if turn > 0.0 else (ICE[2] if turn > -1.25 else ICE[3]))
            if y > foot - 2:
                c = ICE[0] if turn > 0 else ICE[2]
            px[x, y] = c[:3] + (int(min(a, 0.9) * 255),)
    return im


def ice_block(stage, w=34, h=34):
    """A hump of clear ice on the floor with something dark in it; chipped once, chipped twice."""
    rnd = random.Random(40)
    im = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(im)
    out = [(3, 30), (2, 19), (7, 9), (14, 3), (22, 5), (29, 13), (32, 24), (30, 31), (17, 33)]
    if stage == 1:
        out = [(3, 30), (2, 19), (7, 12), (12, 11), (15, 6), (22, 7), (29, 15), (32, 24), (30, 31), (17, 33)]
    if stage == 2:
        out = [(3, 30), (3, 23), (8, 17), (13, 19), (17, 14), (23, 16), (26, 22), (32, 25), (30, 31), (17, 33)]
    d.polygon(out, fill=ICE[2])
    mask = Image.new("L", im.size); ImageDraw.Draw(mask).polygon(out, fill=255)
    inside = Image.new("RGBA", im.size); e = ImageDraw.Draw(inside)
    e.polygon([(3, 30), (2, 19), (7, 9), (14, 3), (15, 14), (10, 24)], fill=ICE[1])
    e.polygon([(14, 3), (22, 5), (20, 15), (15, 14)], fill=ICE[0])
    e.polygon([(29, 13), (32, 24), (30, 31), (22, 28)], fill=ICE[3])
    e.polygon([(9, 28), (8, 23), (13, 21), (16, 17), (21, 20), (25, 23), (23, 29), (15, 30)], fill=ICE[3])      # what is frozen in it
    e.polygon([(11, 27), (11, 24), (15, 23), (17, 20), (20, 23), (22, 26), (19, 28)], fill=(84, 92, 104, 255))
    e.line((12, 26, 15, 24, 17, 22), fill=(132, 124, 116, 255)); e.line((17, 27, 21, 26), fill=ICE[4])
    for a in ((8, 12, 12, 20), (24, 8, 21, 14), (26, 20, 22, 25)):
        e.line(a, fill=ICE[0])
    if stage:
        e.line((9, 18, 17, 20, 21, 17, 28, 21), fill=ICE[0]); e.line((17, 20, 16, 27), fill=ICE[0])
    im.paste(inside, (0, 0), Image.composite(mask, Image.new("L", im.size), inside.getchannel("A")))
    im = outlined(im)
    px = im.load()
    for y in range(im.height):                                # its own dark ink is blue, not black
        for x in range(im.width):
            if px[x, y][3] and max(px[x, y][:3]) < 45:
                px[x, y] = ICE[4]
    d = ImageDraw.Draw(im)
    for _ in range((0, 6, 12)[stage]):
        x, y = rnd.randint(1, im.width - 4), im.height - rnd.randint(2, 6)
        d.line((x, y, x + rnd.randint(1, 2), y), fill=ICE[1]); d.point((x + 1, y + 1), fill=ICE[3])
    return im


def ice_floor():
    """A skin of ice on the floor, ragged at its edge."""
    rnd = random.Random(8)
    im = Image.new("RGBA", (150, 84))
    px = im.load()
    waves = [(rnd.uniform(2, 7), rnd.uniform(0, 6.28), rnd.uniform(0.02, 0.07)) for _ in range(6)]
    for y in range(84):
        for x in range(150):
            a = math.atan2(y - 42, x - 75)
            r = math.hypot((x - 75) / 73.0, (y - 42) / 40.0) + sum(m * math.sin(f * a + o) for f, o, m in [(int(w[0]), w[1], w[2]) for w in waves])
            v = 0.90 - r + 0.030 * math.sin(11 * a + 1.0) + 0.022 * math.sin(23 * a + 2.2) + 0.012 * math.sin(41 * a)
            if v > 0:
                deep = math.sin(x * 0.09 + y * 0.05) + math.sin(y * 0.21 - x * 0.04) + rnd.uniform(-0.25, 0.25)
                c = ICE[1] if deep > 1.35 else (ICE[3] if deep < -1.2 else ICE[2])
                px[x, y] = c[:3] + (165,)
    full = [[px[x, y][3] > 0 for x in range(150)] for y in range(84)]
    here = lambda x, y: 0 <= x < 150 and 0 <= y < 84 and full[y][x]
    for y in range(84):                                       # its own edge: a pale lip at the back, a dark one at the front
        for x in range(150):
            if not here(x, y):
                continue
            if not here(x, y + 1):
                px[x, y] = ICE[4][:3] + (215,)
            elif not here(x, y - 1) or not here(x - 1, y) or not here(x + 1, y):
                px[x, y] = ICE[0][:3] + (225,)
            elif not here(x, y + 2):
                px[x, y] = ICE[1][:3] + (225,)
            elif not here(x, y - 2) and (x * 7 + y) % 5 < 3:
                px[x, y] = ICE[1][:3] + (200,)
    d = ImageDraw.Draw(im)
    for _ in range(5):                                        # cracks in it
        x, y, way = rnd.uniform(35, 115), rnd.uniform(22, 62), rnd.uniform(0, 6.28)
        for n in range(rnd.randint(2, 4)):
            nx, ny = x + math.cos(way) * rnd.uniform(4, 10), y + math.sin(way) * rnd.uniform(2, 5)
            if px[min(max(int(nx), 0), 149), min(max(int(ny), 0), 83)][3] > 120:
                d.line((x, y, nx, ny), fill=ICE[0][:3] + (170,))
            x, y, way = nx, ny, way + rnd.uniform(-0.9, 0.9)
    return im


def caps(seed):
    """Little pale mushrooms that shine of their own: they grow where nobody has been."""
    rnd = random.Random(seed)
    im = Image.new("RGBA", (24, 18))
    d = ImageDraw.Draw(im)
    for x, tall in sorted(((rnd.randint(5, 18), rnd.randint(4, 10)) for _ in range(5)), key=lambda e: -e[1]):
        y = 15 - rnd.randint(0, 1)
        d.line((x, y, x, y - tall), fill=GLOOM[2]); d.point((x, y), fill=GLOOM[3])
        s = 3 if tall > 7 else 2
        d.pieslice((x - s, y - tall - s, x + s, y - tall + s), 180, 360, fill=GLOOM[1])
        d.line((x - s + 1, y - tall - s + 1, x, y - tall - s + 1), fill=GLOOM[0]); d.line((x - s, y - tall, x + s, y - tall), fill=GLOOM[2])
    im = outlined(im)
    rubble(im, rnd, im.width / 2, im.height - 4, 9, 7)
    return im


def crate():
    """A keepers' box, its lid nailed down."""
    im = Image.new("RGBA", (28, 26))
    d = ImageDraw.Draw(im)
    d.rectangle((1, 1, 26, 10), fill=WOOD[1]); d.rectangle((1, 11, 26, 24), fill=WOOD[2])
    for y in (4, 7):
        d.line((1, y, 26, y), fill=WOOD[2])
    d.line((1, 1, 26, 1), fill=WOOD[0]); d.line((1, 11, 26, 11), fill=WOOD[1])
    for y in (15, 20):
        d.line((1, y, 26, y), fill=WOOD[3])
    for x in (1, 23):
        d.rectangle((x, 11, x + 3, 24), fill=WOOD[1]); d.line((x + 3, 12, x + 3, 24), fill=WOOD[3])
        d.point([(x + 1, 13), (x + 1, 22)], fill=IRON[0])
    d.line((2, 9, 14, 9), fill=WOOD[3])
    return outlined(im)


def jars():
    """Two clay jars with cloth tied over them, and one that has fallen over."""
    im = Image.new("RGBA", (34, 24))
    d = ImageDraw.Draw(im)
    for x, w, y in ((2, 11, 3), (14, 9, 7)):
        d.ellipse((x, y + 4, x + w, 21), fill=CLAY[1]); d.ellipse((x + 1, y + 6, x + w // 2, 18), fill=CLAY[0])
        d.pieslice((x, y + 4, x + w, 21), 20, 120, fill=CLAY[2])
        d.rectangle((x + 2, y + 1, x + w - 2, y + 4), fill=SACK[1]); d.line((x + 2, y + 1, x + w - 3, y + 1), fill=SACK[0]); d.line((x + 2, y + 4, x + w - 2, y + 4), fill=CORD[1])
    d.ellipse((23, 13, 32, 21), fill=CLAY[1]); d.ellipse((24, 14, 28, 18), fill=CLAY[0]); d.ellipse((29, 14, 32, 20), fill=DARK[1])
    return outlined(im)


def droppings():
    """What bats leave under where they hang: pale spatter, thickest in the middle."""
    rnd = random.Random(3)
    im = Image.new("RGBA", (66, 34))
    d = ImageDraw.Draw(im)
    for _ in range(150):
        x, y = 33 + rnd.gauss(0, 12), 17 + rnd.gauss(0, 6)
        c = rnd.choice([(150, 144, 130, 150), (116, 108, 100, 170), (84, 76, 74, 190), (170, 164, 148, 130)])
        s = rnd.choice([0, 0, 1, 2])
        d.line((x, y, x + s, y), fill=c)
    return im


def hung(k):
    """A bat asleep: hung by its feet, its wings folded round it."""
    im = Image.new("RGBA", (9, 13))
    d = ImageDraw.Draw(im)
    a, b, c = (74, 62, 78, 255), (52, 44, 60, 255), (98, 82, 98, 255)
    d.line((3, 0, 3, 1), fill=b); d.line((5, 0, 5, 1), fill=b)
    d.polygon([(2, 2), (6, 2), (7, 7), (4, 11), (1, 7)], fill=a)
    d.line((4, 2, 4, 9), fill=b); d.line((2, 3, 2, 7), fill=c)
    d.rectangle((3, 9, 5, 11), fill=b); d.point([(3, 11), (5, 11)], fill=c)
    return outlined(im if k == 0 else im.transpose(Image.FLIP_LEFT_RIGHT))


def fire(k):
    """The approved camp fire's flames alone, frame k: what is bright and warm in it, above its logs."""
    b = json.load(open(os.path.join(ART, "folk/new/folk.json")))["actors"]["camp_fire"]["strips"]["burn"]["box"]
    src = Image.open(os.path.join(ART, "folk/new/folk.png")).convert("RGBA").crop((b[0] + 64 * k, b[1], b[0] + 64 * k + 64, b[1] + 64))
    px = src.load()
    out = Image.new("RGBA", (64, 64))
    o = out.load()
    for y in range(0, 41):
        for x in range(64):
            r, g, bl, a = px[x, y]
            if a > 0 and r > 190 and g > 70 and r - bl > 70:
                o[x, y] = px[x, y]
    return out


def stone():
    """The beacon's foot: the approved waystone from its band down, the carving smoothed off it, and a flat top."""
    q = json.load(open(os.path.join(ART, "highlands/painted/painted.json")))["objects"]["waystone"]["rect"]
    src = Image.open(os.path.join(ART, "highlands/painted/objects.png")).convert("RGBA").crop((q[0], q[1], q[0] + q[2], q[1] + q[3]))
    px = src.load()
    rnd = random.Random(7)
    for y in range(20, 42):                                # the carved ring: laid over with the stone beside it
        for x in range(19, 40):
            if math.hypot(x - 29.5, y - 30.0) < 10.5:
                near = px[15 + (x * 3 + y) % 3, 22 + (y * 2 + x) % 14] if x < 29 else px[41, 24 + (y + x) % 10]
                base = (112, 122, 132) if x + (y - 30) * 0.3 < 30 else (92, 101, 112)
                grain = rnd.choice([0, 0, 0, 0, 6, -7])
                px[x, y] = tuple(max(0, c + grain) for c in base) + (255,)
                if (x * 5 + y * 11) % 37 == 0:
                    px[x, y] = near if near[3] else px[x, y]
    out = Image.new("RGBA", (55, 60))
    out.alpha_composite(src.crop((0, 21, 55, 75)), (0, 6))
    d = ImageDraw.Draw(out)
    d.ellipse((9, 1, 45, 13), fill=(20, 20, 28, 255))       # its flat top, a hand wider than the drum
    d.rectangle((10, 6, 44, 10), fill=(92, 102, 110, 255))
    d.line((9, 7, 9, 10), fill=(20, 20, 28, 255)); d.line((45, 7, 45, 10), fill=(20, 20, 28, 255))
    d.ellipse((10, 4, 44, 14), fill=(92, 102, 110, 255))
    d.line((11, 9, 11, 10), fill=(131, 142, 148, 255))
    d.ellipse((10, 2, 44, 11), fill=(131, 142, 148, 255))
    d.arc((10, 2, 44, 11), 150, 300, fill=(162, 172, 176, 255))
    for x, y in ((14, 8), (15, 9), (16, 9), (37, 4), (38, 5), (40, 11), (39, 12), (22, 13), (23, 13)):
        out.putpixel((x, y), (133, 130, 52, 255))
    return out


def basket(lit):
    """The iron basket on it: flat straps bent up and out, a hoop at the top and one half way."""
    im = Image.new("RGBA", (40, 26))
    d = ImageDraw.Draw(im)
    top, low = 5, 22
    d.ellipse((3, top - 4, 36, top + 5), fill=IRON[3])      # its far side, looked into
    d.ellipse((5, top - 3, 34, top + 4), fill=(24, 20, 26, 255))
    d.polygon([(4, top), (35, top), (28, low), (11, low)], fill=(30, 26, 32, 255))
    if lit:
        d.polygon([(8, top + 2), (31, top + 2), (26, low - 2), (13, low - 2)], fill=(150, 62, 30, 255))
        d.polygon([(11, top + 3), (28, top + 3), (24, low - 5), (15, low - 5)], fill=(238, 142, 46, 255))
        d.polygon([(14, top + 3), (25, top + 3), (22, low - 9), (17, low - 9)], fill=(255, 214, 116, 255))
    else:                                                  # old ash heaped in it, and burnt ends
        d.ellipse((7, top - 3, 32, top + 5), fill=ASH[2])
        d.ellipse((10, top - 3, 28, top + 3), fill=ASH[1])
        d.line((12, top - 1, 20, top - 2), fill=ASH[0])
        d.line((9, top + 1, 17, top - 4), fill=ASH[3], width=2)
        d.line((30, top + 1, 23, top - 4), fill=ASH[3], width=2)
        d.point([(17, top - 4), (23, top - 4), (25, top + 1), (14, top + 2)], fill=ASH[0])
    for k in range(6):                                     # the straps
        t = k / 5.0
        xt, xl = 4 + t * 31, 12 + t * 15
        d.line((xt, top + (3 if 0 < k < 5 else 0), xl, low), fill=IRON[1] if k < 3 else IRON[2], width=2)
        d.line((xt, top + (3 if 0 < k < 5 else 0), xl, low), fill=IRON[0] if k < 2 else IRON[1])
    d.arc((3, top - 4, 36, top + 5), 0, 180, fill=IRON[1], width=2)
    d.arc((3, top - 4, 36, top + 5), 60, 170, fill=IRON[0])
    d.arc((8, top + 5, 31, top + 12), 10, 170, fill=IRON[1])
    d.rectangle((10, low, 29, low + 2), fill=IRON[2]); d.line((10, low, 22, low), fill=IRON[0])
    return outlined(im)


def beacon(lit):
    im = Image.new("RGBA", (55, 80))
    im.alpha_composite(stone(), (0, 20))
    im.alpha_composite(basket(lit), (6, 2))
    return im


def pack(empty=False):
    """A traveller's pack, fallen on its side in the grass, its blanket rolled on top; and the same turned out."""
    im = Image.new("RGBA", (34, 24))
    d = ImageDraw.Draw(im)
    d.polygon([(5, 20), (3, 13), (6, 7), (15, 5), (24, 6), (28, 11), (27, 19), (20, 22), (10, 22)], fill=HIDE[1])
    d.polygon([(6, 8), (15, 5), (24, 6), (27, 9), (16, 9), (7, 12)], fill=HIDE[0])
    d.polygon([(4, 17), (12, 19), (27, 17), (27, 19), (20, 22), (10, 22), (5, 20)], fill=HIDE[2])
    d.rectangle((9, 12, 15, 18), fill=HIDE[2]); d.rectangle((9, 12, 15, 14), fill=HIDE[0]); d.point((12, 15), fill=IRON[0])   # its pocket and buckle
    d.line((8, 6, 7, 20), fill=CORD[1]); d.line((18, 5, 18, 21), fill=CORD[1])                                                  # the straps round it
    d.point([(8, 7), (18, 7), (18, 12)], fill=CORD[0])
    if empty:
        d.polygon([(22, 7), (28, 11), (27, 18), (22, 19)], fill=INK)
        d.polygon([(27, 17), (32, 20), (30, 22), (23, 22), (22, 19)], fill=HIDE[0])
        d.rectangle((24, 11, 26, 15), fill=HIDE[3])
    else:
        d.polygon([(22, 6), (28, 11), (27, 18), (21, 18)], fill=HIDE[2]); d.line((22, 6, 21, 18), fill=HIDE[3])
        d.point([(24, 12), (24, 13)], fill=IRON[0])
    for x in range(5, 21):                                                     # the roll of blanket along its top
        for y in range(1, 7):
            d.point((x, y), fill=((132, 142, 118, 255), (112, 124, 102, 255), (92, 102, 86, 255))[min(2, abs(y - 2) // 2 + (y > 3))])
    d.ellipse((18, 1, 23, 6), fill=(112, 124, 102, 255)); d.arc((19, 2, 22, 5), 0, 300, fill=(70, 78, 68, 255))
    d.line((9, 1, 9, 6), fill=CORD[1]); d.line((15, 1, 15, 6), fill=CORD[1])
    return outlined(im)


def carcass():
    """The approved goat dead on its side, its back to the rocks: the body sunk flat, the legs out along the grass, all one
    way, the neck stretched and the head down on the ground with its eye shut."""
    q = json.load(open(os.path.join(ART, "foes/painted_wild.json")))["actors"]["goat"]["strips"]["idle"]["box"]
    src = Image.open(os.path.join(ART, "foes/painted_wild.png")).convert("RGBA").crop((q[0], q[1], q[0] + 67, q[1] + q[3]))
    for x in range(67):
        for y in range(28, 40):
            if src.getpixel((x, y))[0] > 100 and 46 < x < 60 and y > 30:
                src.putpixel((x, y), (24, 22, 24, 255))
    im = Image.new("RGBA", (92, 48))
    legs = src.crop((0, 57, 50, 71))
    for k in range(legs.height):                               # each row of the legs further along the ground
        row = legs.crop((0, k, 50, k + 1))
        for n in range(2):
            im.alpha_composite(row, (3 + int(k * 1.5) + n, 25 + int(k * 0.85)))
    body = src.crop((0, 33, 50, 59)).resize((52, 18), Image.NEAREST)
    im.alpha_composite(body, (6, 9))
    mask = Image.new("L", src.size)
    ImageDraw.Draw(mask).polygon([(22, 16), (57, 16), (63, 34), (63, 40), (58, 48), (50, 46), (44, 38), (40, 32), (44, 28), (40, 22), (22, 22)], fill=255)
    head = Image.new("RGBA", src.size); head.paste(src, (0, 0), mask)
    big = head.resize((67 * 8, src.height * 8), Image.NEAREST).rotate(-28, Image.NEAREST, center=(48 * 8, 34 * 8)).resize((67, src.height), Image.NEAREST)
    im.alpha_composite(big.crop((0, 8, 67, 56)), (10, 0))
    return im


CROWS = {
    "crow_0": ["..............", ".........###..", "........#+##o.", "........####..", ".....######...", "..#########...", "###-+#####....", "...######.....", ".....#..#.....", ".....#..#....."],
    "crow_1": ["..............", "..............", "..............", ".....####.....", "..########....", "###-+######...", "...#######+#..", ".....#..###o..", ".....#..#..o..", ".....#..#....."],
    "crow_2": ["##........##..", ".###....###...", "..+###.###....", "...+#####.##..", "....########o.", "..########....", ".###..........", "..............", "..............", ".............."],
    "crow_3": ["..............", "..............", "..........##..", "...##########o", ".##########...", "##..####+.....", "...###........", "..##..........", "..............", ".............."],
}


def crow(name):
    """A crow, small: it stands, it pecks, its wings are up, its wings are down."""
    ink = {"#": (34, 34, 46, 255), "+": (74, 78, 100, 255), "-": (52, 54, 72, 255), "o": (126, 120, 112, 255)}
    im = Image.new("RGBA", (16, 12))
    for y, row in enumerate(CROWS[name]):
        for x, c in enumerate(row):
            if c in ink:
                im.putpixel((x + 1, y + 1), ink[c])
    return im


def sack():
    im = Image.new("RGBA", (16, 18))
    d = ImageDraw.Draw(im)
    d.polygon([(2, 14), (1, 10), (4, 6), (11, 6), (14, 10), (13, 15), (9, 17), (5, 17)], fill=SACK[1])
    d.polygon([(2, 10), (5, 6), (10, 6), (9, 9), (5, 11)], fill=SACK[0])
    d.polygon([(4, 14), (13, 12), (13, 15), (9, 17), (5, 17)], fill=SACK[2])
    d.polygon([(5, 5), (4, 1), (7, 2), (10, 0), (11, 5)], fill=SACK[1]); d.line((4, 1, 7, 2), fill=SACK[0])
    d.line((5, 5, 11, 5), fill=CORD[1]); d.point([(5, 5), (8, 5)], fill=CORD[0])
    d.point([(7, 11), (8, 14)], fill=SACK[3])
    return outlined(im)


def stones(k):
    """What came down off the face and shuts the goat in: the approved boulders, split through."""
    name = ("boulder_c", "boulder_b", "boulder_c")[k]
    q = json.load(open(os.path.join(ART, "highlands/painted/painted.json")))["objects"][name]["rect"]
    src = Image.open(os.path.join(ART, "highlands/painted/objects.png")).convert("RGBA").crop((q[0], q[1], q[0] + q[2], q[1] + q[3]))
    if k == 2:
        src = src.transpose(Image.FLIP_LEFT_RIGHT)
    rnd = random.Random(31 + k)
    im = Image.new("RGBA", (src.width + 8, src.height + 3))
    im.paste(src, (4, 0))
    px = im.load()
    for start in ((0.42, 0.10), (0.66, 0.34)):                # the splits in it: dark, their far lip lit
        x, y = 4 + src.width * start[0], src.height * start[1]
        for n in range(int(src.height * 0.62)):
            y += 1
            x += rnd.choice([-1, 0, 0, 1])
            i, j = int(x), int(y)
            if 0 < i < im.width - 1 and j < im.height and px[i, j][3] and px[i + 1, j][3] and px[i - 1, j][3]:
                px[i, j] = (28, 28, 36, 255)
                if n % 3 and px[i + 1, j][0] > 60:
                    px[i + 1, j] = ROCK[0]
    return im


def main():
    pieces, order = {}, []

    def put(name, im, foot):
        order.append((name, im, foot))

    for k in range(3):
        put("crack_%d" % k, crack(CRACKS[k], warm=False), (20, 56))
        put("seam_%d" % k, seam(CRACKS[k]), (20, 56))
    put("glow", soft(56, 60, (255, 222, 160), 0.36), (28, 40))
    put("spill", soft(84, 34, (255, 226, 168), 0.26), (42, 13))
    put("halo", soft(150, 110, (255, 226, 170), 0.24), (75, 55))
    put("fire_halo", soft(150, 130, (255, 176, 92), 0.30), (75, 65))
    for k, (w, h, n) in enumerate(((46, 48, 6), (38, 38, 5), (28, 26, 3), (18, 18, 2))):
        im = cluster(5 + k * 3, w, h, n)
        put("crystals_%d" % k, im, (im.width // 2, im.height - 6))
    for k in range(2):
        put("shards_%d" % k, shards(3 + k), (13, 8))
    for name, lit in (("beacon", False), ("beacon_lit", True)):
        put(name, beacon(lit), (27, 79))
    for k in range(8):
        put("flame_%d" % k, fire(k).crop((12, 0, 52, 42)), (20, 40))
    for k in range(2):
        put("ice_fall_%d" % k, ice_fall(4 + k * 5), (30, 60))
        im = caps(6 + k)
        put("caps_%d" % k, im, (im.width // 2, im.height - 3))
        put("hung_%d" % k, hung(k), (5, 0))
    for k in range(3):
        im = ice_block(k)
        put("ice_block_%d" % k, im, (im.width // 2, im.height - 2))
    put("ice_floor", ice_floor(), (75, 42))
    put("droppings", droppings(), (33, 17))
    im = crate()
    put("crate", im, (im.width // 2, im.height - 1))
    im = jars()
    put("jars", im, (im.width // 2, im.height - 2))
    put("mist", soft(60, 46, (206, 226, 238), 0.20), (30, 23))
    put("cold_halo", soft(150, 110, (176, 214, 240), 0.20), (75, 55))
    put("cap_halo", soft(80, 60, (176, 226, 208), 0.20), (40, 30))
    put("pack", pack(), (17, 23))
    put("sack", sack(), (9, 18))
    im = carcass()
    put("carcass", im, (34, 30))
    for name in CROWS:
        put(name, crow(name), (8, 11))
    put("pack_open", pack(True), (17, 23))
    for k in range(3):
        im = stones(k)
        put("stones_%d" % k, im, (im.width // 2, im.height - 2))

    W, x, y, row = 512, 1, 1, 0
    where = {}
    for name, im, _ in order:
        if x + im.width + 1 > W:
            x, y, row = 1, y + row + 1, 0
        where[name] = (x, y)
        x += im.width + 1
        row = max(row, im.height)
    sheet = Image.new("RGBA", (W, y + row + 1))
    for name, im, foot in order:
        sheet.paste(im, where[name])
        pieces[name] = {"box": [where[name][0], where[name][1], im.width, im.height], "foot": list(foot)}
    out = os.path.join(ART, "fill")
    os.makedirs(out, exist_ok=True)
    sheet.save(os.path.join(out, "fill.png"))
    json.dump({"note": "STAND-INS (tools/new_art/make_fill.py)", "pieces": pieces}, open(os.path.join(out, "fill.json"), "w"), indent=1)
    if "--preview" in sys.argv:
        f = sys.argv[sys.argv.index("--preview") + 1]
        bg = Image.new("RGBA", sheet.size, (88, 104, 60, 255))
        bg.alpha_composite(sheet)
        bg.resize((bg.width * 3, bg.height * 3), Image.NEAREST).save(f)


if __name__ == "__main__":
    main()
