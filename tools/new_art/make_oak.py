#!/usr/bin/env python3
"""What the better workbench makes (31 December 2026), stand-ins made from the wooden pieces: oak walls and doors (the same
boards in oak's colours, bound in iron), oak fences and their gate, and the big oak chest with its open picture.

  art/build/oak_*.png, fence_oak_<which sides it joins>.png, gate_oak_*.png     art/items/<id>_icon.png
  art/loot/chest_oak.png (as chest_new.png's first frame)                       art/ui/chest/chest_7x5.png and its row in layout.json
Run from the repo's root: python3 tools/new_art/make_oak.py
"""
import json

from PIL import Image

INK = (11, 10, 9)
OAK = [(28, 21, 15), (52, 38, 24), (78, 58, 35), (104, 78, 47), (131, 101, 61), (158, 125, 78), (184, 151, 98)]
IRON = [(27, 30, 35), (48, 53, 60), (74, 82, 91), (104, 114, 124), (142, 153, 162)]


def lum(c):
    return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]


def ramp(colours, l, lo, hi):
    k = max(0.0, min(1.0, (l - lo) / float(hi - lo))) * (len(colours) - 1)
    return colours[int(round(k))]


def oak(im, lo, hi, metal=lambda c: abs(c[0] - c[2]) < 22 and lum(c) > 48, iron_hi=125):
    """The boards in oak, whatever is grey in iron, the ink as it is."""
    out = im.convert("RGBA").copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a == 0 or lum((r, g, b)) < 12:
                continue
            c = ramp(IRON, lum((r, g, b)), 40, iron_hi) if metal((r, g, b)) else ramp(OAK, lum((r, g, b)), lo, hi)
            px[x, y] = c + (a,)
    return out


def band(im, y0):
    """An iron band with rivets across a wall's face."""
    px = im.load()
    for x in range(im.width):
        for k, c in enumerate([INK, IRON[3], IRON[2], IRON[2], IRON[1], INK]):
            px[x, y0 + k] = c + (255,)
        if x % 11 in (4, 5):
            px[x, y0 + 2] = IRON[4] + (255,)
            px[x, y0 + 3] = IRON[0] + (255,)


def rect(im, x0, y0, x1, y1, fill, edge=True):
    """A bar of oak: lit along its top, dark under, inked round. Its corners included."""
    px = im.load()
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if not (0 <= x < im.width and 0 <= y < im.height):
                continue
            c = OAK[fill]
            if edge and (x in (x0, x1) or y in (y0, y1)):
                c = INK
            elif y == y0 + 1:
                c = OAK[min(fill + 1, 6)]
            elif (x * 7 + y * 13 + x * y) % 11 == 0:
                c = OAK[fill - 1]
            px[x, y] = c + (255,)


W, H, FOOT = 40, 66, 65           # a fence's picture; the ground under its middle is row FOOT, column 20


def post(im, x=20, tall=27):
    rect(im, x - 3, FOOT - tall, x + 3, FOOT, 3)
    px = im.load()
    for y in range(FOOT - tall + 1, FOOT):
        px[x - 2, y] = OAK[5] + (255,)
    rect(im, x - 3, FOOT - tall - 2, x + 3, FOOT - tall + 1, 5)
    for x1 in range(x - 2, x + 3):
        px[x1, FOOT - tall + 5] = IRON[3] + (255,)
        px[x1, FOOT - tall + 6] = IRON[1] + (255,)


def rails(im, x0, x1):
    for up in (12, 22):
        rect(im, x0, FOOT - up, x1, FOOT - up + 5, 4)


def up_rail(im, to):
    """The rail that runs up the screen, to the next post."""
    rect(im, 17, FOOT - 22 - to, 23, FOOT - 22 + 3, 4)
    px = im.load()
    for y in range(max(FOOT - 22 - to, 0), FOOT - 18):
        px[19, y] = OAK[5] + (255,)
        px[18, y] = OAK[5] + (255,)
    for x in range(18, 23):                               # (the lower rail's end, under it)
        px[x, FOOT - 17] = OAK[2] + (255,)


def fence(mask):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    if mask & 4:
        up_rail(im, 40)
    if mask & 1:
        rails(im, 20, 40)
    if mask & 2:
        rails(im, -1, 20)
    post(im)
    return im


def gate(upright, is_open):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    if not upright:
        if is_open:                                       # (its leaf stands away from you, seen end on)
            rect(im, 4, FOOT - 47, 8, FOOT - 6, 4)
        else:
            rect(im, 5, FOOT - 24, 35, FOOT - 3, 3)
            for x in range(6, 35):
                for y in range(FOOT - 19, FOOT - 7):
                    px[x, y] = (0, 0, 0, 0)
            for x in range(9, 32):                        # (its brace)
                y = FOOT - 8 - (x - 9) * 11 // 22
                for k, c in enumerate([INK, OAK[5], OAK[4], INK]):
                    px[x, y - 2 + k] = c + (255,)
            for x in range(5, 12):
                for y in (FOOT - 22, FOOT - 6):
                    px[x, y] = IRON[3] + (255,)
                    px[x, y + 1] = IRON[1] + (255,)
            rect(im, 30, FOOT - 24, 35, FOOT - 3, 4)
        for x in (3, 36):
            post(im, x)
    else:
        if is_open:                                       # (its leaf stands out to the side)
            rect(im, 20, FOOT - 24, 39, FOOT - 3, 4)
            for x in range(22, 38):
                for y in range(FOOT - 18, FOOT - 8):
                    px[x, y] = (0, 0, 0, 0)
        else:
            up_rail(im, 40)
            for y in range(FOOT - 60, FOOT - 22, 9):
                for x in range(18, 23):
                    px[x, y] = IRON[3] + (255,)
                    px[x, y + 1] = IRON[1] + (255,)
        post(im)
    return im


