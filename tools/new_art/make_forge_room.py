#!/usr/bin/env python3
"""The forge room's thread rack, STAND-IN picture (Claude's, 23 December 2026; PixelLab is back on 3 January 2027): the
timber frame by the forge that the restored threads hang on. On the Bible's "needs proper art" list.

It is a solid model, as every hard thing is (Darren's rule of 22 December): boxes in space seen by the one camera of all
our art, where a step away from the eye is 0.65 of a step up the screen and height a full step, lit from the upper left.
The rings themselves are the approved thread icons (art/spirit/threads/), hung on it by scripts/highlands/forge_room.gd
at the hooks this writes down.

Writes art/cave/thread_rack.png and thread_rack.json.
    python3 tools/new_art/make_forge_room.py
"""
import json, os, random
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
CAVE = os.path.join(ROOT, "art", "cave")


def rgb(h):
    return tuple(int(h[k:k + 2], 16) for k in (0, 2, 4))


INK, SHADE, WOOD, LIT, EDGE = [rgb(c) for c in ("241a24", "3e2a2c", "5c3a30", "7d5138", "a87850")]
IRON, IRON2 = rgb("2b3247"), rgb("5f8072")
AWAY = 0.65
W, H, FOOT = 112, 92, 86                     # the picture, and the row its feet stand on
WIDE, TALL = 100, 74                         # the rack
STEP = 30                                    # from ring to ring


def main():
    rnd = random.Random(23)
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()

    def box(x, y, z, w, d, h, tones=(SHADE, WOOD, LIT, EDGE)):
        """A box: x to the right of the middle, y away from the eye, z up from the ground."""
        dark, mid, lit, edge = tones
        left = W // 2 + x
        base = FOOT - z - round(y * AWAY)
        deep = max(1, round(d * AWAY))
        along = w > h
        for k in range(h):                    # its front
            for n in range(w):
                c = mid
                grain = (k if along else n)
                if grain % 3 == 1 and rnd.random() < 0.55:
                    c = dark
                if n == 0:
                    c = lit
                if n == w - 1 or k == 0:
                    c = dark
                px[left + n, base - 1 - k] = c + (255,)
        for k in range(deep):                 # its top
            for n in range(w):
                px[left + n, base - 1 - h - k] = (edge if k == 0 or n == 0 else lit) + (255,)

    half = WIDE // 2
    for side in (-half, half - 7):            # the feet, then the posts on them
        box(side - 4, 0, 0, 15, 10, 4)
        box(side, 2, 4, 7, 6, TALL - 4)
    hooks = []
    for z in (TALL - 9, TALL - 9 - 33):       # the two rails, a hook for each ring
        box(-half + 7, 3, z, WIDE - 14, 4, 5)
        for k in (-1, 0, 1):
            hx, hy = W // 2 + k * STEP, FOOT - z - 1
            for a, b, c in ((-1, -2, IRON2), (0, -2, IRON2), (-1, -1, IRON), (0, -1, IRON), (-1, 0, IRON), (0, 0, IRON)):
                px[hx + a, hy + b] = c + (255,)
            hooks.append([hx, hy])
    box(-half - 1, 1, TALL, WIDE + 2, 8, 4)   # the cap
    # One dark line round it, as the cave's own props have.
    out = im.copy()
    op = out.load()
    for y in range(H):
        for x in range(W):
            if px[x, y][3] == 0 and any(0 <= x + a < W and 0 <= y + b < H and px[x + a, y + b][3] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                op[x, y] = INK + (255,)
    out.save(os.path.join(CAVE, "thread_rack.png"))
    with open(os.path.join(CAVE, "thread_rack.json"), "w") as f:
        json.dump({"note": "The forge room's thread rack (stand-in, tools/new_art/make_forge_room.py). feet: the point it stands on; hooks: where a ring's top hangs, in the order the threads are hung.",
                   "size": [W, H], "feet": [W // 2, FOOT], "hooks": hooks}, f, indent=1)
        f.write("\n")


if __name__ == "__main__":
    main()
