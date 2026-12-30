#!/usr/bin/env python3
"""The little hand dot (30 December, Darren: "that little hand dot is still there randomly on some").

    python3 tools/new_art/clean_carry.py [--check]

Walking down with something in the hand, the far arm swings back behind the body. On a few steps a scrap of its hand still
showed beside the hip with no arm to it, 4 to 12 pixels of skin that came and went. This takes the scrap out of every
art/body/tools/<body>_..._carry.png, so that the arm is out of sight there, as it already is on the steps between.
The hand-offs are read only and keep theirs. Run it after a carry sheet is copied in, then
`make_looks.py --only _carry` (which cleans the haircuts' sheets with the same rule), then tools/shrink_png.py.
--check: writes nothing, ends with 1 if a sheet still has a scrap.

The approved walks with the sword and the bow have the same scrap on the same steps. Those sheets
(art/body/hand/<body>_<kind>_under.png) are never written: a cleaned copy goes beside each, `.._under_clean.png`, and
scripts/weapon/hand_art.gd `CLEANED` says which the game draws. After cut_hand.py: this, then
`make_looks.py --only _under_clean`, then tools/shrink_png.py. (The staff and the hammer keep both hands on them.)

A step is changed only where the pixels are the ones this was made for, so a new body is reported, never cut by mistake.
"""
import hashlib, os, sys

sys.dont_write_bytecode = True

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LINE = {"man": (26, 17, 18, 255), "woman": (11, 10, 9, 255)}      # (each body's outline)

# For a kind of sheet: "cell" its cells, "row" the walk down, "box" what is looked at (x from, y from, x to, y to), and for
# each body "edge" (its own edge at the hip; the scrap is past it), "steps" (each step's rows with a scrap in them) and
# "marks" (the pixels in the box before and after).
CARRY = {"cell": (128, 122), "row": 3, "box": (70, 72, 76, 84),      # (art/body/tools/carry.json)
    "man": {"edge": 70, "steps": {2: (73, 83), 3: (76, 79), 6: (74, 82)},
        "marks": {2: ("7826c8db0b32", "659f0936fada"), 3: ("bca696d3f321", "6673f1bd619a"), 6: ("ef0faff4515d", "6bd751bf7880")}},
    "woman": {"edge": 70, "steps": {2: (74, 83), 6: (73, 82)},
        "marks": {2: ("9170fff6ead8", "60441c8364ef"), 6: ("64339444518b", "bca93f98d6c2")}}}
SWORD = {"cell": (96, 96), "row": 3, "box": (57, 50, 63, 62),      # (art/body/hand/hand.json)
    "man": {"edge": 57, "steps": {2: (52, 60), 3: (53, 57), 6: (51, 59)}, "marks": {2: ("5cdaf64e0871", "cc3a4853c9eb"), 3: ("868607130e12", "90f83e293ee5"), 6: ("94c3288cb069", "eed4dd44d9f1")}},
    "woman": {"edge": 58, "steps": {2: (52, 59), 6: (52, 58)}, "marks": {2: ("6ae6325be111", "5683b8a78a0f"), 6: ("2c6efdd388eb", "98178cf1f238")}}}
BOW = {"cell": (96, 96), "row": 3, "box": (57, 50, 63, 62),
    "man": {"edge": 57, "steps": {2: (52, 59), 3: (53, 57), 6: (51, 58)}, "marks": {2: ("420e9f909c70", "8c143c64c2d8"), 3: ("ae3c5d5e00e2", "b1f5f90a921c"), 6: ("52acbe5f0c70", "17cab6cd87da")}},
    "woman": {"edge": 58, "steps": {2: (53, 58), 6: (53, 58)}, "marks": {2: ("6ad3ec115798", "3fec8915222f"), 6: ("b5364688c7da", "73577690a3d6")}}}


def rule(sheet):
    """What is known of this sheet's scraps: [its kind of sheet, its body's name], or None."""
    name = os.path.basename(sheet)
    body = name.split("_")[0]
    if body not in LINE:
        return None
    if name.endswith("_carry.png"):
        return [CARRY, body]
    return {f"{body}_sword_under_clean.png": [SWORD, body], f"{body}_bow_under_clean.png": [BOW, body]}.get(name)


def _cell(px, kind, step):
    w, h = kind["cell"]
    return px[kind["row"] * h:(kind["row"] + 1) * h, step * w:(step + 1) * w]


def _mark(cell, box):
    x0, y0, x1, y1 = box
    b = cell[y0:y1, x0:x1].copy()
    b[b[..., 3] == 0] = 0
    return hashlib.md5(b.tobytes()).hexdigest()[:12]


def _clean_cell(cell, line, rows, edge, to):
    for y in range(rows[0], rows[1] + 1):
        cell[y, edge + 1:to] = 0
        if int(cell[y, edge, :3].max()) > 60 or cell[y, edge, 3] == 0:
            cell[y, edge] = line


def _clean_region(region, cell, line, rows, edge, to):
    for y in range(rows[0], rows[1] + 1):
        region[y, edge + 1:to] = 0
        if tuple(int(v) for v in cell[y, edge]) == line:
            region[y, edge] = 0


def clean(sheet, px, region=None):
    """The scraps taken out of `px` (the whole sheet, RGBA, changed in place) and out of its regions (what is skin, what
    is shirt). -> [the steps mended, the steps already clean, the steps that are not as expected]."""
    out, known = [[], [], []], rule(sheet)
    if known is None:
        return out
    kind, body = known
    if px.shape[0] < (kind["row"] + 1) * kind["cell"][1]:
        return out
    line, own, to = LINE[body], kind[body], kind["box"][2]
    for step, rows in own["steps"].items():
        cell = _cell(px, kind, step)
        mark, marks = _mark(cell, kind["box"]), own["marks"].get(step, ("", ""))
        if mark not in marks:
            print("  ", os.path.basename(sheet), "step", step, "is", mark)
            out[2].append(step)
            continue
        if mark == marks[0]:
            _clean_cell(cell, line, rows, own["edge"], to)
            out[0].append(step)
        else:
            out[1].append(step)
        if region is not None:
            _clean_region(_cell(region, kind, step), cell, line, rows, own["edge"], to)
    return out


def pairs():
    """[the sheet read, the sheet written]: a carry sheet is written itself, an approved walk gets a copy."""
    tools, hand = f"{ROOT}/art/body/tools", f"{ROOT}/art/body/hand"
    out = [[f"{tools}/{f}", f"{tools}/{f}"] for f in sorted(os.listdir(tools)) if f.endswith("_carry.png")]
    for body in LINE:
        for kind in ("sword", "bow"):
            out.append([f"{hand}/{body}_{kind}_under.png", f"{hand}/{body}_{kind}_under_clean.png"])
    return out


def main():
    check, bad = "--check" in sys.argv, 0
    for src, dst in pairs():
        name = os.path.basename(dst)
        if check and not os.path.exists(dst):
            print(name, "IS NOT THERE")
            bad += 1
            continue
        px = np.array(Image.open(dst if check else src).convert("RGBA"))
        mended, clean_now, odd = clean(name, px)
        if mended and not check:
            Image.fromarray(px).save(dst, optimize=True)
        bad += len(odd) + (len(mended) if check else 0)
        print(name, "mended" if not check else "still has a scrap at", mended, "clean", clean_now, "NOT AS EXPECTED" if odd else "", odd or "")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
