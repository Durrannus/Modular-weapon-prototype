#!/usr/bin/env python3
"""Cairn Field's STAND-IN pictures (Claude's, 23 December 2026; PixelLab is back on 3 January 2027).

Everything here is made to be drawn again properly: it is on the Bible's "needs proper art" list. Most of it is put
together from COPIES of approved pieces (art/highlands/painted/, which this only reads), so that it is the land's stone:
  - the grid cut into flat rock: a worn patch of the approved rock top (top_grey.png) with three rows of three squares
    and a hollow in each, its edge broken by the grass;
  - the carved stone: the approved broad standing stone with the same grid cut in its face; and the two marks, a tall
    stone's and a stacked one's, cut and lit;
  - the two kinds of stone you carry: the top of the approved leaning stone, and the top of the approved second cairn;
  - the bare earth each of them lies on (the approved path); a lit hollow; the vault's stone, shut and open (Echo Gorge's, with the grid cut in it).

Writes art/cairns/cairns.png and cairns.json: {"pieces": {name: {"box", "foot"}}, "grid": {"cells": [[x, y] of each
hollow's middle, row by row]}, "carved": {"cells": [[x, y] of each square's corner]}}. Run it from the repo's top, then
Godot's --import, then tools/shrink_png.py art/cairns.
    python3 tools/new_art/make_cairns.py [--preview FILE]
"""
import json, math, os, sys
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
from make_watchpost import h2, STONE, INK  # noqa: E402
import make_gorge as G  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "art", "cairns")
LAND = os.path.join(ROOT, "art", "highlands", "painted")
JOINT, LIT = G.JOINT, G.LIT
CELL = (52, 42)            # a square of the grid
W, H = 196, 164            # the rock it is cut in
X0, Y0 = (W - CELL[0] * 3) // 2, (H - CELL[1] * 3) // 2
FACE = (9, 22)            # where the grid begins on the carved stone, and its squares' size
SMALL = 14


def smooth(x, y, seed, size):
    """Smooth noise, 0 to 1."""
    fx, fy = x / size, y / size
    ix, iy = math.floor(fx), math.floor(fy)
    u, v = fx - ix, fy - iy
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    a, b, c, d = (h2(ix + i, iy + j, seed) for j in (0, 1) for i in (0, 1))
    return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v


def piece(name):
    book = json.load(open(os.path.join(LAND, "painted.json")))["objects"][name]
    x, y, w, h = book["rect"]
    return Image.open(os.path.join(LAND, "objects.png")).convert("RGBA").crop((x, y, x + w, y + h))


