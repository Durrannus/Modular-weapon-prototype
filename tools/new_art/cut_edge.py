#!/usr/bin/env python3
"""What of Hollowoak Forest comes out along the ways to it (scripts/highlands/forest_edge.gd), on a small sheet of its own,
so that a world without a forest near does not read the forest's big one. Every piece is art/forest/'s own, a whole
tree in one picture; the leaves on the ground have the colours of its painted litter; the shade is dithered
as every shadow there is. Run it after cut_forest.py, then Godot's --import.
    python3 tools/new_art/cut_edge.py [--preview file.png]"""
import json, math, random, sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2] / "art" / "forest"
PIECES = ["oak_a", "oak_b", "oak_c", "fern_a", "fern_b", "fern_tall", "mush_a", "mush_b", "hazel", "holly"]
DRIFTS = [(150, 84), (120, 96), (178, 70), (96, 60), (70, 44), (210, 110)]      # pixels (40 to a tile)
FEW = [(38, 24), (34, 30), (46, 22)]       # (a handful, for corners and bays too narrow for a drift)
SHADE = (420, 260)
MOUND = (320, 208)


def whole(trees, feet, p):
    x, y, w, h = p["rect"]
    out = trees.crop((x, y, x + w, y + h))
    if p["feet"].get("moss"):
        fx, fy, fw, fh, down = p["feet"]["moss"]
        out.alpha_composite(feet.crop((fx, fy, fx + fw, fy + fh)).crop((0, 0, w, min(fh, h - down))), (0, down))
    if "leaves" in p:
        x, y, w, h = p["leaves"]
        out.alpha_composite(trees.crop((x, y, x + w, y + h)))
    return out


def leaf_colours(litter):
    """The brightest and most coloured of the painted litter: its single leaves."""
    px = [p for p in litter.getdata() if p[0] > 100 and p[0] > p[1] * 1.18]
    px.sort(key=sum)
    return px[len(px) // 5::max(len(px) // 60, 1)]


LEAVES = ["xx.\n.xx", ".xx\nxx.", "xxx\n.x.", ".x.\nxxx", "xx\nxx\n.x", ".x\nxx\nx.", "xxxx\n.xx."]


def drift(colours, size, dice):
    """Fallen leaves, blown together: many in its middle, single ones at its rim. A leaf has a dark side under it."""
    w, h = size
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    px = out.load()
    lobes = [(dice.uniform(0.32, 0.68), dice.uniform(0.35, 0.65)) for _ in range(3)]
    for _ in range(w * h // 58):
        u, v = dice.choice(lobes)
        x, y = int((dice.gauss(u, 0.15)) * w), int((dice.gauss(v, 0.16)) * h)
        c = dice.choice(colours)
        dim = dice.uniform(0.85, 1.3)
        c = tuple(min(int(q * dim), 255) for q in c)
        for dy, line in enumerate(dice.choice(LEAVES).split("\n")):
            for dx, on in enumerate(line):
                if on == "x" and 0 <= x + dx < w and 0 <= y + dy < h - 1:
                    px[x + dx, y + dy] = c + (255,)
                    if px[x + dx, y + dy + 1][3] == 0:
                        px[x + dx, y + dy + 1] = (24, 26, 14, 110)
    return out


def shade():
    w, h = SHADE
    out = Image.new("RGBA", SHADE, (0, 0, 0, 0))
    px = out.load()
    for y in range(h):
        for x in range(w):
            d = math.hypot((x + 0.5 - w / 2) / (w / 2), (y + 0.5 - h / 2) / (h / 2))
            v = min(max((1 - d) / 0.8, 0), 1) * 8
            step = math.floor(v + ((x * 5 + y * 3 + (x ^ y) * 2) % 8) / 8) / 8
            px[x, y] = (9, 20, 14, int(255 * 0.34 * min(step, 1)))
    return out


BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def mound():
    """What a tree on top of the rock stands on: moss and leaves round its foot, then mossy rock, going out into the dark."""
    w, h = MOUND
    moss = Image.open(ROOT / "ground" / "moss_a.png").convert("RGB")
    rock = Image.open(ROOT / "ground" / "top_forest.png").convert("RGB")
    out = Image.new("RGBA", MOUND, (0, 0, 0, 0))
    px, a, b = out.load(), moss.load(), rock.load()
    wob = [random.Random(5 + k).uniform(-0.09, 0.09) for k in range(24)]
    for y in range(h):
        for x in range(w):
            u, v = (x + 0.5 - w / 2) / (w / 2), (y + 0.5 - h / 2) / (h / 2)
            turn = (math.atan2(v, u) / math.tau * 24) % 24
            k = int(turn) % 24
            d = math.hypot(u, v) + wob[k] + (wob[(k + 1) % 24] - wob[k]) * (turn % 1)
            grain = ((x * 5 + y * 3 + (x ^ y) * 2) % 8) / 8
            c = a[(x + 130) % 512, (y + 300) % 512] if d + (grain - 0.5) * 0.16 < 0.46 else b[(x + 40) % 512, (y + 200) % 512]
            foot = 1 - 0.5 * max(0.0, 1 - math.hypot(u * 2.6, v * 2.8))          # (the shadow at its foot)
            lit = math.floor(max(0.0, min(1.0, (1 - d) / 0.62)) * 8 + grain) / 8 * foot * 0.92
            px[x, y] = tuple(int(q * lit) for q in c) + (255 if lit > 0.14 + BAYER[y % 4][x % 4] / 16 * 0.5 else 0,)      # (it thins out: what lies under it, the rock's lit rim, is never blackened)
    return out


def main():
    book = json.load(open(ROOT / "trees.json"))["pieces"]
    trees, feet = Image.open(ROOT / "trees.png").convert("RGBA"), Image.open(ROOT / "feet.png").convert("RGBA")
    dice = random.Random(41)
    litter = Image.open(ROOT / "ground" / "litter_a.png").convert("RGB")
    colours = leaf_colours(litter)
    cut = [(n, whole(trees, feet, book[n]), book[n]["foot"]) for n in PIECES]
    cut += [("drift_%d" % i, drift(colours, s, dice), [s[0] // 2, s[1] // 2]) for i, s in enumerate(DRIFTS)]
    dice = random.Random(97)
    cut += [("few_%d" % i, drift(colours, s, dice), [s[0] // 2, s[1] // 2]) for i, s in enumerate(FEW)]
    cut.append(("shade", shade(), [SHADE[0] // 2, SHADE[1] // 2]))
    cut.append(("mound", mound(), [MOUND[0] // 2, MOUND[1] // 2]))
    cut.sort(key=lambda c: -c[1].size[1])
    x = y = row = 0
    sheet = Image.new("RGBA", (1024, 1200), (0, 0, 0, 0))
    out = {}
    for name, pic, foot in cut:
        w, h = pic.size
        if x + w > 1024:
            x, y, row = 0, y + row + 2, 0
        sheet.paste(pic, (x, y))
        out[name] = {"rect": [x, y, w, h], "foot": foot}
        x, row = x + w + 2, max(row, h)
    sheet = sheet.crop((0, 0, 1024, y + row))
    sheet.save(ROOT / "edge.png", optimize=True)
    json.dump({"note": "tools/new_art/cut_edge.py", "pieces": dict(sorted(out.items()))}, open(ROOT / "edge.json", "w"), indent=1)
    if "--preview" in sys.argv:
        back = Image.new("RGBA", sheet.size, (110, 122, 66, 255))
        back.alpha_composite(sheet)
        back.convert("RGB").save(sys.argv[sys.argv.index("--preview") + 1])
    print(sheet.size, len(out), "pieces")


main()
