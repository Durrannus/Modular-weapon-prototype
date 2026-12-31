#!/usr/bin/env python3
"""The crafting stations' upgraded pictures and every station's snowy one, on a sheet of their own (stand-ins).

From the art thread's hand-offs hollowoak-stations-v1 (each station's second step) and stations-snow-v1 (today's
stations with snow on them): art/highlands/painted/stations2.png and .json (the smelter, the workbench and the anvil,
which stand on the land), art/build/ (the brewing stand, a piece of base building) and an icon for each upgraded one.
"stands_x": where its foot is, moved as far from the hand-off's foot point as the first step's is (painted.json).
Run from the repo's root: python3 tools/new_art/cut_stations.py
"""
import json
import sys

from PIL import Image

sys.path.insert(0, "tools/new_art")
from cut_build import ICON_MOST   # noqa: E402

UP = "/mnt/project-files/art/hollowoak-stations-v1/"
SNOW = "/mnt/project-files/art/stations-snow-v1/pieces/"
ON_LAND = ["smelter", "smelter_lit", "workbench", "anvil"]
WIDE = 512


def icon_of(pic):
    pic = pic.crop(pic.getbbox())
    k = float(ICON_MOST) / max(pic.size)
    small = pic.resize((max(1, round(pic.width * k)), max(1, round(pic.height * k))), Image.NEAREST)
    icon = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    icon.alpha_composite(small, ((24 - small.width) // 2, (24 - small.height) // 2))
    return icon


def main():
    first = json.load(open("art/highlands/painted/painted.json"))["objects"]
    feet = json.load(open(UP + "pieces.json"))
    feet = feet.get("pieces", feet)
    book, sheet = {}, Image.new("RGBA", (WIDE, 256), (0, 0, 0, 0))
    x = y = tall = 0
    for name in ON_LAND:
        was = first[name]
        foot = feet[name + "_2"]["foot"]
        for key, src in [(name + "_snow", SNOW + name + "_snow.png"), (name + "_2", UP + "pieces/%s_2.png" % name),
                         (name + "_2_snow", UP + "pieces/%s_2_snow.png" % name)]:
            pic = Image.open(src).convert("RGBA")
            if x + pic.width > WIDE:
                x, y, tall = 0, y + tall + 1, 0
            sheet.paste(pic, (x, y))
            at = [was["stands_x"], was["foot"][1]] if key == name + "_snow" else [foot[0] + was["stands_x"] - was["foot"][0], foot[1]]
            book[key] = {"rect": [x, y, pic.width, pic.height], "foot": at}
            x, tall = x + pic.width + 1, max(tall, pic.height)
    sheet.crop((0, 0, WIDE, y + tall)).save("art/highlands/painted/stations2.png")
    json.dump(book, open("art/highlands/painted/stations2.json", "w"), indent=1)
    for src, dst in [(SNOW + "brewing_stand_snow.png", "brewing_stand_snow"), (UP + "pieces/brewing_stand_2.png", "brewing_stand_2"),
                     (UP + "pieces/brewing_stand_2_snow.png", "brewing_stand_2_snow")]:
        Image.open(src).convert("RGBA").save("art/build/%s.png" % dst)
    for name in ["smelter", "workbench", "anvil", "brewing_stand"]:
        icon_of(Image.open(UP + "pieces/%s_2.png" % name).convert("RGBA")).save("art/items/%s_2_icon.png" % name)
    print(json.dumps(book))


main()
