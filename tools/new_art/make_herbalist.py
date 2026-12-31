#!/usr/bin/env python3
"""The herbalist's STAND-IN pictures (31 December 2026) on the game's sheets, from the art thread's hollowoak-folk-v1/dropin/
(the look Darren said "Ok fine for now" to):
    art/forest/folk/folk.png, folk.json          her figure, in the form of art/folk/new/folk.json
    art/forest/folk/herbalist_portrait.png       64 x 64
    art/forest/folk/things.png, things.json      her satchel on the ground, the elves' steps (eight ways, two of each), dropped sprigs
    art/items/herb_satchel_icon.png, poison_cure_icon.png, herb_small.png, herb_small.json      what is carried

    python3 tools/new_art/make_herbalist.py [--preview FILE]
"""
import json, os, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DROPIN = "/mnt/project-files/art/hollowoak-folk-v1/dropin/"      # (read only)
THINGS = DROPIN + "things/"
FOLK = ROOT + "/art/forest/folk/"
ITEMS = ROOT + "/art/items/"


def main():
    os.makedirs(FOLK, exist_ok=True)
    Image.open(DROPIN + "herbalist/herbalist.png").convert("RGBA").save(FOLK + "folk.png")
    Image.open(DROPIN + "herbalist/herbalist_portrait.png").convert("RGBA").save(FOLK + "herbalist_portrait.png")
    her = json.load(open(DROPIN + "herbalist/herbalist.json"))
    w, h = her["cell"]
    strips = {n: {"box": [0, h * q["row"], w * q["frames"], h], "frames": q["frames"], "fps": q["fps"], "loop": q["loop"]} for n, q in her["strips"].items()}
    json.dump({"note": "Hollowoak Forest's people: the art thread's STAND-INS (hollowoak-folk-v1) by tools/new_art/make_herbalist.py. One picture pixel to one window pixel. Side views face right.",
        "actors": {"herbalist": {"cell": her["cell"], "origin_feet": her["feet"], "strips": strips}}}, open(FOLK + "folk.json", "w"), indent=1)

    pic = lambda name: Image.open(THINGS + name + ".png").convert("RGBA")
    told = json.load(open(THINGS + "things.json"))
    things = {n: (pic(n), told[n]["foot"]) for n in ("satchel", "sprig_0", "sprig_1", "sprig_2")}
    cell = told["tracks"]["cell"]
    for k, way in enumerate(told["tracks"]["columns"]):
        for row in range(told["tracks"]["rows"]):
            x, y = k * cell[0], row * cell[1]
            things["steps_%s_%d" % (way, row)] = (pic("tracks").crop((x, y, x + cell[0], y + cell[1])), told["tracks"]["foot"])
    wide = 260
    sheet, book, x, y, low = Image.new("RGBA", (wide, 200)), {}, 0, 0, 0
    for name, (p, foot) in things.items():
        if x + p.width > wide:
            x, y, low = 0, y + low + 2, 0
        sheet.paste(p, (x, y))
        book[name] = {"rect": [x, y, p.width, p.height], "foot": foot}
        x, low = x + p.width + 2, max(low, p.height)
    sheet = sheet.crop((0, 0, wide, y + low))
    sheet.save(FOLK + "things.png")
    json.dump({"note": "The herbalist's satchel, the wood elves' steps (by the way walked, as seen on the screen) and what fell from it: the art thread's STAND-INS (hollowoak-folk-v1/dropin/things) by tools/new_art/make_herbalist.py. 40 pixels to a tile.", "pieces": book},
        open(FOLK + "things.json", "w"), indent=1)

    small, told = Image.new("RGBA", (44, 36)), {}
    for k, (n, its) in enumerate({"herb_satchel": "satchel", "poison_cure": "poison_cure"}.items()):
        y = 1 + 17 * k
        pic(its + "_24").save(ITEMS + n + "_icon.png")
        small.paste(pic(its + "_16"), (1, y))
        small.paste(pic("drop_" + its), (18, y))
        told["item_" + n] = {"box": [1, y, 16, 16], "size": [16, 16]}
        told["drop_" + n] = {"box": [18, y, 24, 12], "frame": [12, 12], "frames": 2, "fps": 2, "loop": True, "foot": [6, 12]}
    small.save(ITEMS + "herb_small.png")
    json.dump({"note": "The herbalist's satchel and the poison cure, small: STAND-INS by tools/new_art/make_herbalist.py.", "sprites": told}, open(ITEMS + "herb_small.json", "w"), indent=1)

    if "--preview" in sys.argv:
        big = Image.new("RGBA", (300, 400), (84, 100, 62, 255))
        for n, at in ((FOLK + "folk.png", (2, 2)), (FOLK + "herbalist_portrait.png", (230, 320)), (ITEMS + "herb_small.png", (180, 350)), (ITEMS + "poison_cure_icon.png", (150, 350))):
            big.alpha_composite(Image.open(n).convert("RGBA"), at)
        big.resize((900, 1200), 0).save(sys.argv[sys.argv.index("--preview") + 1])


main()
