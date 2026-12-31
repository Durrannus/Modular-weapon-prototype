#!/usr/bin/env python3
"""Hollowoak Forest's enemies: the art thread's strips (one picture a strip and way) packed into one sheet an enemy, and
their book:
    art/forest/foes/<name>.png, art/forest/foes.json

    python3 tools/new_art/cut_forest_foes.py <drop-in folder> [<another> ...]     (a later folder's strips win)
A folder holds hollowoak_foes.json (frame, origin_feet, strips: frames, fps, ms, file) and dropin/art/ (or art/). ALL
STAND-INS. Every strip is cut down to what is drawn in it, so each has its own "feet" in the book: the sheets take about a
third of the room they would.
Only the enemies in NAMES are taken: add a name when its enemy is built.
"""
import json, os, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
NAMES = ["walking_stump", "root_grabber", "root_grabber_b", "wood_elf"]
WIDE = 2048




def art_of(folder, file):
    for sub in ("dropin/art", "art"):
        at = os.path.join(folder, sub, file)
        if os.path.exists(at):
            return at
    return ""


def cut(file, frames, frame, feet):
    """A strip with only what is drawn: its picture (every frame as wide), and where the feet are in a frame."""
    im = Image.open(file).convert("RGBA")
    fw, fh = frame
    assert im.size == (fw * frames, fh), (file, im.size)
    cells = [im.crop((k * fw, 0, k * fw + fw, fh)) for k in range(frames)]
    boxes = [b for b in (c.getbbox() for c in cells) if b]
    x0, y0 = min(b[0] for b in boxes), min(b[1] for b in boxes)
    x1, y1 = max(b[2] for b in boxes), max(b[3] for b in boxes)
    out = Image.new("RGBA", ((x1 - x0) * frames, y1 - y0))
    for k, c in enumerate(cells):
        out.paste(c.crop((x0, y0, x1, y1)), (k * (x1 - x0), 0))
    return out, [feet[0] - x0, feet[1] - y0]


def main():
    found = {}
    for folder in sys.argv[1:]:
        book = json.load(open(os.path.join(folder, "hollowoak_foes.json")))
        for name, info in book.get("enemies", book).items():
            if name in NAMES:
                was = found.setdefault(name, {"strips": {}})
                was["info"] = dict(info)
                was["shadow"] = art_of(folder, info["shadow"]["file"]) or was.get("shadow", "")
                for s, strip in info["strips"].items():
                    was["strips"][s] = (strip, art_of(folder, strip["file"]), info["frame"], info["origin_feet"])
    os.makedirs(os.path.join(ROOT, "art/forest/foes"), exist_ok=True)
    out = {"_note": "Hollowoak Forest's enemies, STAND-INS. Written by tools/new_art/cut_forest_foes.py.", "actors": {}}
    for name in NAMES:
        info = found[name]["info"]
        cuts = [(s, strip) + cut(file, strip["frames"], frame, feet) for s, (strip, file, frame, feet) in found[name]["strips"].items()]
        cuts.sort(key=lambda c: (-c[2].height, c[0]))
        shade = Image.open(found[name]["shadow"]).convert("RGBA")
        cuts.append(("", {}, shade, [shade.width // 2, shade.height // 2]))
        x = y = row = wide = 0
        lies = []
        for s, strip, im, feet in cuts:
            if x + im.width > WIDE:
                x, y, row = 0, y + row, 0
            lies.append((x, y))
            x, row = x + im.width, max(row, im.height)
            wide = max(wide, x)
        sheet = Image.new("RGBA", (wide, y + row))
        info["strips"] = {}
        for (s, strip, im, feet), (x, y) in zip(cuts, lies):
            sheet.paste(im, (x, y))
            box = [x, y, im.width, im.height]
            if s == "":
                info["shadow"] = {"box": box}
            else:
                info["strips"][s] = {**{k: v for k, v in strip.items() if k != "file"}, "box": box, "feet": feet}
        info["sheet"] = "forest/foes/%s.png" % name
        sheet.save(os.path.join(ROOT, "art/forest/foes", name + ".png"), optimize=True)
        out["actors"][name] = info
        print(name, sheet.size, len(info["strips"]), "strips")
    with open(os.path.join(ROOT, "art/forest/foes.json"), "w") as f:
        json.dump(out, f, separators=(",", ":"))


main()
