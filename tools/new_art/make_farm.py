#!/usr/bin/env python3
"""The wee farm's STAND-IN pictures (31 December 2026) in the game, from the art thread's wee-farm-v1/dropin.zip (HANDOFF.md there
says how the earth is laid; the looks have Darren's thumbs up and are not to be touched):
    art/farm/, art/items/, art/body/tools/      as they are in the zip
    art/farm/plants.json                        with "low": where the lowest four rows of each plant's picture begin and end, for the
                                                lip of earth over its foot
    art/body/tools/carry.json                   the hoe and the can among the tools that have a carried sheet

    python3 tools/new_art/make_farm.py [--looks DIR]

--looks DIR: writes the haircuts' and colours' pictures (looks.zip) into DIR as tools/new_art/make_looks.py wants them; then run
    python3 tools/new_art/make_looks.py --from DIR --only _iron_hoe        and again with --only _watering_can
"""
import io, json, os, sys, zipfile
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FROM = "/mnt/project-files/art/wee-farm-v1/"                    # (read only)
LOOKS = "/mnt/project-files/art/player-looks-v1/regions.zip"    # (its looks.json: the pieces and their colours)


def low(img, foot):
    """[first, last] column of what is drawn in the four rows that end at the foot."""
    a = np.array(img)[max(0, foot[1] - 3):foot[1] + 1, :, 3].any(0).nonzero()[0]
    return [int(a[0]), int(a[-1])] if len(a) else [foot[0], foot[0]]


def books():
    """Every plant's picture the farm draws: its own, the painted moor's, the forest's."""
    farm = json.load(open(f"{ROOT}/art/farm/plants.json"))
    for sheet, book, box in [("farm/plants", farm["pieces"], "box"),
            ("highlands/painted/objects", json.load(open(f"{ROOT}/art/highlands/painted/painted.json"))["objects"], "rect"),
            ("forest/trees", json.load(open(f"{ROOT}/art/forest/trees.json"))["pieces"], "rect")]:
        img = Image.open(f"{ROOT}/art/{sheet}.png").convert("RGBA")
        for name, its in book.items():
            x, y, w, h = its[box]
            yield name, low(img.crop((x, y, x + w, y + h)), its["foot"])


def main():
    with zipfile.ZipFile(FROM + "dropin.zip") as z:
        for n in z.namelist():
            if n.startswith("art/") and not n.endswith("/") and ".." not in n:
                os.makedirs(os.path.dirname(f"{ROOT}/{n}"), exist_ok=True)
                open(f"{ROOT}/{n}", "wb").write(z.read(n))
    path = f"{ROOT}/art/farm/plants.json"
    book = json.load(open(path))
    half = {"half_" + p for p in book["sprout"]} | {"half_flowers_a", "half_flowers_b", "half_flowers_c", "ripe_moor_moss"}
    wild = {"heather_a", "heather_b", "flowers_a", "flowers_b", "flowers_c", "thistle_a", "thistle_b", "toadstools", "cotton_grass_a", "cotton_grass_b",
        "bracken_a", "bracken_b", "reeds_a", "reeds_b"} | {f"{p}_{k}" for p in ["wood_sorrel", "fiddlehead", "bog_myrtle", "sloe", "foxglove", "coltsfoot"] for k in "ab"}
    book["low"] = {n: v for n, v in books() if n.removesuffix("_snow") in half | wild}
    json.dump(book, open(path, "w"), indent=1)
    path = f"{ROOT}/art/body/tools/carry.json"
    text = open(path).read()
    for tool in ["iron_hoe", "watering_can"]:
        if f'"{tool}"' not in text:
            text = text.replace('"basic_shovel"', f'"basic_shovel", "{tool}"', 1) if tool == "iron_hoe" else text.replace('"iron_hoe"', f'"iron_hoe", "{tool}"', 1)
    json.loads(text)
    open(path, "w").write(text)


def looks(out):
    """looks.zip in the parts make_looks.py reads: regions.zip, and a zip a haircut."""
    os.makedirs(out, exist_ok=True)
    parts = {}
    with zipfile.ZipFile(FROM + "looks.zip") as z:
        for n in z.namelist():
            if n.endswith(".png"):
                parts.setdefault(n.split("/")[1], []).append((n, z.read(n)))
    with zipfile.ZipFile(LOOKS) as z:
        told = next(n for n in z.namelist() if os.path.basename(n) == "looks.json")
        parts["regions"].append(("looks.json", z.read(told)))
    for part, files in parts.items():
        with zipfile.ZipFile(f"{out}/{part}.zip", "w") as z:
            for n, data in files:
                z.writestr(n, data)


if __name__ == "__main__":
    main()
    if "--looks" in sys.argv:
        looks(sys.argv[sys.argv.index("--looks") + 1])
