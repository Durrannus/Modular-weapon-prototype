#!/usr/bin/env python3
"""The animals and the bat in the painted look (version 129).

The art thread's batch 2 hand-off (/mnt/project-files/art/highlands-world-pl-v1/batch2-v1/, read only) drew ONE
standing still of each animal, seen from the side facing right (the bat from the front). There is no walk and no
other move yet, so every strip the game asks for is made here from that one still: a bob while walking, hops while
running, a lift while flying, a recoil when hit, a fall onto its back when it dies, a sink into the ground for the
badger's dig. Claude's way of using the stills until walks are drawn (Darren, 16 December: "You pick").

Writes art/foes/painted_wild.png and painted_wild.json: one book of "actors" by the game's kinds, in the moor book's
form ("frame", "origin_feet", "strips" of boxes), with "px" 0.8 (one picture pixel to 0.8 world units, the new look)
and "sheet" (the picture the boxes are in).

Since version 180 the walks (the hare's "run", "move", the bat's "fly") are drawn ones. This writes the bobbing
ones back, so run tools/new_art/cut_animals.py after it.

    python3 tools/new_art/cut_wild.py
"""
import json
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, "..", ".."))
PIECES = "/mnt/project-files/art/highlands-world-pl-v1/batch2-v1/picked/pieces"
OUT_PNG = os.path.join(REPO, "art", "foes", "painted_wild.png")
OUT_JSON = os.path.join(REPO, "art", "foes", "painted_wild.json")

PAD_L, PAD_R, PAD_T, PAD_B = 6, 6, 18, 2      # room round the still for the moves below

# A frame is (dx, dy, how): how is "" (the still moved), "v" (turned over: on its back) or a share sunk into the ground.
STILL = [(0, 0, "")]
WALK = [(0, 0, ""), (0, -1, ""), (0, 0, ""), (0, -1, "")]
HIT = [(-2, 0, ""), (-1, 0, "")]
DEATH = [(0, 0, ""), (0, 0, "v")]
STRIPS = {
    # name: {strip: (frames, fps)}
    "common": {"idle": (STILL, 2), "move": (WALK, 8), "hit": (HIT, 12), "death": (DEATH, 6)},
    "rock_hare": {"run": ([(0, 0, ""), (0, -3, ""), (0, -5, ""), (0, -3, "")], 10)},
    "ptarmigan": {"flush": ([(0, -3, ""), (0, -7, ""), (0, -11, "")], 12), "fly": ([(0, -12, ""), (0, -14, "")], 10)},
    "goat": {"graze": ([(0, 0, ""), (0, 1, "")], 2)},
    "boar": {"charge_windup": ([(-1, 0, ""), (1, 0, "")], 6), "charge": ([(0, 0, ""), (0, -2, ""), (0, -1, "")], 12)},
    "badger": {"bite": ([(-1, 0, ""), (3, 0, ""), (1, 0, "")], 10), "dig": ([(0, 0, 0.25), (0, 0, 0.5), (0, 0, 0.75), (0, 0, 1.0)], 8)},
    "capercaillie": {"display": ([(0, 0, ""), (0, -1, "")], 3), "flee": ([(0, 0, ""), (0, -3, ""), (0, -4, ""), (0, -2, "")], 12)},
    "bat": {"fly": ([(0, 0, ""), (0, -1, ""), (0, -2, ""), (0, -1, "")], 12), "dive": ([(0, 0, ""), (1, 0, "")], 12), "roost": ([(0, 0, "v")], 2)},
}
# The game's kind: the hand-off's piece (a second picture of a kind is "<kind>_b": the game picks it for every other one).
ACTORS = {
    "rock_hare": "hare", "ptarmigan": "ptarmigan_a", "ptarmigan_b": "ptarmigan_b", "goat": "goat",
    "boar": "boar", "badger": "badger", "capercaillie": "capercaillie", "bat": "bat",
}


def frame_of(still, foot_y, fw, fh, ox, oy, f):
    dx, dy, how = f
    out = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    pic = still
    if how == "v":
        pic = still.transpose(Image.FLIP_TOP_BOTTOM)
        # on its back: the picture turned over, its new bottom (the old top) on the ground line
        top = oy - (still.height - 1)
        out.alpha_composite(pic, (ox + dx, top + dy))
        return out
    sink = how if isinstance(how, float) else 0.0
    top = oy - foot_y + dy + int(round(sink * still.height))
    out.alpha_composite(pic, (ox + dx, top))
    if sink > 0.0:
        # nothing below the ground line shows
        for y in range(oy + 1, fh):
            for x in range(fw):
                out.putpixel((x, y), (0, 0, 0, 0))
    return out


def main():
    book = json.load(open(os.path.join(PIECES, "pieces.json")))["pieces"]
    rows = []
    actors = {}
    for kind, piece in ACTORS.items():
        info = book[piece]
        still = Image.open(os.path.join(PIECES, piece + ".png")).convert("RGBA")
        w, h = still.size
        fw, fh = w + PAD_L + PAD_R, h + PAD_T + PAD_B
        base = kind[:-2] if kind.endswith("_b") else kind
        strips = dict(STRIPS["common"])
        strips.update(STRIPS.get(base, {}))
        if base == "rock_hare":
            strips.pop("move")       # the hare only bounds (wild.gd plays "run" where there is no "move")
        ox, oy = PAD_L, PAD_T + int(info["foot"][1])
        if base == "bat":
            origin = [PAD_L + w // 2, PAD_T + h // 2]      # it flies: its origin is its middle, as the old bat's
        else:
            origin = [PAD_L + int(info["stands_x"]), oy]
        actors[kind] = {"frame": [fw, fh], "origin_feet": origin, "px": 0.8, "sheet": "foes/painted_wild.png",
                        "piece": piece, "strips": {}}
        for name, (frames, fps) in strips.items():
            row = [frame_of(still, int(info["foot"][1]), fw, fh, ox, PAD_T + int(info["foot"][1]), f) for f in frames]
            rows.append((kind, name, row, fps))
    width = max(len(r[2]) * r[2][0].width for r in rows)
    height = sum(r[2][0].height for r in rows)
    sheet = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    y = 0
    for kind, name, row, fps in rows:
        fw, fh = row[0].size
        for i, fr in enumerate(row):
            sheet.alpha_composite(fr, (i * fw, y))
        actors[kind]["strips"][name] = {"frames": len(row), "fps": fps, "box": [0, y, fw * len(row), fh]}
        y += fh
    sheet.save(OUT_PNG)
    note = ("The animals and the bat in the painted look (version 129, tools/new_art/cut_wild.py): the art thread's one "
            "still of each (batch2-v1, Claude's picks), every strip made from it (a bob, hops, a lift, a recoil, a "
            "fall onto its back, the badger's sink). Facing right; the bat from the front. px 0.8.")
    json.dump({"note": note, "actors": actors}, open(OUT_JSON, "w"), indent=1)
    print("wrote", OUT_PNG, sheet.size, "and", len(actors), "actors")


if __name__ == "__main__":
    sys.dont_write_bytecode = True
    main()
