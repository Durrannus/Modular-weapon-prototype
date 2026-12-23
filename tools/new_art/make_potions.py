#!/usr/bin/env python3
"""The potions' STAND-IN pictures, drawn by code until proper art can be made (PixelLab, 3 January 2027):
    art/build/brewing_stand.png, well.png, moss_0.png .. moss_3.png      what stands and grows in the world
    art/items/<name>_icon.png      24 x 24: the two pieces, the bottle of water, the four potions, hare's foot, moor moss
    art/items/potions_small.png, potions_small.json      the same at 16 px (the bag) and 12 px (on the ground)

    python3 tools/new_art/make_potions.py [--preview FILE]
Wood and stone are cut from base building's own table and stone wall (cut_build.py), so they match what they stand beside.
"""
import json, math, os, random, sys
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_getabout import BONE, CORK, GLASS, INK, ROOT, made_small, outlined, rows

BUILD = ROOT + "/art/build/"
WOOD = [(129, 89, 58, 255), (105, 73, 49, 255), (76, 50, 36, 255), (51, 33, 31, 255)]
COPPER = [(236, 164, 104, 255), (190, 108, 66, 255), (134, 70, 52, 255), (84, 44, 42, 255)]
MOSS = [(178, 192, 84, 255), (126, 154, 66, 255), (80, 114, 58, 255), (48, 74, 50, 255)]
# Each drink: its light, its middle and its dark. (The healing potion's red is nobody else's.)
DRINKS = {
    "water_bottle": [(176, 220, 232, 255), (96, 164, 196, 255), (58, 112, 152, 255)],
    "swiftfoot": [(250, 236, 140, 255), (222, 184, 66, 255), (164, 118, 40, 255)],
    "ironhide": [(206, 210, 222, 255), (140, 146, 166, 255), (88, 92, 114, 255)],
    "mending": [(176, 230, 140, 255), (100, 176, 92, 255), (54, 118, 74, 255)],
    "night_eye": [(206, 176, 244, 255), (138, 100, 200, 255), (84, 58, 140, 255)],
}
NAMES = list(DRINKS) + ["hare_foot", "moor_moss"]


