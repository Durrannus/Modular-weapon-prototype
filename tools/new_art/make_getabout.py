#!/usr/bin/env python3
"""Getting around's STAND-IN pictures, drawn by code until proper art can be made (PixelLab, 3 January 2027):
    art/items/granite_icon.png, bottle_icon.png, hound_fang_icon.png, wanderer_boots_icon.png     24 x 24
    art/items/around_small.png, around_small.json      the same at 16 px (the bag) and 12 px (on the ground)
    art/build/goat_rug.png, art/items/goat_rug_icon.png      the stand-in rug, lighter: it was dark on dark planks

    python3 tools/new_art/make_getabout.py [--preview FILE]
Run it after cut_build.py, which copies the rug as it was. The rug it was made from (the art thread's) is only read.
"""
import json, os, sys
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
INK = (24, 20, 26, 255)
BONE = [(225, 214, 186, 255), (191, 177, 148, 255), (139, 124, 105, 255), (92, 80, 74, 255)]
LEATHER = [(150, 104, 66, 255), (116, 76, 50, 255), (82, 54, 42, 255)]

RUG = "/mnt/project-files/art/pips-room-v1/standin/"
STONE = [(152, 148, 164, 255), (110, 106, 124, 255), (78, 76, 94, 255), (52, 50, 66, 255)]
GLASS = [(214, 236, 232, 255), (140, 184, 184, 150), (92, 138, 146, 130), (64, 100, 112, 255)]
CORK = [(176, 132, 84, 255), (128, 90, 58, 255)]
WOOL = [(214, 200, 170, 255), (170, 152, 122, 255)]
NAMES = ["granite", "bottle", "hound_fang", "wanderer_boots"]


