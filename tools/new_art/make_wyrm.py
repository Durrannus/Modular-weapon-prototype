#!/usr/bin/env python3
"""The Shale Wyrm, a STAND-IN made by code (23 December 2026): the Game Bible's "long, segmented stone serpent".

Every part is a small solid put together from chipped stone blocks (each the hull of two flattened balls, cut with flat
faces), turned to the way it heads and the slope it climbs, and looked at from the game's one camera: from above at an
angle, front and top. So all facings are the same object, and none is drawn by hand. The greys are the approved
boulders' own (art/highlands/painted/objects.png), the amber of its eyes the Fault's crystals'.

    python3 tools/new_art/make_wyrm.py

Writes art/foes/new/wyrm.png (its parts), art/foes/new/wyrm_bits.png (the broken floor, the acid) and art/foes/wyrm.json. Proper art waits for PixelLab (3 January 2027).
"""
import json
import math
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CAMERA = math.radians(50.0)            # how steeply the game looks down
HEADINGS = [-90.0 + 22.5 * k for k in range(9)]      # up, by way of right, to down; the left half is these mirrored
SLOPES = [-76, -38, 0, 38, 76]         # degrees: diving to climbing

ROCK = ["0a0d13", "151d26", "1f2831", "2d363e", "3b464d", "505a62", "69737a", "8e989e", "a9b3b8", "c9d3d8"]
SLATE = ["0a0d13", "10171f", "18212a", "232c35", "2f3941", "3f4a52", "56616a", "737e85", "929ca2", "b3bec4"]
MOSS = ["0a0d13", "1b2116", "2a311c", "3f4321", "55572c", "6b6a33", "787637", "868138", "91893f", "a29a4e"]
BONE = ["1a1712", "3a332a", "5a5142", "7b705b", "988c73", "b3a78b", "c9be9f", "d9cfb1", "e6ddc2", "f0e9d2"]
MAW = ["0a0d0c", "0c1412", "101c17", "14261c", "1b3322", "254429", "335730", "456c38", "5a8242", "71974d"]
EYE = ["6b2c0c", "8c3d0e", "b45a14", "d47a1c", "e8992c", "f2b445", "f8cc66", "fbdd8a", "fdeab0", "fff6d8"]
RAMPS = [np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in ramp], np.uint8) for ramp in (ROCK, SLATE, MOSS, BONE, MAW, EYE)]
R_ROCK, R_SLATE, R_MOSS, R_BONE, R_MAW, R_EYE = range(6)


def sphere_dirs(n, rng):
    """About evenly spread directions, a little shaken."""
    k = np.arange(n) + 0.5
    z = 1 - 2 * k / n
    a = math.pi * (1 + 5 ** 0.5) * k
    r = np.sqrt(1 - z * z)
    d = np.stack([r * np.cos(a), r * np.sin(a), z], 1) + rng.normal(0, 0.16, (n, 3))
    return d / np.linalg.norm(d, axis=1, keepdims=True)


def rot(yaw=0.0, pitch=0.0, roll=0.0):
    """x forward, y to its right (the screen's down), z up. pitch lifts the front."""
    cy, sy, cp, sp, cr, sr = (f(math.radians(v)) for v in (yaw, pitch, roll) for f in (math.cos, math.sin))
    z = np.array([[cy, -sy, 0], [sy, cy, 0], [0, 0, 1]])
    p = np.array([[cp, 0, -sp], [0, 1, 0], [sp, 0, cp]])
    r = np.array([[1, 0, 0], [0, cr, -sr], [0, sr, cr]])
    return z @ p @ r


