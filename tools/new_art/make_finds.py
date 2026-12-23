#!/usr/bin/env python3
"""What the Bible check added (23 December): STAND-IN pictures, drawn by code until proper art can be made (PixelLab,
3 January 2027):
    art/stash/stash.png, stash.json     an accessory stash: a hide bundle tied with cord, tucked in by a flat stone,
                                        and the same opened and empty
    art/items/feathered_boots_icon.png, cache_map_icon.png     24 x 24
    art/items/finds_small.png, finds_small.json     the same at 16 px (the bag) and 12 px (on the ground)

    python3 tools/new_art/make_finds.py [--preview FILE]
Run tools/shrink_png.py on art/stash and art/items afterwards, then Godot's --import.
"""
import json, os, sys

sys.dont_write_bytecode = True

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_den import ROOT, INK, outlined
from make_getabout import made_small

HIDE = [(178, 142, 96, 255), (146, 110, 72, 255), (108, 78, 56, 255), (74, 52, 44, 255)]
CORD = [(214, 196, 150, 255), (150, 128, 92, 255)]
STONE = [(152, 163, 168, 255), (131, 142, 148, 255), (92, 102, 110, 255), (52, 60, 68, 255)]
MOSS = [(133, 130, 52, 255), (98, 98, 40, 255)]
PLUME = [(232, 230, 220, 255), (188, 184, 178, 255), (128, 122, 122, 255)]
PAPER = [(226, 208, 164, 255), (198, 174, 126, 255), (150, 126, 88, 255), (92, 74, 58, 255)]
RED = (150, 62, 48, 255)


def slab(d):
    """The flat stone behind it, leaning, moss on its shoulder."""
    d.polygon([(2, 12), (4, 5), (10, 2), (19, 3), (22, 8), (22, 16), (3, 17)], fill=STONE[2])
    d.polygon([(2, 12), (4, 5), (10, 2), (19, 3), (21, 6), (12, 7), (5, 10)], fill=STONE[1])
    d.line([(3, 9), (4, 5), (10, 2), (18, 3)], fill=STONE[0])
    d.line([(9, 9), (11, 13)], fill=STONE[3])
    d.point([(5, 6), (6, 5), (7, 5), (6, 6), (17, 4)], fill=MOSS[0])
    d.point([(5, 8), (4, 8), (7, 6), (18, 5), (19, 5)], fill=MOSS[1])


def bundle(opened):
    im = Image.new("RGBA", (30, 24))
    d = ImageDraw.Draw(im)
    slab(d)
    if not opened:                                    # a fat roll of hide, its neck tied
        d.polygon([(8, 20), (7, 14), (10, 10), (17, 9), (25, 11), (28, 15), (27, 20), (22, 22), (12, 22)], fill=HIDE[1])
        d.polygon([(8, 16), (10, 10), (17, 9), (25, 11), (26, 13), (18, 12), (11, 13)], fill=HIDE[0])
        d.polygon([(9, 19), (13, 20), (22, 20), (28, 16), (27, 20), (22, 22), (12, 22)], fill=HIDE[2])
        d.line([(12, 22), (22, 22), (27, 20)], fill=HIDE[3])
        d.polygon([(22, 11), (21, 6), (24, 4), (28, 6), (26, 11)], fill=HIDE[1])                 # its mouth, gathered up
        d.line([(21, 6), (24, 4), (27, 6)], fill=HIDE[0]); d.line([(24, 6), (24, 8)], fill=HIDE[3])
        d.line((22, 10, 26, 10), fill=CORD[0]); d.line((23, 11, 25, 11), fill=CORD[1])          # and tied
        for x in (12, 18):                            # two turns of cord round it
            d.line((x, 10, x - 1, 15), fill=CORD[0]); d.line((x - 1, 16, x, 21), fill=CORD[1])
        d.point([(27, 12), (28, 13), (21, 13)], fill=CORD[0])      # the cord's two ends
        d.point([(15, 15), (15, 18), (24, 15)], fill=HIDE[2])
    else:                                             # laid open and flat, nothing in it
        d.polygon([(5, 19), (9, 14), (17, 12), (25, 13), (29, 17), (25, 21), (14, 23), (7, 22)], fill=HIDE[2])
        d.polygon([(8, 18), (11, 15), (17, 14), (24, 15), (26, 17), (23, 19), (14, 21), (9, 20)], fill=HIDE[1])
        d.line([(5, 19), (9, 14), (17, 12), (25, 13), (29, 17)], fill=HIDE[0])
        d.line([(12, 18), (18, 17)], fill=HIDE[2])
        d.line([(23, 20), (26, 22)], fill=CORD[1]); d.point([(27, 22), (22, 20)], fill=CORD[0])
    return outlined(im), (16, 22)      # (the game grows the moor's grass over its foot: place.gd `_grow_in`)


