#!/usr/bin/env python3
"""The Keeper's Watchpost's STAND-IN pictures (Claude's, 23 December 2026; PixelLab is back on 3 January 2027).

Everything here is made to be drawn again properly: it is on the Bible's "needs proper art" list.
  - the ruined lookout (its walls in pieces, so whoever walks round or into it is sorted with each) is built as blocks
    on a plan and drawn from it, at the floor's own angle, in the approved waystone's pale keeper stone and moss;
  - its paving is the base building set's stone floor (art/watchpost/paving.png is the crop it is cut from), worn away
    at the edges;
  - the lectern, the journal, the cellar's door (shut, open) and the keeper's ghost are drawn here;
  - the caravan's cart is drawn here and holds the approved lumps of falling scrap (art/scrapyard/new/chunk_<n>.png),
    as they are.

Writes art/watchpost/watchpost.png and watchpost.json: {"px": 1, "pieces": {name: {"box": [x, y, w, h], "foot":
[x, y], ("at": [x, y]: where that foot stands on the ruin's plan)}}, "ruin": {"size", "solid": [[x, y, w, h]]}}.
Run it from the repo's top, then Godot's --import.
    python3 tools/new_art/make_watchpost.py [--preview DIR]
"""
import json, math, os, random, sys
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "art", "watchpost")

INK = (9, 8, 12)
# the approved waystone's stone, dark to light, and its moss
STONE = [(52, 60, 68), (72, 81, 89), (92, 102, 110), (112, 123, 130), (131, 142, 148), (152, 163, 168), (178, 188, 191)]
MOSS = [(66, 68, 30), (98, 98, 40), (133, 130, 52)]
WOOD = [(31, 26, 24), (45, 41, 37), (73, 62, 46), (85, 73, 58), (94, 81, 64), (118, 103, 82)]
IRON = [(36, 34, 25), (69, 62, 54), (94, 86, 77), (172, 163, 147)]
GHOST = [(38, 74, 92), (70, 122, 138), (112, 172, 180), (164, 216, 214), (222, 246, 236)]
COURSE = 11                       # a course of the wall's stone is this high (pixels)
PLAN = (200, 150)                 # the ruin's ground, in pixels (five tiles by not quite four)
THICK = 19                        # how thick its walls are


def h2(*k):
    """A number from 0 to 1, always the same for the same numbers."""
    n = 2166136261
    for v in k:
        n = ((n ^ (int(v) & 0xffff)) * 16777619) & 0xffffffff
    n ^= n >> 15
    return ((n * 2246822519) & 0xffffffff) / 4294967296.0


# --- The ruin ---------------------------------------------------------------------------------------------

