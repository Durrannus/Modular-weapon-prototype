#!/usr/bin/env python3
"""The player grabbed, thrown and landing (version 122), and the falling scrap's lumps.

Darren approved the frames on 10 December (the art thread's frozen folders, read only):
  arena-v1/approved_player_grabbed/frames/<him|her>/<grabbed|thrown|landing>_<south|east|north|west>_<n>.png
  arena-v1/approved_player_grabbed/grip/grip_<him|her>.png     his fingers, drawn over the held player
  arena-v1/approved_red_grip/grip/grip_red_<him|her>.png       the same hand in his red form (approved 14 December,
                                                               version 124)
  arena-v1/approved_falling_scrap/chunks/chunk_<1..8>.png

Rattlecrown's grab is drawn facing left or right only (his fist is only measured in those views), and a held player
faces him, so the game uses the EAST frames (mirrored when he faces right). Writes art/body/grabbed/:
  <man|woman>_<move>_east.png   a strip of 96 x 96 cells
  grip_<man|woman>.png, grip_red_<man|woman>.png
  grabbed.json                  {cell, strips: {name: {file, frames, pts}}}: `pts` is, for each frame, the point of the
                                cell the game puts where the body is held: grabbed = the chest his fist holds (the
                                middle of the body, 16 px under the top of the head: the art thread's rule), thrown =
                                the body's middle, landing = the middle of its foot.
and the lumps to art/scrapyard/new/chunk_<n>.png.

  python3 tools/new_art/cut_grabbed.py
"""
import json
import os
import sys

from PIL import Image

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
from cut_rattlecrown import save_png  # noqa: E402

SRC = "/mnt/project-files/art/rattlecrown-pixellab-v1/arena-v1"
OUT = os.path.join(REPO, "art", "body", "grabbed")
WHO = {"man": "him", "woman": "her"}
MOVES = {"grabbed": 8, "thrown": 8, "landing": 12}
CELL = 96


def point(move, box):
    if move == "grabbed":
        return [(box[0] + box[2]) / 2.0, box[1] + 16.0]
    if move == "thrown":
        return [(box[0] + box[2]) / 2.0, (box[1] + box[3]) / 2.0]
    return [(box[0] + box[2]) / 2.0, float(box[3])]


def main():
    os.makedirs(OUT, exist_ok=True)
    strips = {}
    for who, theirs in WHO.items():
        for move, n in MOVES.items():
            sheet = Image.new("RGBA", (CELL * n, CELL), (0, 0, 0, 0))
            pts = []
            for i in range(n):
                im = Image.open("%s/approved_player_grabbed/frames/%s/%s_east_%d.png" % (SRC, theirs, move, i)).convert("RGBA")
                assert im.size == (CELL, CELL), im.size
                sheet.paste(im, (CELL * i, 0))
                pts.append(point(move, im.getbbox()))
            name = "%s_%s_east" % (who, move)
            save_png(sheet, os.path.join(OUT, name + ".png"))
            strips[name] = {"file": "body/grabbed/%s.png" % name, "frames": n, "pts": pts}
        save_png(Image.open("%s/approved_player_grabbed/grip/grip_%s.png" % (SRC, theirs)).convert("RGBA"), os.path.join(OUT, "grip_%s.png" % who))
        green = Image.open("%s/approved_player_grabbed/grip/grip_%s.png" % (SRC, theirs))
        red = Image.open("%s/approved_red_grip/grip/grip_red_%s.png" % (SRC, theirs)).convert("RGBA")
        assert red.size == green.size, (red.size, green.size)       # (the same canvas and place as the green hand)
        save_png(red, os.path.join(OUT, "grip_red_%s.png" % who))
    with open(os.path.join(OUT, "grabbed.json"), "w") as f:
        json.dump({"note": "Version 122: the player grabbed, thrown and landing (tools/new_art/cut_grabbed.py).", "cell": CELL, "strips": strips}, f, indent=1, sort_keys=True)
        f.write("\n")
    yard = os.path.join(REPO, "art", "scrapyard", "new")
    for i in range(1, 9):
        save_png(Image.open("%s/approved_falling_scrap/chunks/chunk_%d.png" % (SRC, i)).convert("RGBA"), os.path.join(yard, "chunk_%d.png" % i))
    print("%d strips, 2 grips and their red copies, 8 lumps" % len(strips))


if __name__ == "__main__":
    main()