def block(a, ra, b=None, rb=None, turn=None, mat=R_ROCK, n=34, chip=0.07, seed=1, tone=0.0):
    """A chipped stone: the hull of a ball `ra` at `a` and one `rb` at `b`, cut with n flat faces."""
    rng = np.random.default_rng(seed)
    turn = np.eye(3) if turn is None else turn
    b, rb = (a, ra) if b is None else (b, rb)
    a, ra, b, rb = (np.array(v, float) for v in (a, ra, b, rb))
    u = sphere_dirs(n, rng)
    mean = np.maximum((ra + rb) / 2, 0.8)
    nl = u / mean
    nl /= np.linalg.norm(nl, axis=1, keepdims=True)
    cut = 1.0 - rng.uniform(0, chip, n)
    h = np.maximum((nl * ra) @ np.zeros(3) + np.linalg.norm(nl * ra, axis=1) * cut,
                   nl @ (turn.T @ (b - a)) + np.linalg.norm(nl * rb, axis=1) * cut)
    nw = nl @ turn.T
    return {"n": nw, "h": h + nw @ a, "mat": mat, "tone": tone, "shake": rng.uniform(-0.055, 0.055, n)}


def mirrored(b):
    """The same stone on its other side."""
    m = np.array([1, -1, 1.0])
    return dict(b, n=b["n"] * m)


def both(b):
    return [b, mirrored(b)]


def segment(size, seed):
    """One ring of its body: a boulder with shingles of shale laid back over it and a spike at each side."""
    s = size
    out = [block((-10 * s, 0, -2 * s), (17 * s, 24 * s, 20 * s), (9 * s, 0, -2 * s), (15 * s, 25 * s, 21 * s), n=40, chip=0.1, seed=seed, tone=-0.1)]
    for k, x in enumerate((12, -5)):              # two shingles, the front one over the next, each lifted at its back
        out.append(block((x * s, 0, 15 * s), (15 * s, 20 * s, 4.5 * s), turn=rot(0, -17), mat=R_SLATE, n=30, chip=0.1, seed=seed + 7 + k, tone=0.16 - 0.05 * k))
        out += both(block((x * s, 21 * s, 5 * s), (14 * s, 4.5 * s, 13 * s), turn=rot(12, -10, -30), mat=R_SLATE, n=26, chip=0.1, seed=seed + 17 + k, tone=0.08 - 0.05 * k))
    out += both(block((3 * s, 25 * s, -2 * s), (6 * s, 5 * s, 5 * s), (-9 * s, 37 * s, 3 * s), (1.2, 1.2, 1.2), n=26, seed=seed + 31, tone=0.08))
    out.append(block((-2 * s, 0, 19 * s), (8 * s, 3.2 * s, 5 * s), (-13 * s, 0, 32 * s), (1.2, 1.0, 1.2), n=26, seed=seed + 37, tone=0.1))
    return out


def tail():
    out = [block((-2, 0, -2), (13, 13, 12), (-30, 0, -3), (6, 5, 6), n=36, chip=0.1, seed=81, tone=-0.1)]
    for k, x in enumerate((3, -8, -18)):
        s = (1.0, 0.8, 0.62)[k]
        out.append(block((x, 0, 8 * s), (9 * s, 12 * s, 3.4), turn=rot(0, 16), mat=R_SLATE, n=26, chip=0.12, seed=83 + k, tone=0.1))
    out.append(block((-30, 0, -1), (6, 5, 3), (-52, 0, 0), (1, 1, 1), n=24, seed=87, tone=0.05))                 # the blade at its end
    out += both(block((-30, 3, -1), (5, 5, 2.6), (-42, 14, 1), (1, 1, 1), n=24, seed=88, tone=0.08))
    return out


