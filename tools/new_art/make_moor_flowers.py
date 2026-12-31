#!/usr/bin/env python3
"""The moor's six flowers in their own colours, and heather and bracken with snow lying ON them (31 December, art thread).

    python3 tools/new_art/make_moor_flowers.py [--from /mnt/project-files/art/ground-remembers-v1/part2-flowers-and-snow.zip]

Run after make_moor.py. Puts flower_<harebell ...> and flower_<...>_snow at the end of the painted objects' sheet
(art/highlands/painted/objects.png and painted.json), and draws the four snowy bushes over the ones there, which have the
same sizes and feet. Running it again changes nothing. Then tools/shrink_png.py art/highlands/painted, and Godot's --import.
Stand-ins, drawn in code. Used by scripts/highlands/painted_land.gd (wild) and farm_plants.gd (planted)."""
import io, json, os, sys, zipfile

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PAINTED = os.path.join(ROOT, "art", "highlands", "painted")
FROM = sys.argv[sys.argv.index("--from") + 1] if "--from" in sys.argv else "/mnt/project-files/art/ground-remembers-v1/part2-flowers-and-snow.zip"
BUSHES = ["heather_a_snow", "heather_b_snow", "bracken_a_snow", "bracken_b_snow"]


def main():
    z = zipfile.ZipFile(FROM)
    wild = json.loads(z.read("art/farm/wild.json"))["pieces"]
    pics = Image.open(io.BytesIO(z.read("art/farm/wild.png"))).convert("RGBA")
    path = os.path.join(PAINTED, "painted.json")
    book = json.load(open(path))
    objects = book["objects"]
    flowers = [n for n in wild if n not in BUSHES]
    for n in flowers:
        objects.pop(n, None)
    old = Image.open(os.path.join(PAINTED, "objects.png")).convert("RGBA")
    end = max(e["rect"][0] + e["rect"][2] for e in objects.values()) + 1

    def picture(n):
        x, y, w, h = wild[n]["box"]
        return pics.crop((x, y, x + w, y + h))

    sheet = Image.new("RGBA", (end + sum(wild[n]["box"][2] + 1 for n in flowers), old.height), (0, 0, 0, 0))
    sheet.paste(old.crop((0, 0, end, old.height)), (0, 0))
    for n in BUSHES:
        x, y, w, h = objects[n]["rect"]
        assert [w, h] == wild[n]["box"][2:] and objects[n]["foot"] == wild[n]["foot"], n
        sheet.paste(picture(n), (x, y))
    x = end
    for n in flowers:
        p = picture(n)
        sheet.paste(p, (x, 1))
        ys, xs = np.nonzero(np.array(p)[..., 3] > 0)
        foot = wild[n]["foot"]
        low = xs[ys >= foot[1] - 3]
        objects[n] = {"rect": [x, 1, p.width, p.height], "foot": foot, "stands_x": foot[0], "ground_shadow": False,
                      "low": [int(low.min()), int(low.max()), foot[1]], "kind": "flowers"}
        x += p.width + 1
    sheet.save(os.path.join(PAINTED, "objects.png"))
    json.dump(book, open(path, "w"), indent=1)
    print("wrote", len(flowers), "flowers and", len(BUSHES), "bushes")


main()
