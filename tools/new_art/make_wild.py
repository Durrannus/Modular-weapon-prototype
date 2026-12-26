#!/usr/bin/env python3
"""The moor's small plants as things you carry (scripts/highlands/wild_plants.gd): STAND-INS until proper icons can be
made (PixelLab, 3 January 2027).
    art/items/<name>_icon.png      24 x 24: thistle, toadstool, bog cotton, bracken, reeds
    art/items/wild_small.png, wild_small.json      the same at 16 px (the bag) and 12 px (on the ground)

    python3 tools/new_art/make_wild.py [--preview FILE]
Each is cut from the approved plant's own picture on the land (art/highlands/painted/objects.png, only read), so what
you hold is what you pulled up.
"""
import json, os, sys
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_getabout import ROOT, made_small

LAND = ROOT + "/art/highlands/painted/"
SIDE = 24


def piece(name):
    x, y, w, h = json.load(open(LAND + "painted.json"))["objects"][name]["rect"]
    return Image.open(LAND + "objects.png").convert("RGBA").crop((x, y, x + w, y + h))


def without_columns(im, gone):
    """The picture with these columns taken out, so it is narrower and none of it is redrawn."""
    keep = [x for x in range(im.width) if x not in gone]
    out = Image.new("RGBA", (len(keep), im.height))
    for to, x in enumerate(keep):
        out.paste(im.crop((x, 0, x + 1, im.height)), (to, 0))
    return out


def seated(im):
    """In the middle of an icon, its lowest rows (the stems, cut) left off if it is too tall."""
    im = im.crop((0, 0, im.width, min(im.height, SIDE)))
    out = Image.new("RGBA", (SIDE, SIDE))
    out.paste(im, ((SIDE - im.width) // 2, (SIDE - im.height) // 2))
    return out


def icons():
    return {
        "thistle": seated(without_columns(piece("thistle_a"), (9, 17))),
        "toadstool": seated(without_columns(piece("toadstools"), (6, 18))),
        "bog_cotton": seated(piece("cotton_grass_a")),
        "bracken": made_small(piece("bracken_a"), SIDE),
        "reeds": seated(piece("reeds_a")),
    }


def main():
    small = icons()
    book = {"note": "The moor's small plants, small: STAND-INS by tools/new_art/make_wild.py.", "sprites": {}}
    sheet = Image.new("RGBA", (43, 1 + 17 * len(small)))
    for n, (name, im) in enumerate(small.items()):
        im.save(f"{ROOT}/art/items/{name}_icon.png")
        y = 1 + 17 * n
        bag, drop = made_small(im, 16), made_small(im, 12)
        sheet.paste(bag, (1, y))
        for f in range(2):                      # (two frames on the ground, as every drop has: here the same)
            sheet.paste(drop, (18 + 12 * f, y))
        book["sprites"]["item_" + name] = {"box": [1, y, 16, 16], "size": [16, 16]}
        book["sprites"]["drop_" + name] = {"box": [18, y, 24, 12], "frames": 2, "frame": [12, 12], "foot": [6, 12]}
    sheet.save(f"{ROOT}/art/items/wild_small.png")
    json.dump(book, open(f"{ROOT}/art/items/wild_small.json", "w"), indent=1)
    if "--preview" in sys.argv:
        out = Image.new("RGBA", (30 * len(small) + 60, 90), (78, 74, 62, 255))
        for n, im in enumerate(small.values()):
            out.alpha_composite(im, (30 * n + 3, 3))
        out.alpha_composite(sheet, (30 * len(small) + 6, 2))
        out.resize((out.width * 4, out.height * 4), 0).save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