def outlined(img, ink=INK):
    """A one-pixel dark line round what is drawn (four ways)."""
    w, h = img.size
    out = Image.new("RGBA", (w + 2, h + 2))
    out.paste(img, (1, 1))
    src, dst = out.copy().load(), out.load()
    for y in range(h + 2):
        for x in range(w + 2):
            if not src[x, y][3] and any(0 <= x + i < w + 2 and 0 <= y + j < h + 2 and src[x + i, y + j][3] for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                dst[x, y] = ink
    return out


def rows(art, inks):
    """A picture from rows of letters: '.' is nothing, any other letter its ink."""
    im = Image.new("RGBA", (max(len(r) for r in art), len(art)))
    px = im.load()
    for y, r in enumerate(art):
        for x, c in enumerate(r):
            if c != ".":
                px[x, y] = inks[c]
    return im


def granite():
    im = Image.new("RGBA", (24, 24))
    d = ImageDraw.Draw(im)
    for x, y, w, h in ((3, 12, 8, 7), (12, 13, 8, 6), (7, 6, 9, 8)):      # three blocky lumps, the last on top
        d.polygon([(x + 1, y), (x + w - 2, y), (x + w, y + 2), (x + w, y + h - 1), (x + w - 2, y + h), (x + 1, y + h), (x, y + h - 2), (x, y + 2)], fill=STONE[2])
        d.polygon([(x + 1, y), (x + w - 2, y), (x + w - 1, y + 2), (x, y + 2)], fill=STONE[0])
        d.rectangle((x, y + 3, x + w // 2, y + h - 2), fill=STONE[1])
        d.line((x + 1, y + h, x + w - 2, y + h), fill=STONE[3])
        d.line((x + w, y + 3, x + w, y + h - 2), fill=STONE[3])
        d.point([(x + 2, y + 5), (x + w - 3, y + 4), (x + w - 2, y + h - 2)], fill=STONE[0])      # its speckle
    return outlined(im).crop((1, 1, 25, 25))


def bottle():
    art = ["...cc...", "..cCCc..", "...Cc...", "..gwgg..", "...wg...", "...wg...", "..gwgg..", ".gwbbbg.", "gwbbbbbg", "gwbbbbbg", "gwbbbbkg", "gwbbbkkg", "gbbbkkkg", "gkbkkkkg", ".gkkkkg.", "..gggg.."]
    im = rows(art, {"c": CORK[1], "C": CORK[0], "g": GLASS[3], "w": GLASS[0], "b": GLASS[1], "k": GLASS[2]})
    out = Image.new("RGBA", (24, 24))
    out.paste(im, (8, 4))
    return outlined(out).crop((1, 1, 25, 25))


def fang():
    art = [".aabb......", "aabbbc.....", "aabbbcc....", "dabbbbc....", ".dabbbcc...", "..aabbbc...", "..aabbbcc..", "...aabbbc..", "...aabbbc..", "....aabbc..", "....aabbc..", ".....abbc..", ".....aabc..", "......abc..", "......aac..", ".......a..."]
    im = rows(art, {"a": BONE[0], "b": BONE[1], "c": BONE[2], "d": BONE[3]})
    out = Image.new("RGBA", (24, 24))
    out.paste(im, (7, 4))
    return outlined(out).crop((1, 1, 25, 25))


def boots():
    art = [".wwwww...", "wWwWwWw..", ".aabbc...", ".aabbc...", ".aabbc...", ".sssss...", ".aabbc...", ".aabbcc..", ".aabbbcc.", ".aabbbbcc", ".aabbbbbc", ".ddddddd.", "kkkkkkkkk"]
    inks = {"w": WOOL[1], "W": WOOL[0], "a": LEATHER[0], "b": LEATHER[1], "c": LEATHER[2], "s": BONE[2], "d": LEATHER[2], "k": INK}
    one = outlined(rows(art, inks))
    out = Image.new("RGBA", (24, 24))
    out.alpha_composite(one, (1, 3))       # the far boot, then the near one over it
    out.alpha_composite(one, (11, 7))
    return out


def made_small(im, side):
    box = im.getbbox()
    cut = im.crop(box)
    k = min((side - 2) / cut.width, (side - 2) / cut.height, 1.0)
    cut = cut.resize((max(1, round(cut.width * k)), max(1, round(cut.height * k))), Image.BOX)
    px = cut.load()
    for y in range(cut.height):
        for x in range(cut.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255 if a >= 128 else 0)
    out = Image.new("RGBA", (side, side))
    out.paste(cut, ((side - cut.width) // 2, side - 1 - cut.height))
    return outlined(out).crop((1, 1, side + 1, side + 1))


def small_sheet(icons):
    sheet = Image.new("RGBA", (44, 1 + 17 * len(icons)))
    book = {"note": "Getting around's things, small: STAND-INS by tools/new_art/make_getabout.py.", "sprites": {}}
    for k, (name, im) in enumerate(icons.items()):
        y = 1 + 17 * k
        sheet.paste(made_small(im, 16), (1, y))
        low = made_small(im, 12)
        glint = low.copy()
        on = [(x, z) for z in range(12) for x in range(12) if low.getpixel((x, z))[3] and low.getpixel((x, z)) != INK]
        x, z = on[len(on) // 4]
        glint.putpixel((x, z), (255, 255, 244, 255))
        sheet.paste(low, (18, y))
        sheet.paste(glint, (30, y))
        book["sprites"]["item_" + name] = {"box": [1, y, 16, 16], "size": [16, 16]}
        book["sprites"]["drop_" + name] = {"box": [18, y, 24, 12], "frames": 2, "frame": [12, 12], "foot": [6, 12]}
    sheet.save(f"{ROOT}/art/items/around_small.png")
    json.dump(book, open(f"{ROOT}/art/items/around_small.json", "w"), indent=1)


def lighter(im):
    """The rug's own drawing, its darks lifted and everything warmer: a pale goat hide. Its black outline stays."""
    im = im.convert("RGBA")
    was = im.copy().load()
    px = im.load()

    def edge(x, y):
        return any(not (0 <= x + i < im.width and 0 <= y + j < im.height) or was[x + i, y + j][3] == 0
                   for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1)))

    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a and not edge(x, y):
                px[x, y] = (min(255, round(68 + r * 1.45)), min(255, round(58 + g * 1.42)), min(255, round(42 + b * 1.32)), a)
    return im


if __name__ == "__main__":
    icons = {"granite": granite(), "bottle": bottle(), "hound_fang": fang(), "wanderer_boots": boots()}
    for name, im in icons.items():
        im.save(f"{ROOT}/art/items/{name}_icon.png")
    small_sheet(icons)
    lighter(Image.open(RUG + "goat_rug.png")).save(f"{ROOT}/art/build/goat_rug.png")
    lighter(Image.open(RUG + "goat_rug_icon.png")).save(f"{ROOT}/art/items/goat_rug_icon.png")
    if "--preview" in sys.argv:
        out = Image.new("RGBA", (330, 90), (58, 52, 60, 255))
        for k, im in enumerate(icons.values()):
            out.alpha_composite(im, (6 + 30 * k, 6))
        out.alpha_composite(Image.open(f"{ROOT}/art/items/around_small.png"), (130, 6))
        out.alpha_composite(Image.open(RUG + "goat_rug.png").convert("RGBA"), (180, 6))
        out.alpha_composite(Image.open(f"{ROOT}/art/build/goat_rug.png"), (254, 6))
        out.resize((1320, 360), Image.NEAREST).save(sys.argv[sys.argv.index("--preview") + 1])
