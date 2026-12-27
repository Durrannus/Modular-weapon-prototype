#!/usr/bin/env python3
"""Bakes Darren's approved player weapon animations (7 December 2026, "Pass all approved to prototype builder") into
the game's sheets:

    tests/pictures/held/<body>_<item>_<metal>.png     one sheet per body, example weapon and metal
    art/body/held/held.json                     the book: rows, timings, the blow's frame, feet, the staff's tip

The frames come from the sprite thread's hand-off, /mnt/project-files/art/player-weapons-approved-v1/ (its README is
the hand-off: him = the man, her = the woman; two example weapons of each kind drawn into the frames), and the staff's
cast frames 12-14 from player-weapons-approved-v1-nobolt/ (the same drawing without the stand-in bolt, since the game
fires its own). Nothing is redrawn here: each frame is copied as it is, except that a copper or bronze example is
recoloured to another metal, colour for colour, by the same steps the game's own part pictures use for that metal
(MAPS below, read off art/swing/new/sword/blades/, where every blade exists in each metal). A tin example is never
recoloured (some of its tin shades are also on the woman's shirt).

A sheet has six rows and 18 columns of the weapon's canvas (sword and bow 96 x 96, hammer 128 x 110, staff 144 x 136):
rows 0-2 the standing-and-attack flow facing south (down), east (right) and north (up), rows 3-5 the eight walking
steps the same way. Facing west is east mirrored (never drawn). Flow columns: 0-7 standing, 8-9 readying, 10-15 the
blow, 16-17 back to standing (the hand-off's 18-21 repeat standing and are left out).

    python3 tools/new_art/cut_held.py          # writes into art/body/held/
Needs numpy and Pillow. Nothing here runs in the game.
"""
import json, os
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
SRC = "/mnt/project-files/art/player-weapons-approved-v1/"
NOBOLT = "/mnt/project-files/art/player-weapons-approved-v1-nobolt/"
OUT = os.path.join(ROOT, "art", "body", "held")
PICTURES = os.path.join(ROOT, "tests", "pictures", "held")      # (the checks' only, since 26 December 2026)
BODIES = {"man": "him", "woman": "her"}
DIRS = ["south", "east", "north"]
COLS = 18

# Each kind's two drawn examples, the head shapes each one stands for, and its canvas (the body's 96 x 96 box sits at
# `box` in it). The first example is the one whose body the feet are measured on (no weapon end near the feet).
KINDS = {
    "sword": {"items": {"copper_sabre": ["sabre", "falchion"], "bronze_broadsword": []}, "box": [0, 0],
              "feet_from": "copper_sabre", "hit": 13,
              "ms": [120] * 8 + [70, 70] + [90, 90, 140, 50, 110, 170] + [90, 90]},
    "hammer": {"items": {"tin_maul": [], "copper_warhammer": ["warhammer", "spiked"]}, "box": [16, 14],
               "feet_from": "tin_maul", "hit": 14,
               "ms": [120] * 8 + [80, 80] + [140, 90, 130, 50, 180, 120] + [90, 90]},
    "bow": {"items": {"tin_shortbow": [], "copper_recurve": ["recurve"]}, "box": [0, 0],
            "feet_from": "tin_shortbow", "hit": 14,
            "ms": [120] * 8 + [90, 90] + [110, 110, 260, 70, 130, 160] + [110, 110]},
    "staff": {"items": {"tin_crook": [], "copper_orb": ["orb"]}, "box": [24, 20],
              "feet_from": "tin_crook", "hit": 12,
              "ms": [120] * 8 + [90, 90] + [100, 130, 240, 90, 110, 120] + [100, 100]},
}
WALK_MS = 110
METALS = ["tin", "copper", "bronze"]
# copper or bronze -> each other metal: the job each shade does (dark, shade, low, face, rim, glint, and the second
# low tone), as the game's tin, copper and bronze blades have them.
RAMP = {"copper": ["3e1e1c", "6a3430", "864630", "a05a34", "cf8a48", "f0c070", "934f32"],
        "bronze": ["4a2c2a", "70482e", "83603a", "96703a", "dcba74", "f8e8b8", "8d6838"],
        "tin":    ["4a473d", "545344", "80705e", "a8987c", "b4b8bc", "d8dad6", "8e8e84"]}


def hexc(s):
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))