def icon_from(im, most=20):
    pic = im.crop(im.getbbox())
    k = min(1.0, float(most) / max(pic.size))
    pic = pic.resize((max(1, round(pic.width * k)), max(1, round(pic.height * k))), Image.NEAREST)
    out = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    out.alpha_composite(pic, ((24 - pic.width) // 2, (24 - pic.height) // 2))
    return out


def longer(im, at, by, times, across):
    """The picture with `by` of its columns (or rows) from `at` on there again `times` more."""
    w, h = im.size
    out = Image.new("RGBA", (w + by * times, h) if across else (w, h + by * times), (0, 0, 0, 0))
    cut = lambda a, b: im.crop((a, 0, b, h) if across else (0, a, w, b))
    put = lambda pic, to: out.paste(pic, (to, 0) if across else (0, to))
    put(cut(0, at + by), 0)
    for n in range(times):
        put(cut(at, at + by), at + by * (n + 1))
    put(cut(at + by, w if across else h), at + by * (times + 1))
    return out


def chests():
    book = json.load(open("art/ui/chest/layout.json"))
    was = book["chests"]["5x4"]
    book["chests"].pop("7x5", None)
    pic = Image.open("art/ui/chest/chest_5x4.png").convert("RGBA")
    px, py = was["pockets"][0][0] - was["x"], was["pockets"][0][1] - was["y"]
    step = was["pitch"]
    pic = longer(longer(longer(pic, px + step * 3, step, 1, True), px + step, step, 1, True), py + step, step, 1, False)
    # (The wood in oak; the pockets, the shadow and the straps as they are.)
    out = pic.copy()
    q = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = q[x, y]
            if a == 255 and r - b > 12 and lum((r, g, b)) > 18:
                q[x, y] = ramp(OAK[1:], lum((r, g, b)), 24, 104) + (a,)
    out.save("art/ui/chest/chest_7x5.png")
    x0, y0 = 396, 40
    pockets = [[x0 + px + step * c, y0 + py + step * r, x0 + px + step * c + 24, y0 + py + step * r + 24] for r in range(5) for c in range(7)]
    mid = pockets[3][0] + 12
    book["chests"]["7x5"] = {"file": "pieces/chest_7x5.png", "x": x0, "y": y0, "w": out.width, "h": out.height, "cells": [7, 5], "pocket": 24, "pitch": step,
                             "pockets": pockets, "title_centre": [mid, y0 - 12], "second_line_top": y0 - 8, "lid_top": y0,
                             "take_all": {"rect": [mid - 46, y0 + out.height + 2, 92, 18]}, "note_centre_top": [mid, y0 + out.height + 24], "note_width": 120}
    json.dump(book, open("art/ui/chest/layout.json", "w"), indent=1)
    # The one on the land: the wooden chest a third wider, in oak and brighter iron.
    first = Image.open("art/loot/chest_new.png").convert("RGBA").crop((0, 0, 42, 40))
    wide = longer(longer(first, 27, 5, 1, True), 11, 5, 1, True)          # (either side of its lock)
    big = oak(wide, 22, 100, lambda c: abs(c[0] - c[2]) < 14 and lum(c) > 50, 130)
    big.save("art/loot/chest_oak.png")
    icon_from(big).save("art/items/chest_oak_icon.png")


def main():
    face = oak(Image.open("art/build/wood_wall_face.png"), 8, 126)
    band(face, 42)
    face.save("art/build/oak_wall_face.png")
    for n in ["wall_top", "wall_top_upright"]:
        oak(Image.open("art/build/wood_%s.png" % n), 14, 96, lambda c: False).save("art/build/oak_%s.png" % n)
    for n in ["door_front", "door_open_front", "door_edge"]:
        oak(Image.open("art/build/%s.png" % n), 22, 104, lambda c: abs(c[0] - c[2]) < 16 and lum(c) > 48 or c in [(64, 53, 51), (53, 44, 44)], 110).save("art/build/oak_%s.png" % n)
    oak(Image.open("art/items/wall_wood_icon.png"), 8, 116).save("art/items/wall_oak_icon.png")
    oak(Image.open("art/items/door_wood_icon.png"), 22, 82, lambda c: c in [(64, 53, 51), (53, 44, 44)] or abs(c[0] - c[2]) < 16 and lum(c) > 48).save("art/items/door_oak_icon.png")
    for mask in range(8):
        fence(mask).save("art/build/fence_oak_%d.png" % mask)
    for name, up, wide in [("gate_oak", False, False), ("gate_oak_open", False, True), ("gate_oak_up", True, False), ("gate_oak_up_open", True, True)]:
        gate(up, wide).save("art/build/%s.png" % name)
    icon_from(fence(3).crop((0, 30, 40, 66))).save("art/items/fence_oak_icon.png")
    icon_from(gate(False, False)).save("art/items/gate_oak_icon.png")
    chests()


main()
