#!/usr/bin/env python3
"""Bronze armour (23 December): STAND-INS until proper art can be made (PixelLab, 3 January 2027).
    art/items/bronze_*_icon.png       24 x 24, from Art builder 2's bronze-armour-v2 (2 December, the browner bronze;
                                      not seen by Darren yet)
    art/items/bronze_small.png/.json  the same at 16 px (the bag) and 12 px (on the ground)

    python3 tools/new_art/make_bronze_armour.py [--icons /mnt/project-files/art/bronze-armour-v2/icons]
Without --icons the icons in art/items stay as they are and only the small ones are drawn again.
"""
import json, os, shutil, sys

sys.dont_write_bytecode = True

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_den import ROOT
from make_getabout import made_small

# What each piece is in the game, and the icon it has in bronze-armour-v2 (eight helms were drawn; five are used).
ICONS = {"bronze_sword_helm": "bronze_helm_duellist", "bronze_hammer_helm": "bronze_helm_breaker", "bronze_bow_helm": "bronze_helm_hunter",
         "bronze_staff_helm": "bronze_helm_wellspring", "bronze_guard_helm": "bronze_helm_great", "bronze_cuirass": "bronze_cuirass",
         "bronze_scale_coat": "bronze_scale_coat", "bronze_legplates": "bronze_legplates", "bronze_leggings": "bronze_studded_leggings"}


def main():
    items = f"{ROOT}/art/items"
    if "--icons" in sys.argv:
        at = sys.argv[sys.argv.index("--icons") + 1]
        for name, was in ICONS.items():
            shutil.copyfile(f"{at}/{was}_icon.png", f"{items}/{name}_icon.png")
    sheet = Image.new("RGBA", (44, 1 + 17 * len(ICONS)))
    book = {"note": "Small pictures: STAND-INS by tools/new_art/make_bronze_armour.py.", "sprites": {}}
    for k, name in enumerate(ICONS):
        im = Image.open(f"{items}/{name}_icon.png").convert("RGBA")
        y = 1 + 17 * k
        sheet.paste(made_small(im, 16), (1, y))
        low = made_small(im, 12)
        sheet.paste(low, (18, y))
        sheet.paste(low, (30, y))
        book["sprites"]["item_" + name] = {"box": [1, y, 16, 16], "size": [16, 16]}
        book["sprites"]["drop_" + name] = {"box": [18, y, 24, 12], "frames": 2, "frame": [12, 12], "foot": [6, 12]}
    sheet.save(f"{items}/bronze_small.png")
    json.dump(book, open(f"{items}/bronze_small.json", "w"), indent=1)


if __name__ == "__main__":
    main()
