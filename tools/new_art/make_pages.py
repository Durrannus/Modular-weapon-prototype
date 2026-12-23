#!/usr/bin/env python3
"""The keepers' journal pages (scripts/highlands/pages.gd): STAND-INS drawn by code, until proper art can be made.

    art/pages/pages.png, pages.json     the keeper who sat down (with the page in his hands, and without), a flat stone
                                        with a folded page on it, and the bare stone
    art/items/page_<gorge|fault|body>_icon.png      the three pages in the inventory

Run it from the repo's top, then Godot's --import.
    python3 tools/new_art/make_pages.py [--preview DIR]
"""
import json, os, sys

sys.dont_write_bytecode = True

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_den import ROOT, INK, BONE, IRON, LEATHER, long_bone, outlined, settle

# the keepers' robe: the watch-ghost's blue-green, faded and dirty
ROBE = [(118, 140, 134, 255), (88, 110, 108, 255), (62, 80, 84, 255), (42, 54, 62, 255)]
MOSS = [(133, 130, 52, 255), (98, 98, 40, 255), (66, 68, 30, 255)]
PAPER = [(232, 220, 186, 255), (206, 190, 150, 255), (150, 132, 98, 255), (92, 78, 62, 255)]
STONE = [(152, 163, 168, 255), (131, 142, 148, 255), (92, 102, 110, 255), (52, 60, 68, 255)]


def keeper(bare):
    """He sat down with his legs out, his hood sunk forward and his hands in his lap. Seen from the front and a little
    above, as everything on the land is. A cold lantern stands at his side."""
    im = Image.new("RGBA", (48, 42))
    d = ImageDraw.Draw(im)
    # the robe, spread over his legs toward you
    d.polygon([(4, 36), (7, 27), (11, 18), (16, 13), (27, 13), (32, 18), (35, 27), (38, 36), (35, 40), (7, 40)], fill=ROBE[1])
    d.polygon([(4, 36), (7, 27), (11, 18), (15, 14), (13, 26), (9, 39), (7, 40)], fill=ROBE[0])
    d.polygon([(29, 15), (32, 18), (35, 27), (38, 36), (35, 40), (31, 40), (30, 27)], fill=ROBE[2])
    for x0, y0, x1, y1 in ((14, 30, 12, 39), (19, 32, 18, 39), (25, 32, 26, 39), (30, 29, 32, 38)):
        d.line((x0, y0, x1, y1), fill=ROBE[2])
        d.line((x0 + 1, y0 + 1, x1 + 1, y1), fill=ROBE[0])
    d.line((8, 40, 34, 40), fill=ROBE[3])
    # one shin through the worn hem
    d.polygon([(20, 36), (25, 36), (27, 40), (19, 40)], fill=INK)
    long_bone(d, 21, 37, 25, 39)
    # sleeves meeting in his lap, a rope belt under them
    d.polygon([(11, 20), (15, 18), (19, 27), (17, 31), (12, 28)], fill=ROBE[0])
    d.polygon([(32, 20), (28, 18), (24, 27), (26, 31), (31, 28)], fill=ROBE[2])
    d.line((13, 28, 17, 31), fill=ROBE[3]); d.line((26, 31, 31, 28), fill=ROBE[3])
    d.line((17, 24, 26, 24), fill=LEATHER[0]); d.line((17, 25, 26, 25), fill=LEATHER[2])
    d.rectangle((17, 28, 20, 30), fill=BONE[1]); d.rectangle((23, 28, 26, 30), fill=BONE[2])
    d.point([(18, 30), (20, 29), (24, 30), (26, 29)], fill=BONE[3])
    if not bare:                                      # the page, held in both hands
        d.polygon([(17, 24), (26, 23), (27, 30), (18, 31)], fill=PAPER[0])
        d.line((18, 31, 27, 30), fill=PAPER[2])
        d.line((19, 26, 24, 25), fill=PAPER[3]); d.line((20, 28, 25, 27), fill=PAPER[2])
        d.rectangle((16, 28, 18, 30), fill=BONE[1]); d.rectangle((26, 27, 28, 29), fill=BONE[2])
    # the hood, sunk forward over the skull
    d.polygon([(12, 14), (12, 7), (16, 2), (21, 0), (27, 2), (31, 7), (31, 14), (27, 18), (16, 18)], fill=ROBE[1])
    d.polygon([(12, 14), (12, 7), (16, 2), (21, 0), (18, 4), (15, 9), (15, 16)], fill=ROBE[0])
    d.polygon([(28, 4), (31, 7), (31, 14), (27, 18), (28, 11)], fill=ROBE[2])
    d.ellipse((15, 6, 28, 18), fill=INK)
    d.ellipse((17, 8, 26, 16), fill=BONE[2])          # (in the hood's shade: darker than bone in the sun)
    d.arc((17, 8, 26, 16), 190, 300, fill=BONE[1])
    d.rectangle((18, 12, 20, 13), fill=INK); d.rectangle((23, 12, 25, 13), fill=INK)
    d.line((21, 15, 22, 15), fill=BONE[3]); d.rectangle((19, 17, 24, 18), fill=BONE[3])
    d.point([(20, 17), (22, 17)], fill=BONE[2])
    # what has grown on him since
    d.point([(13, 8), (14, 7), (13, 9), (10, 22), (11, 21), (9, 24), (33, 24), (34, 27)], fill=MOSS[1])
    d.point([(14, 6), (15, 5), (10, 21), (33, 23)], fill=MOSS[0])
    d.point([(8, 31), (9, 32), (35, 33), (36, 34)], fill=MOSS[2])
    # his lantern, gone out
    d.rectangle((40, 28, 46, 38), fill=IRON[2]); d.rectangle((41, 30, 45, 36), fill=INK)
    d.line((43, 30, 43, 36), fill=IRON[2]); d.line((40, 28, 46, 28), fill=IRON[1]); d.line((40, 28, 40, 38), fill=IRON[1])
    d.line((40, 38, 46, 38), fill=IRON[2]); d.rectangle((42, 26, 44, 27), fill=IRON[2])
    d.arc((41, 21, 45, 27), 180, 360, fill=IRON[1])
    d.point([(41, 36), (42, 35)], fill=BONE[3])       # (the stub of its candle)
    return outlined(im), (22, 40)


