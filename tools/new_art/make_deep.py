#!/usr/bin/env python3
"""The Deep Quarry's STAND-IN pictures (Claude's, 23 December 2026; PixelLab is back on 3 January 2027): the old
timbers round the sealed shaft's mouth and the boards nailed across it, with the keepers' warning cut in one of them.

  - shaft: two props and a beam, two tiles wide between them, standing at the foot of the rock face the shaft goes into;
  - boards: what is nailed across it until somebody has dug through (laid over it);
  - shaft_side, boards_side: the same seen end on, where the shaft goes into the rock to the left or the right.

Writes art/deep/deep.png and deep.json: {"pieces": {name: {"box", "foot"}}}; a piece's foot is the middle of the opening,
on the ground. Run it from the repo's top, then Godot's --import, then tools/shrink_png.py art/deep.
    python3 tools/new_art/make_deep.py [--preview FILE]
"""
import json, math, os, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
from make_watchpost import h2, WOOD, IRON  # noqa: E402
import make_gorge as G  # noqa: E402

ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "art", "deep")
LAND = os.path.join(ROOT, "art", "highlands", "painted")
DARK = (18, 15, 17)
CUT = (24, 19, 19)
PALE = (146, 130, 104)


def prop(im, x, y, w, h, seed, end=False):
    """An upright log: round, lit from the left, its grain running up it; `end`: its sawn top is seen."""
    px = im.load()
    for j in range(h):
        # (a little crooked, as a tree is)
        off = int(round(math.sin(j / float(h) * 2.6 + seed) * 1.2))
        for i in range(w):
            u = (i + 0.5) / w
            k = 3.4 - 4.4 * abs(u - 0.34) ** 1.15 + (h2(i, j // 5, seed) - 0.5) * 1.3
            if h2(i // 2, j // 9, seed + 3) > 0.86:
                k -= 1.2
            if j > h - 5:
                k -= 0.8 * (j - h + 5) / 4.0
            c = WOOD[max(0, min(5, int(round(k + 0.6))))]
            px[x + i + off, y + j] = c + (255,)
    if end:
        off = int(round(math.sin(seed) * 1.2))
        for j in range(-2, 3):
            half = w / 2.0 * math.sqrt(max(0.0, 1 - (j / 2.7) ** 2))
            for i in range(w):
                if abs(i + 0.5 - w / 2.0) <= half:
                    r = math.hypot((i + 0.5 - w / 2.0) / (w / 2.0), j / 2.7)
                    px[x + i + off, y + j] = (PALE if 0.35 < r < 0.7 else WOOD[5] if r <= 0.35 else WOOD[3]) + (255,)


def beam(im, x, y, w, h, seed):
    """A squared beam lying across: its top edge lit, its face darker, its ends sawn."""
    px = im.load()
    for i in range(w):
        sag = int(round(math.sin(i / float(w) * math.pi) * 1.6))
        for j in range(h):
            if j < 3:
                k = 4.6 + (h2(i // 7, j, seed) - 0.5) * 1.2
            else:
                k = 2.7 - 0.9 * (j - 3) / float(h - 3) + (h2(i // 11, j, seed + 1) - 0.5) * 1.6
            if h2(i // 13, j // 2, seed + 2) > 0.9:
                k -= 1.4
            px[x + i, y + j + sag] = WOOD[max(0, min(5, int(round(k))))] + (255,)
        if i in (0, 1, w - 1, w - 2):
            for j in range(3, h):
                px[x + i, y + j + sag] = WOOD[4] + (255,)


def board(im, x0, y0, x1, y1, wide, seed):
    """A plank from one place to another, nailed at both ends."""
    px = im.load()
    far = math.hypot(x1 - x0, y1 - y0)
    ux, uy = (x1 - x0) / far, (y1 - y0) / far
    for y in range(im.height):
        for x in range(im.width):
            a = (x - x0) * ux + (y - y0) * uy
            b = -(x - x0) * uy + (y - y0) * ux
            rag = 2.0 * h2(int(b) + 40, seed)
            if a < -4 + rag or a > far + 4 - rag or abs(b) > wide / 2.0:
                continue
            k = 3.6 + (h2(int(a) // 9, int(b + 20), seed) - 0.5) * 1.8 - (1.3 if b > wide / 2.0 - 1.6 else 0) + (1.0 if b < -wide / 2.0 + 1.2 else 0)
            px[x, y] = WOOD[max(1, min(5, int(round(k))))] + (255,)
    for a in (1.5, far - 1.5):
        for b in (-1.6, 1.6):
            x, y = int(round(x0 + ux * a - uy * b)), int(round(y0 + uy * a + ux * b))
            px[x, y] = IRON[3] + (255,)
            px[x, y + 1] = IRON[0] + (255,)


def shaft():
    w, h = 108, 80
    im = G.new(w, h)
    prop(im, 4, 14, 11, 62, 11)
    prop(im, w - 15, 14, 11, 62, 12)
    beam(im, 1, 5, w - 2, 12, 14)
    # the braces in its corners
    board(im, 16, 30, 26, 19, 5, 15)
    board(im, w - 17, 30, w - 27, 19, 5, 16)
    G.moss(im, [(1, 4, 16, 4), (70, 4, 18, 4), (4, 66, 9, 8), (94, 68, 9, 6)], 17)
    G.no_sole(G.outline(im)) if hasattr(G, "outline") else None
    return im, (w // 2, 75)


def boards():
    w, h = 108, 80
    im = G.new(w, h)
    board(im, 9, 28, 99, 58, 9, 21)
    board(im, 99, 31, 9, 62, 9, 22)
    # the board in the middle, hung on both: a long thing winding out of a hole is cut in it
    px = im.load()
    for y in range(30, 56):
        for x in range(33, 76):
            if (x in (33, 75) and y in (30, 55)):
                continue
            k = 4.2 + (h2(x // 10, y // 2, 25) - 0.5) * 1.5 - (1.4 if y > 53 else 0) + (0.8 if y < 32 else 0)
            px[x, y] = WOOD[max(2, min(5, int(round(k))))] + (255,)
    for x, y in ((35, 32), (73, 32), (35, 53), (73, 53)):
        px[x, y] = IRON[3] + (255,)
    pts = []
    for k in range(90):
        t = k / 89.0
        pts.append((39 + t * 27, 43 + math.sin(t * 9.4) * (5.6 - 2.4 * t)))
    for k, (x, y) in enumerate(pts):
        for d in range(2 if k < 12 else 3):
            px[int(x), int(y) + d] = CUT + (255,)
        px[int(x), int(y) + (2 if k < 12 else 3)] = PALE + (255,)
    for x, y in ((67, 41), (68, 40), (69, 40), (70, 41), (68, 45), (69, 46), (70, 45), (66, 43), (67, 43), (67, 44)):     # its jaws, open
        px[x, y] = CUT + (255,)
    G.no_sole(G.outline(im)) if hasattr(G, "outline") else None
    return im, (w // 2, 75)


def side(shut):
    """End on: the far prop, the beam from it towards us, the near prop."""
    w, h = 20, 150
    im = G.new(w, h)
    if shut:
        for y0, seed in ((52, 31), (74, 32)):
            for j in range(80):
                for i in range(4):
                    k = 3.8 - i * 0.7 + (h2(i, j // 8, seed) - 0.5) * 1.6
                    im.putpixel((3 + i if seed == 31 else 13 + i, y0 + j - 20), WOOD[max(1, min(5, int(round(k))))] + (255,))
    px = im.load()
    if not shut:
        prop(im, 5, 84, 11, 62, 11)
        for j in range(88):                       # (the beam's top)
            for i in range(11):
                k = 4.4 - 0.25 * i + (h2(i, j // 9, 34) - 0.5) * 1.8
                if i in (0, 10):
                    k -= 1.6
                px[5 + i, 6 + j] = WOOD[max(1, min(5, int(round(k))))] + (255,)
        for i in range(11):
            for j in range(9):
                px[5 + i, 94 + j] = (PALE if 2 < i < 8 and 2 < j < 7 else WOOD[4]) + (255,)
        G.moss(im, [(5, 20, 9, 14), (5, 70, 9, 10)], 35)
    G.no_sole(G.outline(im)) if hasattr(G, "outline") else None
    return im, (10, 105)


def main():
    pieces = {"shaft": shaft(), "boards": boards(), "shaft_side": side(False), "boards_side": side(True)}
    wide = 220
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
    book = {"px": 1, "pieces": {}}
    for name in sorted(places):
        x, y, im, foot = places[name]
        sheet.paste(im, (x, y))
        book["pieces"][name] = {"box": [x, y, im.width, im.height], "foot": list(foot)}
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, "deep.png"))
    with open(os.path.join(OUT, "deep.json"), "w") as f:
        json.dump(book, f, indent=1)
        f.write("\n")
    if "--preview" in sys.argv:
        pv = Image.new("RGBA", (330, 180), (86, 92, 60, 255))
        face = Image.open(os.path.join(LAND, "top_grey.png")).convert("RGBA")
        pv.paste(face.crop((0, 0, 330, 100)), (0, 0))
        for at, names in ((60, ["shaft", "boards"]), (180, ["shaft"])):
            for n in names:
                im, foot = pieces[n]
                pv.alpha_composite(im, (at - foot[0], 110 - foot[1]))
        for at, names in ((260, ["boards_side", "shaft_side"]), (300, ["shaft_side"])):
            for n in names:
                im, foot = pieces[n]
                pv.alpha_composite(im, (at - foot[0], 120 - foot[1]))
        pv.resize((990, 540), Image.NEAREST).convert("RGB").save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
