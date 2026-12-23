#!/usr/bin/env python3
"""The rock wall wholly in an ore's colour (version 142).

Darren, 22 December: "i want the ore too lock different from rock, so make it compoletely the ore colour". Until then an
ore tile's wall was a piece of ore stone with grey rock round it. This makes the whole wall in each ore's stone: the
approved grey wall (art/highlands/painted/face_grey.png) with every grey laid over by the approved ore piece's own
colour of the same rank from dark to light, so an ore block joins the rock beside it crack for crack.

    python3 tools/new_art/full_ore.py

It reads face_grey.png, face_tin_a/b.png, face_copper_a/b.png and their _oremask.png, changes none of them, and writes
face_tin_full.png and face_copper_full.png beside them (512 x 64, no moss: the painter lays the wall's foot grass over).
A STAND-IN, Claude's. Run tools/shrink_png.py on the folder after.
"""
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parents[2] / "art" / "highlands" / "painted"
STEPS = 14            # how many colours the ore's wall is drawn in (the pieces' own, so no in-between ones are made)


def light(p):
    return p[0] * 0.30 + p[1] * 0.59 + p[2] * 0.11


def green(p):
    return p[1] > p[2] + 12 and p[1] >= p[0] - 4


def ore_colours(name):
    """The ore stone's own pixels of both approved pieces, dark to light (its moss and verdigris left out)."""
    got = []
    for look in "ab":
        im = Image.open(HERE / f"face_{name}_{look}.png").convert("RGB")
        mask = Image.open(HERE / f"face_{name}_{look}_oremask.png").convert("L")
        for y in range(im.height):
            for x in range(im.width):
                p = im.getpixel((x, y))
                if mask.getpixel((x, y)) > 127 and (name == "tin" or p[0] > p[1] + 12):
                    if name == "tin" and p[1] > p[0]:
                        continue
                    got.append(p)
    got.sort(key=light)
    return got


def main():
    grey = Image.open(HERE / "face_grey.png").convert("RGB")
    px = grey.load()
    # The grey wall's lightness, moss as dark as the stone round it, then each pixel's rank among all of them.
    val = {}
    stone = sorted(light(px[x, y]) for y in range(64) for x in range(512) if not green(px[x, y]))
    for y in range(64):
        for x in range(512):
            p = px[x, y]
            val[(x, y)] = light(p) * (0.86 if green(p) else 1.0)
    for name in ("tin", "copper"):
        ramp = ore_colours(name)
        dark, pale = ramp[len(ramp) // 60], ramp[-len(ramp) // 60]
        out = Image.new("RGB", (512, 64))
        q = out.load()
        cuts = [stone[min(len(stone) - 1, int(len(stone) * (k + 1) / STEPS))] for k in range(STEPS)]
        cols = [max(set(part), key=part.count) for part in
                (ramp[len(ramp) * k // STEPS:len(ramp) * (k + 1) // STEPS] for k in range(STEPS))]
        cols[0], cols[-1] = dark, pale
        for y in range(64):
            for x in range(512):
                v = val[(x, y)]
                if light(px[x, y]) < 14:          # (the ink between the stones stays ink)
                    q[x, y] = tuple(int(c * 0.35) for c in dark)
                    continue
                k = next((k for k in range(STEPS) if v <= cuts[k]), STEPS - 1)
                q[x, y] = cols[k]
        out.save(HERE / f"face_{name}_full.png")
        print(name, cols)


if __name__ == "__main__":
    main()
