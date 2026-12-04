#!/usr/bin/env python3
"""Cuts the new look's cast (Darren, 4 December 2026: "Add these into game", every new picture switched in together)
out of the PixelLab sheets into the game's strips:

    art/body/man_*.png, woman_*.png, man.json, woman.json      the player's two base bodies
    art/foes/<goblin>_*.png and their books in art/foes/enemies.json   the seven goblins

The sheets (/mnt/project-files/art/pixellab-player-v3-animated/player_sheet.png and
pixellab-goblins-v5-animated/goblins_v4_sheet.png) hold, for each character, a block 8 cells wide of 112 x 112 cells:
row 0 the eight facings (S, SE, E, NE, N, NW, W, SW; E faces right), rows 1-4 walking S, N, E, W and rows 5-8 standing
S, N, E, W, eight frames each. They are drawn at the new size: one picture pixel is one screen pixel at 1280 x 720,
40 to a tile, so the books say "px": 0.8 (world units to a picture pixel; a tile is 32 world units).

What the PixelLab sheets do not have yet is made here from their own frames, as clearly temporary stand-ins until it is
drawn (Claude's, listed in the README): a goblin's wind-up, blow, block, hurt, notice, sitting and busy strips are its
standing or walking frames moved a pixel or two; its death and the player's knocked-out strip are its standing frame
turned over onto its back (a quarter turn, so no pixel is changed). The player's dodge is its walk.

    python3 tools/new_art/cut_cast.py          # writes into art/
Needs numpy and Pillow. Nothing here runs in the game.
"""
import json, os, sys
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
ART = "/mnt/project-files/art/"
PLAYER_SHEET = ART + "pixellab-player-v3-animated/player_sheet.png"
GOBLIN_SHEET = ART + "pixellab-goblins-v5-animated/goblins_v4_sheet.png"
C = 112
PX = 0.8
DIRS = {"down": 0, "up": 1, "right": 2, "left": 3}          # row offset in the walk (1..4) and stand (5..8) blocks
STILL = {"down": 0, "down_right": 1, "right": 2, "up_right": 3, "up": 4, "up_left": 5, "left": 6, "down_left": 7}


def cells(sheet, block):
    """The block's 9 x 8 cells, as RGBA arrays."""
    return [[sheet[r * C:(r + 1) * C, (block * 8 + f) * C:(block * 8 + f + 1) * C] for f in range(8)] for r in range(9)]


def low(c):
    ys = np.nonzero(c[..., 3].any(1))[0]
    return int(ys.max()) if len(ys) else -1


def settle(cs, views):
    """PixelLab stands each direction a pixel or three higher or lower in its cell, so a character hopped when it
    turned. Each view (its standing cells decide; `views` maps a name to (the rows it is drawn in, its standing
    cells)) is moved down onto the lowest one's ground, its walking frames with it. Changes `cs` in place."""
    ground = max(max(low(c) for c in stand) for rows, stand in views.values())
    for name, (rows, stand) in views.items():
        dy = ground - max(low(c) for c in stand)
        if dy <= 0:
            continue
        for r, f in rows:
            c = cs[r][f]
            moved = np.zeros_like(c); moved[dy:] = c[:-dy]
            cs[r][f] = moved
    return ground


def bbox(cs):
    lo_x = lo_y = 999; hi_x = hi_y = -1
    for row in cs:
        for c in row:
            ys, xs = np.nonzero(c[..., 3] > 0)
            if len(xs):
                lo_x, hi_x, lo_y, hi_y = min(lo_x, xs.min()), max(hi_x, xs.max()), min(lo_y, ys.min()), max(hi_y, ys.max())
    return lo_x, lo_y, hi_x, hi_y


