#!/usr/bin/env python3
"""Version 119: Darren's approved hounds in the game.

The hounds art thread's hand-off (9 Dec 2026, /mnt/project-files/art/hounds-approved-v1/, README there): three hounds
redrawn in PixelLab, every picture approved by Darren and frozen ("Yeah all good", 21:21Z; "Yes, hand them over",
21:34Z):

  war_dog     the goblins' war dog (scrap armour, red eyes)     -> the game's "scrap_hound"
  leader      the white pack leader, goblin-kept, red mane      -> the game's "hound_elite" (the elite Cliff Hound)
  snow_hound  the wild snow hound, no armour                    -> the game's "hound" (Darren: it REPLACES the grey
                                                                    wild Cliff Hound)

Each has standing and walking in all eight facings, and attack, hurt, death, lying down, sleeping and waking from the
front (south), the side (east) and behind (north); the leader howls too. This writes each strip as a picture of its own
in art/foes/new/ and the three books in art/foes/enemies.json (replacing the old hounds' boxes there).

  python3 tools/new_art/cut_hounds.py

The hand-off is read, never written. Its frames are PixelLab canvases, the hound centred on x and standing on the
README's feet line; each hound's frames are cut to the box round everything it ever draws (PAD spare), so its feet are
at the same point of every frame.

Names: a strip with no ending is the side view facing right (east), as for every other enemy; `_s` is the front,
`_n` the back, and standing and walking also have `_se`, `_sw`, `_w`, `_nw`, `_ne`. A move drawn three ways is
mirrored for the left (hound.gd `_shown`). The book says `"views": "eight"`.

The attack is one clip of 12 frames (crouch, lunge, land: the README). It is cut into the three strips the game
already plays (CUT): "crouch" over the hound's crouch, "lunge" over its lunge, "land" as it gathers itself, each fitted
to the game's own times by foe.gd `_fit`. The hurt is fitted to the goblins' 0.28 seconds (cut_goblin_moves.py
HIT_TIME); the fall plays as drawn, its last frame held half a second and then fading (as the goblins' do); the rest
play at the README's speeds.
"""
import json
import os

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
HAND = "/mnt/project-files/art/hounds-approved-v1/"
OUT = os.path.join(ROOT, "art", "foes", "new")

# hand-off folder, file prefix, canvas, feet line -> the game's book name
HOUNDS = (
    ("snow_hound", "snow", 96, 80, "hound"),
    ("leader", "leader", 116, 100, "hound_elite"),
    ("war_dog", "war_dog", 104, 88, "scrap_hound"),
)
PAD = 2
EIGHT = (("east", ""), ("south-east", "_se"), ("south", "_s"), ("south-west", "_sw"), ("west", "_w"),
         ("north-west", "_nw"), ("north", "_n"), ("north-east", "_ne"))
THREE = (("east", ""), ("south", "_s"), ("north", "_n"))
CUT = (("crouch", 0, 7), ("lunge", 7, 10), ("land", 10, 12))   # the attack's frames [from, to) for each strip (Claude's)
HIT_TIME = 0.28
DEATH_LAST = 500
DEATH_HOLD = 0.5
# README speeds (ms a frame)
MS = {"idle": 150, "walk": 100, "attack": 80, "hurt": 100, "death": 110, "howl": 110, "liedown": 120, "sleep": 180,
      "wake": 90}
GAME = {"walk": "move", "hurt": "hit"}          # the hand-off's names -> the game's


def frames(folder, pre, anim, view):
    out = []
    i = 0
    while True:
        p = os.path.join(HAND, folder, "%s_%s_%s_%d.png" % (pre, anim, view, i))
        if not os.path.exists(p):
            return out
        out.append(np.asarray(Image.open(p).convert("RGBA")))
        i += 1


