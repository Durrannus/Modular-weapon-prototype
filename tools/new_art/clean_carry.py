#!/usr/bin/env python3
"""The little hand dot (30 December, Darren: "that little hand dot is still there randomly on some").

    python3 tools/new_art/clean_carry.py [--check]

Walking down with something in the hand, the far arm swings back behind the body. On a few steps a scrap of its hand still
showed beside the hip with no arm to it, 4 to 12 pixels of skin that came and went. This takes the scrap out of every
art/body/tools/<body>_..._carry.png, so that the arm is out of sight there, as it already is on the steps between.
The hand-offs are read only and keep theirs. Run it after a carry sheet is copied in, then
`make_looks.py --only _carry` (which cleans the haircuts' sheets with the same rule), then tools/shrink_png.py.
--check: writes nothing, ends with 1 if a sheet still has a scrap.

A step is changed only where the pixels are the ones this was made for, so a new body is reported, never cut by mistake.
"""
import hashlib, os, sys

sys.dont_write_bytecode = True

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CELL_W, CELL_H, ROW = 128, 122, 3      # (walk_south: art/body/tools/carry.json)
EDGE = 70                              # (the body's own edge at the hip; the scrap is past it)
BOX = (70, 72, 76, 84)                 # (what is looked at: x from, y from, x to, y to)
# body: its outline, and for each step the rows with a scrap in them
SCRAPS = {
    "man": ((26, 17, 18, 255), {2: (73, 83), 3: (76, 79), 6: (74, 82)}),
    "woman": ((11, 10, 9, 255), {2: (74, 83), 6: (73, 82)}),
}


# The pixels round the scrap before and after, for each step.
MARKS = {
    "man": {2: ("7826c8db0b32", "659f0936fada"), 3: ("bca696d3f321", "6673f1bd619a"), 6: ("ef0faff4515d", "6bd751bf7880")},
    "woman": {2: ("9170fff6ead8", "60441c8364ef"), 6: ("64339444518b", "bca93f98d6c2")},
}


def _cell(px, step):
    y, x = ROW * CELL_H, step * CELL_W
    return px[y:y + CELL_H, x:x + CELL_W]


def _mark(cell):
    x0, y0, x1, y1 = BOX
    b = cell[y0:y1, x0:x1].copy()
    b[b[..., 3] == 0] = 0
    return hashlib.md5(b.tobytes()).hexdigest()[:12]


def _clean_cell(cell, line, rows):
    for y in range(rows[0], rows[1] + 1):
        cell[y, EDGE + 1:BOX[2]] = 0
        if int(cell[y, EDGE, :3].max()) > 60 or cell[y, EDGE, 3] == 0:
            cell[y, EDGE] = line


def _clean_region(region, cell, line, rows):
    for y in range(rows[0], rows[1] + 1):
        region[y, EDGE + 1:BOX[2]] = 0
        if tuple(int(v) for v in cell[y, EDGE]) == line:
            region[y, EDGE] = 0


def clean(sheet, px, region=None):
    """The scraps taken out of `px` (the whole sheet, RGBA, changed in place) and out of its regions (what is skin, what
    is shirt). -> [the steps mended, the steps already clean, the steps that are not as expected]."""
    body = os.path.basename(sheet).split("_")[0]
    out = [[], [], []]
    if not sheet.endswith("_carry.png") or body not in SCRAPS or px.shape[0] < (ROW + 1) * CELL_H:
        return out
    line, steps = SCRAPS[body]
    for step, rows in steps.items():
        cell = _cell(px, step)
        mark = _mark(cell)
        if mark not in MARKS[body][step]:
            out[2].append(step)
            continue
        if mark == MARKS[body][step][0]:
            _clean_cell(cell, line, rows)
            out[0].append(step)
        else:
            out[1].append(step)
        if region is not None:
            _clean_region(_cell(region, step), cell, line, rows)
    return out


def main():
    check, bad = "--check" in sys.argv, 0
    folder = f"{ROOT}/art/body/tools"
    for f in sorted(os.listdir(folder)):
        if not f.endswith("_carry.png"):
            continue
        px = np.array(Image.open(f"{folder}/{f}").convert("RGBA"))
        mended, clean_now, odd = clean(f, px)
        if mended and not check:
            Image.fromarray(px).save(f"{folder}/{f}", optimize=True)
        bad += len(odd) + (len(mended) if check else 0)
        print(f, "mended" if not check else "still has a scrap at", mended, "clean", clean_now, "NOT AS EXPECTED" if odd else "", odd or "")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
