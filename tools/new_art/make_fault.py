#!/usr/bin/env python3
"""The Fault's STAND-IN pictures (Claude's, 23 December 2026; PixelLab is back on 3 January 2027).

Everything here is made to be drawn again properly: it is on the Bible's "needs proper art" list. The stone is COPIED
from the approved rock (art/highlands/painted/, which this only reads), so that it is the land's own:
  - the blood altar: a squat block of the rock with a bowl cut in its top, and the blood in the bowl, four heights of it;
  - the sealed door, shut and open (Echo Gorge's frame, with the bowl cut in the stone instead of the bell);
  - crystals of clear amber quartz, big, middling and small, each growing out of broken rock;
  - the crusted Emberite: a black crust on a face of rock with dull red cracks in it;
  - bits of copper ore lying in the crack's broken stone, and stones spilled from the rockfall.

Writes art/fault/fault.png and fault.json: {"pieces": {name: {"box", "foot"}}, "bowl": [x, y] of the bowl's middle on
the altar's picture}. Run it from the repo's top, then Godot's --import, then tools/shrink_png.py art/fault.
    python3 tools/new_art/make_fault.py [--preview FILE]
"""
import json, math, os, sys
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
from make_watchpost import h2, STONE, INK  # noqa: E402
import make_gorge as G  # noqa: E402
import make_cairns as C  # noqa: E402
from make_uniques import lump  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "art", "fault")
LAND = os.path.join(ROOT, "art", "highlands", "painted")
JOINT = G.JOINT
BLOOD = [(58, 8, 14), (98, 14, 20), (142, 24, 28), (186, 48, 42), (226, 104, 84)]
QUARTZ = [(58, 32, 26), (102, 58, 36), (150, 90, 48), (196, 132, 70), (230, 178, 106), (250, 222, 164)]
COPPER = [(84, 44, 30), (134, 74, 44), (182, 110, 64), (222, 158, 100)]
CRUST = [(17, 14, 18), (30, 25, 29), (46, 38, 40), (66, 54, 52)]
EMBER = [(84, 22, 18), (134, 38, 22), (178, 66, 30)]
W, H = 62, 50
BOWL = (31, 15)


def altar():
    """A block of the rock, its top seen from above and its front below it."""
    im = G.new(W, H)
    px = im.load()
    rock = Image.open(os.path.join(LAND, "top_grey.png")).convert("RGB")
    src = rock.load()
    mask = Image.new("L", (W, H))
    d = ImageDraw.Draw(mask)
    d.polygon([(4, 14), (9, 5), (22, 2), (42, 2), (53, 6), (57, 15), (57, 36), (52, 44), (38, 48), (20, 48), (8, 44), (4, 36)], fill=1)
    d.polygon([(4, 14), (9, 5), (22, 2), (42, 2), (53, 6), (57, 15), (52, 24), (38, 28), (20, 28), (8, 23)], fill=2)
    m = mask.load()
    for y in range(H):
        for x in range(W):
            if not m[x, y]:
                continue
            c = src[(x + 210) % rock.width, (y + 150) % rock.height]
            if m[x, y] == 2:
                k = 1.32
                if not m[x, y - 1] or (y > 20 and m[x, y + 1] == 1):
                    k = 1.55
            else:
                k = 0.86 if x < 40 else 0.68
                k -= 0.12 * (y - 24) / 24.0
                if x in (8, 9, 38, 39) and h2(x, y, 3) > 0.2:
                    k *= 0.72
            px[x, y] = tuple(min(255, int(v * k)) for v in c) + (255,)
    # the bowl: a rim worn light, its far wall in shade
    for y in range(-10, 11):
        for x in range(-19, 20):
            q = math.hypot(x / 18.5, y / 9.0)
            at = (BOWL[0] + x, BOWL[1] + y)
            if q <= 0.8:
                px[at] = ((24, 25, 31) if y < 1 else (38, 40, 47)) + (255,)
            elif q <= 1.0:
                px[at] = (STONE[2] if y < 0 else STONE[5]) + (255,)
            elif q <= 1.1:
                px[at] = JOINT + (255,)
    # a runnel over the lip and down the front, dry and dark
    for y in range(24, 46):
        x = 31 + (1 if y > 33 else 0)
        for i in (0, 1):
            px[x + i, y] = (46, 26, 30, 255)
        px[x + 2, y] = STONE[3] + (255,)
    G.moss(im, [(5, 34, 12, 9), (45, 36, 11, 8), (44, 4, 9, 4)], 71)
    G.ragged_foot(im, 72)
    G.no_sole(G.outline(im))
    return im, (31, 45)