def blocks():
    """The wall's stones: [(part, x, y, w, d, courses)] on the plan. A part is drawn as one picture."""
    out = []
    W, D = PLAN
    # the back wall, highest at its left corner and broken in the middle
    x = 0
    for w, c in [(24, 5), (22, 5), (26, 4), (20, 3), (24, 2), (22, 3), (24, 4), (20, 4), (18, 3)]:
        out.append(("back", x, 0, w, THICK, c))
        x += w
    # the left wall comes down towards you in steps
    y = THICK
    for k, (d, c) in enumerate([(22, 5), (22, 4), (24, 3), (22, 3), (22, 2), (PLAN[1] - THICK - 112, 1)]):
        out.append(("left_%d" % (k // 2), 0, y, THICK, d, c))
        y += d
    # the right one has fallen further
    y = THICK
    for k, (d, c) in enumerate([(22, 3), (22, 2), (24, 1), (22, 0), (22, 1), (PLAN[1] - THICK - 112, 2)]):
        if c:
            out.append(("right_%d" % (k // 2), W - THICK, y, THICK, d, c))
        y += d
    # what is left of the front, either side of the doorway
    for x, w, c in [(THICK, 24, 1), (THICK + 24, 16, 1)]:
        out.append(("front_l", x, D - THICK, w, THICK, c))
    for x, w, c in [(W - THICK - 26, 26, 1)]:
        out.append(("front_r", x, D - THICK, w, THICK, c))
    return out


def shade(tone):
    return STONE[max(0, min(len(STONE) - 1, int(tone)))]


def face_px(x, z, seed):
    """The wall's face: running courses of cut stone. x along it, z up from the ground."""
    c = z // COURSE
    zz = z % COURSE
    # the joints of this course
    at = -int(h2(c, seed, 5) * 17)
    k = 0
    while True:
        w = 15 + int(h2(c, k, seed, 3) * 15)
        if x < at + w:
            break
        at += w
        k += 1
    xx = x - at
    if zz == 0 or xx == 0:
        return (24, 27, 33)
    t = 2.0 + h2(c, k, seed, 9) * 1.6
    if zz == COURSE - 1 or xx == 1:
        t += 1.0
    elif zz == 1 or xx == w - 1:
        t -= 1.0
    n = h2(x, z, seed, 21)
    if n > 0.93:
        t -= 1.0
    elif n < 0.05:
        t += 1.0
    if h2(c, k, seed, 14) > 0.82 and abs(xx - w // 2 - int(math.sin(zz * 1.3) * 1.5)) < 1:
        return (30, 33, 40)                     # (a cracked one)
    if z < 9 and h2(x // 3, z // 2, seed, 31) > 0.30 + z * 0.08:
        return MOSS[1 if h2(x, z, 8) > 0.45 else 0]
    return shade(t)


def ruin():
    """Each part of the wall as a picture: {name: (image, foot in it, foot on the plan)}. Drawn from the blocks: a
    pixel of ground (x, y) with stone h high on it shows its top at (x, y - h) and its face below that."""
    bs = blocks()
    parts = {}
    for b in bs:
        parts.setdefault(b[0], []).append(b)
    out = {}
    for name, list_ in parts.items():
        x0 = min(b[1] for b in list_)
        x1 = max(b[1] + b[3] for b in list_)
        y0 = min(b[2] for b in list_)
        y1 = max(b[2] + b[4] for b in list_)
        top = max(b[5] for b in list_) * COURSE
        W, H = x1 - x0 + 2, (y1 - y0) + top + 2
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        px = im.load()
        # heights, each stone's corners knocked off so no top is a plain box
        height = {}
        stone_of = {}
        for n, (_, bx, by, bw, bd, c) in enumerate(list_):
            for y in range(by, by + bd):
                for x in range(bx, bx + bw):
                    height[(x, y)] = c * COURSE
                    stone_of[(x, y)] = n + 1
            # a bite out of the top course at one upper corner (lower by a course there)
            if c >= 1:
                side = h2(bx, by, 77) > 0.5
                bite = 4 + int(h2(bx, by, 78) * 5)
                for j in range(bite):
                    for i in range(bite - j):
                        x = bx + i if side else bx + bw - 1 - i
                        y = by + bd - 1 - j
                        height[(x, y)] = c * COURSE - 5
        for y in range(y0, y1):
            for x in range(x0, x1):
                h = height.get((x, y), 0)
                if h <= 0:
                    continue
                n = stone_of[(x, y)]
                _, bx, by, bw, bd, c = list_[n - 1]
                sx, sy = x - x0 + 1, y - y0 + top - h + 1
                # the top: each stone its own tone, lit on its upper left edge, moss here and there
                t = 4.2 + h2(bx, by, 4) * 1.2 - (0.8 if h % COURSE else 0.0)
                if x == bx or y == by:
                    t += 1.0
                if x == bx + bw - 1 or y == by + bd - 1:
                    t -= 1.6
                nn = h2(x, y, 41)
                t += 1.0 if nn < 0.05 else (-1.0 if nn > 0.92 else 0.0)
                col = shade(t)
                mossy = h2(bx, by, 50) > 0.45
                if mossy and h2(x // 3, y // 2, bx, 51) > 0.62 + 0.03 * min(x - bx, y - by):
                    col = MOSS[2 if h2(x, y, 52) > 0.6 else 1]
                px[sx, sy] = col + (255,)
                # the face under its front edge
                below = height.get((x, y + 1), 0)
                for z in range(h - 1, below - 1, -1):
                    ssy = y - y0 + top - z + 1
                    if 0 <= ssy < H:
                        along = x if name in ("back", "front_l", "front_r") else x + y * 3
                        px[sx, ssy] = (face_px(along, z, 3 if name == "back" else 11 + y) if z > 0 else (24, 27, 33)) + (255,)
        # ink round it
        ref = im.copy().load()
        for y in range(H):
            for x in range(W):
                if ref[x, y][3]:
                    continue
                if any(0 <= x + i < W and 0 <= y + j < H and ref[x + i, y + j][3] for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    px[x, y] = INK + (255,)
        # the foot: small notches of ground along it (it stands in grass)
        for x in range(1, W - 1):
            if h2(x // 2, y1, 61) > 0.55:
                for k in range(1 + int(h2(x, y1, 62) * 3)):
                    yy = H - 1 - k
                    if px[x, yy][3]:
                        px[x, yy] = (0, 0, 0, 0)
        out[name] = (im, ((x1 - x0) // 2 + 1, H - 2), (x0 + (x1 - x0) // 2, y1))
    return out


def paving():
    """The ruin's floor: paving stones, whole in the middle, gone here and there and at the edges."""
    src = Image.open(os.path.join(OUT, "paving.png")).convert("RGB")
    W, D = PLAN
    w, d = W + 36, D + 30
    im = Image.new("RGBA", (w, d), (0, 0, 0, 0))
    ps, pi = src.load(), im.load()
    rnd = random.Random(9)
    holes = [(rnd.uniform(20, w - 20), rnd.uniform(30, d - 6), rnd.uniform(5, 12)) for _ in range(9)] + [(w - 26, d * 0.62, 26), (w - 6, d * 0.8, 24)]
    for y in range(d):
        for x in range(w):
            e = min(x, w - 1 - x) if not (0.36 * w < x < 0.66 * w and y > d * 0.5) else 99      # (the way in is worn further out)
            e = min(e, y + 6, d - 1 - y)
            ragged = 6 + 9 * h2(x // 7, y // 6, 1) + 4 * h2(x // 3, y // 3, 2)
            a = 255 if e > ragged else 0
            for hx, hy, r in holes:
                if math.hypot((x - hx), (y - hy) * 1.5) < r * (0.75 + 0.5 * h2(x // 4, y // 3, 6)):
                    a = 0
            if a and e < ragged + 5 and h2(x, y, 7) > 0.62:
                a = 0
            if not a:
                continue
            r, g, b = ps[x % src.width, y % src.height]
            # a little lighter and a little moss in the joints, as the ruin's stone
            lum = (r * 3 + g * 4 + b) / 8
            if lum < 58 and h2(x // 4, y // 4, 12) > 0.35:
                pi[x, y] = MOSS[0 if h2(x, y, 13) > 0.4 else 1] + (255,)
            else:
                pi[x, y] = (min(255, int(r * 1.05 + 4)), min(255, int(g * 1.08 + 6)), min(255, int(b * 1.05 + 5)), 255)
    return im, (18, 18)                          # where the plan's corner lies in it


# --- What stands in it ---------------------------------------------------------------------------------------

def outline(im):
    ref = im.copy().load()
    px = im.load()
    W, H = im.size
    for y in range(H):
        for x in range(W):
            if ref[x, y][3] == 0 and any(0 <= x + i < W and 0 <= y + j < H and ref[x + i, y + j][3] > 200 for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = INK + (255,)
    return im


def lectern(book):
    """The keeper's stone lectern (Darren, 26 December 2026: "The journal can be on a lectern at the watchtower"): a
    sloped reading top on a pillar, on a slab sunk into the paving. With the journal lying open on it, or bare. Its slab
    is as wide and as deep as what stops you (the box the keeper's desk had before it)."""
    W, H = 54, 58
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    px = im.load()

    def stone(x0, y0, x1, y1, tone, seed, lit=True):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                t = tone + (1 if lit and (y == y0 or x == x0) else 0) - (1 if x == x1 or y == y1 else 0)
                n = h2(x, y, seed)
                px[x, y] = shade(t + (1 if n < 0.04 else (-1 if n > 0.93 else 0))) + (255,)

    # the slab in the floor: its top, then its worn front edge
    stone(4, 41, 49, 50, 4, 90)
    stone(4, 51, 49, 54, 2, 91, False)
    for x in range(4, 50):
        px[x, 51] = shade(5 if h2(x, 3, 92) > 0.2 else 4) + (255,)
    # the pillar's shadow on it, then the pillar: a foot, a shaft rounded by its light, a collar under the top
    for y in range(43, 50):
        for x in range(18, 42 - abs(y - 46)):
            px[x, y] = STONE[2 if y < 49 else 3] + (255,)
    for y in range(24, 43):
        for i, x in enumerate(range(20, 34)):
            t = [3, 4, 5, 5, 4, 4, 4, 3, 3, 3, 2, 2, 1, 1][i]
            n = h2(x, y, 94)
            px[x, y] = shade(t - (1 if n > 0.93 else 0) - (2 if y < 28 else 0)) + (255,)
    for y in range(41, 48):                          # (it spreads to a round foot)
        more = 1 if y < 43 else (3 if y < 47 else 2)
        for x in range(20 - more, 34 + more):
            i = (x - 20 + more) * 14 // (14 + more * 2)
            t = [4, 5, 6, 6, 5, 5, 4, 4, 3, 3, 2, 2, 1, 1][i] - (1 if y in (42, 47) else 0) - (1 if y > 45 else 0)
            px[x, y] = shade(t) + (255,)
    # the watchtower cut into it
    for x, y in [(25, 31), (27, 31), (29, 31)] + [(x, 32) for x in range(25, 30)] + [(26, y) for y in range(33, 39)] + [(28, y) for y in range(33, 39)] + [(27, 38), (25, 39), (26, 39), (27, 39), (28, 39), (29, 39)]:
        px[x, y] = (40, 45, 53, 255)
    # the sloped top, wider at the edge near you, and the ledge that holds a book
    for y in range(4, 24):
        in_ = (23 - y) // 6
        for x in range(6 + in_, 48 - in_):
            t = 4 + (1 if y == 4 or x == 6 + in_ else 0) - (1 if x == 47 - in_ else 0)
            n = h2(x, y, 95)
            px[x, y] = shade(t + (1 if n < 0.04 else (-1 if n > 0.93 else 0))) + (255,)
    d.line((6, 22, 47, 22), fill=STONE[1])
    d.line((5, 23, 48, 23), fill=STONE[6]); d.rectangle((5, 24, 48, 25), fill=STONE[3]); d.line((5, 26, 48, 26), fill=STONE[1])
    for x, y in [(44, 5), (43, 6), (43, 7), (42, 8), (43, 9), (42, 10), (41, 11)]:
        px[x, y] = (40, 45, 53, 255)                 # (a crack in the corner)
    # moss where it is damp: the slab's edge and one side of the foot
    for x in range(4, 50):
        k = h2(x // 4, 7, 96)
        if k > 0.52:
            for y in range(54 - int(k * 5 * h2(x, 8, 97)), 55):
                px[x, y] = MOSS[1 if h2(x, y, 98) > 0.45 else 0] + (255,)
    for x, y in [(4, 42), (5, 41), (6, 41), (4, 43), (5, 42), (7, 42), (18, 46), (19, 47), (18, 45), (20, 47), (47, 24), (48, 24), (48, 25), (47, 25), (46, 25)]:
        px[x, y] = MOSS[1 if (x + y) % 3 else 2] + (255,)
    if book:
        put_open_book(im)
    else:                                            # (the dust shows where it lay)
        for x in range(12, 42):
            for y in range(8, 21):
                if (x in (12, 41) or y == 8) and h2(x, y, 99) > 0.35:
                    px[x, y] = STONE[3] + (255,)
    im = outline(im)
    px = im.load()
    for x in range(3, 51):                           # (it sits in the paving: moss and grit over its front edge, as the walls')
        k = h2(x // 3, 11, 100)
        if k > 0.45:
            px[x, 55] = (MOSS[0] if k > 0.6 else (38, 42, 48)) + (255,)
        if k > 0.8 and h2(x, 12, 101) > 0.4:
            px[x, 56] = MOSS[0 if h2(x, 13, 102) > 0.5 else 1] + (255,)
    return im, (27, 54)


def put_open_book(im):
    """The journal lying open on the lectern: two pale pages with his writing, a drawing of the tower, a red ribbon."""
    px = im.load()
    PAGE = [(150, 132, 98), (196, 180, 140), (222, 208, 170), (240, 230, 198)]
    PEN = (92, 74, 58)
    for x in range(11, 43):
        k = abs(x - 26.5) - 0.5                      # 0 at the fold, 15 at the edge
        top = 6 + (2 if k < 1 else (1 if k < 3 else (0 if k < 11 else 1)))
        for y in range(top, top + 14):
            px[x, y] = PAGE[1 if k < 1 else (2 if k < 3 or k > 13 else 3)] + (255,)
        px[x, top - 1] = INK + (255,)
        px[x, top + 14] = PAGE[1] + (255,)
        px[x, top + 15] = PAGE[0] + (255,)
        px[x, top + 16] = (96, 48, 34, 255)          # (its leather, under the pages)
    for y in range(7, 23):
        px[10, y] = (96, 48, 34, 255)
        px[43, y] = (58, 30, 24, 255)
    for y, a, b in [(9, 13, 23), (11, 13, 22), (13, 13, 24), (15, 13, 21), (17, 13, 23), (15, 30, 40), (17, 30, 37)]:
        for x in range(a, b):
            if h2(x, y, 60) > 0.16:
                px[x, y] = PEN + (255,)
    for x, y in [(33, 8), (35, 8), (37, 8), (33, 9), (34, 9), (35, 9), (36, 9), (37, 9), (34, 10), (36, 10), (34, 11), (36, 11), (34, 12), (36, 12), (33, 13), (34, 13), (35, 13), (36, 13), (37, 13)]:
        px[x, y] = PEN + (255,)
    for y in range(20, 30):
        px[26, y] = (150, 44, 40, 255) if y < 29 else (104, 28, 30, 255)
        px[27, y] = (112, 30, 32, 255)


def put_book(im, x, y):
    """An old leather book lying shut, 14 by 10, a strap round it."""
    d = ImageDraw.Draw(im)
    LEATHER = [(58, 30, 24), (96, 48, 34), (134, 72, 46)]
    d.rectangle((x - 1, y + 1, x + 14, y + 10), fill=INK)
    d.rectangle((x, y, x + 13, y + 7), fill=LEATHER[1])
    d.line((x, y, x + 13, y), fill=LEATHER[2]); d.line((x, y, x, y + 7), fill=LEATHER[2])
    d.rectangle((x, y + 8, x + 13, y + 9), fill=(206, 190, 150))
    d.line((x, y + 9, x + 13, y + 9), fill=(150, 132, 98))
    d.line((x + 10, y, x + 10, y + 9), fill=LEATHER[0]); d.point((x + 10, y + 4), fill=(214, 176, 92))
    for a, b in [(4, 2), (5, 2), (3, 3), (6, 3), (4, 4), (5, 4), (4, 5), (5, 5)]:
        d.point((x + a, y + b), fill=(176, 136, 62))           # (the watchtower stamped on it)


def door(opened):
    """The cellar's door in the rock's face: keeper brick round it, a carved head stone, old boards and iron. 46 x 62;
    open, only the frame, and you see in."""
    W, H = 46, 64
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # the frame: jambs of cut stone, a lintel with the keepers' spiral
    for x in (1, 37):
        for k in range(5):
            y = 16 + k * 9
            t = 3 + int(h2(x, k, 3) * 2)
            d.rectangle((x, y, x + 7, y + 8), fill=STONE[t])
            d.line((x, y, x + 7, y), fill=STONE[t + 1]); d.line((x, y, x, y + 8), fill=STONE[t + 1])
            d.line((x, y + 8, x + 7, y + 8), fill=(24, 27, 33)); d.line((x + 7, y, x + 7, y + 7), fill=STONE[t - 1])
    d.rectangle((0, 3, 45, 15), fill=STONE[4])
    d.line((0, 3, 45, 3), fill=STONE[6]); d.line((0, 14, 45, 14), fill=STONE[2]); d.line((0, 15, 45, 15), fill=(24, 27, 33))
    for x in (14, 31):
        d.line((x, 4, x, 14), fill=STONE[1])
    for x, y in [(22, 9), (23, 9), (24, 8), (23, 7), (22, 7), (21, 8), (20, 9), (21, 11), (22, 11), (23, 12), (24, 11), (25, 10), (26, 9), (26, 8), (25, 6), (24, 5), (23, 5), (22, 5), (20, 11), (21, 12), (22, 12), (20, 6), (21, 5), (19, 8), (19, 7)]:
        d.point((x, y), fill=STONE[1])
    if not opened:
        d.rectangle((9, 16, 36, 60), fill=WOOD[3])
        for k, x in enumerate(range(9, 37, 7)):
            t = [3, 4, 2, 3][k % 4]
            d.rectangle((x, 16, min(x + 6, 36), 60), fill=WOOD[t])
            d.line((x, 16, x, 60), fill=WOOD[min(t + 1, 5)]); d.line((min(x + 6, 36), 16, min(x + 6, 36), 60), fill=WOOD[0])
        px = im.load()
        for y in range(17, 60):
            for x in range(10, 36):
                if h2(x, y // 5, 71) > 0.90:
                    px[x, y] = WOOD[1] + (255,)
        d.rectangle((9, 16, 36, 18), fill=(16, 14, 16))         # (the lintel's shade)
        for y in (25, 49):
            d.rectangle((9, y, 36, y + 4), fill=IRON[1]); d.line((9, y, 36, y), fill=IRON[2]); d.line((9, y + 4, 36, y + 4), fill=INK)
            for x in (12, 19, 26, 33):
                d.point((x, y + 2), fill=IRON[3])
        d.rectangle((29, 35, 34, 43), fill=IRON[1]); d.line((29, 35, 34, 35), fill=IRON[2])
        d.rectangle((31, 37, 32, 38), fill=INK); d.line((31, 39, 31, 41), fill=INK)
        d.line((9, 60, 36, 60), fill=INK)
    else:
        # the leaf stands open against the wall inside: a strip of it behind the left jamb
        d.rectangle((9, 16, 12, 56), fill=WOOD[1]); d.line((12, 16, 12, 56), fill=WOOD[3]); d.line((13, 16, 13, 56), fill=INK)
        for y in (25, 47):
            d.line((9, y, 12, y), fill=IRON[2])
    px = im.load()
    for x, y in [(1, 14), (2, 14), (3, 13), (4, 14), (2, 13), (5, 14), (40, 3), (41, 3), (42, 4), (43, 3), (44, 4), (41, 4), (1, 58), (2, 57), (3, 58), (38, 59), (40, 58), (41, 59), (39, 57)]:
        px[x, y] = MOSS[1 if (x + y) % 3 else 2] + (255,)
    return outline(im), (23, 61)


def cart():
    """The scrap caravan's cart: a two-wheeled handcart seen from its front, its shafts towards you, heaped with scrap
    (the approved lumps, as they are)."""
    W, H = 78, 82
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    def wheel(cx):
        d.ellipse((cx - 5, 36, cx + 5, 70), fill=INK)
        d.ellipse((cx - 4, 37, cx + 4, 69), fill=WOOD[2])
        d.ellipse((cx - 2, 41, cx + 2, 65), fill=WOOD[0])
        d.line((cx - 4, 53, cx + 4, 53), fill=WOOD[4]); d.line((cx, 40, cx, 66), fill=WOOD[3])
        d.rectangle((cx - 2, 51, cx + 2, 55), fill=IRON[2]); d.point((cx, 53), fill=IRON[3])
        d.arc((cx - 5, 36, cx + 5, 70), 100, 260, fill=IRON[1])
    # the back board, then the load, then the sides and the front
    d.rectangle((13, 22, 64, 30), fill=WOOD[1]); d.line((13, 22, 64, 22), fill=WOOD[3])
    d.rectangle((13, 28, 64, 46), fill=(18, 15, 14, 255))
    im2 = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for n, x, foot, flip in [(5, 14, 40, False), (6, 34, 38, True), (2, 26, 32, False), (8, 12, 48, True), (3, 34, 50, False), (4, 20, 52, True)]:
        c = Image.open(os.path.join(ROOT, "art", "scrapyard", "new", "chunk_%d.png" % n)).convert("RGBA")
        if flip:
            c = c.transpose(Image.FLIP_LEFT_RIGHT)
        im2.alpha_composite(c, (max(min(x, W - c.width), 0), max(foot - c.height, 0)))
    im.alpha_composite(im2)
    d = ImageDraw.Draw(im)
    d.rectangle((10, 26, 13, 50), fill=WOOD[3]); d.line((10, 26, 13, 26), fill=WOOD[5]); d.line((14, 27, 14, 48), fill=INK)
    d.rectangle((64, 26, 67, 50), fill=WOOD[2]); d.line((64, 26, 67, 26), fill=WOOD[5]); d.line((63, 27, 63, 48), fill=INK)
    for k in range(3):
        y = 44 + k * 6
        t = [4, 3, 2][k]
        d.rectangle((10, y, 67, y + 5), fill=WOOD[t]); d.line((10, y, 67, y), fill=WOOD[min(t + 1, 5)]); d.line((10, y + 5, 67, y + 5), fill=WOOD[0])
    d.line((9, 43, 68, 43), fill=INK)
    px = im.load()
    for y in range(45, 61):
        for x in range(11, 67):
            if h2(x // 3, y, 81) > 0.90 and px[x, y][3]:
                px[x, y] = WOOD[1] + (255,)
    for x in (14, 38, 63):
        d.rectangle((x - 1, 44, x + 1, 61), fill=IRON[1]); d.line((x - 1, 44, x - 1, 61), fill=IRON[2])
        for y in (47, 53, 59):
            d.point((x, y), fill=IRON[3])
    # a red goblin daub on the front, as on their kegs
    for x, y in [(26, 57), (25, 56), (24, 55), (25, 54), (26, 53), (27, 52), (28, 53), (29, 54), (30, 55), (29, 56), (28, 57), (27, 54), (27, 55), (26, 55), (28, 55), (27, 56), (25, 50), (29, 50), (24, 49), (30, 49)]:
        px[x, y] = (148, 38, 26, 255)
    wheel(6); wheel(71)
    # the shafts, laid down on the ground towards you
    for x in (24, 50):
        d.rectangle((x, 62, x + 3, 78), fill=WOOD[4]); d.line((x, 62, x, 78), fill=WOOD[5]); d.line((x + 3, 62, x + 3, 78), fill=WOOD[1])
        d.rectangle((x, 76, x + 3, 79), fill=IRON[1])
    return outline(im), (39, 70)


def keeper():
    """The keeper's echo: a hooded, robed figure with a hanging lantern, all in one pale colour, its hem fading to
    nothing. Four frames each of the front, the side (facing right) and the back; 44 x 66."""
    W, H = 44, 66
    out = []
    for view in ("front", "side", "back"):
        for f in range(4):
            sway = [0, 1, 0, -1][f]
            im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            px = im.load()
            for y in range(4, 62):
                # the robe's outline, row by row: hood, shoulders, a long fall of cloth
                t = (y - 4) / 57.0
                if y < 20:
                    half = 3.0 + 5.2 * math.sin(min((y - 3) / 16.0, 1.0) * math.pi * 0.55)
                elif y < 26:
                    half = 8.2 + (y - 20) * 0.85
                else:
                    half = 12.6 + (y - 26) * 0.07 + 1.2 * math.sin(y * 0.33 + f * math.pi / 2) * t
                mid = 21.0 + sway * 1.4 * t * t
                if view == "side":
                    half *= 0.80
                    mid += (1.6 if y < 20 else -0.6)        # (the hood leans forward)
                for x in range(W):
                    dx = x - mid
                    if abs(dx) > half:
                        continue
                    # light from the upper left; folds in the cloth
                    k = 2.2 - dx / half * 1.1
                    if y >= 26:
                        k += 0.75 * math.sin((dx + sway * t * 2) * 0.95 + (0.6 if view == "back" else 0.0))
                    if y < 6 or abs(dx) > half - 1.1:
                        k -= 1.2 if dx > 0 else 0.2
                    # the hood's dark, with two small lights in it
                    if view == "front" and 9 <= y <= 19 and abs(dx) < 5.0 - abs(y - 14) * 0.45:
                        k = -0.2
                        if y in (13, 14) and int(round(abs(dx))) in (2,):
                            k = 4.0
                    if view == "side" and 9 <= y <= 19 and dx > 1.0 + abs(y - 14) * 0.5:
                        k = -0.2
                        if y in (13, 14) and int(dx) == 4:
                            k = 4.0
                    # arms: a sleeve crossing the front
                    if view == "front" and 32 <= y <= 37 and -2 < dx < half - 1:
                        k = 3.1 if y < 35 else 0.9
                    if view == "side" and 32 <= y <= 37 and dx > -3:
                        k = 3.1 if y < 35 else 0.9
                    a = 1.0
                    if y > 40:
                        a = 1.0 - (y - 40) / 21.0           # the hem fades: fewer and fewer pixels
                        if h2(x * 3 + f, y, 5) > a * a * 0.4 + a * 0.75:
                            continue
                    px[x, y] = GHOST[max(0, min(4, int(k + 0.5)))] + (255,)
            # the lantern, hung from the hand: a small bright cage
            if view != "back":
                lx, ly = (34, 38) if view == "front" else (35, 38)
                lx += sway
                d = ImageDraw.Draw(im)
                d.line((lx, ly - 3, lx, ly), fill=GHOST[1])
                d.rectangle((lx - 3, ly + 1, lx + 3, ly + 9), fill=GHOST[1])
                d.rectangle((lx - 2, ly + 2, lx + 2, ly + 8), fill=GHOST[4])
                d.rectangle((lx - 1, ly + 4, lx + 1, ly + 7), fill=(255, 255, 244))
                d.line((lx - 2, ly, lx + 2, ly), fill=GHOST[2])
            out.append(("keeper_%s_%d" % (view, f), im, (21, 63)))
    return out


def journal_icon():
    im = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    put_book(im, 5, 7)
    return im


def main():
    os.makedirs(OUT, exist_ok=True)
    if "--paving" in sys.argv:                    # (once: the crop of the base building set's stone floor)
        src = Image.open(sys.argv[sys.argv.index("--paving") + 1]).convert("RGB").crop((0, 0, 256, 192))
        src.save(os.path.join(OUT, "paving.png"))
    sets = []
    for name, (im, foot, at) in ruin().items():
        sets.append(("ruin_" + name, im, foot, {"at": list(at)}))
    im, corner = paving()
    sets.append(("paving", im, corner, {}))
    for name, (im, foot) in [("lectern", lectern(False)), ("lectern_journal", lectern(True)), ("door", door(False)), ("door_open", door(True)), ("cart", cart())]:
        sets.append((name, im, foot, {}))
    for name, im, foot in keeper():
        sets.append((name, im, foot, {}))
    # packed in rows
    W = 640
    x = y = 1
    row = 0
    places = []
    for name, im, foot, more in sets:
        if x + im.width + 1 > W:
            x, y, row = 1, y + row + 1, 0
        places.append((x, y))
        x += im.width + 1
        row = max(row, im.height)
    sheet = Image.new("RGBA", (W, y + row + 1), (0, 0, 0, 0))
    solid = [[0, 0, PLAN[0], THICK], [0, THICK, THICK, PLAN[1] - THICK], [PLAN[0] - THICK, THICK, THICK, 68], [PLAN[0] - THICK, 109, THICK, PLAN[1] - 109],
             [THICK, PLAN[1] - THICK, 40, THICK], [PLAN[0] - THICK - 26, PLAN[1] - THICK, 26, THICK]]
    book = {"note": "STAND-IN pictures made by tools/new_art/make_watchpost.py (Claude's). One picture pixel to one of the new look's.", "px": 1,
            "ruin": {"size": list(PLAN), "solid": solid}, "pieces": {}}
    for (name, im, foot, more), (x, y) in zip(sets, places):
        sheet.alpha_composite(im, (x, y))
        entry = {"box": [x, y, im.width, im.height], "foot": list(foot)}
        entry.update(more)
        book["pieces"][name] = entry
    sheet.save(os.path.join(OUT, "watchpost.png"))
    journal_icon().save(os.path.join(ROOT, "art", "items", "keeper_journal_icon.png"))
    json.dump(book, open(os.path.join(OUT, "watchpost.json"), "w"), indent=1)
    if "--preview" in sys.argv:
        to = sys.argv[sys.argv.index("--preview") + 1]
        os.makedirs(to, exist_ok=True)
        bg = Image.new("RGBA", sheet.size, (92, 104, 58, 255))
        bg.alpha_composite(sheet)
        bg.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).convert("RGB").save(os.path.join(to, "sheet.png"))
        # the ruin put together on grass
        im = Image.new("RGBA", (300, 260), (92, 104, 58, 255))
        ox, oy = 50, 80
        p = [s for s in sets if s[0] == "paving"][0]
        im.alpha_composite(p[1], (ox - p[2][0], oy - p[2][1]))
        things = [(s[3]["at"][1], s[1], ox + s[3]["at"][0] - s[2][0], oy + s[3]["at"][1] - s[2][1]) for s in sets if "at" in s[3]]
        dk = [s for s in sets if s[0] == "lectern_journal"][0]
        things.append((48, dk[1], ox + 120 - dk[2][0], oy + 48 - dk[2][1]))
        g = [s for s in sets if s[0] == "keeper_front_0"][0]
        things.append((110, g[1], ox + 95 - g[2][0], oy + 100 - g[2][1]))
        for _, pic, x, y in sorted(things, key=lambda t: t[0]):
            im.alpha_composite(pic, (x, y))
        im.resize((900, 780), Image.NEAREST).convert("RGB").save(os.path.join(to, "ruin.png"))
    print("wrote", sheet.size, len(sets), "pieces")


if __name__ == "__main__":
    main()