def head(gape):
    """gape: how far the jaw hangs open, in degrees."""
    out = [
        block((-14, 0, 0), (22, 27, 20), (12, 0, 0), (18, 20, 14), n=44, chip=0.09, seed=101, tone=-0.04),       # the skull
        block((14, 0, 2), (16, 18, 11), (40, 0, 0), (9, 11, 7), n=40, chip=0.08, seed=102),                        # the snout
        block((-2, 0, 17), (22, 18, 5), (22, 0, 10), (12, 10, 3.5), turn=rot(0, -8), mat=R_SLATE, n=30, chip=0.12, seed=103, tone=0.12),
        block((-20, 0, 21), (16, 20, 5), turn=rot(0, 14), mat=R_SLATE, n=30, chip=0.13, seed=104, tone=0.1),
    ]
    out += both(block((6, 15, 12), (13, 6, 4), (22, 12, 9), (6, 4, 3), turn=rot(-6, -8, 12), mat=R_SLATE, n=26, chip=0.1, seed=105, tone=0.2))   # brows
    out += both(block((15, 15.5, 6), (5.2, 4.0, 3.8), mat=R_EYE, n=30, chip=0.02, seed=106, tone=0.22))                                            # eyes
    for k, (x, y, z, dx, dy, dz) in enumerate(((-18, 18, 12, -30, 14, 12), (-14, 25, 2, -26, 22, 2), (-24, 8, 18, -30, 5, 20))):                   # the crest, swept back
        out += both(block((x, y, z), (8, 6, 5), (x + dx, y + dy, z + dz), (1.2, 1.2, 1.2), n=26, chip=0.1, seed=110 + k, tone=0.06))
    # The jaw hangs from the back of the skull.
    j = rot(0, -gape)
    hinge = np.array([-8.0, 0, -8.0])
    def jaw(p):
        return tuple(hinge + j @ (np.array(p, float) - hinge))
    out.append(block(jaw((2, 0, -13)), (16, 17, 6), jaw((36, 0, -11)), (8, 9, 4), turn=j, n=34, chip=0.1, seed=120, tone=-0.12))
    if gape > 4:
        out.append(block(jaw((4, 0, -8)), (13, 14, 4), jaw((30, 0, -8)), (7, 7, 3), turn=j, mat=R_MAW, n=28, chip=0.03, seed=121, tone=0.25))
        out.append(block((6, 0, -6), (14, 13, 4), (32, 0, -5), (8, 7, 3), mat=R_MAW, n=28, chip=0.03, seed=122, tone=-0.1))
    for k, x in enumerate((16, 26, 36)):
        y = (13.5, 11.5, 8.0)[k]
        out += both(block((x, y, -4), (2.6, 2.2, 3), (x + 1, y, -12 - (k == 2) * 2), (0.7, 0.7, 0.7), mat=R_BONE, n=18, chip=0.02, seed=130 + k, tone=0.15))
        p, q = jaw((x + 3, y - 1.5, -8)), jaw((x + 3, y - 1.5, -1))
        out += both(block(p, (2.3, 2.0, 2.4), q, (0.7, 0.7, 0.7), mat=R_BONE, n=18, chip=0.02, seed=140 + k, tone=0.1))
    return out


LIGHT = np.array([-0.42, 0.30, 0.86])
LIGHT /= np.linalg.norm(LIGHT)
INTO = np.array([0.0, -math.cos(CAMERA), -math.sin(CAMERA)])
UP = np.array([0.0, -math.sin(CAMERA), math.cos(CAMERA)])


def grain(at, cell, seed):
    """A steady speckle in the stone itself (0 to 1): the same spot of a part keeps it however the part is turned."""
    q = np.floor(at / cell).astype(np.int64)
    h = (q[..., 0] * 73856093) ^ (q[..., 1] * 19349663) ^ (q[..., 2] * 83492791) ^ (seed * 2654435761)
    h = (h ^ (h >> 13)) * 1274126177
    return ((h ^ (h >> 16)) & 1023) / 1023.0


