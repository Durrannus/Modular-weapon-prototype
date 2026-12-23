#!/usr/bin/env python3
"""The Forge Sparks' and the ember fall's STAND-IN pictures (Claude's, 23 December 2026; PixelLab is back on 3 January
2027). Everything here is made to be drawn again properly: it is on the Bible's "needs proper art" list.
  - nest: the split stones a Forge Spark lies in on its pocket's floor, lit from inside; and the same gone cold;
  - spark: the Forge Spark itself, four frames (its points a little longer and shorter: a slow glint, not a flame);
  - seep: its light coming up through the rock over a pocket nobody has opened, soft and dithered to nothing;
  - ember: a forge ember lying on the moor, four frames of its cracks brighter and darker; ash: the singed grass under it;
    fall: the ember on its way down, three frames;
  - halo_ember, halo_spark: the warm light close round each, on the ground;
  - art/items/forge_spark_icon.png and the small pictures of it (art/items/sparks_small.png and .json).

The rock's colours are read off the painted land's own dug floor and rock (art/highlands/painted); the light is the
lantern's gold, never the legendary orange. Writes art/fx/sparks.png and sparks.json ({"pieces": {name: {"box": [x, y,
w, h] of one frame, "frames", "foot": [x, y]}}}). Run it from the repo's top, then Godot's --import, then
tools/shrink_png.py art/fx art/items.
    python3 tools/new_art/make_sparks.py [--preview FILE]
"""
import json, math, os, sys
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
from make_watchpost import h2  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
INK = (17, 17, 24)
ROCK = [(38, 40, 50), (54, 57, 68), (72, 75, 86), (92, 95, 104), (116, 118, 124)]
GOLD = [(96, 62, 34), (150, 104, 52), (206, 158, 82), (240, 206, 126), (253, 240, 196), (255, 254, 244)]
COAL = [(24, 18, 24), (46, 30, 34), (84, 40, 36), (150, 62, 40), (214, 112, 54), (246, 184, 96), (255, 232, 170)]
BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def stone(im, cx, cy, rx, ry, seed, lit, to):
    """One split stone: a lump with flat faces, lighter on top, its side toward the spark (`to`) lit by it."""
    px = im.load()
    n = 7
    pts = []
    for k in range(n):
        a = 2 * math.pi * (k + 0.35 * h2(seed, k, 1)) / n
        r = 0.82 + 0.26 * h2(seed, k, 2)
        pts.append((cx + math.cos(a) * rx * r, cy + math.sin(a) * ry * r))
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    mp = m.load()
    x0, x1 = int(cx - rx - 2), int(cx + rx + 3)
    y0, y1 = int(cy - ry - 2), int(cy + ry + 3)
    for y in range(max(y0, 0), min(y1, im.height)):
        for x in range(max(x0, 0), min(x1, im.width)):
            if not mp[x, y]:
                continue
            v = (y - cy) / ry
            u = (x - cx) / rx
            tone = 2.2 - 1.5 * v + 0.5 * (h2(x // 2, y // 2, seed) - 0.5)
            if (u * 0.8 + v * 0.45 + 0.18) > 0.35:
                tone -= 0.9                                # (the face turned away from the sky)
            c = ROCK[max(0, min(4, int(round(tone))))]
            if lit:
                dx, dy = to[0] - x, to[1] - y
                d = math.hypot(dx, dy * 1.5)
                facing = (dx * (x - cx) / rx + dy * (y - cy) / ry) / max(math.hypot(dx, dy), 1)
                g = max(0.0, 1.0 - d / 15.0) * (0.45 + 0.75 * max(0.0, facing))
                g = int(g * 4 + (BAYER[(x % 4) + (y % 4) * 4] + 0.5) / 16.0) / 4.0
                gold = GOLD[2] if g < 0.6 else GOLD[3]
                k = min(0.85, g * 0.8)
                c = tuple(int(a + (b - a) * k) for a, b in zip(c, gold))
            px[x, y] = c + (255,)


def nest(lit):
    w, h = 40, 28
    im = new(w, h)
    to = (20, 15)
    # the hollow they lie in: scorched dust, uneven at its edge, fading out
    px = im.load()
    for y in range(h):
        for x in range(w):
            u, v = (x - 19.5) / 19.0, (y - 17.0) / 10.5
            r = math.hypot(u, v) + (h2(x // 3, y // 2, 7) - 0.5) * 0.22
            if r < 1.0:
                a = min(1.0, (1.0 - r) * 2.2)
                if a * 16 > BAYER[(x % 4) + (y % 4) * 4]:
                    c = (30, 27, 34) if r > 0.5 else (40, 33, 36)
                    if lit and r < 0.62:
                        g = (0.62 - r) * 1.1
                        c = tuple(int(a_ + (b_ - a_) * min(0.8, g + 0.12)) for a_, b_ in zip(c, GOLD[1] if r > 0.3 else GOLD[2]))
                    px[x, y] = c + (int(150 + 80 * a) if r > 0.55 else 255,)
    ring = new(w, h)
    # back stones first, then the sides, then the front ones that stand before the spark
    for k, (cx, cy, rx, ry) in enumerate([(13, 9.5, 5.2, 4.4), (22, 7.6, 5.6, 4.6), (30, 10.5, 4.6, 4.2), (6.5, 15.5, 4.6, 4.2), (34.4, 17, 3.8, 3.8),
                                          (11, 21.8, 5.0, 3.9), (29, 22.6, 5.4, 3.8), (20.5, 24.2, 3.4, 2.6)]):
        one = new(w, h)
        stone(one, cx, cy, rx, ry, 40 + k, lit, to)
        op = one.load()
        for y in range(h):                                  # its own dark edge
            for x in range(w):
                if op[x, y][3] == 0 and any(0 <= x + i < w and 0 <= y + j < h and op[x + i, y + j][3] == 255 and op[x + i, y + j][:3] != INK for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    op[x, y] = INK + (254,)
        ring.alpha_composite(one)
    im.alpha_composite(ring)
    return im


def spark(k):
    """Four points of light round a white-hot middle. Its long points breathe by a pixel."""
    w, h = 17, 21
    im = new(w, h)
    px = im.load()
    cx, cy = 8, 10
    up = [8, 9, 8, 7][k]
    side = [5, 5, 6, 5][k]
    for y in range(h):
        for x in range(w):
            u, v = abs(x - cx), abs(y - cy)
            # an astroid: thin points, a full middle
            a = (u / (side + 0.6)) ** 0.62 + (v / (up + 0.6)) ** 0.62
            if a < 0.50:
                c = GOLD[5]
            elif a < 0.72:
                c = GOLD[4]
            elif a < 0.90:
                c = GOLD[3]
            elif a < 1.02:
                c = GOLD[2]
            else:
                continue
            px[x, y] = c + (255,)
    if k in (1, 2):
        for x, y in ((cx - 3, cy - 3), (cx + 3, cy + 2)):
            px[x, y] = GOLD[3] + (255,)
    ref = im.copy().load()
    for y in range(h):
        for x in range(w):
            if ref[x, y][3] == 0 and any(0 <= x + i < w and 0 <= y + j < h and ref[x + i, y + j][3] for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = GOLD[1] + (190,)
    return im


def seep():
    """Light through rock: strongest along the cracks over the pocket, dithered away to nothing long before its edge."""
    w, h = 176, 132
    im = new(w, h)
    px = im.load()
    cx, cy = w / 2 - 0.5, h / 2 - 0.5
    cracks = []
    for n in range(5):                       # five cracks out from the pocket, each a crooked line that keeps its way
        a = 2 * math.pi * (n + 0.5 * h2(n, 3)) / 5
        x, y = cx + math.cos(a) * (7 + 6 * h2(n, 4)), cy + math.sin(a) * (5 + 4 * h2(n, 4))
        pts = [(x, y)]
        for s in range(5):
            b = a + (0.75 if (s + n) % 2 else -0.75) * (0.5 + 0.7 * h2(n, s, 9))
            x += math.cos(b) * (3.0 + 4.5 * h2(n, s, 2))
            y += math.sin(b) * (2.2 + 3.2 * h2(n, s, 2))
            pts.append((x, y))
        cracks.append(pts)
    near = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(near)
    for pts in cracks:
        d.line(pts, fill=255, width=1)
    np = near.load()
    for y in range(h):
        for x in range(w):
            r = math.hypot((x - cx) / (w * 0.48), (y - cy) / (h * 0.48))
            if r >= 1.0:
                continue
            g = (1.0 - r) ** 2.1
            n = 14
            t = (BAYER[(x % 4) + (y % 4) * 4] + 0.5) / 16.0
            step = int(g * n + t) / n
            a = step * 0.42
            c = GOLD[2]
            if np[x, y]:
                a = min(1.0, a + max(0.0, 1.0 - r * 1.9) * 0.45)
                c = GOLD[3] if r < 0.3 else GOLD[2]
            if a > 0.004:
                px[x, y] = c + (int(a * 255),)
    return im


def halo(w, h, col, most):
    """The warm light close round a small fire, on whatever it lies on: soft steps dithered away to nothing."""
    im = new(w, h)
    px = im.load()
    for y in range(h):
        for x in range(w):
            r = math.hypot((x - w / 2 + 0.5) / (w * 0.49), (y - h / 2 + 0.5) / (h * 0.49))
            if r < 1.0:
                t = (BAYER[(x % 4) + (y % 4) * 4] + 0.5) / 16.0
                a = int((1.0 - r) ** 1.7 * 12 + t) / 12 * most
                if a > 0.004:
                    px[x, y] = col + (int(a * 255),)
    return im


def ember(k):
    w, h = 13, 10
    im = new(w, h)
    px = im.load()
    glow = [0.0, 0.5, 1.0, 0.5][k]
    rows = ["....###.....", "..#######...", ".#########..", ".##########.", ".##########.", "..########..", "...#####...."]
    cracks = {(4, 1), (5, 2), (5, 3), (6, 3), (7, 2), (8, 2), (4, 4), (3, 4), (8, 4), (9, 3), (6, 5), (2, 3), (7, 5)}
    for j, r in enumerate(rows):
        for i, c in enumerate(r):
            if c != "#":
                continue
            tone = 2 if j < 2 else (1 if j < 5 else 0)
            if h2(i, j, 3) > 0.72:
                tone += 1
            col = COAL[tone]
            if (i, j) in cracks:
                col = COAL[4 if glow < 0.25 else (5 if glow < 0.75 else 6)]
            elif any((i + a, j + b) in cracks for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                col = COAL[3 if glow < 0.6 else 4] if h2(i, j, 5) > 0.35 else COAL[3]
            px[i, j + 2] = col + (255,)
    ref = im.copy().load()
    for y in range(h):
        for x in range(w):
            if ref[x, y][3] == 0 and any(0 <= x + i < w and 0 <= y + j < h and ref[x + i, y + j][3] for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = COAL[0] + (235,)
    return im


def ash():
    """The grass it came down in: singed brown in the middle, single dark blades at the edge, nothing cut off."""
    w, h = 34, 22
    im = new(w, h)
    px = im.load()
    for y in range(h):
        for x in range(w):
            u, v = (x - 16.5) / 16.0, (y - 10.5) / 10.0
            r = math.hypot(u, v) + (h2(x, y // 3, 5) - 0.5) * 0.34
            a = (1.0 - r) * 1.7
            if a <= 0 or a * 16 <= BAYER[(x % 4) + (y % 4) * 4]:
                continue
            c = (38, 31, 27) if r < 0.45 else ((58, 48, 33) if h2(x, y // 2, 8) > 0.4 else (74, 66, 40))
            px[x, y] = c + (int(110 + 110 * min(1.0, a)),)
    return im


def fall(k):
    """On its way down: a small bright coal and the few sparks it sheds above it."""
    w, h = 9, 20
    im = new(w, h)
    px = im.load()
    for (x, y, t) in [(3, 15, 4), (4, 15, 5), (5, 15, 4), (3, 16, 5), (4, 16, 6), (5, 16, 5), (3, 17, 3), (4, 17, 4), (5, 17, 3), (4, 14, 4), (4, 18, 2), (2, 16, 3), (6, 16, 3)]:
        px[x, y] = COAL[t] + (255,)
    trail = [[(4, 11, 4, 220), (5, 8, 3, 170), (3, 5, 3, 120), (5, 2, 2, 70)],
             [(5, 11, 4, 220), (4, 8, 3, 170), (5, 5, 3, 120), (3, 2, 2, 70)],
             [(4, 12, 4, 220), (3, 9, 3, 170), (4, 5, 3, 120), (4, 1, 2, 70)]][k]
    for (x, y, t, a) in trail:
        px[x, y] = COAL[t] + (a,)
    return im


def icon():
    im = new(24, 24)
    n = nest(True).crop((3, 3, 38, 28))
    n = n.resize((21, 15), Image.NEAREST)
    np = n.load()
    for y in range(n.height):
        for x in range(n.width):
            if np[x, y][3] < 200:
                np[x, y] = (0, 0, 0, 0)
    im.alpha_composite(n, (1, 9))
    s = spark(0)
    im.alpha_composite(s, (3, 0))
    return im


def less(im, n):
    im = im.crop(im.getbbox())
    k = max(im.size) / n
    w, h = max(1, round(im.width / k)), max(1, round(im.height / k))
    out = new(n, n)
    for y in range(h):
        for x in range(w):
            box = (int(x * k), int(y * k), max(int(x * k) + 1, int((x + 1) * k)), max(int(y * k) + 1, int((y + 1) * k)))
            part = im.crop(box)
            cols = [part.getpixel((i, j)) for j in range(part.height) for i in range(part.width)]
            solid = [c for c in cols if c[3] > 128]
            if len(solid) * 2 >= len(cols):
                out.putpixel((x + (n - w) // 2, y + n - h - (n - h) // 2), max(sorted(set(solid)), key=solid.count))
    return out


def main():
    pieces = {"nest": ([nest(True)], (20, 20)), "nest_cold": ([nest(False)], (20, 20)), "spark": ([spark(k) for k in range(4)], (8, 10)), "seep": ([seep()], (88, 66)),
              "ember": ([ember(k) for k in range(4)], (6, 7)), "ash": ([ash()], (17, 11)), "fall": ([fall(k) for k in range(3)], (4, 17)),
              "halo_ember": ([halo(76, 56, COAL[4], 0.46)], (38, 28)), "halo_spark": ([halo(110, 80, GOLD[2], 0.40)], (55, 40))}
    W = 200
    x = y = high = 0
    put = []
    for name, (ims, foot) in pieces.items():
        w, h = ims[0].size
        if x + w * len(ims) > W:
            x, y, high = 0, y + high + 1, 0
        put.append((name, ims, foot, x, y))
        x += w * len(ims) + 1
        high = max(high, h)
    sheet = new(W, y + high)
    book = {"note": "Forge Sparks and the ember fall: STAND-INS by tools/new_art/make_sparks.py.", "pieces": {}}
    for name, ims, foot, x, y in put:
        w, h = ims[0].size
        for k, im in enumerate(ims):
            sheet.paste(im, (x + k * w, y))
        book["pieces"][name] = {"box": [x, y, w, h], "frames": len(ims), "foot": list(foot)}
    sheet.save(f"{ROOT}/art/fx/sparks.png")
    json.dump(book, open(f"{ROOT}/art/fx/sparks.json", "w"), indent=1)
    ic = icon()
    ic.save(f"{ROOT}/art/items/forge_spark_icon.png")
    two = new(44, 17)
    a, b = less(ic, 16), less(ic, 12)
    two.paste(a, (1, 0))
    two.paste(b, (18, 1))
    c = b.copy()
    lit = [(q, r) for r in range(12) for q in range(12) if b.getpixel((q, r))[3] and sum(b.getpixel((q, r))[:3]) > 560]
    for q in lit[:3]:
        c.putpixel(q, GOLD[5] + (255,))
    two.paste(c, (30, 1))
    two.save(f"{ROOT}/art/items/sparks_small.png")
    json.dump({"note": "The Forge Spark, small: STAND-IN by tools/new_art/make_sparks.py.", "sprites": {
        "item_forge_spark": {"box": [1, 0, 16, 16], "size": [16, 16]},
        "drop_forge_spark": {"box": [18, 1, 24, 12], "frames": 2, "frame": [12, 12], "foot": [6, 12]}}}, open(f"{ROOT}/art/items/sparks_small.json", "w"), indent=1)
    if "--preview" in sys.argv:
        out = sys.argv[sys.argv.index("--preview") + 1]
        p = Image.new("RGBA", (420, 240), (46, 48, 58, 255))
        n = nest(True); p.alpha_composite(n, (10, 10)); p.alpha_composite(spark(0), (10 + 12, 10 + 2))
        p.alpha_composite(nest(False), (60, 10))
        for k in range(4):
            p.alpha_composite(spark(k), (110 + 20 * k, 10))
        dark = Image.new("RGBA", (190, 140), (12, 11, 16, 255)); p.paste(dark, (5, 60)); p.alpha_composite(seep(), (12, 64))
        grass = Image.new("RGBA", (200, 60), (82, 96, 52, 255)); p.paste(grass, (210, 60))
        for k in range(4):
            p.alpha_composite(ash(), (214 + 44 * k, 74)); p.alpha_composite(ember(k), (214 + 44 * k + 11, 74 + 4))
        for k in range(3):
            p.alpha_composite(fall(k), (214 + 20 * k, 130))
        p.alpha_composite(ic, (300, 130)); p.alpha_composite(two, (330, 130))
        p.resize((p.width * 3, p.height * 3), Image.NEAREST).save(out)


if __name__ == "__main__":
    main()
