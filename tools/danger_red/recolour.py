#!/usr/bin/env python3
"""Turns the danger marks red (version 120).

Darren, 8 December 2026: the bosses' danger marks change from orange to RED, because orange is the colour of
legendary loot now. The marks are the Art builder's pictures (a five-colour ramp from dark red through orange to a
pale flash, and one plain warning orange on the spike traps). This re-colours exactly those colours, in exactly those
pictures, and nothing else: the shapes, the hatching and the frames are untouched.

Run it from the repository's root:  python3 tools/danger_red/recolour.py
Running it again changes nothing (the old colours are gone).
"""
import json
import os
import sys

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")

# old -> new. The darkest red stays; the two oranges become reds, and the pale yellow flash a pale rose.
RAMP = {
    (0xC8, 0x3C, 0x34): (0xAE, 0x1E, 0x2E),   # red -> a deeper red
    (0xF0, 0x6A, 0x2A): (0xE0, 0x36, 0x2C),   # orange -> the danger red (rarity.gd DANGER)
    (0xFF, 0x9C, 0x32): (0xFF, 0x62, 0x4C),   # bright orange -> a hot light red
    (0xFF, 0xEC, 0x98): (0xFF, 0xDE, 0xD2),   # the pale flash, off yellow
    (0xFF, 0x8A, 0x3C): (0xE0, 0x36, 0x2C),   # the spike traps' warning orange
}

# Whole pictures.
FILES = ["fx/warn_circle_r92.png", "fx/warn_circle_r58.png", "fx/warn_lane_wide_aim.png", "fx/warn_lane_wide_aim_cap.png",
         "fx/warn_lane_wide_lock.png", "fx/warn_lane_wide_lock_cap.png", "fx/warn_lane_thin_aim.png", "fx/warn_lane_thin_aim_cap.png",
         "fx/warn_lane_thin_lock.png", "fx/warn_lane_thin_lock_cap.png", "fx/warn_ring.png"]
# Parts of a sheet: [picture, its book, the book's table, the names].
PARTS = [["foes/rattlecrown.png", "foes/rattlecrown.json", "shots", ["slam_mark", "scrap_mark"]],
         ["foes/enemies.png", "foes/enemies.json", "shots", ["pebble_mark"]],
         ["scrapyard/scrapyard.png", "scrapyard/scrapyard.json", "sprites", ["spike_trap_warn"]]]


def recolour(im, box=None):
    px = im.load()
    x0, y0, x1, y1 = box if box else (0, 0, im.width, im.height)
    n = 0
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b, a = px[x, y]
            if a and (r, g, b) in RAMP:
                px[x, y] = RAMP[(r, g, b)] + (a,)
                n += 1
    return n


def main():
    art = os.path.join(ROOT, "art")
    for name in FILES:
        path = os.path.join(art, name)
        im = Image.open(path).convert("RGBA")
        n = recolour(im)
        if n:
            im.save(path)
        print("%-36s %6d pixels" % (name, n))
    for sheet, book, table, names in PARTS:
        path = os.path.join(art, sheet)
        im = Image.open(path).convert("RGBA")
        boxes = json.load(open(os.path.join(art, book)))[table]
        total = 0
        for name in names:
            x, y, w, h = boxes[name]["box"]
            n = recolour(im, (x, y, x + w, y + h))
            total += n
            print("%-36s %6d pixels (%s)" % (sheet, n, name))
        if total:
            im.save(path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