def draw(model, heading, slope, size):
    """One picture, `size` square, the part's middle in its middle."""
    turn = rot(heading, slope)
    c = (np.arange(size) + 0.5 - size / 2)
    sx, sy = np.meshgrid(c, c)
    base = np.stack([sx, -sy * UP[1], -sy * UP[2]], -1) - INTO * 200.0
    best = np.full((size, size), 1e9)
    face = np.full((size, size), -1, np.int32)
    part = np.full((size, size), -1, np.int32)
    value = np.zeros((size, size))
    mat = np.zeros((size, size), np.int32)
    for k, b in enumerate(model):
        n = b["n"] @ turn.T
        dn = n @ INTO                                        # each face against the ray
        d = b["h"][None, None, :] - base @ n.T
        with np.errstate(divide="ignore", invalid="ignore"):
            t = d / dn
        near = np.where(dn < -1e-9, t, -1e9)
        far = np.where(dn > 1e-9, t, 1e9).min(-1)
        i = near.argmax(-1)
        tn = np.take_along_axis(near, i[..., None], -1)[..., 0]
        hit = (tn < far) & (tn < best)
        lit = n @ LIGHT
        v = 0.27 + 0.42 * lit + b["shake"] + b["tone"]
        best = np.where(hit, tn, best)
        face = np.where(hit, i + k * 100, face)
        part = np.where(hit, k, part)
        value = np.where(hit, v[i], value)
        mat = np.where(hit, b["mat"], mat)
    solid = part >= 0
    # The stone's grain, and moss where dust would lie: on what faces up while it lies flat.
    at = (base + INTO * np.where(solid, best, 0.0)[..., None]) @ turn
    stone = solid & (mat <= R_SLATE)
    value = np.where(stone, value + (grain(at, 3.0, 5) - 0.5) * 0.11 + (grain(at, 9.0, 9) - 0.5) * 0.08, value)
    pit = stone & (grain(at, 2.2, 21) > 0.982)
    value = np.where(pit, value - 0.2, value)
    p = lambda a, dy, dx, f: np.pad(a, 1, constant_values=f)[1 + dy:1 + dy + size, 1 + dx:1 + dx + size]
    # A worn edge catches the light where a face meets a darker one below or right of it; a part's own shadow lies on
    # what it stands over.
    here = value.copy()
    for dy, dx in ((1, 0), (0, 1)):
        other = p(face, dy, dx, -1)
        same = p(part, dy, dx, -1) == part
        darker = p(here, dy, dx, 0.0) < here - 0.08
        value = np.where(solid & same & (other != face) & darker, value + 0.10, value)
    for dy, dx in ((-1, 0), (0, -1), (-2, 0)):
        over = p(best, dy, dx, 1e9) if abs(dy) < 2 else np.pad(best, 2, constant_values=1e9)[0:size, 2:2 + size]
        value = np.where(solid & (over < best - 3.0), value - (0.16 if abs(dy) < 2 else 0.08), value)
    gap = solid & ((p(best, 0, 1, 1e9) < best - 7) | (p(best, -1, 0, 1e9) < best - 7))
    value = np.where(gap & (mat != R_EYE), np.minimum(value, 0.12), value)
    # The lower it hangs the darker, as everything the game's light falls on from above.
    out = np.zeros((size, size, 4), np.uint8)
    step = np.clip((value * 10).astype(int), 1, 9)
    ramps = np.stack(RAMPS)
    out[..., :3] = ramps[mat, step]
    out[..., 3] = np.where(solid, 255, 0)
    edge = ~solid & (p(solid, 1, 0, False) | p(solid, -1, 0, False) | p(solid, 0, 1, False) | p(solid, 0, -1, False))
    out[edge] = (10, 13, 19, 255)
    return out


# name: (the part, its cell)
PARTS = {
    "head": (lambda: head(3), 136), "roar": (lambda: head(34), 136),
    "body_0": (lambda: segment(1.0, 11), 100), "body_1": (lambda: segment(0.9, 41), 92), "body_2": (lambda: segment(0.78, 61), 80),
    "body_3": (lambda: segment(0.64, 71), 68), "tail": (tail, 116),
}


def row(job):
    name, slope = job
    make, size = PARTS[name]
    model = make()
    return name, slope, np.concatenate([draw(model, h, slope, size) for h in HEADINGS], 1)


# --- What it breaks and what it spits ------------------------------------------------------------

def heap(stones, size, tone=0.0):
    """Loose stones on the floor: [(x, y, how big, seed)], x and y on the floor."""
    model = [block((x, y, r * 0.45), (r, r * 0.9, r * 0.8), turn=rot(sd * 77.0, (sd * 31) % 30 - 15), n=22, chip=0.16, seed=300 + sd,
                   mat=R_SLATE if sd % 3 == 0 else R_ROCK, tone=tone) for x, y, r, sd in stones]
    return draw(model, 0.0, 0.0, size)