def blood(n):
    """The blood in the bowl: from a little at the bottom (1) to the brim (4)."""
    im = G.new(35, 17)
    px = im.load()
    r = [0, 0.42, 0.62, 0.8, 0.96][n]
    low = [0, 2, 1, 1, 0][n]
    for y in range(17):
        for x in range(35):
            q = math.hypot((x - 17) / 17.0, (y - 8 - low) / 8.2) / r
            if q > 1.0:
                continue
            t = 2 if h2(x // 3, y, n) > 0.25 else 1
            if q > 0.86:
                t = 1 if y < 8 + low else 3
            if 0.2 < q < 0.6 and x < 15 and y < 8 + low and h2(x // 4, y, 5) > 0.5:
                t = 3
            px[x, y] = BLOOD[t] + (255,)
    if n == 4:
        for x, y in ((9, 5), (10, 5), (11, 4), (12, 4)):
            px[x, y] = BLOOD[4] + (255,)
    return im, (17, 8)


def slab(opened):
    im, foot = G.slab(opened)
    if opened:
        return im, foot
    G.stone_block(im, 11, 21, 28, 41, 97)          # (the gorge's bell comes off, and a bowl with a drop over it goes on)
    d = ImageDraw.Draw(im)
    for a in [(16, 44, 33, 44), (17, 45, 17, 48), (32, 45, 32, 48), (18, 49, 19, 51), (30, 49, 31, 51), (20, 52, 29, 52), (22, 53, 27, 54), (20, 56, 29, 56),
              (25, 27, 25, 29), (24, 30, 26, 32), (23, 33, 27, 37), (24, 38, 26, 39)]:
        d.rectangle(a, fill=JOINT)
    for a in [(17, 43, 33, 43), (20, 57, 29, 57), (28, 34, 28, 37)]:
        d.rectangle(a, fill=STONE[5])
    G.moss(im, [(12, 54, 9, 7), (31, 22, 8, 4)], 38)
    return im, foot


def drop():
    """The door's drop and bowl again, wet: laid over them when the altar is full."""
    im = G.new(50, 66)
    d = ImageDraw.Draw(im)
    for a in [(25, 27, 25, 29), (24, 30, 26, 32), (23, 33, 27, 37), (24, 38, 26, 39), (18, 45, 31, 48), (20, 49, 29, 51)]:
        d.rectangle(a, fill=BLOOD[2])
    d.rectangle((24, 34, 24, 36), fill=BLOOD[4])
    d.rectangle((19, 45, 30, 45), fill=BLOOD[3])
    return im, (25, 63)


def prism(im, x, y, w, h, lean, dark=0):
    """One crystal: its foot's middle at x, y; six-sided, lit from the left, its point cut to one side."""
    px = im.load()
    tip = max(4, int(w * 0.9))
    for j in range(h):
        t = j / h
        mid = x + lean * t
        half = w / 2.0
        if j > h - tip:
            half *= (h - j) / float(tip)
            mid -= (1 - (h - j) / float(tip)) * w * 0.12
        for i in range(math.floor(mid - half), math.ceil(mid + half) + 1):
            f = (i - mid) / max(0.5, half)
            if abs(f) > 1.0 or not (0 <= i < im.width and 0 <= y - j < im.height):
                continue
            c = 4 if f < -0.35 else (3 if f < 0.4 else 1)
            if j > h - tip and f >= -0.35:
                c = 5 if f < 0.25 else 2
            if abs(f + 0.35) < 1.0 / max(1.0, half) * 0.6 and j < h - tip:
                c = 5
            if j < h * 0.28:
                c -= 1                       # cloudy where it leaves the rock
            if h2(i, j, w) > 0.94:
                c += 1
            px[i, y - j] = QUARTZ[max(0, min(5, c - dark))] + (255,)


def bits(im, spots):
    """Broken rock at a crystal's foot, a few lumps at each spot."""
    for k, (x, y) in enumerate(spots):
        im.alpha_composite(lumps([[(6, 8, 5, 5), (14, 10, 5, 4)], [(6, 9, 5, 4), (13, 7, 4, 5), (18, 11, 3, 3)]][k % 2], 90 + k), (x, y))


def lumps(rows, seed):
    """Small stones: [(middle, half width and height)]."""
    im = G.new(24, 16)
    px = im.load()
    for n, (cx, cy, rx, ry) in enumerate(rows):
        for y in range(16):
            for x in range(24):
                a = math.atan2(y - cy, x - cx)
                q = math.hypot((x - cx) / (rx + 0.3), (y - cy) / (ry + 0.3)) * (1 + 0.16 * math.cos(3 * a + seed + n * 2) + 0.1 * math.cos(5 * a + n))
                if q > 1.0 + (h2(x, y, seed + n) - 0.5) * 0.2:
                    continue
                lit = (x - cx) / rx + (y - cy) / ry * 1.3
                c = STONE[max(0, min(6, int(1.9 - lit * 1.5)))]
                px[x, y] = c + (255,)
    return G.no_sole(G.outline(im))


def crystal(size, k):
    if size == 2:
        im = G.new(64, 74)
        rows = [(20, 60, 11, 34, -10, 1), (44, 60, 12, 40, 9, 1), (33, 62, 16, 57, 1 - 3 * k, 0), (22, 65, 10, 22, -6, 0), (47, 65, 9, 20, 7, 0), (36, 67, 7, 13, 2, 0)]
        if k:
            rows = [(64 - r[0],) + r[1:4] + (-r[4], r[5]) for r in rows]
        foot = (32, 66)
        rock = [(1, 54), (39, 53), (17, 57)]
    elif size == 1:
        im = G.new(44, 48)
        rows = [(16, 39, 8, 23, -6, 1), (24, 40, 11, 34, 3, 0), (32, 42, 7, 16, 6, 0), (15, 43, 6, 11, -4, 0)]
        if k:
            rows = [(44 - r[0],) + r[1:4] + (-r[4], r[5]) for r in rows]
        foot = (22, 42)
        rock = [(0, 31), (21, 31)]
    else:
        im = G.new(26, 24)
        rows = [(9, 19, 5, 11, -3, 0), (15, 20, 6, 15, 2, 0), (20, 20, 4, 7, 3, 0)]
        if k:
            rows = [(26 - r[0],) + r[1:4] + (-r[4], r[5]) for r in rows]
        foot = (13, 20)
        rock = []
    for r in rows:
        one = G.new(im.width, im.height)
        prism(one, *r)
        im.alpha_composite(G.outline(one))
    bits(im, rock)
    G.no_sole(im)
    return im, foot


def crust(k):
    """Emberite under its crust, on a face of rock: black lumps, and dull red where they are cracked."""
    w, h = 38, 44
    im = G.new(w, h)
    px = im.load()
    parts = [(12, 12, 10, 9), (24, 18, 11, 10), (13, 27, 9, 9), (26, 33, 9, 7)] if k == 0 else [(25, 11, 10, 8), (13, 17, 10, 10), (24, 27, 11, 9), (12, 34, 8, 6)]
    for y in range(h):
        for x in range(w):
            best = None
            for n, (cx, cy, rx, ry) in enumerate(parts):
                q = math.hypot((x - cx) / rx, (y - cy) / ry) + (C.smooth(x, y, 80 + n, 4) - 0.5) * 0.5
                if q < 1.0 and (best is None or q < best[0]):
                    best = (q, (x - cx) / rx + (y - cy) / ry)
            if best is None:
                continue
            t = 2 - int(best[1] * 1.5 + 0.5)
            px[x, y] = CRUST[max(0, min(3, t))] + (255,)
    # the cracks, walking down over it
    for n in range(3):
        x, y = parts[n][0] - 5, parts[n][1] - 4
        for s in range(22):
            if 0 < x < w - 1 and 0 < y < h - 1 and px[x, y][3]:
                px[x, y] = EMBER[2 if h2(s, n, k) > 0.55 else 1] + (255,)
                if px[x, y + 1][3] and px[x, y + 1][:3] in CRUST:
                    px[x, y + 1] = EMBER[0] + (255,)
            r = h2(s, n, 7 + k)
            x += 1 if r < 0.62 else (-1 if r > 0.9 else 0)
            y += 1 if h2(s, n, 9 + k) < 0.55 else 0
    return G.outline(im), (w // 2, h)


def ore(k):
    """Two or three broken stones with a thin seam of copper in them, damp earth under each (the painted rock's greys,
    the painted copper top's own colours, no bright lumps)."""
    rows = [[(8, 5, 9, 8), (17, 9, 7, 6), (5, 12, 5, 4)], [(15, 6, 10, 8), (6, 10, 6, 5)], [(7, 6, 7, 6), (16, 9, 9, 7), (21, 3, 4, 3)]][k]
    im = G.new(26, 18)
    px = im.load()
    for x, y, w, h in rows:
        for j in range(-2, 3):
            for i in range(-w, w + 1):
                q = math.hypot((i - 1) / (w * 0.6), j / (h * 0.34))
                at = (x + i, y + h // 2 + j)
                if q <= 1.0 and 0 <= at[0] < 26 and 0 <= at[1] < 18 and (q < 0.75 or (at[0] + at[1]) % 2):
                    px[at] = (20, 22, 20, 110)
    for n, (x, y, w, h) in enumerate(sorted(rows, key=lambda r: r[1])):
        s = lump(w, h, 31 + k * 5 + n, 1)
        sp = s.load()
        if w > 5:                                  # (the seam: down across the stone, a pixel or two wide)
            for i in range(1, s.width - 1):
                j = int(s.height * 0.3 + i * 0.45) + (i * 7 + k + n) % 2
                for e, c in ((0, COPPER[2]), (1, COPPER[1])):
                    if 0 < j + e < s.height - 1 and sp[i, j + e][3] and sum(sp[i, j + e][:3]) > 150 and (i + n + k) % 4:
                        sp[i, j + e] = c + (255,)
        im.alpha_composite(s, (max(0, x - w // 2), max(0, y - h // 2)))
    return im, (13, 12)


def spill(k):
    """Stones that rolled out of the rockfall: a heap (0 and 1), a few (2), one or two (3)."""
    rows = [[(20, 9, 18, 14, 0), (8, 14, 12, 10, 0), (30, 16, 14, 11, 1), (18, 22, 13, 10, 0), (6, 25, 8, 7, 1), (31, 26, 8, 7, 0)],
            [(12, 10, 17, 13, 0), (28, 11, 13, 11, 1), (22, 20, 15, 12, 0), (8, 23, 10, 8, 0), (34, 24, 9, 7, 0)],
            [(10, 12, 12, 10, 0), (28, 9, 8, 7, 1), (24, 22, 10, 8, 0)],
            [(14, 13, 9, 7, 0), (27, 20, 7, 6, 0)]][k]
    im = G.new(40, 34)
    px = im.load()
    for x, y, w, h, _dark in rows:                 # (damp earth under each, a little to its right)
        for j in range(-4, 5):
            for i in range(-w, w + 1):
                q = math.hypot((i - 1.5) / (w * 0.62), j / (h * 0.34))
                at = (x + i, y + h // 2 - 1 + j)
                if q <= 1.0 and 0 <= at[0] < 40 and 0 <= at[1] < 34:
                    px[at] = (20, 22, 20, 110 if q < 0.75 or (at[0] + at[1]) % 2 else 0)
    for n, (x, y, w, h, dark) in enumerate(sorted(rows, key=lambda r: r[1])):
        im.alpha_composite(lump(w, h, 11 + k * 7 + n, dark), (max(0, x - w // 2), max(0, y - h // 2)))
    return im, (20, 17)


def main():
    pieces = {"altar": altar(), "slab": slab(False), "slab_open": slab(True), "slab_wet": drop()}
    for n in range(1, 5):
        pieces["blood_%d" % n] = blood(n)
    for s in range(3):
        for k in range(2):
            pieces["crystal_%d_%d" % (s, k)] = crystal(s, k)
    for k in range(2):
        pieces["crust_%d" % k] = crust(k)
    for k in range(3):
        pieces["ore_%d" % k] = ore(k)
    for k in range(4):
        pieces["spill_%d" % k] = spill(k)
    wide = 300
    x = y = 1
    row = 0
    places = {}
    for name, (im, foot) in sorted(pieces.items(), key=lambda e: (-e[1][0].height, e[0])):
        if x + im.width + 1 > wide:
            x, y, row = 1, y + row + 1, 0
        places[name] = (x, y, im, foot)
        x += im.width + 1
        row = max(row, im.height)
    sheet = G.new(wide, y + row + 1)
    book = {"px": 1, "pieces": {}, "bowl": list(BOWL)}
    for name in sorted(places):
        x, y, im, foot = places[name]
        sheet.paste(im, (x, y))
        book["pieces"][name] = {"box": [x, y, im.width, im.height], "foot": list(foot)}
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, "fault.png"))
    with open(os.path.join(OUT, "fault.json"), "w") as f:
        json.dump(book, f, indent=1)
        f.write("\n")
    if "--preview" in sys.argv:
        pv = Image.open(os.path.join(LAND, "rubble.png")).convert("RGBA").resize((1, 1)).resize((400, 270))
        floor = Image.open(os.path.join(LAND, "dug_floor.png")).convert("RGBA")
        for i in range(0, 400, floor.width):
            for j in range(0, 270, floor.height):
                pv.paste(floor, (i, j))

        def lay(name, x, y):
            im, foot = pieces[name]
            pv.alpha_composite(im, (x - foot[0], y - foot[1]))
        for k in range(5):
            lay("altar", 40 + k * 74, 60)
            if k:
                lay("blood_%d" % k, 40 + k * 74 - 31 + BOWL[0], 60 - 45 + BOWL[1])
        lay("slab", 40, 140); lay("slab", 100, 140); lay("slab_wet", 100, 140); lay("slab_open", 160, 140)
        lay("crust_0", 220, 140); lay("crust_1", 270, 140)
        lay("ore_0", 310, 100); lay("ore_1", 340, 110); lay("ore_2", 320, 130)
        for k in range(4):
            lay("spill_%d" % k, 230 + 42 * k, 180)
        for s, x in ((2, 40), (1, 190), (0, 290)):
            lay("crystal_%d_0" % s, x, 240); lay("crystal_%d_1" % s, x + (75 if s == 2 else 50), 240)
        pv.resize((1200, 810), Image.NEAREST).convert("RGB").save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
