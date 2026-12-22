#!/usr/bin/env python3
"""Version 118: Darren's approved goblin moves in the game.

The sprite thread's hand-off (8 Dec 2026, /mnt/project-files/art/goblin-moves-approved-v1/, README there): every
goblin's attack, hurt and death drawn from the front, the back and the side, new side standing and walking for the
slinger, the shaman, the elite brute and the elite shaman (their first side view was broken), and the elite slinger's
big rock. Darren approved them all ("Perfect all good", 8 Dec 07:50Z). This makes the goblins' strips again from the
PixelLab sheet the way cut_cast.py does (idle, walk and the stand-ins not drawn yet), with the approved frames in place
of the old stand-ins, and writes them to art/foes/new/ and their books in art/foes/enemies.json.

  python3 tools/new_art/cut_goblin_moves.py

The hand-off is read, never written. Its frames are PixelLab's own canvases, centred like the sheet's cells and
standing on the same feet line, so each goes into a cell centred and is moved down with its view exactly as cut_cast's
`settle` moves that view. The feet stay where the game has them now (the old frame's origin) and the frame grows round
whatever the new moves reach (a raised club, a body lying down); the old frame's width is kept as "stand_w" for how
much room a goblin takes (foe.gd body_w).

An attack drawn as one clip (wind-up, blow, recovery) is cut at the frame its blow lands or its shot leaves
(RELEASE) into the two strips the game already plays: before the blow, over the wind-up's time; from it, over the
blow's. foe.gd `_fit` plays them over the game's own times (which the lab can change), so the drawn wind-up always ends
as the blow lands. Each strip carries "ms" (each frame's time: Art.strip_frame) and an fps that gives its whole
length, for anything that only reads fps.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cut_cast as cc   # noqa: E402

HAND = cc.ART + "goblin-moves-approved-v1/"
FOLDER = {"goblin": "warrior"}                       # the game's goblin is the hand-off's spear Warrior
NEW_SIDE = ("slinger", "shaman", "brute_elite", "shaman_elite")
BIG = 160                                            # the working cell: the sheet's 112 with room for the elite brute's 116
SHEET_OFF = (BIG - cc.C) // 2
VIEWS = (("side", "", 2), ("back", "_back", 1), ("front", "_front", 0))   # hand-off name, the game's suffix, sheet row offset
PAD = 2

# The frame of the 12-frame attack where the blow lands or the shot leaves, per view (looked at frame by frame: the
# club past halfway down, the sling or staff come forward, the rock out of his hands).
RELEASE = {
    "slinger": {"side": 7, "front": 7, "back": 7},
    "brute": {"side": 7, "front": 8, "back": 7},
    "shaman": {"side": 7, "front": 7, "back": 8},
    "slinger_elite": {"side": 8, "front": 8, "back": 7},
    "brute_elite": {"side": 9, "front": 8, "back": 8},
    "shaman_elite": {"side": 8, "front": 8, "back": 6},
}
# The two strips each attack is cut into, and the game's times they are fitted to (slinger.gd WINDUP / ELITE_WINDUP,
# THROW_TIME; scrap_brute.gd WINDUP, SWING_TIME; shaman.gd CAST_TIME, CAST_AFTER). The game plays them over its own
# times whatever these say (foe.gd `_fit`); these give the books a length.
SPLIT = {
    "slinger": ("windup", 0.55, "throw", 0.3),
    "slinger_elite": ("windup", 0.8, "throw", 0.3),
    "brute": ("windup", 0.4, "swing", 0.3),
    "brute_elite": ("windup", 0.4, "swing", 0.3),
    "shaman": ("cast", 0.5, "release", 0.3),
    "shaman_elite": ("cast", 0.5, "release", 0.3),
}
WARRIOR_WINDUP = 0.4            # goblin.gd WINDUP: the drawn wind-up (110, 110, 110, 300 ms) is fitted to it
WARRIOR_STAB = 0.6              # the stab, drawn 0.54 s from the side, 0.6 from the front, 0.71 from behind: every view
                                # the front's length (it plays as it is timed, on through the rest after the chop)
HIT_TIME = 0.28                 # the hurt flinch (drawn 70, 90, 110, 120 ms = 0.39 s; the old stand-in was 0.17 s)
DEATH_LAST = 500               # death as drawn, but the last (lying) frame 500 ms of its 900 ...
DEATH_HOLD = 0.5               # ... then it stays this long more, fading (SpriteOnce hold)


def big(a):
    """A picture of up to BIG pixels square, centred in a working cell."""
    out = np.zeros((BIG, BIG, 4), np.uint8)
    h, w = a.shape[:2]
    y, x = (BIG - h) // 2, (BIG - w) // 2
    out[y:y + h, x:x + w] = a
    return out


def shift(c, dx, dy):
    out = np.zeros_like(c)
    h, w = c.shape[:2]
    out[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = c[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    return out


def load(path):
    return np.asarray(Image.open(path).convert("RGBA"))


def hand_frames(folder, move, view):
    out = []
    while os.path.exists(os.path.join(HAND, folder, "%s_%s_%d.png" % (move, view, len(out)))):
        out.append(load(os.path.join(HAND, folder, "%s_%s_%d.png" % (move, view, len(out)))))
    return out


def scaled(ms, length):
    """Frame times `ms` stretched or squeezed to `length` seconds, in whole milliseconds, adding up exactly."""
    total = float(sum(ms))
    out, acc, done = [], 0.0, 0
    for m in ms:
        acc += m
        upto = int(round(acc / total * length * 1000.0))
        out.append(upto - done)
        done = upto
    return out


def old_frame(sheet, i):
    """The frame the game has now (cut_cast.goblin): its origin in the sheet's cell, and its width."""
    cs = cc.cells(sheet, i)
    cc.settle(cs, {v: ([(1 + o, f) for f in range(8)] + [(5 + o, f) for f in range(8)], [cs[5 + o][f] for f in range(8)])
                   for v, _s, o in [("front", "", 0), ("back", "", 1), ("side", "", 2)]})
    F = cc.Frame(cs, pad=4)
    return F.left + F.origin[0] + SHEET_OFF, F.top + F.origin[1] + SHEET_OFF, F.w, F.h, F.left + SHEET_OFF, F.top + SHEET_OFF