def hound(folder, pre, canvas, feet, name):
    anims = {"idle": EIGHT, "walk": EIGHT, "attack": THREE, "hurt": THREE, "death": THREE, "liedown": THREE,
             "sleep": THREE, "wake": THREE}
    if os.path.exists(os.path.join(HAND, folder, "%s_howl_east_0.png" % pre)):
        anims["howl"] = THREE
    clips = {}
    box = [canvas, canvas, -1, -1]
    for anim, views in anims.items():
        for view, sfx in views:
            fr = frames(folder, pre, anim, view)
            assert fr, (folder, anim, view)
            for f in fr:
                assert f.shape[:2] == (canvas, canvas), (folder, anim, view, f.shape)
                ys, xs = np.nonzero(f[..., 3] > 0)
                if len(xs):
                    box = [min(box[0], xs.min()), min(box[1], ys.min()), max(box[2], xs.max()), max(box[3], ys.max())]
            clips[(anim, sfx)] = fr
    x0, y0 = max(int(box[0]) - PAD, 0), max(int(box[1]) - PAD, 0)
    x1, y1 = min(int(box[2]) + PAD, canvas - 1), min(int(box[3]) + PAD, canvas - 1)
    w, h = x1 - x0 + 1, y1 - y0 + 1
    origin = [canvas // 2 - x0, feet - y0]
    strips = {}

    def put(game, sfx, fr, ms, loop=None, hold=None):
        file = "foes/new/%s_%s%s.png" % (name, game, sfx)
        img = np.concatenate([f[y0:y1 + 1, x0:x1 + 1] for f in fr], axis=1)
        os.makedirs(OUT, exist_ok=True)
        Image.fromarray(img, "RGBA").save(os.path.join(ROOT, "art", file))
        s = {"frames": len(fr)}
        if len(set(ms)) > 1:
            s["ms"] = ms
        s["fps"] = round(len(fr) * 1000.0 / sum(ms), 4)
        if loop is not None:
            s["loop"] = loop
        if hold is not None:
            s["hold"] = hold
        s["file"] = file
        strips[game + sfx] = s

    for (anim, sfx), fr in clips.items():
        n = len(fr)
        if anim == "attack":
            for game, a, b in CUT:
                put(game, sfx, fr[a:b], [MS["attack"]] * (b - a), loop=False)
        elif anim == "hurt":
            put("hit", sfx, fr, [int(round(HIT_TIME * 1000 / n))] * n, loop=False)
        elif anim == "death":
            put("death", sfx, fr, [MS["death"]] * (n - 1) + [DEATH_LAST], loop=False, hold=DEATH_HOLD)
        elif anim in ("idle", "walk", "sleep"):
            put(GAME.get(anim, anim), sfx, fr, [MS[anim]] * n)
        else:
            put(anim, sfx, fr, [MS[anim]] * n, loop=False)
    side = clips[("idle", "")]
    ys, xs = np.nonzero(np.max([f[..., 3] for f in side], axis=0) > 0)
    front = clips[("idle", "_s")]
    fy = np.nonzero(np.max([f[..., 3] for f in front], axis=0).any(1))[0]
    return {
        "note": "Version 119: the hounds art thread's approved PixelLab hound (hand-off art/hounds-approved-v1/, "
                "folder %s), cut by tools/new_art/cut_hounds.py. Strips with no ending face right (east); _s front, "
                "_n back; idle and move also _se, _sw, _w, _nw, _ne. Three-way strips are mirrored for the left."
                % folder,
        "frame": [w, h],
        "origin_feet": origin,
        "px": 0.8,
        "new_look": True,
        "views": "eight",
        "drawn_big": name.endswith("_elite"),
        "stand_w": int(xs.max() - xs.min() + 1),
        "front_h": int(fy.max() - fy.min() + 1),
        "strips": strips,
    }


def main():
    bp = os.path.join(ROOT, "art", "foes", "enemies.json")
    books = json.load(open(bp))
    for folder, pre, canvas, feet, name in HOUNDS:
        b = hound(folder, pre, canvas, feet, name)
        books["enemies"][name] = b
        print(name, b["frame"], b["origin_feet"], "stand_w", b["stand_w"], "front_h", b["front_h"], len(b["strips"]))
    # The leader is drawn bigger than the snow hound by the art thread: the game draws it as drawn ("drawn_big", one
    # picture pixel to one, as Darren approved it); drawn_share is how tall it stands against its kind, for the record.
    e = books["enemies"]["hound_elite"]
    e["drawn_share"] = round(e["front_h"] / books["enemies"]["hound"]["front_h"], 3)
    json.dump(books, open(bp, "w"), indent=1)


if __name__ == "__main__":
    main()