def centred(im, side=24):
    out = Image.new("RGBA", (side, side))
    out.paste(im, ((side - im.width) // 2, (side - im.height) // 2 + 1))
    return out


def drink(name):
    """Water in Pip's plain bottle; a potion in a rounder flask with a tied cork."""
    light, mid, dark = DRINKS[name]
    inks = {"c": CORK[1], "C": CORK[0], "g": GLASS[3], "w": GLASS[0], "b": GLASS[1], "l": light, "m": mid, "d": dark, "s": BONE[1]}
    if name == "water_bottle":
        art = ["...cc...", "..cCCc..", "...Cc...", "..gwgg..", "...wg...", "...wg...", "..gwbg..", ".gwbbbg.", "gwllllmg", "gwlmmmmg", "gwmmmmdg", "gwmmmmdg", "gmmmmddg", "gmmmdddg", ".gddddg.", "..gggg.."]
    else:
        art = ["....cc....", "...cCCc...", "...ssss...", "...gwbg...", "...gwbg...", "..gwbbbg..", ".gwbbbbbg.", "gwllllllmg", "gwlmmmmmdg", "gwmmmmmmdg", "gmlmmmmddg", "gmmmmmmddg", ".gmmmmddg.", "..gddddg..", "...gggg..."]
    return centred(outlined(rows(art, inks)))


def hare_foot():
    art = ["......kk..", ".....kssk.", "....abbck.", "...aabbc..", "...aabbc..", "..aaabbc..", "..aabbbc..", "..aabbc...", ".aaabbc...", ".aabbbc...", ".aabbbbc..", "aaabbbbcc.", "aaabbbbbcc", "aabbbbbbcc", ".cbcbbcbc.", "..d.dd.d.."]
    return centred(outlined(rows(art, {"a": BONE[0], "b": (196, 170, 136, 255), "c": (146, 116, 90, 255), "d": BONE[3], "s": COPPER[1], "k": COPPER[2]})))


def moss(n, w=38, h=22):
    """A low cushion seen from above at the land's angle: lit on its top left, dark where it meets the ground, its edge broken into tufts."""
    dice = random.Random(77 + n)
    im = Image.new("RGBA", (w, h))
    px = im.load()
    blobs = [(w * f, h * g, w * r) for f, g, r in ((0.3, 0.55, 0.23), (0.66, 0.6, 0.21), (0.48, 0.4, 0.2), (0.82, 0.48, 0.12))]
    blobs = [(x + dice.uniform(-2, 2), y + dice.uniform(-1, 1), r * dice.uniform(0.85, 1.1)) for x, y, r in blobs]
    for y in range(h):
        for x in range(w):
            best = 9.0
            tone = 0.0
            for bx, by, r in blobs:
                dx, dy = (x + 0.5 - bx) / r, (y + 0.5 - by) / (r * 0.62)
                d = math.hypot(dx, dy)
                if d < best:
                    best, tone = d, -0.55 * dx - 0.8 * dy
            rough = dice.uniform(-0.18, 0.18)
            if best + rough > 1.06:
                continue
            tone += dice.uniform(-0.45, 0.45)
            px[x, y] = MOSS[3] if best + rough > 0.94 and tone < 0.3 else MOSS[0] if tone > 0.75 else MOSS[1] if tone > 0.05 else MOSS[2]
    for k in range(w // 5):      # its little stalks
        bx, by, r = dice.choice(blobs)
        x, y = int(bx + dice.uniform(-r * 0.6, r * 0.6)), int(by - r * 0.3)
        if 0 <= x < w and 2 <= y < h and px[x, y][3]:
            px[x, y - 1] = (150, 74, 54, 255)
            px[x, y - 2] = (218, 120, 74, 255)
    return im


def moor_moss():
    one = moss(1, 21, 14)
    out = Image.new("RGBA", (24, 24))
    out.paste(one, (1, 6))
    return outlined(out).crop((1, 1, 25, 25))


def ellipse(cx, cy, rx, ry):
    return lambda x, y: ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0


def well():
    """A ring of the stone wall's stones, water in it, and a winding beam on two posts. Seen as the table is: its top and its front."""
    w, h = 66, 70
    im = Image.new("RGBA", (w, h))
    px = im.load()
    face = Image.open(BUILD + "stone_wall_face.png").convert("RGBA").load()
    top, base, cx, rx, ry = 40, 58, 33, 28, 11
    outer, low, inner = ellipse(cx, top, rx, ry), ellipse(cx, base, rx, ry), ellipse(cx, top, rx - 7, ry - 4)
    for y in range(h):
        for x in range(w):
            if outer(x, y):
                if inner(x, y):
                    deep = y - (top - (ry - 4))
                    px[x, y] = (26, 30, 38, 255) if deep < 5 else (38, 72, 92, 255)
                else:      # the ring's top: a stone every so many degrees
                    turn = math.atan2((y + 0.5 - top) / ry, (x + 0.5 - cx) / rx)
                    part = (turn / math.tau * 14) % 1.0
                    r = math.hypot((x + 0.5 - cx) / rx, (y + 0.5 - top) / ry)
                    px[x, y] = (30, 33, 39, 255) if part < 0.09 or r > 0.965 else (118, 130, 136, 255) if y < top - 3 or part < 0.2 else (97, 108, 114, 255)
            elif (low(x, y) or (y < base and abs(x + 0.5 - cx) <= rx)) and y > top:
                turn = math.asin(max(-1.0, min(1.0, (x + 0.5 - cx) / rx)))
                drop = y - (top + ry * math.sqrt(max(0.0, 1.0 - ((x + 0.5 - cx) / rx) ** 2)))
                r, g, b, _a = face[int(turn * rx) % 240, int(drop) % 56]
                k = 1.16 - 0.5 * max(0.0, (turn + 0.5) / 2.0)
                px[x, y] = tuple(min(255, int(c * k)) for c in (r, g, b)) + (255,)
    for x, y in ((24, 42), (25, 42), (26, 42), (36, 43), (37, 43), (38, 43), (39, 43), (30, 45), (31, 45)):
        px[x, y] = (120, 176, 188, 255)
    d = ImageDraw.Draw(im)
    for x in (6, 56):          # the posts stand on the ring's two ends
        d.rectangle((x, 7, x + 3, top + 1), fill=WOOD[1])
        d.line((x, 7, x, top + 1), fill=WOOD[0])
        d.line((x + 3, 7, x + 3, top + 1), fill=WOOD[2])
    d.rectangle((3, 10, 62, 14), fill=WOOD[1])
    d.line((3, 10, 62, 10), fill=WOOD[0])
    d.line((3, 14, 62, 14), fill=WOOD[3])
    d.rectangle((27, 9, 38, 15), fill=BONE[2])      # the rope round it
    for x in range(28, 38, 2):
        d.line((x, 9, x, 15), fill=BONE[3])
    d.line((33, 16, 33, 25), fill=BONE[2])
    d.arc((28, 23, 38, 34), 180, 360, fill=(84, 88, 98, 255))
    d.rectangle((29, 29, 37, 37), fill=WOOD[1])     # and the bucket
    d.line((29, 29, 29, 37), fill=WOOD[0])
    d.line((36, 30, 36, 37), fill=WOOD[2])
    d.line((29, 32, 37, 32), fill=(84, 88, 98, 255))
    d.line((29, 29, 37, 29), fill=WOOD[3])
    return outlined(im)


def brewing_stand():
    """Half of base building's table, and on it a copper kettle on its little fire, its spout to a flask, and two bottles."""
    table = Image.open(BUILD + "table.png").convert("RGBA")
    w = 50
    im = Image.new("RGBA", (w, 66))
    im.paste(table.crop((0, 0, w // 2, 50)), (0, 16))
    im.paste(table.crop((70 - w // 2, 0, 70, 50)), (w // 2, 16))
    out = Image.new("RGBA", im.size)
    d = ImageDraw.Draw(out)
    d.rectangle((9, 27, 23, 29), fill=(52, 50, 60, 255))                     # the fire's iron dish
    d.polygon([(12, 27), (14, 22), (16, 25), (18, 21), (20, 27)], fill=(236, 150, 62, 255))
    d.polygon([(15, 27), (16, 24), (18, 27)], fill=(252, 226, 140, 255))
    d.line((9, 14, 9, 29), fill=(52, 50, 60, 255))
    d.line((23, 14, 23, 29), fill=(52, 50, 60, 255))
    d.ellipse((8, 7, 24, 21), fill=COPPER[1])                                # the kettle
    d.pieslice((8, 7, 24, 21), 10, 120, fill=COPPER[2])
    d.ellipse((11, 9, 15, 13), fill=COPPER[0])
    d.rectangle((13, 3, 19, 8), fill=COPPER[1])
    d.line((13, 3, 13, 8), fill=COPPER[0])
    d.line((12, 3, 20, 3), fill=COPPER[2])
    d.line((20, 5, 29, 5, 33, 14), fill=COPPER[1], width=2)                  # its spout
    light, mid, dark = DRINKS["mending"]
    d.ellipse((28, 17, 38, 27), fill=GLASS[3])                               # the flask it drips into
    d.ellipse((29, 18, 37, 26), fill=mid)
    d.rectangle((30, 18, 36, 20), fill=GLASS[0])
    d.line((30, 22, 30, 24), fill=light)
    d.rectangle((32, 13, 34, 17), fill=GLASS[1][:3] + (255,))
    for x, name in ((41, "night_eye"),):
        light, mid, dark = DRINKS[name]
        d.rectangle((x, 19, x + 4, 27), fill=mid)
        d.line((x, 19, x, 27), fill=light)
        d.rectangle((x + 1, 16, x + 3, 18), fill=CORK[0])
    out = outlined(out).crop((1, 1, w + 1, 67))
    im.alpha_composite(out)
    return im


def icon_of(im, most=20):
    im = im.crop(im.getbbox())
    k = min(most / im.width, most / im.height)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.BOX)
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255 if a >= 110 else 0)
    out = Image.new("RGBA", (24, 24))
    out.paste(im, ((24 - im.width) // 2, (24 - im.height) // 2))
    return outlined(out).crop((1, 1, 25, 25))


def main():
    world = {"brewing_stand": brewing_stand(), "well": well()}
    world.update({"moss_%d" % n: moss(n) for n in range(4)})
    for name, im in world.items():
        im.save(f"{BUILD}{name}.png")
    icons = {name: drink(name) for name in DRINKS}
    icons.update({"hare_foot": hare_foot(), "moor_moss": moor_moss()})
    for name, im in icons.items():
        im.save(f"{ROOT}/art/items/{name}_icon.png")
    pieces = {name: icon_of(world[name]) for name in ("brewing_stand", "well")}
    for name, im in pieces.items():
        im.save(f"{ROOT}/art/items/{name}_icon.png")
    small = {**icons, **pieces}
    sheet = Image.new("RGBA", (44, 1 + 17 * len(small)))
    book = {"note": "The potions' things, small: STAND-INS by tools/new_art/make_potions.py.", "sprites": {}}
    for k, (name, im) in enumerate(small.items()):
        y = 1 + 17 * k
        sheet.paste(made_small(im, 16), (1, y))
        low = made_small(im, 12)
        glint = low.copy()
        on = [(x, z) for z in range(12) for x in range(12) if low.getpixel((x, z))[3] and low.getpixel((x, z)) != INK]
        glint.putpixel(on[len(on) // 4], (255, 255, 244, 255))
        sheet.paste(low, (18, y))
        sheet.paste(glint, (30, y))
        book["sprites"]["item_" + name] = {"box": [1, y, 16, 16], "size": [16, 16]}
        book["sprites"]["drop_" + name] = {"box": [18, y, 24, 12], "frames": 2, "frame": [12, 12], "foot": [6, 12]}
    sheet.save(f"{ROOT}/art/items/potions_small.png")
    json.dump(book, open(f"{ROOT}/art/items/potions_small.json", "w"), indent=1)
    for name in world:
        print(name, world[name].size)
    if "--preview" in sys.argv:
        show = list(world.values()) + list(small.values()) + [sheet]
        out = Image.new("RGBA", (sum(i.width + 6 for i in show), max(i.height for i in show)), (78, 104, 62, 255))
        x = 0
        for i in show:
            out.alpha_composite(i, (x, 0))
            x += i.width + 6
        out.resize((out.width * 3, out.height * 3), 0).save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