def goblin(sheet, i, name, old):
    folder = FOLDER.get(name, name)
    ox, oy, old_w, old_h, old_left, old_top = old_frame(sheet, i)
    cs = [[big(c) for c in row] for row in cc.cells(sheet, i)]
    if name in NEW_SIDE:                              # the new side view stands in for PixelLab's broken one
        for f, a in enumerate(hand_frames(folder, "walk", "side")):
            cs[1 + 2][f] = big(a)
        for f, a in enumerate(hand_frames(folder, "idle", "side")):
            cs[5 + 2][f] = big(a)
    stand_low = {v: max(cc.low(cs[5 + o][f]) for f in range(8)) for v, _s, o in VIEWS}
    ground = cc.settle(cs, {v: ([(1 + o, f) for f in range(8)] + [(5 + o, f) for f in range(8)], [cs[5 + o][f] for f in range(8)])
                            for v, _s, o in VIEWS})
    down = {v: max(ground - stand_low[v], 0) for v, _s, o in VIEWS}

    drawn = json.load(open(os.path.join(HAND, folder, "set.json")))["moves"]
    ms_of = lambda move, view: [int(m) for m in drawn[move][view]["ms"]]

    def hand(move, view):
        return [shift(big(a), 0, down[view]) for a in hand_frames(folder, move, view)]

    walk = lambda o, f: cs[1 + o][f % 8]
    idle = lambda o, f: cs[5 + o][f % 8]
    fwd = {2: (1, 0), 1: (0, -1), 0: (0, 1)}
    made = {}                                         # strip name (with its view's suffix) -> (cells, entry)

    def put(anim, view, sfx, cells, ms, loop=None, hold=None, fps=None):
        if fps is not None:                           # evenly timed, as before
            e = {"frames": len(cells), "fps": fps}
        else:
            e = {"frames": len(cells), "ms": [int(m) for m in ms], "fps": round(len(cells) / (sum(ms) / 1000.0), 4)}
        if loop is not None:
            e["loop"] = loop
        if hold is not None:
            e["hold"] = hold
        made[anim + sfx] = (cells, e)

    # What stays as it was: the drawn stand and walk, and the stand-ins for what is not drawn yet (cut_cast's recipes;
    # the four new side views' stand-ins are made again from their new frames).
    replaced = {"windup", "chop", "throw", "swing", "cast", "hit", "death"}
    for anim, e in old["strips"].items():
        if anim.endswith(("_back", "_rim", "_glow")) or anim in replaced:
            continue
        n, fps, loop = int(e["frames"]), float(e["fps"]), e.get("loop")
        for view, sfx, o in VIEWS:
            if anim == "idle":
                cells = [idle(o, f) for f in range(8)]; fps = 8
            elif anim == "move":
                cells = [walk(o, f) for f in range(8)]; fps = 10
            elif anim == "bash_windup":
                cells = [shift(idle(o, f), -fwd[o][0] * (1 + f), -fwd[o][1] * (1 + f)) for f in range(n)]
            elif anim == "bash":
                cells = [shift(walk(o, 2 + f), fwd[o][0] * (3 - f), fwd[o][1] * (3 - f)) for f in range(n)]
            elif anim in ("block", "open", "ward"):
                cells = [idle(o, f * 2) for f in range(n)]
            elif anim == "notice":
                cells = [shift(idle(o, f), 0, -(2 if f == 1 else 0)) for f in range(n)]
            elif anim in ("sit", "busy"):
                cells = [shift(idle(o, f * 2), 0, 1) for f in range(n)]
            else:
                cells = [idle(o, f) for f in range(n)]
            put(anim, view, sfx, cells, None, loop, fps=fps)

    # The approved moves.
    for view, sfx, o in VIEWS:
        if name == "goblin":
            w = hand("windup", view)
            put("windup", view, sfx, w, scaled(ms_of("windup", view), WARRIOR_WINDUP))
            t = hand("thrust", view)                  # the stab lands on its first frame; played as drawn
            put("chop", view, sfx, t, scaled(ms_of("thrust", view), WARRIOR_STAB))
        else:
            first, t1, second, t2 = SPLIT[name]
            a = hand("attack", view)
            r = RELEASE[name][view]
            put(first, view, sfx, a[:r], scaled(ms_of("attack", view)[:r], t1))
            put(second, view, sfx, a[r:], scaled(ms_of("attack", view)[r:], t2))
        put("hit", view, sfx, hand("hit", view), scaled(ms_of("hit", view), HIT_TIME))
        put("death", view, sfx, hand("death", view), ms_of("death", view)[:-1] + [DEATH_LAST], False, DEATH_HOLD)

    # One frame round everything, the feet where they are now.
    x0, y0, x1, y1 = old_left, old_top, old_left + old_w - 1, old_top + old_h - 1
    for cells, _e in made.values():
        for c in cells:
            ys, xs = np.nonzero(c[..., 3] > 0)
            if len(xs):
                x0, x1 = min(x0, int(xs.min()) - PAD), max(x1, int(xs.max()) + PAD)
                y0, y1 = min(y0, int(ys.min()) - PAD), max(y1, int(ys.max()) + PAD)
    w, h = x1 - x0 + 1, y1 - y0 + 1
    out = os.path.join(cc.ROOT, "art", "foes", "new")
    strips = {}
    for key, (cells, e) in made.items():
        pic = np.concatenate([c[y0:y1 + 1, x0:x1 + 1] for c in cells], axis=1)
        cc.save(Image.fromarray(pic, "RGBA"), os.path.join(out, "%s_%s.png" % (name, key)))
        e = dict(e)
        e["file"] = "foes/new/%s_%s.png" % (name, key)
        strips[key] = e
    book = {"frame": [w, h], "origin_feet": [ox - x0, oy - y0], "origin_feet_back": [ox - x0, oy - y0], "px": cc.PX,
            "new_look": True, "views": "four", "drawn_big": False, "stand_w": old_w,
            "note": "The new look (PixelLab, Darren approved 3 Dec 2026; in the game 4 Dec: tools/new_art/cut_cast.py). "
                    "Version 118 (tools/new_art/cut_goblin_moves.py): the attack, hurt and death moves Darren approved "
                    "on 8 Dec, and new side standing and walking for the slinger, shaman, elite brute and elite shaman. "
                    "Side strips face right (mirror for left); `_back` faces away and `_front` faces the camera, neither "
                    "mirrored. A strip's \"ms\" is each frame's time (Art.strip_frame). sit, busy, notice, block, open, "
                    "ward, bash_windup and bash are still stand-ins made from the stand and walk frames.",
            "strips": strips}
    return book