def rim(rng):
    """The broken floor round a hole: [the half behind it, the half before it]."""
    halves = [[], []]
    n = 17
    for k in range(n):
        a = 2 * math.pi * (k + rng.uniform(-0.25, 0.25)) / n
        r = rng.uniform(5.5, 10.0)
        out = 38 + rng.uniform(-1, 5)
        x, y = math.cos(a) * out, math.sin(a) * out
        halves[1 if y > 4 else 0].append((x, y, r, k + 1))
        if k % 3 == 0:
            halves[1 if y > 4 else 0].append((x * 1.28, y * 1.28, 3.2, k + 40))
    return halves


def blank(w, h):
    return np.zeros((h, w, 4), np.uint8)


def ragged(w, h, rx, ry, rng, rough, waves=7):
    """How far inside (1 in the middle, 0 at its edge) each pixel of a ragged oval lies."""
    y, x = np.mgrid[0:h, 0:w].astype(float)
    x, y = (x + 0.5 - w / 2) / rx, (y + 0.5 - h / 2) / ry
    a = np.arctan2(y, x)
    edge = np.ones_like(a)
    for k in range(2, waves + 2):
        edge += rough / k * np.sin(k * a + rng.uniform(0, 6.28))
    return 1.0 - np.hypot(x, y) / edge


def hexes(*cols):
    return [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in cols]


def hole():
    rng = np.random.default_rng(5)
    d = ragged(96, 76, 41, 31, rng, 0.10)
    out = blank(96, 76)
    dark = hexes("232c35", "151d26", "0b0f15", "06080c")
    for at, col in zip((0.0, 0.10, 0.24, 0.42), dark):
        out[d > at] = (*col, 255)
    return out


def crack(stage):
    """The floor giving way: cracks that grow out from the middle, three pictures."""
    rng = np.random.default_rng(17)
    out = blank(120, 92)
    for k in range(9):
        a = 2 * math.pi * k / 9 + rng.uniform(-0.2, 0.2)
        long = rng.uniform(0.7, 1.0) * (18, 34, 52)[stage]
        x, y, went = 60.0, 46.0, 0.0
        while went < long:
            a += rng.uniform(-0.45, 0.45)
            x, y, went = x + math.cos(a) * 1.0, y + math.sin(a) * 0.77, went + 1.0
            wide = 1 + (went < long * 0.55) + (stage == 2 and went < long * 0.3)
            for dx in range(wide):
                px, py = int(x) + dx, int(y)
                if 0 <= px < 120 and 0 <= py < 91:
                    out[py, px] = (10, 13, 19, 255)
                    if out[py + 1, px, 3] == 0:
                        out[py + 1, px] = (105, 115, 122, 255)
    return out


ACID = hexes("161d10", "26331a", "394a22", "4f642c", "687c38", "8a9a52", "b6bf83")

