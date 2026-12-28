#!/usr/bin/env python3
"""STAND-INS for the first walk through Hollowoak Forest. art/forest/pegs.png: the pegs that say "something of this kind will be here", 18 x 30 each, a strip of cloth in the kind's
colour (forest_things.gd KINDS, the same order; the map's dots have the same colours).
From the repo's top; then tools/shrink_png.py and Godot's --import.   python3 tools/new_art/make_forest_pegs.py
"""
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "art", "forest")
CLOTH = ["b8483a", "c07a3c", "d8b85c", "b87a9a", "7fa05c", "6f9fae", "8a72b0"]      # fight, trap, find, site, gather, stag, spark
WOOD = [(58, 40, 30), (104, 74, 50), (136, 100, 68)]
INK = (16, 12, 14, 255)


def pegs():
    out = Image.new("RGBA", (18 * len(CLOTH), 30))
    for k, c in enumerate(CLOTH):
        rgb = [int(c[i:i + 2], 16) for i in (0, 2, 4)]
        im = Image.new("RGBA", (18, 30))
        p = im.load()
        for y in range(3, 28):                            # the peg
            for i, tone in enumerate((WOOD[2], WOOD[1], WOOD[0])):
                p[3 + i, y] = tone + (255,)
        p[4, 2] = WOOD[2] + (255,)
        for y in range(9):                                # the cloth: folds, its end torn
            for x in range(10 - (y % 3 == 1) * 2 - (y > 6)):
                fold = 1.12 if (x + y // 3) % 5 == 1 else 0.78 if (x + y // 3) % 5 == 3 else 1.0
                p[6 + x, 5 + y] = tuple(min(255, int(v * fold)) for v in rgb) + (255,)
        solid = {(x, y) for x in range(18) for y in range(30) if p[x, y][3]}
        for x, y in solid:
            for u, v in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if (x + u, y + v) not in solid and 0 <= x + u < 18 and 0 <= y + v < 28:
                    p[x + u, y + v] = INK
        out.paste(im, (18 * k, 0))
    out.save(os.path.join(OUT, "pegs.png"))


if __name__ == "__main__":
    pegs()
    print("wrote pegs.png")