def recolour(a, src, dst):
    if src == dst:
        return a
    out = a.copy()
    rgb = a[..., :3]
    for s, d in zip(RAMP[src], RAMP[dst]):
        m = np.all(rgb == np.array(hexc(s), np.uint8), axis=-1) & (a[..., 3] > 0)
        out[..., :3][m] = hexc(d)
    return out


def frame(who, item, name):
    p = NOBOLT + "%s/%s/%s.png" % (who, item, name)
    if not os.path.exists(p):
        p = SRC + "%s/%s/%s.png" % (who, item, name)
    return np.array(Image.open(p).convert("RGBA"))


def feet(who, item, d, box):
    """Where the feet stand in the canvas: the middle of the lowest rows of the standing frames, 3 px under them (the
    base bodies' books stand the same way: origin 3 px under the lowest pixel)."""
    bots, xs = [], []
    for f in range(8):
        a = frame(who, item, "flow_%s_%02d" % (d, f))[..., 3] > 0
        ys = np.nonzero(a.any(1))[0]
        b = int(ys.max())
        bots.append(b)
        xx = np.nonzero(a[b - 4:b + 1].any(0))[0]
        xs.append((xx.min() + xx.max()) / 2.0)
    return [int(round(float(np.mean(xs)))), min(bots) + 3]


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(PICTURES, exist_ok=True)
    book = {"note": "Darren's approved player weapon animations (sprite thread hand-off, 7 Dec 2026), baked by "
                    "tools/new_art/cut_held.py. Rows: flow south, east, north, then walk south, east, north (west = east "
                    "mirrored). Flow columns 0-7 standing, 8-9 readying, 10-15 the blow, 16-17 back. 'ms' are the "
                    "approved frame times; 'hit' is the column the blow lands (the arrow or bolt leaves) on. Two "
                    "examples of each kind are drawn; a copper or bronze one is recoloured to the weapon's metal.",
            "rows": ["flow_south", "flow_east", "flow_north", "walk_south", "walk_east", "walk_north"],
            "cols": COLS, "walk_ms": WALK_MS, "kinds": {}, "items": {}, "bodies": {}}
    for kind, k in KINDS.items():
        book["kinds"][kind] = {"ms": k["ms"], "hit": k["hit"], "box": k["box"]}
        for item, shapes in k["items"].items():
            book["items"][item] = {"kind": kind, "metal": item.split("_")[0], "shapes": shapes}
    for body, who in BODIES.items():
        bb = book["bodies"][body] = {}
        for kind, k in KINDS.items():
            ft = {d: feet(who, k["feet_from"], d, k["box"]) for d in DIRS}
            for item in k["items"]:
                src = item.split("_")[0]
                h, w = frame(who, item, "flow_south_00").shape[:2]
                sheets = {}
                for metal in METALS:
                    if metal != src and src == "tin":
                        continue
                    sheet = np.zeros((h * 6, w * COLS, 4), np.uint8)
                    for r, d in enumerate(DIRS):
                        for c in range(COLS):
                            sheet[r * h:(r + 1) * h, c * w:(c + 1) * w] = recolour(frame(who, item, "flow_%s_%02d" % (d, c)), src, metal)
                        for c in range(8):
                            sheet[(3 + r) * h:(4 + r) * h, c * w:(c + 1) * w] = recolour(frame(who, item, "walk_%s_%d" % (d, c)), src, metal)
                    name = "%s_%s_%s.png" % (body, item, metal)
                    Image.fromarray(sheet).save(os.path.join(PICTURES, name), optimize=True)
                    sheets[metal] = name
                info = {"cell": [w, h], "feet": ft, "sheets": sheets}
                if kind == "staff":
                    # Where the bolt leaves: the staff's tip on the thrust (the hit column), in the canvas.
                    tr = json.load(open(SRC + "%s/%s/flow_track.json" % (who, item)))
                    n = k["hit"] - 10
                    info["tip"] = {d: [round(tr["cast_%s_%d" % (d, n)]["tip"][0] + k["box"][0], 1),
                                       round(tr["cast_%s_%d" % (d, n)]["tip"][1] + k["box"][1], 1)] for d in DIRS}
                bb[item] = info
                print(body, item, w, h, ft, sorted(sheets))
    json.dump(book, open(os.path.join(OUT, "held.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