TUMBLE = cc.ART + "tumble-approved-v1/dropin/art/foes/new/big_rock.png"


def big_rock():
    """The elite slinger's boulder, turning. Since version 140 it is the sprite thread's 16-step strip (tumble-approved-v1,
    read only: the four approved quarter turns are its frames 0, 4, 8 and 12), copied as it is; the same turning speed.
    Without that folder: the hand-off's four quarter turns, each centred in one square frame."""
    dest = os.path.join(cc.ROOT, "art", "foes", "new", "big_rock.png")
    note = ("Version 118: the elite slinger's boulder, cut from his own approved frame (Darren 7 Dec: bigger, "
            "and slower). Drawn at its thrower's pixel size (rock.gd px).")
    if os.path.exists(TUMBLE):
        strip = load(TUMBLE)
        side = strip.shape[0]
        cc.save(Image.fromarray(strip, "RGBA"), dest)
        return {"file": "foes/new/big_rock.png", "frame": [side, side], "origin": [side // 2, side // 2],
                "frames": strip.shape[1] // side, "fps": 24, "px": "thrower",
                "note": note + " Version 140: it turns in 16 small steps (the sprite thread's tumble-approved-v1; frames "
                        "0, 4, 8 and 12 are the four approved pictures), as fast and the same way round as before."}
    pics = [load(os.path.join(HAND, "projectiles", n)) for n in ("big_rock.png", "big_rock_1.png", "big_rock_2.png", "big_rock_3.png")]
    side = max(max(p.shape[:2]) for p in pics)
    side += side % 2
    cells = []
    for p in pics:
        c = np.zeros((side, side, 4), np.uint8)
        h, w = p.shape[:2]
        c[(side - h) // 2:(side - h) // 2 + h, (side - w) // 2:(side - w) // 2 + w] = p
        cells.append(c)
    cc.save(Image.fromarray(np.concatenate(cells, axis=1), "RGBA"), dest)
    return {"file": "foes/new/big_rock.png", "frame": [side, side], "origin": [side // 2, side // 2], "frames": 4, "fps": 6,
            "px": "thrower", "note": note + " Turning a quarter a frame."}


def main():
    sheet = np.asarray(Image.open(cc.GOBLIN_SHEET).convert("RGBA"))
    bp = os.path.join(cc.ROOT, "art", "foes", "enemies.json")
    books = json.load(open(bp))
    olds = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "old_goblin_strips.json")))
    for i, name in enumerate(cc.GOBLINS):
        keep = {k: v for k, v in books["enemies"][name].items() if k == "drawn_share"}
        nb = goblin(sheet, i, name, olds[name])
        nb.update(keep)
        books["enemies"][name] = nb
        print(name, nb["frame"], nb["origin_feet"], len(nb["strips"]))
    books["shots"]["big_rock"] = big_rock()
    json.dump(books, open(bp, "w"), indent=1)


if __name__ == "__main__":
    main()