def boots():
    """The Wanderer's Boots' own picture (make_getabout.py), a white wing of three feathers bound at each ankle."""
    im = Image.open(f"{ROOT}/art/items/wanderer_boots_icon.png").convert("RGBA")
    d = ImageDraw.Draw(im)
    for x, y in ((2, 9), (12, 5)):
        for k, (dx, dy, long) in enumerate(((0, 4, 5), (0, 2, 6), (1, 0, 6))):
            d.line((x + 5, y + 5, x + dx + 5 - long, y + dy), fill=INK, width=3)
        for k, (dx, dy, long) in enumerate(((0, 4, 5), (0, 2, 6), (1, 0, 6))):
            d.line((x + 5, y + 5, x + dx + 5 - long, y + dy), fill=PLUME[0 if k == 2 else 1])
        d.rectangle((x + 5, y + 4, x + 6, y + 6), fill=CORD[1]); d.point((x + 5, y + 4), fill=CORD[0])
    return im


def chart():
    """A scrap of hide with a way scratched on it and a red cross."""
    im = Image.new("RGBA", (22, 22))
    d = ImageDraw.Draw(im)
    d.polygon([(2, 5), (7, 3), (13, 4), (19, 2), (20, 9), (19, 18), (13, 19), (8, 18), (3, 20), (1, 12)], fill=PAPER[0])
    d.line([(2, 5), (1, 12), (3, 20), (8, 18), (13, 19), (19, 18)], fill=PAPER[2])
    d.line([(20, 9), (19, 18)], fill=PAPER[1]); d.line([(13, 5), (13, 18)], fill=PAPER[1]); d.line([(7, 4), (7, 17)], fill=PAPER[1])
    for p in ((4, 16), (6, 15), (8, 13), (9, 11), (11, 10)):
        d.point(p, fill=PAPER[3])
    d.polygon([(3, 9), (5, 6), (7, 9)], fill=PAPER[2]); d.point((5, 6), fill=PAPER[3])      # a hill
    d.line((13, 7, 17, 11), fill=RED); d.line((17, 7, 13, 11), fill=RED)
    d.point([(14, 7), (16, 7)], fill=RED)
    return outlined(im)


def small_sheet(icons):
    sheet = Image.new("RGBA", (44, 1 + 17 * len(icons)))
    book = {"note": "Small pictures: STAND-INS by tools/new_art/make_finds.py.", "sprites": {}}
    for k, (name, im) in enumerate(icons.items()):
        y = 1 + 17 * k
        sheet.paste(made_small(im, 16), (1, y))
        low = made_small(im, 12)
        sheet.paste(low, (18, y))
        sheet.paste(low, (30, y))
        book["sprites"]["item_" + name] = {"box": [1, y, 16, 16], "size": [16, 16]}
        book["sprites"]["drop_" + name] = {"box": [18, y, 24, 12], "frames": 2, "frame": [12, 12], "foot": [6, 12]}
    sheet.save(f"{ROOT}/art/items/finds_small.png")
    json.dump(book, open(f"{ROOT}/art/items/finds_small.json", "w"), indent=1)


def main():
    os.makedirs(f"{ROOT}/art/stash", exist_ok=True)
    sets = [("bundle", *bundle(False)), ("open", *bundle(True))]
    sheet = Image.new("RGBA", (sum(im.width + 1 for _, im, _ in sets), max(im.height for _, im, _ in sets)))
    book = {"note": "STAND-INS by tools/new_art/make_finds.py until proper art can be made (3 January 2027).", "pieces": {}}
    x = 0
    for name, im, foot in sets:
        sheet.paste(im, (x, 0))
        book["pieces"][name] = {"box": [x, 0, im.width, im.height], "foot": list(foot)}
        x += im.width + 1
    sheet.save(f"{ROOT}/art/stash/stash.png")
    json.dump(book, open(f"{ROOT}/art/stash/stash.json", "w"), indent=1)
    icons = {"feathered_boots": boots(), "cache_map": chart()}
    for name, im in icons.items():
        im.save(f"{ROOT}/art/items/{name}_icon.png")
    small_sheet(icons)
    if "--preview" in sys.argv:
        out = Image.new("RGBA", (190, 40), (88, 104, 62, 255))
        out.alpha_composite(sheet, (2, 6))
        for n, im in enumerate(icons.values()):
            out.alpha_composite(im, (80 + n * 28, 8))
        out.alpha_composite(Image.open(f"{ROOT}/art/items/finds_small.png"), (140, 2))
        out.convert("RGB").resize((out.width * 6, out.height * 6), 0).save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
