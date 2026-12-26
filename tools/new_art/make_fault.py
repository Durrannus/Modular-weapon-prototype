#!/usr/bin/env python3
"""The Fault's STAND-IN pictures (Claude's, 23 December 2026; PixelLab is back on 3 January 2027).

Everything here is made to be drawn again properly: it is on the Bible's "needs proper art" list. The stone is COPIED
from the approved rock (art/highlands/painted/, which this only reads), so that it is the land's own:
  - the blood altar: a squat block of the rock with a bowl cut in its top, and the blood in the bowl, four heights of it;
  - the sealed door, shut and open (Echo Gorge's frame, with the bowl cut in the stone instead of the bell);
  - crystals of clear amber quartz, big, middling and small, each growing out of broken rock;
  - the crusted Emberite: a black crust on a face of rock with dull red cracks in it;
  - bits of copper ore lying in the crack's broken stone, and stones spilled from the rockfall.

THE RITE (26 December; Darren: "the blood altar needs a ring around it on the floor ... make it feel like a blood ritual
and sinister"), stand-ins as well:
  - `ring_0` and `ring_1` (four fifths of it, for the rare small ground): old black slabs laid round the altar, a channel
    cut round them with seven basins in it, and a runnel from each basin to the altar. `wet<size>_b<k>`, `_a<k>`, `_s<k>`
    are the blood in basin k, in the channel on from it, and in its runnel;
  - the altar on its step, with horns, skulls and burnt-down candles; two black stones; stakes with a skull or a rag;
  - what lies on the way to it: dragged and spilled blood, long dry, burnt earth, slabs of the same black stone, bones.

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
RING = [(212, 140), (170, 112)]      # half the channel's width and height, in picture pixels (fault_plan.gd RING_HALF)
BASINS = 7
DRY = [(17, 13, 17), (27, 20, 25), (92, 90, 100)]                 # the channel empty: its bed, its far side, its lit lip
OLD = [(62, 20, 24), (82, 28, 30), (46, 15, 19)]                  # blood dried long ago
BONE = [(222, 211, 184), (186, 172, 144), (134, 119, 101), (88, 76, 71)]
WAX = [(228, 214, 178), (190, 170, 132), (138, 116, 92)]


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


def granite():
    """The land's own granite, a shade darker: what the rite's stones are cut from."""
    return Image.open(os.path.join(LAND, "top_granite.png")).convert("RGB")


def basin_angle(k):
    return -math.pi / 2 + (k + 0.5) * 2 * math.pi / BASINS


def turned(a, b):
    """The angle from b to a, -pi to pi."""
    return (a - b + math.pi) % (2 * math.pi) - math.pi


def ring(size):
    """The floor round the altar, and the blood for its channel: {name: (picture, foot)}, every foot the ring's middle."""
    A, B = RING[size]
    w, h = int(A * 2.42), int(B * 2.42)
    cx, cy = w // 2, h // 2
    im = G.new(w, h)
    px = im.load()
    rock = granite().load()
    # the slabs lie in courses round the altar: [from, to, how many]
    courses = [(0.0, 0.24, 5), (0.24, 0.46, 9), (0.46, 0.70, 13), (0.70, 0.90, 17), (0.90, 1.10, 21), (1.10, 1.21, 19)]
    wide = 5.0 if size == 0 else 4.4
    marks = [G.new(w, h) for _ in range(BASINS * 3)]
    wet = [m.load() for m in marks]
    for y in range(h):
        for x in range(w):
            dx, dy = (x + 0.5 - cx) / A, (y + 0.5 - cy) / B
            q = math.hypot(dx, dy)
            if q > 1.24:
                continue
            a = math.atan2(dy, dx)
            wob = (C.smooth(x, y, 301, 16) - 0.5) * 0.045
            c = next((k for k, o in enumerate(courses) if o[0] <= q + wob < o[1]), None)
            if c is None:
                continue
            lo, hi, n = courses[c]
            turn = (a / (2 * math.pi) + 0.5 + h2(c, 5, 9)) * n + (C.smooth(x, y, 302, 22) - 0.5) * 0.35
            slab_ = int(turn) % n
            off = turn - int(turn)
            broke = h2(slab_, c, 77)
            # the outer course is broken: some of it is gone, and all of it runs out into the grass
            if c == 5 and broke > 0.62:
                continue
            if c >= 4 and q > 1.08 + 0.1 * h2(slab_, c, 41) and (h2(x, y, 8) < (q - 1.08) * 7.0):
                continue
            per = 2 * math.pi * q * math.hypot(A * math.sin(a), B * math.cos(a)) / n      # (a slab's length here, pixels)
            thick = (hi - lo) * math.hypot(A * math.cos(a), B * math.sin(a))
            side = min(off, 1 - off) * per
            up = min(q + wob - lo, hi - q - wob) / (hi - lo) * thick
            base = rock[(x * 1 + slab_ * 61 + c * 37) % 512, (y + slab_ * 23) % 512]
            k = 1.18 + 0.34 * (h2(slab_, c, 3) - 0.5) - (0.10 if c in (1, 3) else 0.0)
            if side < 1.1 or up < 1.1:
                col = (20, 18, 23) if c < 5 else (30, 32, 28)
            else:
                if (side < 2.2 and off < 0.5) or (up < 2.2 and dy < 0):
                    k *= 1.22                             # its near edge catches the light
                elif side < 2.4 or up < 2.4:
                    k *= 0.8
                col = tuple(min(255, int(v * k)) for v in base)
                # (cracks, and what was spilled here before)
                stain = C.smooth(x, y, 303, 26) + 0.25 * C.smooth(x, y, 304, 7) - 0.16 * abs(q - 0.55)
                if stain > 0.80 and h2(x, y, 6) > 0.12:
                    col = tuple(int(v * 0.45 + o * 0.62) for v, o in zip(col, OLD[1]))
                elif stain > 0.75 and (x + y) % 2:
                    col = tuple(int(v * 0.6 + o * 0.5) for v, o in zip(col, OLD[1]))
            px[x, y] = col + (255,)
            # moss and grass in the outer joints
            if c >= 4 and (side < 1.6 or up < 1.6) and h2(x // 2, y // 2, 12) > 0.45:
                px[x, y] = [(70, 82, 48), (88, 100, 56), (56, 66, 42)][int(h2(x, y, 13) * 3)] + (255,)
    # the channel, the runnels and the basins, cut into them; and the blood for each
    for y in range(h):
        for x in range(w):
            dx, dy = (x + 0.5 - cx) / A, (y + 0.5 - cy) / B
            q = math.hypot(dx, dy)
            if q > 1.2 or q < 0.1:
                continue
            a = math.atan2(dy, dx)
            k = min(range(BASINS), key=lambda i: abs(turned(a, basin_angle(i))))
            t = turned(a, basin_angle(k))
            # a basin: a small bowl in the floor
            bx, by = x + 0.5 - cx - A * math.cos(basin_angle(k)), y + 0.5 - cy - B * math.sin(basin_angle(k))
            m = math.hypot(bx / (13.0 if size == 0 else 11.0), by / (8.6 if size == 0 else 7.3))
            if m <= 1.0:
                px[x, y] = (DRY[1] if by < -2 and m > 0.45 else DRY[0]) + (255,)
                if m < 0.84:
                    v = 1 if h2(x // 3, y, 21) > 0.3 else 0
                    if m > 0.7 and by > 0:
                        v = 2
                    if -7 < bx < -2 and -4 < by < -1 and h2(x // 3, y, 22) > 0.45:
                        v = 2
                    wet[k][x, y] = BLOOD[v] + (255,)
                continue
            if m <= 1.22:
                px[x, y] = (DRY[2] if by > 0 else (52, 49, 58)) + (255,)
                continue
            # the channel round
            r = math.hypot(A * math.cos(a), B * math.sin(a))
            d = (q - 1.0) * r + (C.smooth(x, y, 305, 9) - 0.5) * 1.6
            if abs(d) <= wide / 2 + 1:
                if abs(d) <= wide / 2:
                    px[x, y] = (DRY[1] if (d < -0.6) == (dy > 0) else DRY[0]) + (255,)
                    if abs(d) <= wide / 2 - 0.4:
                        on = k if t >= 0 else (k - 1) % BASINS
                        wet[BASINS + on][x, y] = BLOOD[1 if h2(int(a * 60), int(d), 23) > 0.35 else (2 if h2(int(a * 25), 3, 24) > 0.7 else 0)] + (255,)
                elif (d > 0) == (dy > 0):
                    px[x, y] = DRY[2] + (255,)
                continue
            # the runnels, not quite straight
            if 0.2 < q < 1.0:
                bend = 0.10 * math.sin((q - 0.2) * 7.0 + k * 1.9)
                e = math.sin(t - bend * (1 - q)) * q * math.hypot(A * math.sin(a), B * math.cos(a))
                if abs(t) < 1.0 and abs(e) <= 2.6:
                    if abs(e) <= 1.6:
                        px[x, y] = (DRY[0] if e < 0.6 else DRY[1]) + (255,)
                        if abs(e) <= 1.3:
                            wet[2 * BASINS + k][x, y] = BLOOD[1 if h2(int(q * 90), k, 25) > 0.3 else 0] + (255,)
                    elif e > 0:
                        px[x, y] = tuple((v + 2 * o) // 3 for v, o in zip(DRY[2], px[x, y][:3])) + (255,)
    out = {"ring_%d" % size: (im, (cx, cy))}
    for n, m in enumerate(marks):
        box = m.getbbox()
        out["wet%d_%s%d" % (size, "bas"[n // BASINS], n % BASINS)] = (m.crop(box), (cx - box[0], cy - box[1]))
    return out


def skull(im, x, y, face=1):
    """A skull, its foot at x, y: seven pixels wide."""
    px = im.load()
    rows_ = [".0000..", "000001.", "0010011", "0XX1XX1", ".111112", "..1X12.", "..2222."]
    for j, row in enumerate(rows_):
        for i, ch in enumerate(row if face > 0 else row[::-1]):
            at = (x - 3 + i, y - len(rows_) + 1 + j)
            if ch != "." and 0 <= at[0] < im.width and 0 <= at[1] < im.height:
                px[at] = ((22, 17, 20) if ch == "X" else BONE[int(ch)]) + (255,)


def candle(im, x, y, tall, lit=True):
    """A stump of tallow with its foot at x, y, run down on one side."""
    px = im.load()
    for j in range(tall):
        for i, c in ((0, WAX[0]), (1, WAX[1]), (2, WAX[2])):
            px[x + i, y - j] = c + (255,)
    px[x - 1, y] = px[x + 3, y] = WAX[1] + (255,)
    px[x - 1, y - tall // 2] = WAX[0] + (255,)
    px[x + 1, y - tall] = (40, 28, 26, 255)
    if lit:
        for dx, dy, c in ((1, 1, (214, 96, 40)), (1, 2, (246, 178, 84)), (1, 3, (252, 224, 150)), (0, 2, (214, 96, 40)), (2, 2, (228, 128, 56)), (1, 4, (228, 128, 56))):
            px[x + dx, y - tall - dy] = c + (255,)


def block(mask, tint=1.0, seed=0):
    """Granite in the shape of `mask` (1 a front, 2 a top, 3 a side in shade)."""
    im = G.new(*mask.size)
    px, m, rock = im.load(), mask.load(), granite().load()
    for y in range(im.height):
        for x in range(im.width):
            v = m[x, y]
            if not v:
                continue
            k = {1: 1.06, 2: 1.62, 3: 0.72}[v] * tint
            if v == 2 and (y == 0 or not m[x, y - 1] or (y + 1 < im.height and m[x, y + 1] != 2)):
                k *= 1.25
            if v == 1 and x and not m[x - 1, y]:
                k *= 1.3
            px[x, y] = tuple(min(255, int(c * k)) for c in rock[(x + seed) % 512, (y + seed * 3) % 512]) + (255,)
    return im


def rite_altar():
    """The altar on a step of black stone: horns at its back, skulls and candles at its feet, and what has run down it."""
    w, h = 104, 92
    im = G.new(w, h)
    # the horns behind it, one each side, curving in
    for m in (-1, 1):
        for j in range(44):
            t = j / 43.0
            x = 52 + m * (33 + 9 * math.sin(t * math.pi * 0.9) - 9 * t)
            r = 3.6 * (1 - t) + 0.6
            y = 50 - j
            for i in range(int(-r - 0.5), int(r + 1.5)):
                c = BONE[1] if i < -0.2 * r else (BONE[2] if i < 0.5 * r else BONE[3])
                if j % 7 == 0:
                    c = BONE[3]
                if t < 0.25:
                    c = tuple(int(v * 0.6 + o * 0.4) for v, o in zip(c, OLD[0]))
                im.putpixel((int(x) + i, y), c + (255,))
    im = G.outline(im)
    # the step
    mask = Image.new("L", im.size)
    d = ImageDraw.Draw(mask)
    d.polygon([(6, 62), (16, 50), (88, 50), (98, 62), (98, 78), (88, 86), (16, 86), (6, 78)], fill=1)
    d.polygon([(6, 62), (16, 50), (88, 50), (98, 62), (88, 74), (16, 74)], fill=2)
    step = block(mask, 0.92, 40)
    sp = step.load()
    for x in (33, 52, 71):                             # (joints in its front)
        for y in range(74, 87):
            if sp[x, y][3]:
                sp[x, y] = (18, 16, 20, 255)
    im.alpha_composite(G.outline(step))
    # the block itself: the first altar, blackened
    top, _ = altar()
    tp = top.load()
    for y in range(top.height):
        for x in range(top.width):
            if tp[x, y][3]:
                inside = math.hypot((x - BOWL[0]) / 18.5, (y - BOWL[1]) / 9.0) <= 0.8
                c = tp[x, y][:3]
                if c[1] > c[0] + 6 and not inside:      # (no moss on it)
                    c = (c[0], c[0], c[0] + 4)
                k = 1.0 if inside else 0.74
                tp[x, y] = (int(c[0] * k), int(c[1] * k * 0.96), int(c[2] * k), tp[x, y][3])
    at = (52 - 31, 72 - 45)
    im.alpha_composite(top, at)
    bowl = (at[0] + BOWL[0], at[1] + BOWL[1])
    px = im.load()
    for n, x0 in enumerate((37, 41, 47, 52, 58, 63, 68)):      # runs down its front, over the step
        end = [58, 64, 76, 84, 72, 80, 60][n]
        x = x0
        for y in range(bowl[1] + 9, end):
            if y % 9 == 8 and h2(n, y, 4) > 0.5:
                x += 1 if h2(n, y, 5) > 0.5 else -1
            for i in range(2 if n % 3 else 3):
                if px[x + i, y][3]:
                    px[x + i, y] = (OLD[1] if i == 0 else OLD[0]) + (255,)
    skull(im, 22, 80); skull(im, 83, 78, -1); skull(im, 30, 84); skull(im, 76, 85, -1)
    for x, y, t in ((12, 72, 9), (17, 76, 6), (90, 70, 11), (86, 74, 5), (24, 62, 7), (78, 61, 8)):
        candle(im, x, y, t)
    G.no_sole(im)
    return im, (52, 82), bowl


def menhir(k):
    """A black stone set on end, a sign cut in it and rubbed with blood, candles burnt down at its foot."""
    w, h = 40, 66
    mask = Image.new("L", (w, h))
    d = ImageDraw.Draw(mask)
    if k == 0:
        d.polygon([(10, 60), (11, 24), (14, 9), (20, 4), (25, 10), (28, 26), (29, 60)], fill=1)
        d.polygon([(22, 5), (25, 10), (28, 26), (29, 60), (24, 60), (24, 24)], fill=3)
        d.polygon([(14, 9), (20, 4), (25, 10), (20, 13)], fill=2)
    else:
        d.polygon([(9, 60), (12, 30), (17, 15), (24, 10), (28, 17), (29, 38), (31, 60)], fill=1)
        d.polygon([(25, 11), (28, 17), (29, 38), (31, 60), (26, 60), (25, 34)], fill=3)
        d.polygon([(17, 15), (24, 10), (28, 17), (22, 20)], fill=2)
    im = G.outline(block(mask, 0.95, 90 + k * 50))
    px = im.load()
    d = ImageDraw.Draw(im)
    if k == 0:                                         # the bowl and the drop over it
        d.arc((13, 30, 22, 41), 0, 180, fill=OLD[1]); d.line((13, 35, 22, 35), fill=OLD[1])
        d.line((17, 20, 17, 27), fill=OLD[1]); d.line((18, 22, 18, 28), fill=OLD[1]); d.line((16, 24, 16, 28), fill=OLD[1])
    else:                                              # an eye shut
        d.arc((13, 28, 24, 38), 10, 170, fill=OLD[1]); d.line((15, 38, 14, 41), fill=OLD[1]); d.line((18, 39, 18, 43), fill=OLD[1]); d.line((22, 38, 23, 41), fill=OLD[1])
    for y in range(41, 55):
        if px[17, y][3] and h2(1, y, k) > 0.2:
            px[17, y] = OLD[0] + (255,)
    candle(im, 4, 60, 8); candle(im, 33, 61, 5); candle(im, 9, 62, 4)
    G.no_sole(im)
    return im, (20, 60)


def stake(k):
    """A stake driven in by the way: a skull on it, or bones tied across it and a rag."""
    im = G.new(30, 56)
    d = ImageDraw.Draw(im)
    WOOD = [(96, 72, 54), (70, 52, 42), (46, 35, 32)]
    lean = [1, -2, 0][k]
    for y in range(8, 52):
        x = 15 + round(lean * (52 - y) / 40.0)
        for i, c in ((-1, WOOD[0]), (0, WOOD[1]), (1, WOOD[2])):
            im.putpixel((x + i, y), (c if h2(k, y, i) > 0.12 else WOOD[2]) + (255,))
    x = 15 + lean
    if k == 0:                                         # a stag's skull
        for m in (1, -1):
            d.line([(x + 3 * m, 8), (x + 7 * m, 5), (x + 9 * m, 0)], fill=BONE[2]); d.line([(x + 7 * m, 5), (x + 12 * m, 4)], fill=BONE[2])
        d.polygon([(x - 4, 8), (x + 4, 8), (x + 4, 12), (x + 2, 18), (x - 2, 18), (x - 4, 12)], fill=BONE[1])
        d.line([(x - 4, 8), (x + 3, 8)], fill=BONE[0]); d.line([(x - 4, 9), (x - 3, 14)], fill=BONE[0])
        d.rectangle((x - 3, 11, x - 2, 12), fill=(22, 17, 20)); d.rectangle((x + 2, 11, x + 3, 12), fill=(22, 17, 20))
        d.line((x - 1, 13, x - 2, 26), fill=OLD[1])
    elif k == 1:                                       # a rag, stiff with old blood
        d.polygon([(x + 1, 10), (x + 11, 12), (x + 10, 20), (x + 12, 30), (x + 8, 27), (x + 6, 34), (x + 4, 28), (x + 1, 31)], fill=(84, 26, 30))
        d.polygon([(x + 6, 12), (x + 11, 12), (x + 10, 20), (x + 12, 30), (x + 8, 27)], fill=(58, 20, 25))
        d.line([(x + 1, 10), (x + 6, 11)], fill=(118, 44, 42))
        skull(im, x, 10)
    else:                                              # two bones tied across it, a skull hung under them
        d.line((x - 8, 13, x + 8, 9), fill=BONE[1], width=2); d.line((x - 8, 9, x + 8, 14), fill=BONE[2], width=2)
        for a, b in ((-9, 13), (-9, 8), (8, 8), (8, 13)):
            d.rectangle((x + a, b, x + a + 1, b + 1), fill=BONE[0])
        skull(im, x, 24)
    if k != 1:
        candle(im, 7, 51, 6); candle(im, 20, 52, 4)
        if k == 2:
            candle(im, 4, 52, 3)
    im = G.outline(im)
    G.no_sole(im)
    return im, (15, 51)


def smear(k):
    """Blood on the way to the altar, long dry: a pool of it (0), drops and a hand's print (1)."""
    w, h = [(52, 34), (40, 30)][k]
    im = G.new(w, h)
    px = im.load()
    for y in range(h):
        for x in range(w):
            u, v = (x + 0.5) / w * 2 - 1, (y + 0.5) / h * 2 - 1
            if k == 0:
                q = math.hypot(u, v) + (C.smooth(x, y, 402, 9) - 0.5) * 0.7
                on = q < 0.78
            else:
                q = min(math.hypot((x - a) / r, (y - b) / (r * 0.75)) for a, b, r in ((9, 9, 4.0), (17, 5, 2.0), (6, 19, 2.4), (29, 21, 4.4), (25, 14, 1.5), (28, 13, 1.5), (31, 13, 1.5), (34, 15, 1.5), (16, 24, 1.6)))
                on = q < 1.0
            if on and (q < (0.62 if k == 0 else 0.8) or (x + y) % 2):
                c = OLD[0] if h2(x // 2, y, 41) > 0.35 else OLD[1]
                if k == 0 and q < 0.4:
                    c = OLD[2]
                px[x, y] = c + (190,)
    return im, (w // 2, h // 2)


def drag(d, k):
    """A stretch of the trail where something bleeding was dragged, running at d * 22.5 degrees: thin streaks side by
    side that break off and go on, so that stretch after stretch reads as one trail."""
    w = h = 64
    im = G.new(w, h)
    px = im.load()
    a = d * math.pi / 8
    ux, uy = math.cos(a), math.sin(a)
    for y in range(h):
        for x in range(w):
            dx, dy = x + 0.5 - w / 2, (y + 0.5 - h / 2) / 0.8
            t, e = dx * ux + dy * uy, -dx * uy + dy * ux
            if abs(t) > 27 or abs(e) > 11:
                continue
            e += (C.smooth(int(t) + 40, 7 + k * 9, 430, 14) - 0.5) * 5.0
            lane = int(math.floor(e / 1.6))
            run = C.smooth(int(t * 1.0) + 60 + lane * 31, 90 + k * 17, 431, 9)              # (where this streak shows)
            much = 0.62 - abs(e) * 0.030 - max(0, abs(t) - 19) * 0.035
            if run > much or (run > much - 0.08 and (x + y) % 2):
                continue
            c = OLD[1] if h2(lane, int(t) // 6, 44 + k) > 0.55 else OLD[0]
            px[x, y] = c + (int(150 + 60 * h2(lane, k, 45)),)
    return im, (w // 2, h // 2)


def dead(k):
    """Ground where the grass has died back: a dark breath over the moor, thinning out in a dither to nothing."""
    w, h = [(150, 96), (112, 84)][k]
    im = G.new(w, h)
    px = im.load()
    for y in range(h):
        for x in range(w):
            q = math.hypot((x + 0.5) / w * 2 - 1, (y + 0.5) / h * 2 - 1) + (C.smooth(x, y, 440 + k, 15) - 0.5) * 0.6 + (C.smooth(x, y, 442, 5) - 0.5) * 0.2
            # (four steps, each dithered into the next)
            v = max(0.0, min(1.0, (1.0 - q) * 1.9)) * 4 + [[0.0, 0.5], [0.75, 0.25]][y % 2][x % 2] - 0.5
            n = int(max(0, math.floor(v)))
            if n:
                px[x, y] = (38, 26, 28, 37 * n)
    return im, (w // 2, h // 2)


def burnt(k):
    """Earth where nothing grows any more."""
    w, h = [(96, 60), (70, 48)][k]
    im = G.new(w, h)
    px = im.load()
    earth = Image.open(os.path.join(LAND, "path_earth.png")).convert("RGB").load()
    for y in range(h):
        for x in range(w):
            q = math.hypot((x + 0.5) / w * 2 - 1, (y + 0.5) / h * 2 - 1) + (C.smooth(x, y, 410 + k, 11) - 0.5) * 0.7
            if q > 0.86 or (q > 0.6 and h2(x, y, 9) < (q - 0.6) * 3.6):
                continue
            c = earth[(x + k * 90) % 512, (y + 40) % 512]
            v = 0.42 + 0.2 * C.smooth(x, y, 412, 5)
            px[x, y] = (int(c[0] * v * 0.8), int(c[1] * v * 0.86), int(c[2] * v), 255)
    return im, (w // 2, h // 2)


def paver(k):
    """A slab or two of the ring's stone, sunk in the way."""
    w, h = 46, 30
    mask = Image.new("L", (w, h))
    d = ImageDraw.Draw(mask)
    for poly in ([[(4, 8), (20, 4), (24, 14), (18, 23), (5, 20)], [(27, 9), (40, 7), (43, 18), (33, 25), (26, 17)]] if k == 0 else [[(8, 9), (26, 5), (36, 11), (34, 22), (14, 25), (6, 18)]]):
        d.polygon(poly, fill=2)
    im = block(mask, 0.5, 200 + k * 60)
    px, m = im.load(), mask.load()
    for y in range(h):
        for x in range(w):
            if m[x, y] and (y + 1 >= h or not m[x, y + 1] or not m[x + 1, y]):
                px[x, y] = (22, 20, 25, 255)
            if m[x, y] and any(not m[min(w - 1, max(0, x + i)), min(h - 1, max(0, y + j))] for i in (-2, 0, 2) for j in (-2, 0, 2)) and h2(x, y, 3) > 0.62:
                px[x, y] = (0, 0, 0, 0)
    return im, (w // 2, h // 2)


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


def den_bones(k):
    from make_den import bones
    im = bones(k)
    px = im.load()
    for y in range(im.height):                         # (out of the Den's dust: here they lie in grass)
        for x in range(im.width):
            if px[x, y][:3] in ((74, 72, 78), (58, 57, 64), (46, 45, 53)):
                px[x, y] = (0, 0, 0, 0)
    return im, (im.width // 2, im.height // 2)


def main():
    one, foot, bowl = rite_altar()
    pieces = {"altar": (one, foot), "slab": slab(False), "slab_open": slab(True), "slab_wet": drop()}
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
    for size in range(2):
        pieces.update(ring(size))
    for k in range(2):
        pieces["menhir_%d" % k] = menhir(k)
        pieces["burnt_%d" % k] = burnt(k)
        pieces["paver_%d" % k] = paver(k)
    for k in range(3):
        pieces["stake_%d" % k] = stake(k)
        pieces["bones_%d" % k] = den_bones(k)
    for k in range(2):
        pieces["smear_%d" % k] = smear(k)
        pieces["dead_%d" % k] = dead(k)
    for d in range(8):
        for k in range(3):
            pieces["drag_%d_%d" % (d, k)] = drag(d, k)
    wide = 930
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
    book = {"px": 1, "pieces": {}, "bowl": list(bowl), "ring": [list(v) for v in RING], "basins": BASINS}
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
        sheet_ = Image.new("RGBA", sheet.size, (112, 124, 80, 255))
        sheet_.alpha_composite(sheet)
        sheet_.convert("RGB").save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
