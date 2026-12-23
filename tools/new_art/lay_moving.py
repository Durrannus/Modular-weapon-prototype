#!/usr/bin/env python3
"""Lays the art thread's moving dungeon pieces (dungeon-moving-v1, 22 December 2026) into the game's pictures: the sharp
crane over the soft one, and the sheets of moving fire, lava and hanging bits with their book (dungeon_fx.json, which
scripts/highlands/yard_fires.gd reads). cut_scrapyard.py calls it at the end of a bake, or the soft crane would come back.

usage: python3 tools/new_art/lay_moving.py          (from the project's folder; then tools/shrink_png.py on what it wrote)
"""
import json
import os
import shutil

FROM = "/mnt/project-files/art/dungeon-moving-v1/dropin/art/scrapyard/new"
OUT = "art/scrapyard/new"


def lay(out: str = OUT) -> None:
    for f in sorted(os.listdir(FROM)):
        if f != "dungeon_crane.json":
            shutil.copyfile(os.path.join(FROM, f), os.path.join(out, f))
    path = os.path.join(out, "dungeon.json")
    with open(path) as f:
        book = json.load(f)
    with open(os.path.join(FROM, "dungeon_crane.json")) as f:
        new = json.load(f)["poses"]
    for p in book["crane"]["poses"]:
        p.update(new[p["name"]])
    with open(path, "w") as f:
        json.dump(book, f, indent=1, sort_keys=True)
        f.write("\n")
    print("moving pieces laid: %d crane turns" % len(new))


if __name__ == "__main__":
    lay()