def pool(k):
    """A wet puddle of it, bubbling: four pictures, the same edge, other bubbles."""
    d = ragged(84, 60, 35, 23, np.random.default_rng(29), 0.09)
    y, x = np.mgrid[0:60, 0:84]
    out = blank(84, 60)
    speck = np.random.default_rng(41).uniform(-0.05, 0.05, d.shape)
    for at, c in zip((0.0, 0.07, 0.34), (0, 1, 2)):
        out[d + speck * (at > 0.0) > at] = (*ACID[c], 255)
    # It eats into the floor: its upper edge is a lip in shadow, its lower one catches the light.
    low = (d > 0.0) & (np.roll(d, -2, 0) <= 0.0)
    out[low] = (*ACID[3], 255)
    for sx, sy, r in ((9, 18, 3.4), (75, 41, 3.0), (66, 9, 2.4), (20, 52, 2.6)):      # drops flung round it
        ring = np.hypot(x - sx, (y - sy) * 1.3)
        out[ring <= r] = (*ACID[1], 255)
        out[ring <= r - 1.2] = (*ACID[2], 255)
    # Light on the wet: short level strokes toward the upper left, drifting a little.
    sheen = (d > 0.2) & (((y + (k // 2)) % 9) == 3) & (np.sin(x * 0.23 + y * 1.7 + k * 0.5) > 0.5)
    out[sheen] = (*ACID[4], 255)
    rng = np.random.default_rng(31)
    for j in range(9):
        a, r = rng.uniform(0, 6.28), rng.uniform(0.1, 0.72)
        bx, by, life = int(42 + math.cos(a) * 34 * r), int(30 + math.sin(a) * 23 * r), (k + j) % 4
        if life == 3:
            continue                      # (it has burst)
        size = 1 + life
        ring = np.hypot(x - bx, (y - by) * 1.2)
        out[ring <= size + 0.9] = (*ACID[1], 255)
        out[ring <= size] = (*ACID[4], 255)
        out[by - size // 2, bx - size // 2] = (*ACID[6], 255)
    return out


def blob(k):
    """A gob of it in the air: four pictures, wobbling."""
    y, x = np.mgrid[0:26, 0:26].astype(float)
    rx, ry = ((9, 8), (8, 9), (7.5, 9.5), (8.5, 8.5))[k]
    r = np.hypot((x - 12.5) / rx, (y - 12.5) / ry)
    lit = np.hypot((x - 9.5) / rx, (y - 8.5) / ry)
    out = blank(26, 26)
    out[r < 1.14] = (*ACID[0], 255)
    out[r < 1.0] = (*ACID[2], 255)
    out[(r < 0.95) & (lit < 0.85)] = (*ACID[3], 255)
    out[(r < 0.9) & (lit < 0.5)] = (*ACID[4], 255)
    out[(r < 0.9) & (lit < 0.2)] = (*ACID[6], 255)
    return out


def bits():
    rng = np.random.default_rng(3)
    back, front = rim(rng)
    out = {"rim_back": heap(back, 124), "rim_front": heap(front, 124), "hole": hole()}
    for k in range(3):
        out["crack_%d" % k] = crack(k)
    for k in range(4):
        out["pool_%d" % k] = pool(k)
        out["blob_%d" % k] = blob(k)
    for k in range(3):
        r = np.random.default_rng(50 + k)
        out["rubble_%d" % k] = heap([(r.uniform(-17, 17), r.uniform(-11, 11), r.uniform(4, 10), 60 + 9 * k + j) for j in range(9)], 72)
        out["chip_%d" % k] = heap([(0, 0, (7, 5, 3.4)[k], 90 + k)], 24)
    return out


def paste(sheet, a, x, y):
    part = sheet[y:y + a.shape[0], x:x + a.shape[1]]
    np.copyto(part, a, where=a[..., 3:] > 0)


def main():
    book = {"note": "STAND-IN, made by tools/new_art/make_wyrm.py", "px": 0.8, "headings": len(HEADINGS), "slopes": SLOPES, "parts": {}, "bits": {}}
    jobs = [(n, s) for n in PARTS for s in SLOPES]
    with ProcessPoolExecutor() as pool_:
        rows = list(pool_.map(row, jobs))
    wide = max(r[2].shape[1] for r in rows)
    sheet = np.zeros((sum(r[2].shape[0] for r in rows), wide, 4), np.uint8)
    y = 0
    for name, slope, r in rows:
        if slope == SLOPES[0]:
            book["parts"][name] = {"y": y, "cell": PARTS[name][1]}
        paste(sheet, r, 0, y)
        y += r.shape[0]
    small = bits()
    bw = 512
    x = y = tall = 0
    places = {}
    for name, a in small.items():
        if x + a.shape[1] > bw:
            x, y, tall = 0, y + tall, 0
        places[name] = (x, y)
        book["bits"][name] = [x, y, a.shape[1], a.shape[0]]
        x, tall = x + a.shape[1], max(tall, a.shape[0])
    bit_sheet = np.zeros((y + tall, bw, 4), np.uint8)
    for name, a in small.items():
        paste(bit_sheet, a, *places[name])
    folder = os.path.join(ROOT, "art", "foes")
    Image.fromarray(sheet).save(os.path.join(folder, "new", "wyrm.png"))
    Image.fromarray(bit_sheet).save(os.path.join(folder, "new", "wyrm_bits.png"))
    with open(os.path.join(folder, "wyrm.json"), "w") as f:
        json.dump(book, f, indent=1)


if __name__ == "__main__":
    main()