def stone(page):
    """A flat stone on the ground, its front edge toward you."""
    im = Image.new("RGBA", (28, 16))
    d = ImageDraw.Draw(im)
    d.polygon([(2, 8), (5, 3), (21, 2), (26, 6), (25, 11), (20, 13), (5, 13), (1, 11)], fill=STONE[2])
    d.polygon([(2, 8), (5, 3), (21, 2), (26, 6), (24, 9), (19, 10), (5, 10)], fill=STONE[1])
    d.line([(3, 7), (5, 3), (21, 2)], fill=STONE[0])
    d.line([(1, 11), (5, 13), (20, 13), (25, 11)], fill=STONE[3])
    d.point([(9, 6), (17, 4), (21, 7), (7, 8)], fill=STONE[2]); d.point([(4, 5), (3, 8), (4, 8), (24, 7)], fill=MOSS[1])
    if page:
        d.polygon([(8, 5), (18, 3), (20, 8), (10, 10)], fill=PAPER[0])
        d.line((10, 10, 20, 8), fill=PAPER[2]); d.line((8, 5, 10, 10), fill=PAPER[1])
        d.line((11, 6, 16, 5), fill=PAPER[3]); d.line((12, 8, 17, 7), fill=PAPER[2])
        d.rectangle((16, 3, 19, 5), fill=STONE[2]); d.line((16, 3, 18, 3), fill=STONE[0]); d.line((16, 6, 19, 6), fill=STONE[3])      # (a pebble on it)
    return settle(outlined(im), 9, rows=2, reach=2), (17, 9)      # (the cave's dust drifted against it)


def icon(kind):
    """A folded sheet, each with its own wear: a torn corner, a red-brown smear, a crease and moss."""
    im = Image.new("RGBA", (22, 22))
    d = ImageDraw.Draw(im)
    d.polygon([(4, 3), (15, 2), (18, 5), (18, 19), (5, 20)], fill=PAPER[0])
    d.polygon([(15, 2), (15, 5), (18, 5)], fill=PAPER[1]); d.line([(15, 2), (15, 5), (18, 5)], fill=PAPER[2])
    d.line((18, 6, 18, 19), fill=PAPER[1]); d.line((5, 20, 18, 19), fill=PAPER[2]); d.line((4, 3, 5, 20), fill=PAPER[1])
    for k, (a, b) in enumerate([(7, 13), (7, 15), (7, 12), (7, 15), (7, 14), (7, 10)]):
        d.line((a, 6 + k * 2, b, 6 + k * 2), fill=PAPER[3 if k % 2 == 0 else 2])
    if kind == "gorge":                               # its lower corner torn off
        d.polygon([(12, 20), (14, 17), (16, 17), (18, 14), (19, 21)], fill=(0, 0, 0, 0))
        d.line([(12, 19), (14, 17), (16, 17), (17, 15)], fill=PAPER[2])
    elif kind == "fault":                             # a thumb's smear from the bowl
        d.ellipse((12, 14, 16, 17), fill=(150, 78, 58, 255)); d.line((11, 18, 14, 17), fill=(178, 112, 84, 255))
    else:                                             # folded in four, and long in the damp
        d.line((11, 3, 12, 19), fill=PAPER[1]); d.line((5, 11, 18, 10), fill=PAPER[1])
        d.point([(5, 18), (6, 19), (6, 18), (7, 19), (17, 7), (17, 8)], fill=MOSS[1])
    return outlined(im)


def main():
    os.makedirs(f"{ROOT}/art/pages", exist_ok=True)
    sets = [("keeper", *keeper(False)), ("keeper_bare", *keeper(True)), ("page", *stone(True)), ("stone", *stone(False))]
    W = sum(im.width + 1 for _, im, _ in sets)
    sheet = Image.new("RGBA", (W, max(im.height for _, im, _ in sets)))
    book = {"note": "STAND-INS by tools/new_art/make_pages.py until proper art can be made (3 January 2027).", "pieces": {}}
    x = 0
    for name, im, foot in sets:
        sheet.paste(im, (x, 0))
        book["pieces"][name] = {"box": [x, 0, im.width, im.height], "foot": list(foot)}
        x += im.width + 1
    sheet.save(f"{ROOT}/art/pages/pages.png")
    json.dump(book, open(f"{ROOT}/art/pages/pages.json", "w"), indent=1)
    icons = [icon(k) for k in ("gorge", "fault", "body")]
    for k, im in zip(("gorge", "fault", "body"), icons):
        im.save(f"{ROOT}/art/items/page_{k}_icon.png")
    if "--preview" in sys.argv:
        to = sys.argv[sys.argv.index("--preview") + 1]
        out = Image.new("RGBA", (W + 90, 50), (88, 104, 62, 255))
        out.alpha_composite(sheet, (2, 3))
        for n, im in enumerate(icons):
            out.alpha_composite(im, (W + 8 + n * 27, 10))
        out.convert("RGB").resize((out.width * 5, out.height * 5), 0).save(f"{to}/pages_art.png")


if __name__ == "__main__":
    main()
