#!/usr/bin/env python3
"""Base building's STAND-IN pictures, copied as they are into the game (the build version after 140).

From the art threads' hand-offs, read only:
  /mnt/project-files/art/base-building-v1/        walls, floors, rock coverings, furniture, torch, Builder's Tool, icons
  /mnt/project-files/art/pips-room-v1/standin/    the one wooden door, tin lantern, bedroll, goat-hide rug, icons
into art/build/ (each piece its own file, so the final PixelLab art drops in under the same name, size and foot) and
art/items/<item>_icon.png (the 24 x 24 icons the inventory and the bar draw). No pixel is changed, but an icon taller or
wider than ICON_MOST loses its middle rows or columns, so that it stays inside its slot's frame like the tools' (the
Overseer's review, 23 December). The three stations' icons are made here (no art thread drew them): the painted station
made small, nearest pixel.

Run from the repository's root:  python3 tools/new_art/cut_build.py [--check]
Then tools/new_art/shrink_png.py art/build (pictures are packed without a pixel changed).
"""
import json
import os
import shutil
import sys

from PIL import Image

BASE = "/mnt/project-files/art/base-building-v1/"
PIP = "/mnt/project-files/art/pips-room-v1/standin/"
OUT = "art/build/"
ITEMS = "art/items/"

PIECES = [
    "wood_wall_face", "wood_wall_top", "wood_wall_top_upright", "stone_wall_face", "stone_wall_top",
    "plank_floor", "stone_floor", "wood_cover_face", "stone_cover_face",
    "table", "chair_front", "chair_back", "bed", "builders_tool",
    "wall_torch_0", "wall_torch_1", "wall_torch_2", "wall_torch_3", "wall_torch_cold",
]
PIP_PIECES = ["door_front", "door_open_front", "door_edge", "door_top", "tin_lantern_lit", "tin_lantern_cold", "bedroll", "goat_rug"]
# hand-off icon -> the item's id in the game (bag.gd)
ICONS = {
    BASE + "icons/wood_wall_icon.png": "wall_wood", BASE + "icons/stone_wall_icon.png": "wall_stone",
    BASE + "icons/plank_floor_icon.png": "floor_plank", BASE + "icons/stone_floor_icon.png": "floor_stone",
    BASE + "icons/wall_torch_icon.png": "wall_torch", BASE + "icons/table_icon.png": "table",
    BASE + "icons/chair_icon.png": "chair", BASE + "icons/bed_icon.png": "bed",
    BASE + "icons/builders_tool_icon.png": "builders_tool",
    PIP + "wooden_door_icon.png": "door_wood", PIP + "tin_lantern_icon.png": "tin_lantern",
    PIP + "bedroll_icon.png": "bedroll", PIP + "goat_rug_icon.png": "goat_rug",
}
STATIONS = ["workbench", "smelter", "anvil"]
ICON_MOST = 20                   # an icon's picture is at most this wide and tall in its 24 x 24 (a slot of the bar holds 20) ...
BLOCK_MOST = 16                  # ... and a piece that is a full square this, so the slot's frame and number show round it
BLOCKS = ["wall_wood", "wall_stone", "floor_plank", "floor_stone", "door_wood"]


def fit_icon(icon, most=ICON_MOST):
    """The icon with its middle columns and rows left out until it is `most` at most, in the middle of its 24 x 24."""
    pic = icon.crop(icon.getbbox())
    if pic.width <= most and pic.height <= most:
        return icon
    for turn in (False, True):
        side = pic.height if turn else pic.width
        if side <= most:
            continue
        a, b = most // 2, side - (most - most // 2)
        size = (pic.width, most) if turn else (most, pic.height)
        cut = Image.new("RGBA", size, (0, 0, 0, 0))
        cut.paste(pic.crop((0, 0, pic.width, a) if turn else (0, 0, a, pic.height)), (0, 0))
        cut.paste(pic.crop((0, b, pic.width, pic.height) if turn else (b, 0, pic.width, pic.height)), (0, a) if turn else (a, 0))
        pic = cut
    out = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    out.paste(pic, ((24 - pic.width) // 2, (24 - pic.height) // 2))
    return out


def most_of(src):
    return BLOCK_MOST if ICONS[src] in BLOCKS else ICON_MOST


def station_icon(name):
    book = json.load(open("art/highlands/painted/painted.json"))["objects"][name]
    x, y, w, h = book["rect"]
    pic = Image.open("art/highlands/painted/objects.png").convert("RGBA").crop((x, y, x + w, y + h))
    k = float(ICON_MOST) / max(w, h)
    small = pic.resize((max(1, round(w * k)), max(1, round(h * k))), Image.NEAREST)
    icon = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    icon.alpha_composite(small, ((24 - small.width) // 2, (24 - small.height) // 2))
    return icon


def main():
    check = "--check" in sys.argv
    os.makedirs(OUT, exist_ok=True)
    bad = 0
    pairs = [(BASE + n + ".png", OUT + n + ".png") for n in PIECES] + [(PIP + n + ".png", OUT + n + ".png") for n in PIP_PIECES]
    pairs += [(src, ITEMS + item + "_icon.png") for src, item in ICONS.items()]
    for src, dst in pairs:
        if check:
            want = Image.open(src).convert("RGBA")
            want = fit_icon(want, most_of(src)) if src in ICONS else want
            same = os.path.exists(dst) and want.tobytes() == Image.open(dst).convert("RGBA").tobytes()
            if not same:
                bad += 1
                print("NOT as handed over:", dst)
        else:
            shutil.copyfile(src, dst)
            icon = Image.open(src).convert("RGBA")
            if src in ICONS and fit_icon(icon, most_of(src)) is not icon:
                fit_icon(icon, most_of(src)).save(dst)
    if not check:
        for name in STATIONS:
            station_icon(name).save(ITEMS + name + "_icon.png")
        shutil.copyfile(BASE + "pieces.json", OUT + "pieces.json")
    print("%d pictures %s" % (len(pairs), "checked, %d differ" % bad if check else "copied, 3 station icons made"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