class Frame:
    """Every strip of one character is cut to the same frame, the feet at the same point (`origin`)."""
    def __init__(s, cs, pad=4, lying=True):
        x0, y0, x1, y1 = bbox(cs)
        s.feet_y = y1 + 1                                   # the row under the lowest pixel
        s.cx = (x0 + x1 + 1) // 2
        w = x1 - x0 + 1 + pad * 2
        h = y1 - y0 + 1 + pad * 2
        if lying:
            w = max(w, h + 2)                               # (room for the figure lying on its back)
        s.w = w + (w % 2)
        s.h = h
        s.top = s.feet_y - (h - pad)                        # the cell row at the frame's top
        s.left = s.cx - s.w // 2
        s.w, s.h, s.top, s.left = int(s.w), int(s.h), int(s.top), int(s.left)
        s.origin = [int(s.w // 2), int(h - pad)]

    def cut(s, c, dx=0, dy=0):
        out = np.zeros((s.h, s.w, 4), np.uint8)
        for y in range(s.h):
            sy = s.top + y - dy
            if not 0 <= sy < C: continue
            for_x0 = s.left - dx
            xs = np.arange(s.w) + for_x0
            ok = (xs >= 0) & (xs < C)
            out[y, ok] = c[sy, xs[ok]]
        return out

    def lying(s, c, back_to="left"):
        """Its standing picture turned a quarter onto its back (head toward `back_to`), its side on the ground."""
        ys, xs = np.nonzero(c[..., 3] > 0)
        fig = c[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        fig = np.rot90(fig, 1 if back_to == "left" else -1)   # (rot90 by 1 = a quarter turn anticlockwise: head left)
        out = np.zeros((s.h, s.w, 4), np.uint8)
        fh, fw = fig.shape[:2]
        x = s.origin[0] - fw // 2
        y = s.origin[1] - fh
        x = max(0, min(s.w - fw, x)); y = max(0, y)
        fh = min(fh, s.h - y); fw = min(fw, s.w - x)
        out[y:y + fh, x:x + fw] = fig[:fh, :fw]
        return out


def strip(frames):
    return Image.fromarray(np.concatenate(frames, axis=1), "RGBA")


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)


# ----------------------------------------------------------------------------------------------- the player
# PixelLab's walk and stand frames were locked to a palette with no skin colours, so the skin came out a grey khaki
# (and its shade orange). Darren, 4 Dec 22:35Z: "the colour of the character face is off". Put back the skin of the
# picture he picked (pixellab-player-v2-style/raw/p_scarf_02.png, f_scarf_02.png): those two colours are only skin.
SKIN = {(171, 158, 124): (216, 160, 120), (200, 120, 78): (176, 120, 80)}


def reskin(sheet):
    out = sheet.copy()
    for was, now in SKIN.items():
        m = (sheet[..., 0] == was[0]) & (sheet[..., 1] == was[1]) & (sheet[..., 2] == was[2]) & (sheet[..., 3] > 0)
        out[m, 0], out[m, 1], out[m, 2] = now
    return out


SKIN_NOW = [(216, 160, 120), (176, 120, 80)]


def hand_in(fr, origin, d):
    """[x, y] of the weapon hand in one frame (frame pixels), or None. The skin between the chest and the thighs is
    split into blobs; the one on the hand's side is taken, and its grip is the middle of its lowest four rows."""
    h, w = fr.shape[:2]
    skin = np.zeros((h, w), bool)
    for c in SKIN_NOW:
        skin |= (fr[..., 0] == c[0]) & (fr[..., 1] == c[1]) & (fr[..., 2] == c[2]) & (fr[..., 3] > 0)
    oy = origin[1]
    skin[:max(0, oy - 32)] = False
    skin[oy - 6:] = False
    seen = np.zeros_like(skin)
    blobs = []
    for y0, x0 in zip(*np.nonzero(skin)):
        if seen[y0, x0]:
            continue
        todo, pts = [(y0, x0)], []
        seen[y0, x0] = True
        while todo:
            y, x = todo.pop()
            pts.append((y, x))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < h and 0 <= xx < w and skin[yy, xx] and not seen[yy, xx]:
                        seen[yy, xx] = True
                        todo.append((yy, xx))
        if len(pts) >= 3:
            blobs.append(np.array(pts))
    if not blobs:
        return None
    left = d in ("down", "down_right", "left")
    pick = min(blobs, key=lambda b: b[:, 1].mean()) if left else max(blobs, key=lambda b: b[:, 1].mean())
    low = pick[:, 0].max()
    grip = pick[pick[:, 0] >= low - 3]
    return [int(round(grip[:, 1].mean())), int(round(grip[:, 0].mean()))]


def player(sheet, block, name, old_book):
    cs = cells(reskin(sheet), block)
    views = {d: ([(1 + off, f) for f in range(8)] + [(5 + off, f) for f in range(8)], [cs[5 + off][f] for f in range(8)])
             for d, off in DIRS.items()}
    for d in ("down_right", "up_right"):
        views["still_" + d] = ([(0, STILL[d])], [cs[0][STILL[d]]])
    settle(cs, views)
    F = Frame(cs, pad=3)
    out = os.path.join(ROOT, "art", "body")
    strips = {}
    # The old crew's hand points (the sword's pivot), moved onto the new body: the same place on a body twice as tall.
    old_o = old_book["origin_feet"]
    k = 2.0

    def hands(old_strip, n):
        hs = old_book["strips"].get(old_strip, {}).get("hand", [])
        if not hs:
            return []
        out_ = []
        for i in range(n):
            h = hs[int(i * len(hs) / n)]
            out_.append([int(round(F.origin[0] + (h[0] - old_o[0]) * k)), int(round(F.origin[1] + (h[1] - old_o[1]) * k))])
        return out_

    def own_hands(frames, d, old, anim="idle"):
        """The weapon hand as it is drawn in each frame (Darren 4 Dec 22:35Z: "the weapons are not being held
        correctly"): the hand the old crew held with (screen-left facing down, screen-right facing up, the front one
        side on), found as the lowest blob of skin below the neck on that side. Falls back to the old point."""
        found = []
        for i, fr in enumerate(frames):
            h = hand_in(fr, F.origin, d)
            found.append(h if h is not None else (old[i] if i < len(old) else [F.origin[0], F.origin[1] - 20]))
        # A frame whose blob came out far from the rest of the strip's (the arm and hand drawn as two) takes the
        # strip's middle, so the weapon does not jump about while standing.
        mx = int(np.median([f[0] for f in found])); my = int(np.median([f[1] for f in found]))
        swings = anim != "idle" and d in ("right", "left")      # (walking side on, the arm swings: kept)
        return [f if abs(f[0] - mx) + abs(f[1] - my) <= 5 or swings else [mx, my] for f in found]

    for d, off in DIRS.items():
        walk = [F.cut(cs[1 + off][f]) for f in range(8)]
        idle = [F.cut(cs[5 + off][f]) for f in range(8)]
        for anim, fr in (("walk", walk), ("idle", idle), ("dodge", walk)):
            save(strip(fr), os.path.join(out, "%s_%s_%s.png" % (name, anim, d)))
            strips["%s_%s" % (anim, d)] = {"frames": 8, "hand": own_hands(fr, d, hands("%s_%s" % (anim, d), 8), anim)}
    for d in ("down_right", "up_right"):
        still = [F.cut(cs[0][STILL[d]])]
        save(strip(still), os.path.join(out, "%s_idle_%s.png" % (name, d)))
        strips["idle_" + d] = {"frames": 1, "hand": own_hands(still, d, hands("idle_" + d, 1))}
    # Knocked out (a stand-in): reeling, then lying on the back.
    s0 = cs[5][0]
    down = [F.cut(s0, 0, 2), F.lying(s0), F.lying(s0)]
    save(strip(down), os.path.join(out, "%s_down.png" % name))
    book = {"character": name, "frame": [F.w, F.h], "origin_feet": F.origin, "px": PX, "new_look": True,
            "weapon_behind_body_when_facing": old_book.get("weapon_behind_body_when_facing", ["up"]),
            "fps": {"idle": 8, "walk": 10, "dodge": 24}, "strips": strips,
            "note": "The new look's base body (PixelLab, Darren picked it 3 Dec 2026; in the game 4 Dec: tools/new_art/cut_cast.py). "
                    "8 frames to every walk and stand strip in 4 directions, the diagonals standing (one frame). px 0.8: world "
                    "units to a picture pixel. The hand points are the old crew's moved onto this body (Claude's stand-in); "
                    "the dodge is the walk and the knocked-out strip is the standing frame turned over (stand-ins). No glow, "
                    "no strips without the lower arms, no worn armour yet."}
    json.dump(book, open(os.path.join(out, name + ".json"), "w"), indent=1)
    return F


def fist():
    """A fist at the new size (skin from the new bodies, their near-black outline), for a weapon held in two hands."""
    o, L, M, S = (11, 10, 9, 255), (240, 200, 160, 255), (216, 160, 120, 255), (176, 120, 80, 255)
    rows = [".oooo.", "oLLMMo", "oLMMSo", "oMMSSo", ".oooo."]
    cols = {"o": o, "L": L, "M": M, "S": S, ".": (0, 0, 0, 0)}
    a = np.array([[cols[ch] for ch in r] for r in rows], np.uint8)
    save(Image.fromarray(a, "RGBA"), os.path.join(ROOT, "art", "body", "new_fist.png"))


# ----------------------------------------------------------------------------------------------- the goblins
GOBLINS = ["goblin", "slinger", "brute", "shaman", "slinger_elite", "brute_elite", "shaman_elite"]   # the sheet's order


def goblin(sheet, block, name, old):
    cs = cells(sheet, block)
    settle(cs, {v: ([(1 + off, f) for f in range(8)] + [(5 + off, f) for f in range(8)], [cs[5 + off][f] for f in range(8)])
                for v, off in (("front", 0), ("back", 1), ("side", 2))})
    F = Frame(cs, pad=4)
    out = os.path.join(ROOT, "art", "foes", "new")
    strips = {}
    views = {"": 2, "_back": 1, "_front": 0}               # side (faces right; mirrored for left), back, front

    def put(anim, frames, fps, loop=None):
        for v, off in views.items():
            fr = frames(off)
            save(strip(fr), os.path.join(out, "%s_%s%s.png" % (name, anim, v)))
            e = {"frames": len(fr), "fps": fps, "file": "foes/new/%s_%s%s.png" % (name, anim, v)}
            if loop is not None: e["loop"] = loop
            strips[anim + v] = e

    walk = lambda off, f: cs[1 + off][f % 8]
    idle = lambda off, f: cs[5 + off][f % 8]
    fwd = {2: (1, 0), 1: (0, -1), 0: (0, 1)}               # a step toward where it faces, per view
    old_s = old.get("strips", {})
    for anim, e in old_s.items():
        if anim.endswith("_back") or anim.endswith("_rim") or anim.endswith("_glow"):
            continue
        n, fps, loop = int(e["frames"]), e["fps"], e.get("loop")
        if anim == "idle":
            put(anim, lambda off: [F.cut(idle(off, f)) for f in range(8)], 8)
        elif anim == "move":
            put(anim, lambda off: [F.cut(walk(off, f)) for f in range(8)], 10)
        elif anim in ("windup", "bash_windup"):            # drawn back, a pixel or two from where it faces
            put(anim, lambda off, n=n: [F.cut(idle(off, f), -fwd[off][0] * (1 + f), -fwd[off][1] * (1 + f)) for f in range(n)], fps, loop)
        elif anim in ("chop", "throw", "swing", "bash", "cast"):   # lunging: the first frame is the blow
            put(anim, lambda off, n=n: [F.cut(walk(off, 2 + f), fwd[off][0] * (3 - f), fwd[off][1] * (3 - f)) for f in range(n)], fps, loop)
        elif anim in ("block", "open", "ward"):
            put(anim, lambda off, n=n: [F.cut(idle(off, f * 2)) for f in range(n)], fps, loop)
        elif anim == "hit":                                  # knocked back a little
            put(anim, lambda off, n=n: [F.cut(idle(off, 0), -fwd[off][0] * 2, -fwd[off][1] * 2 - 1) for f in range(n)], fps, loop)
        elif anim == "notice":                               # a start: a hop
            put(anim, lambda off, n=n: [F.cut(idle(off, f), 0, -(2 if f == 1 else 0)) for f in range(n)], fps, loop)
        elif anim in ("sit", "busy"):                        # sat down: a pixel lower, breathing
            put(anim, lambda off, n=n: [F.cut(idle(off, f * 2), 0, 1) for f in range(n)], fps, loop)
        elif anim == "death":                                # falling over onto its back
            put(anim, lambda off, n=n: [F.cut(idle(off, 0), 0, 1)] + [F.lying(idle(off, 0)) for _ in range(n - 1)], fps, loop)
        else:
            put(anim, lambda off, n=n: [F.cut(idle(off, f)) for f in range(n)], fps, loop)
    book = {"frame": [F.w, F.h], "origin_feet": F.origin, "origin_feet_back": F.origin, "px": PX, "new_look": True,
            "views": "four", "drawn_big": False,
            "note": "The new look (PixelLab, Darren approved 3 Dec 2026; in the game 4 Dec: tools/new_art/cut_cast.py). Side strips "
                    "face right (mirror for left); `_back` faces away and `_front` faces the camera, neither mirrored. idle and "
                    "move are the drawn stand and walk (8 frames); every other strip is a stand-in made from those frames "
                    "(moved a pixel or two, or turned over for death) until its own is drawn (STILL_TO_DO.md)."}
    book["strips"] = strips
    return book


def main():
    psheet = np.asarray(Image.open(PLAYER_SHEET).convert("RGBA"))
    gsheet = np.asarray(Image.open(GOBLIN_SHEET).convert("RGBA"))
    for i, (name, old) in enumerate((("man", "crew_a"), ("woman", "crew_b"))):
        ob = json.load(open(os.path.join(ROOT, "art", "body", old + ".json")))
        F = player(psheet, i, name, ob)
        print(name, F.w, F.h, F.origin)
    fist()
    bp = os.path.join(ROOT, "art", "foes", "enemies.json")
    books = json.load(open(bp))
    for i, name in enumerate(GOBLINS):
        old = books["enemies"][name]
        if old.get("new_look"):
            old = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "old_goblin_strips.json")))[name]
        nb = goblin(gsheet, i, name, old)
        books["enemies"][name] = nb
        print(name, nb["frame"], nb["origin_feet"], len(nb["strips"]))
    # The elites are drawn about their kind's size: how tall each stands against its kind, so the game can make it
    # ELITE_SIZE times as tall (foe.gd _grow; Darren 28 Nov: "a meaner and bigger variant").
    for name in GOBLINS:
        if name.endswith("_elite"):
            books["enemies"][name]["drawn_share"] = round(drawn_h(name) / drawn_h(name[:-6]), 3)
    json.dump(books, open(bp, "w"), indent=1)


def drawn_h(name):
    a = np.asarray(Image.open(os.path.join(ROOT, "art", "foes", "new", "%s_idle_front.png" % name)).convert("RGBA"))
    ys = np.nonzero(a[..., 3].any(1))[0]
    return float(ys.max() - ys.min() + 1)


if __name__ == "__main__":
    main()
