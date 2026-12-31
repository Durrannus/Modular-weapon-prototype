#!/usr/bin/env python3
"""The woodcutter's STAND-IN pictures (31 December 2026) on the game's sheets, from the art thread's hollowoak-folk-v1/dropin/
(the look Darren said "Ok fine for now" to):
    art/forest/folk/woodcutter.png, woodcutter.json       his figure, in the form of folk.json, and what lies before his door
    art/forest/folk/woodcutter_portrait.png               64 x 64
    art/forest/trees.png, trees.json                      his hut half cut free and open, under what cut_forest.py packs there
    art/items/mossweave_boots_icon.png, mossweave_small.png, mossweave_small.json      the boots: Claude's stand-in, from the
                                                          Wanderer's Boots' picture

    python3 tools/new_art/make_woodcutter.py [--preview FILE]         (again after cut_forest.py, which writes trees.png anew)
"""
import json, os, sys
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DROPIN = "/mnt/project-files/art/hollowoak-folk-v1/dropin/"      # (read only)
FOREST = ROOT + "/art/forest/"
FOLK = FOREST + "folk/"
ITEMS = ROOT + "/art/items/"
LEATHER = [(30, 22, 20), (62, 44, 34), (92, 66, 46), (122, 90, 60)]
MOSS = [(38, 52, 30), (66, 88, 44), (96, 122, 58), (134, 158, 80)]


def pic(path):
    return Image.open(path).convert("RGBA")


def him():
    pic(DROPIN + "woodcutter/woodcutter_portrait.png").save(FOLK + "woodcutter_portrait.png")
    told = json.load(open(DROPIN + "woodcutter/woodcutter.json"))
    hut = json.load(open(DROPIN + "hut/hut.json"))
    w, h = told["cell"]
    strips = {n: {"box": [0, h * q["row"], w * q["frames"], h], "frames": q["frames"], "fps": q["fps"], "loop": q["loop"]} for n, q in told["strips"].items()}
    figure = pic(DROPIN + "woodcutter/woodcutter.png")
    cuttings = [pic(DROPIN + "hut/hut_wood_cuttings_%d.png" % k) for k in (1, 2)]
    sheet = Image.new("RGBA", (figure.width, figure.height + sum(c.height + 1 for c in cuttings)))
    sheet.paste(figure, (0, 0))
    pieces, y = {}, figure.height + 1
    for k, c in enumerate(cuttings):
        sheet.paste(c, (0, y))
        pieces["cuttings_%d" % (k + 1)] = {"rect": [0, y, c.width, c.height], "from_foot": hut["hut_wood_cuttings_%d" % (k + 1)]["corner_from_hut_foot"]}
        y += c.height + 1
    sheet.save(FOLK + "woodcutter.png")
    json.dump({"note": "The woodcutter of Hollowoak Forest and what is cut from before his door: the art thread's STAND-INS (hollowoak-folk-v1) by tools/new_art/make_woodcutter.py. One picture pixel to one window pixel. Side views face right.",
        "actors": {"woodcutter": {"cell": told["cell"], "origin_feet": told["feet"], "strips": strips}}, "pieces": pieces}, open(FOLK + "woodcutter.json", "w"), indent=1)


def huts():
    """Under the packed sheet. Their feet are as frayed as the shut one's, whose book they share."""
    book = json.load(open(FOREST + "trees.json"))
    sheet = pic(FOREST + "trees.png")
    low = book.get("packed", sheet.height)
    sheet = sheet.crop((0, 0, sheet.width, low))
    shut = book["pieces"]["hut_wood"]
    x, y, w, h = shut["rect"]
    gone = np.array(sheet.crop((x, y, x + w, y + h)))[..., 3] == 0
    gone[:shut["foot"][1] - 7] = False
    out = Image.new("RGBA", (sheet.width, low + 1 + h))
    out.paste(sheet, (0, 0))
    for k, n in enumerate(("hut_wood_half", "hut_wood_open")):
        p = np.array(pic(DROPIN + "hut/" + n + ".png"))
        bright = p[..., 0] > 150                       # (a fresh cut end hangs where nothing was before)
        p[gone & ~bright] = 0
        out.paste(Image.fromarray(p), (k * (w + 1), low + 1))
        book["pieces"][n] = dict(shut, rect=[k * (w + 1), low + 1, w, h])
    book["packed"] = low
    out.save(FOREST + "trees.png")
    json.dump(book, open(FOREST + "trees.json", "w"), indent=1)


def boots():
    """The Wanderer's Boots of darker leather, moss woven round the shafts and over the toes."""
    im = np.array(pic(ITEMS + "wanderer_boots_icon.png"))
    lum = im[..., :3].mean(-1)
    solid = im[..., 3] > 0
    steps = np.quantile(lum[solid], [0.3, 0.55, 0.8])
    for yy, xx in zip(*np.nonzero(solid)):
        k = int(np.searchsorted(steps, lum[yy, xx]))
        rows = np.nonzero(solid[:, xx])[0]
        cuff = yy < rows.min() + 5
        woven = k > 0 and (cuff or (xx + yy) % 4 == 0 and yy > rows.min() + 6)
        im[yy, xx, :3] = (MOSS if woven else LEATHER)[k]
    return Image.fromarray(im)


def small(icon):
    s = Image.new("RGBA", (44, 18))
    s.paste(icon.resize((16, 16), 0), (1, 1))
    for f in range(2):
        s.paste(icon.resize((12, 12), 0), (18 + 12 * f, 1 + (0 if f else 0)))
    s.save(ITEMS + "mossweave_small.png")
    json.dump({"note": "Mossweave Boots, small: Claude's STAND-IN by tools/new_art/make_woodcutter.py.", "sprites": {
        "item_mossweave_boots": {"box": [1, 1, 16, 16], "size": [16, 16]},
        "drop_mossweave_boots": {"box": [18, 1, 24, 12], "frame": [12, 12], "frames": 2, "fps": 2, "loop": True, "foot": [6, 12]}}}, open(ITEMS + "mossweave_small.json", "w"), indent=1)
    return s


def main():
    him()
    huts()
    icon = boots()
    icon.save(ITEMS + "mossweave_boots_icon.png")
    s = small(icon)
    if "--preview" in sys.argv:
        t, book = pic(FOREST + "trees.png"), json.load(open(FOREST + "trees.json"))["pieces"]
        out = Image.new("RGBA", (1130, 330), (84, 100, 62, 255))
        for k, n in enumerate(("hut_wood", "hut_wood_half", "hut_wood_open")):
            x, y, w, h = book[n]["rect"]
            out.alpha_composite(t.crop((x, y, x + w, y + h)), (k * 376, 0))
        for k, q in enumerate((pic(ITEMS + "wanderer_boots_icon.png"), icon, s)):
            out.alpha_composite(q.resize((q.width * 2, q.height * 2), 0), (k * 60, 270))
        out.save(sys.argv[sys.argv.index("--preview") + 1])


main()
