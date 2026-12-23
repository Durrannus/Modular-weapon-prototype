#!/usr/bin/env python3
"""Makes two painted things smaller (22 December 2026, Darren's test notes: "chests are too big"; the caged crate "is a
little too big"), offline, so the game still draws every picture one of its pixels to one window pixel.

  the chest       art/loot/chest_new.png/.json          CHEST of its size (the loot chests and the ones you put down)
  the caged crate art/scrapyard/new/crate_*.png, book   CRATE of its size

Each new pixel takes the colour that covers most of it in the old picture, the dark outline counting a little more, so
nothing is blended and no colour is new. The full-size pictures are kept in `tools/new_art/full/`
the first time, and it always works from those: running it again changes nothing. Both are STAND-INS until they are drawn
at this size by hand (PixelLab, from 3 January).

usage: python3 tools/new_art/shrink_pieces.py          (from the project's folder; then tools/shrink_png.py on what it wrote)
"""
import json
import math
import os
import shutil

import numpy as np
from PIL import Image

CHEST = 0.7
CRATE = 0.82
FULL = "tools/new_art/full"     # the pictures at the size they came
INK = 1.35          # how much more a dark outline pixel counts than another


def small(a: np.ndarray, k: float, foot=None) -> np.ndarray:
    """`a` (h, w, 4) made k times its size. `foot` (x, y) lands on a whole pixel of the new picture."""
    h, w = a.shape[:2]
    fx, fy = foot if foot else (w / 2.0, float(h))
    left, up = math.ceil(fx * k), math.ceil(fy * k)
    right, down = math.ceil((w - fx) * k), math.ceil((h - fy) * k)
    out = np.zeros((up + down, left + right, 4), np.uint8)
    for y in range(out.shape[0]):
        y0, y1 = fy + (y - up) / k, fy + (y - up + 1) / k
        for x in range(out.shape[1]):
            x0, x1 = fx + (x - left) / k, fx + (x - left + 1) / k
            votes, clear, soft = {}, 0.0, {}
            for sy in range(max(math.floor(y0), 0), min(math.ceil(y1), h)):
                hy = min(y1, sy + 1) - max(y0, sy)
                for sx in range(max(math.floor(x0), 0), min(math.ceil(x1), w)):
                    c = hy * (min(x1, sx + 1) - max(x0, sx))
                    if c <= 0:
                        continue
                    p = tuple(int(v) for v in a[sy, sx])
                    if p[3] == 0:
                        clear += c
                    elif p[3] < 200:
                        soft[p] = soft.get(p, 0.0) + c
                    else:
                        lum = p[0] * 0.3 + p[1] * 0.59 + p[2] * 0.11
                        votes[p] = votes.get(p, 0.0) + c * (INK if lum < 34 else 1.0)
            solid = sum(votes.values())
            if solid > 0 and solid >= clear + sum(soft.values()):
                out[y, x] = max(votes, key=lambda q: (votes[q], q))
            elif soft and sum(soft.values()) >= clear:
                out[y, x] = max(soft, key=lambda q: (soft[q], q))
    return out


def full(path: str) -> np.ndarray:
    os.makedirs(FULL, exist_ok=True)
    keep = os.path.join(FULL, os.path.basename(path))
    if not os.path.exists(keep):
        shutil.copy(path, keep)
    return np.array(Image.open(keep).convert("RGBA"))


def chest() -> None:
    path, book = "art/loot/chest_new.png", "art/loot/chest_new.json"
    sheet = full(path)
    b = json.load(open(book))
    c = b["chest"]
    if "full" not in c:
        c["full"] = {k: c[k] for k in ("frame", "foot", "solid", "shadow", "shadow_at")}
    was = c["full"]
    w, h = was["frame"]
    n = c["empty"] + 1
    frames = [small(sheet[0:h, i * w:(i + 1) * w], CHEST, was["foot"]) for i in range(n)]
    sx, sy, sw, sh = was["shadow"]
    shadow = small(sheet[sy:sy + sh, sx:sx + sw], CHEST, (-was["shadow_at"][0], -was["shadow_at"][1]))
    fh, fw = frames[0].shape[:2]
    out = np.zeros((max(fh, shadow.shape[0]), fw * n + 1 + shadow.shape[1], 4), np.uint8)
    for i, f in enumerate(frames):
        out[0:fh, i * fw:(i + 1) * fw] = f
    out[0:shadow.shape[0], fw * n + 1:] = shadow
    Image.fromarray(out, "RGBA").save(path)
    c["frame"] = [fw, fh]
    c["foot"] = [math.ceil(was["foot"][0] * CHEST), math.ceil(was["foot"][1] * CHEST)]
    c["solid"] = [round(was["solid"][0] * CHEST), max(round(was["solid"][1] * CHEST), 4)]
    c["shadow"] = [fw * n + 1, 0, shadow.shape[1], shadow.shape[0]]
    c["shadow_at"] = [-math.ceil(-was["shadow_at"][0] * CHEST), -math.ceil(-was["shadow_at"][1] * CHEST)]
    json.dump(b, open(book, "w"), indent=1)
    print("chest", w, h, "->", fw, fh, c["foot"], c["solid"])


def crate() -> None:
    book = "art/scrapyard/new/dungeon.json"
    b = json.load(open(book))
    c = b["crane"]
    if "crate_full" not in c:
        c["crate_full"] = {k: dict(c[k]) for k in ("crate", "crate_placed")}
        c["crate_full"]["box"] = list(c["crate_box"])
    for k in ("crate", "crate_placed"):
        was = c["crate_full"][k]
        foot = (was["ground"][0] - was["x"], was["ground"][1] - was["y"])
        path = "art/" + was["file"]
        pic = small(full(path), CRATE, foot)
        Image.fromarray(pic, "RGBA").save(path)
        c[k].update({"w": pic.shape[1], "h": pic.shape[0], "x": was["ground"][0] - math.ceil(foot[0] * CRATE),
                     "y": was["ground"][1] - math.ceil(foot[1] * CRATE)})
        print(k, was["w"], was["h"], "->", pic.shape[1], pic.shape[0])
    c["crate_box"] = [round(v * CRATE) for v in c["crate_full"]["box"]]
    json.dump(b, open(book, "w"), indent=1)


if __name__ == "__main__":
    chest()
    crate()