def grid():
    rock = Image.open(os.path.join(LAND, "top_grey.png")).convert("RGB")
    im = G.new(W, H)
    px, src = im.load(), rock.load()
    for y in range(H):
        for x in range(W):
            # A worn oblong with a broken edge: how far in from its side.
            d = min(x, W - 1 - x, y, H - 1 - y) - 2.0
            corner = max(0.0, math.hypot(max(0, 26 - min(x, W - 1 - x)), max(0, 22 - min(y, H - 1 - y))) - 16.0)
            d -= corner + smooth(x, y, 5, 17) * 9.0 + smooth(x, y, 6, 5) * 4.0
            if d < 0 or (d < 3 and h2(x, y, 9) > 0.35 + d * 0.22):
                continue
            c = src[(x + 90) % rock.width, (y + 60) % rock.height]
            k = 1.12 if d > 4 else 0.95
            px[x, y] = tuple(min(255, int(v * k)) for v in c) + (255,)
    # The cut lines: dark, with a lighter lower and right lip; worn away here and there.
    def cut(x, y):
        if 0 <= x < W and 0 <= y < H - 1 and px[x, y][3] and h2(x // 3, y // 3, 15) > 0.05:
            px[x, y] = JOINT + (255,)
            if px[x, y + 1][3] and px[x, y + 1][:3] != JOINT:
                px[x, y + 1] = STONE[5] + (255,)
    for k in range(4):
        for y in range(Y0, Y0 + CELL[1] * 3 + 1):
            for t in (0, 1):
                cut(X0 + CELL[0] * k + t, y)
        for x in range(X0, X0 + CELL[0] * 3 + 2):
            for t in (0, 1):
                cut(x, Y0 + CELL[1] * k + t)
    cells = []
    for r in range(3):
        for c in range(3):
            mx, my = X0 + CELL[0] * c + CELL[0] // 2 + 1, Y0 + CELL[1] * r + CELL[1] // 2 + 1
            cells.append([mx, my])
            for y in range(-9, 10):
                for x in range(-14, 15):
                    q = (x / 13.5) ** 2 + (y / 8.5) ** 2
                    if q > 1.0 or not px[mx + x, my + y][3]:
                        continue
                    o = px[mx + x, my + y][:3]
                    # a shallow hollow: its near wall in shade, its far lip light
                    k = 0.62 if y < -2 and q > 0.45 else (1.18 if y > 3 and q > 0.6 else 0.8)
                    px[mx + x, my + y] = (tuple(min(255, int(v * k)) for v in o) if q < 0.86 else JOINT) + (255,)
    G.moss(im, [(8, 10, 16, 8), (150, 120, 26, 14), (20, 130, 18, 10), (100, 16, 14, 5), (170, 40, 12, 9)], 51)
    return im, (W // 2, H // 2), cells


def hollow_lit():
    """The light in a hollow whose stone is right: a ring round the stone's foot."""
    im = G.new(41, 29)
    px = im.load()
    for y in range(29):
        for x in range(41):
            q = math.hypot((x - 20) / 13.5, (y - 14) / 8.5)
            if 0.78 < q <= 1.03:
                px[x, y] = LIT[2 if h2(x, y, 3) > 0.35 else 1] + (255,)
            elif 0.6 < q <= 0.78 or 1.03 < q <= 1.3:
                a = 120 if q < 1.03 else int(110 * (1.3 - q) / 0.27)
                if (x + y) % 2 == 0 or q < 1.15:
                    px[x, y] = LIT[0] + (max(0, a),)
    return im, (20, 14)


# The two marks, eleven pixels square: a tall stone's stands, a stacked one's lies, in two courses.
MARKS = {
    "tall": ["....###....", "...####....", "...####....", "...####....", "...####....", "...####....", "..#####....", "..#####....", "..#####....", "..#####....", "..#####...."],
    "stack": ["...........", "...........", "...#####...", "...#####...", "...#####...", "...........", ".#########.", ".#########.", ".#########.", "...........", "..........."],
}


def carved():
    """The broad stone with the pattern: flat rock stood on end, its face dressed smooth where the grid is cut."""
    w, h = 74, 92
    im = G.new(w, h)
    px = im.load()
    rock = Image.open(os.path.join(LAND, "top_grey.png")).convert("RGB")
    src = rock.load()
    d = ImageDraw.Draw(im)
    front = [(7, 88), (5, 46), (9, 14), (20, 5), (33, 8), (46, 2), (56, 9), (58, 40), (57, 89)]
    side = [(56, 9), (64, 16), (68, 50), (67, 86), (57, 89), (58, 40)]
    mask = Image.new("L", (w, h))
    ImageDraw.Draw(mask).polygon(front, fill=1)
    ImageDraw.Draw(mask).polygon(side, fill=2)
    m = mask.load()
    for y in range(h):
        for x in range(w):
            if not m[x, y]:
                continue
            c = src[(x + 118) % rock.width, (y + 84) % rock.height]
            k = 1.22 - 0.2 * y / h if m[x, y] == 1 else 0.72
            if m[x, y] == 1 and (x == 0 or not m[x - 1, y] or not m[x - 2, y] or not m[x, y - 1] or not m[x, y - 2]):
                k += 0.3
            px[x, y] = tuple(min(255, int(v * k)) for v in c) + (255,)
    n = SMALL * 3 + 1
    for y in range(FACE[1] - 2, FACE[1] + n + 2):
        for x in range(FACE[0] - 2, FACE[0] + n + 2):
            v = STONE[4 if h2(x, y, 8) > 0.12 else 5]
            edge = x < FACE[0] or y < FACE[1]
            px[x, y] = (STONE[2] if edge else v) + (255,)
    for k in range(4):
        for t in range(n):
            for x, y in ((FACE[0] + SMALL * k, FACE[1] + t), (FACE[0] + t, FACE[1] + SMALL * k)):
                px[x, y] = JOINT + (255,)
    G.moss(im, [(5, 72, 16, 16), (44, 78, 22, 10), (18, 5, 12, 4), (56, 12, 9, 6)], 61)
    # small stones lying at its foot: the approved standing stone's own
    bits = piece("stone_a")
    im.alpha_composite(bits.crop((33, 60, 55, 80)), (w - 23, h - 22))
    im.alpha_composite(bits.crop((0, 64, 9, 76)), (0, h - 17))
    G.no_sole(G.outline(im))
    cells = [[FACE[0] + SMALL * c + 2, FACE[1] + SMALL * r + 2] for r in range(3) for c in range(3)]
    return im, (34, 89), cells


def mark(name, lit):
    im = G.new(11, 11)
    px = im.load()
    for y, r in enumerate(MARKS[name]):
        for x, c in enumerate(r):
            if c == "#":
                px[x, y] = (LIT[2 if h2(x, y, 4) > 0.4 else 1] if lit else INK) + (255,)
    return im, (0, 0)


def tall():
    """The top of the leaning stone, broken off: it stands on its own."""
    im = piece("stone_b").crop((18, 0, 54, 42))
    px = im.load()
    for x in range(im.width):
        low = 36 + int(3 * h2(x // 4, 3)) - (2 if x < 8 else 0)
        for y in range(low, im.height):
            px[x, y] = (0, 0, 0, 0)
    im = im.crop(im.getbbox())
    return im, (im.width // 2 - 2, im.height - 2)


def bare():
    """Bare trodden earth where a loose stone has been dragged about: how it is told from the field's own stones."""
    w, h = 62, 34
    im = G.new(w, h)
    px = im.load()
    earth = Image.open(os.path.join(LAND, "path_earth.png")).convert("RGB")
    src = earth.load()
    for y in range(h):
        for x in range(w):
            q = math.hypot((x - w / 2) / (w / 2 - 1), (y - h / 2) / (h / 2 - 1)) + (smooth(x, y, 23, 7) - 0.5) * 0.42 + (smooth(x, y, 24, 3) - 0.5) * 0.16
            if q > 1.0 or (q > 0.86 and h2(x, y, 25) > (1.0 - q) / 0.14):
                continue
            k = 0.86 if q < 0.55 else 1.0
            px[x, y] = tuple(int(v * k) for v in src[(x + 70) % earth.width, (y + 40) % earth.height]) + (255,)
    return im, (w // 2, h // 2)


def stack():
    """The top of the second cairn: one stone on another."""
    im = piece("cairn_b").crop((14, 0, 58, 21))
    im = im.crop(im.getbbox())
    return im, (im.width // 2, im.height - 2)


def slab(opened):
    im, foot = G.slab(opened)
    if opened:
        return im, foot
    # The gorge's bell comes off its stone and the grid goes on.
    G.stone_block(im, 11, 21, 28, 41, 97)
    px = im.load()
    for k in range(4):
        for t in range(25):
            for x, y in ((13 + 8 * k, 28 + t), (13 + t, 28 + 8 * k)):
                px[x, y] = JOINT + (255,)
                if px[x, y + 1][:3] != JOINT:
                    px[x, y + 1] = STONE[5] + (255,)
    G.moss(im, [(12, 54, 12, 7), (30, 22, 8, 4)], 38)
    return im, foot


def main():
    g, gfoot, cells = grid()
    c, cfoot, faces = carved()
    pieces = {"grid": (g, gfoot), "carved": (c, cfoot), "tall": tall(), "stack": stack(), "lit": hollow_lit(), "bare": bare(), "slab": slab(False), "slab_open": slab(True)}
    for name in MARKS:
        pieces["mark_" + name] = mark(name, False)
        pieces["mark_%s_lit" % name] = mark(name, True)
    wide = 420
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
    book = {"px": 1, "pieces": {}, "grid": {"cells": cells}, "carved": {"cells": faces}}
    for name in sorted(places):
        x, y, im, foot = places[name]
        sheet.paste(im, (x, y))
        book["pieces"][name] = {"box": [x, y, im.width, im.height], "foot": list(foot)}
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, "cairns.png"))
    with open(os.path.join(OUT, "cairns.json"), "w") as f:
        json.dump(book, f, indent=1)
        f.write("\n")
    if "--preview" in sys.argv:
        grass = Image.open(os.path.join(LAND, "grass_a.png")).convert("RGBA")
        pv = grass.crop((0, 0, 400, 270))

        def lay(name, x, y):
            im, foot = pieces[name]
            pv.alpha_composite(im, (x - foot[0], y - foot[1]))
        gx, gy = 120, 175
        lay("carved", gx, 92)
        want = {0: "tall", 2: "stack", 4: "stack", 5: "tall", 7: "stack"}
        for k, n in want.items():
            lay("mark_" + n, gx - 34 + faces[k][0], 92 - 89 + faces[k][1])
        lay("grid", gx, gy)
        lay("lit", gx - W // 2 + cells[0][0], gy - H // 2 + cells[0][1])
        lay("tall", gx - W // 2 + cells[0][0], gy - H // 2 + cells[0][1] + 3)
        lay("stack", gx - W // 2 + cells[4][0], gy - H // 2 + cells[4][1] + 3)
        lay("tall", 250, 130); lay("stack", 250, 180); lay("slab", 305, 130); lay("slab_open", 365, 130)
        pv.resize((1200, 810), Image.NEAREST).convert("RGB").save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
