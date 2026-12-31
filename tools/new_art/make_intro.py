#!/usr/bin/env python3
"""The pictures of the new opening (scripts/cave/boat_intro.gd; the Bible, World doc, "Opening and tutorial cave"): the
dream, waking at sea, steering for a glow, the storm under the island's cliffs, the wreck, the forge.

ALL STAND-INS made by code (no PixelLab until 3 January 2027). One of their pixels is one dot of the 640 x 360 screen,
the players' own bodies among them at the same size. Rock, water and the smith come from the approved paintings,
which are only read; the boat, the sea's waves, the sky, the island's peaks and moor, the sketch and the chains are drawn here.

  python3 tools/new_art/make_intro.py [--preview DIR]
then tools/shrink_png.py art/cutscene/boat, and Godot's --import.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "art", "cutscene", "boat")
LAND = os.path.join(ROOT, "art", "highlands", "painted")
W, H = 640, 360
INK = (13, 13, 18)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.47
# The sea by night, darkest first: the painted water's own blue-greens, let down.
SEA = np.array([(9, 16, 25), (13, 24, 35), (19, 34, 46), (27, 46, 59), (39, 62, 74), (62, 88, 98), (120, 142, 146)], np.uint8)
SKY = np.array([(9, 11, 19), (13, 16, 26), (19, 23, 35), (27, 31, 44), (38, 42, 55), (54, 57, 68)], np.uint8)
FRAMES = 8


def load(*path):
    return Image.open(os.path.join(ROOT, "art", *path)).convert("RGBA")


def noise(w, h, step, seed, loop_x=False):
    """Smooth noise, 0 to 1: random numbers on a grid `step` apart, eased between."""
    r = np.random.default_rng(seed)
    gx, gy = w // step + 2, h // step + 2
    g = r.random((gy, gx))
    if loop_x:
        g[:, w // step] = g[:, 0]
    ys, xs = np.mgrid[0:h, 0:w]
    i, j = xs // step, ys // step
    u, v = (xs % step) / step, (ys % step) / step
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    a = g[j, i] * (1 - u) + g[j, i + 1] * u
    b = g[j + 1, i] * (1 - u) + g[j + 1, i + 1] * u
    return a * (1 - v) + b * v


def fbm(w, h, step, seed, loop_x=False):
    return (noise(w, h, step, seed, loop_x) * 4 + noise(w, h, max(step // 2, 2), seed + 1, loop_x) * 2 + noise(w, h, max(step // 4, 2), seed + 2, loop_x)) / 7


def toned(level, ramp):
    """Levels to the ramp's colours, the step between two colours dithered by a little."""
    h, w = level.shape
    d = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    k = np.clip(np.floor(level + d * 0.8 + 0.5), 0, len(ramp) - 1).astype(int)
    return ramp[k]


def sea(horizon, rough, seed, base):
    """FRAMES pictures of the sea that run into each other. `horizon`: the row it ends at, or -1 (seen from above, no end)."""
    out = []
    top = max(horizon, 0)
    ys, xs = np.mgrid[top:H, 0:W].astype(float)
    if horizon >= 0:
        near = (ys - top + 9.0) / (H - top)
        u = (xs - W / 2) / (near * 0.85 + 0.15) / 95.0
        v = 6.2 * np.log(near + 0.02)
    else:
        near = np.ones_like(ys)
        u, v = xs / 95.0, ys / 46.0
    warp = fbm(W, H - top, 72, seed) * 5.0
    fine = noise(W, H - top, 3, seed + 9)
    patch = fbm(W, H - top, 44, seed + 5)
    waves = [(0.35, 1.0, 1, 1.0), (-0.5, 1.7, 1, 0.7), (0.9, 2.6, 2, 0.45), (-1.4, 3.9, 2, 0.3), (0.2, 6.3, 3, 0.2)]
    for f in range(FRAMES):
        t = f / FRAMES
        s = sum(a * (1.0 - np.abs(np.sin(math.pi * (kx * u + ky * v) + warp + k * 1.7 - math.pi * n * t))) for k, (kx, ky, n, a) in enumerate(waves)) / 2.65
        # (sharp tops, round troughs; the side toward us of each is darker)
        up = np.roll(s, 2, axis=0)
        level = base + (s - 0.45) * (2.6 + rough * 2.4) + (s - up) * 9.0 * (0.6 + rough) + (patch - 0.5) * 1.4
        level *= 0.55 + 0.45 * np.clip(near * 1.6, 0, 1)
        foam = (s > 0.80 - rough * 0.07) & (fine + patch * 0.5 > 0.95 - rough * 0.18)
        level = np.minimum(level, 4.4)
        level[foam] = 5.2 + rough * 0.7
        im = np.zeros((H, W, 3), np.uint8)
        im[top:] = toned(level, SEA)
        out.append(Image.fromarray(im[top:]))
    strip = Image.new("RGB", (W, (H - top) * FRAMES))
    for f, im in enumerate(out):
        strip.paste(im, (0, f * (H - top)))
    return strip


def sky(seed):
    """The night over the sea: darker high up, a few stars."""
    ys, xs = np.mgrid[0:200, 0:W].astype(float)
    im = toned(0.4 + ys / 200 * 2.2 + (fbm(W, 200, 90, seed) - 0.5) * 1.2, SKY).copy()
    r = np.random.default_rng(seed)
    for k in range(60):
        x, y = int(r.integers(0, W)), int(r.integers(0, 90))
        im[y, x] = (120, 126, 136) if k % 4 else (178, 180, 178)
    return Image.fromarray(im)


def clouds(seed, thick, h):
    """A bank of storm cloud, 1280 wide and running into itself, thinning out toward its lower edge."""
    w = 1280
    n = np.zeros((h, w))                                         # (banks drawn out sideways: made short, then stretched)
    for k, (step, a) in enumerate(((40, 0.4), (20, 0.28), (10, 0.18), (5, 0.14))):
        short = noise(w // 2, h, step, seed + k * 3, True)
        n += a * np.array(Image.fromarray((short * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)) / 255.0
    ys = np.mgrid[0:h, 0:w][0] / h
    solid = n + thick - ys * 0.75
    lit = np.roll(n, 5, axis=0) - n
    rgb = toned(1.9 + (n - 0.5) * 4.0 - lit * 9.0, SKY)
    d = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    a = np.where(solid + d * 0.10 > 0.5, 255, 0).astype(np.uint8)
    return Image.fromarray(np.dstack([rgb, a]))


# --- The boat -----------------------------------------------------------------------------------

WOOD = [(38, 26, 24), (58, 39, 31), (82, 55, 39), (108, 74, 50), (136, 98, 66)]


def outlined(im):
    a = np.array(im)
    s = a[..., 3] > 0
    p = np.pad(s, 1)
    edge = (p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]) & ~s
    a[edge] = INK + (255,)
    return Image.fromarray(a)


def planks(mask, tone_of, seed):
    """`mask` (bool) filled with wood: tone_of(x, y) gives 0 to 4, with grain along x."""
    h, w = mask.shape
    grain = noise(w, h, 3, seed)
    g2 = np.repeat(noise(w // 9 + 2, h, 2, seed + 3), 9, axis=1)[:, :w]
    ys, xs = np.mgrid[0:h, 0:w]
    level = tone_of(xs, ys) + (g2 - 0.5) * 1.5 + (grain - 0.5) * 0.5
    rgb = toned(level, np.array(WOOD, np.uint8))
    return Image.fromarray(np.dstack([rgb, np.where(mask, 255, 0).astype(np.uint8)]))


def boat_side():
    """Bow to the right, 252 x 120: [what is behind whoever is in it, what is in front of them]."""
    w, h = 252, 120
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    # The rim from above: a long almond, blunt at the stern, sharp at the bow; the bow rides up.
    s = np.clip((xs - 14) / 224.0, 0, 1)
    half = 25.0 * np.where(s < 0.35, 1.0 - 0.38 * (1 - s / 0.35) ** 2, 1.0 - np.clip((s - 0.35) / 0.65, 0, 1) ** 2.3)
    mid = 58.0 - 13.0 * s ** 2.6 - 3.0 * (1 - s) ** 3
    on = (xs >= 14) & (xs <= 238)
    rim = on & (np.abs(ys - mid) <= half)
    inner = on & (np.abs(ys - mid - 1) <= half - 5) & (xs > 19) & (xs < 230)
    keel = 21.0 - 10.0 * s ** 3
    hull = on & (ys > mid) & (ys <= mid + half + keel * np.clip(half / 12.0, 0.25, 1))
    back = planks(rim, lambda x, y: np.where(inner, 1.3 - (y < mid - half * 0.3) * 0.9, 3.6), 3)
    d = ImageDraw.Draw(back)
    for x in (62, 118, 170):                                     # the thwarts, and boards on the floor
        k = min(max((x - 14) / 224.0, 0), 1)
        m = 58 - 13 * k ** 2.6
        d.rectangle([x, m - 19, x + 11, m + 17], fill=WOOD[3])
        d.line([x, m - 19, x, m + 17], fill=WOOD[4])
        d.line([x + 11, m - 19, x + 11, m + 17], fill=WOOD[1])
    d.line([24, 60, 222, 50], fill=WOOD[0])
    d.line([24, 70, 200, 66], fill=WOOD[0])
    front = planks(hull & ~(rim & ~(ys > mid + half - 5)), lambda x, y: 2.6 - (y - mid - half) / 9.0, 11)
    fa = np.array(front)
    lip = on & (ys > mid + half - 5) & (ys <= mid + half) & (half > 3)
    fa[lip] = WOOD[4] + (255,)
    fa[on & (ys > mid + half) & (ys <= mid + half + 1)] = WOOD[0] + (255,)
    for off in (8, 15):                                          # the strakes
        fa[on & (np.abs(ys - (mid + half + off * np.clip(half / 25, 0.2, 1))) < 0.55) & hull] = WOOD[0] + (255,)
    front = Image.fromarray(fa)
    # The mast is behind everybody: a stump with its sail furled along a yard.
    m = Image.new("RGBA", (w, h + 70))
    d = ImageDraw.Draw(m)
    d.rectangle([143, 4, 147, 122], fill=WOOD[2])
    d.line([143, 4, 143, 122], fill=WOOD[4])
    d.line([147, 4, 147, 122], fill=WOOD[0])
    for x in range(100, 192):
        k = (x - 100) / 91.0
        y = 20 + 3 * math.sin(k * math.pi) + (x * 7 % 5 == 0)
        c = [(150, 140, 122), (122, 112, 100), (96, 87, 82)]
        for j in range(9):
            d.point((x, y + j), fill=c[0 if j < 3 else 1 if j < 6 else 2])
        if x % 15 == 7:
            d.line([x, y - 1, x, y + 9], fill=WOOD[1])
    d.rectangle([149, 44, 155, 53], fill=(58, 44, 36))            # a lamp on it
    d.rectangle([150, 46, 154, 51], fill=(246, 190, 104))
    d.line([148, 42, 152, 42], fill=WOOD[1])
    d.point((152, 43), fill=WOOD[1])
    m = outlined(m)
    bb = Image.new("RGBA", (w, h + 70))
    bb.alpha_composite(outlined(back), (0, 70))
    bb.alpha_composite(m)
    ff = Image.new("RGBA", (w, h + 70))
    ff.alpha_composite(outlined(front), (0, 70))
    return bb, ff


def boat_away():
    """Seen from behind, going up the picture, 150 x 150: [behind, in front]."""
    w, h = 150, 150
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    s = np.clip((ys - 14) / 108.0, 0, 1)                         # 0 at the bow, 1 at the stern
    half = 46.0 * np.where(s < 0.62, 1 - np.clip(1 - s / 0.62, 0, 1) ** 2.2, 1 - 0.16 * ((s - 0.62) / 0.38) ** 2)
    on = (ys >= 14) & (ys <= 122)
    dx = np.abs(xs - 75)
    rim = on & (dx <= half)
    inner = (ys >= 25) & (ys <= 117) & (dx <= half - 6)
    back = planks(rim, lambda x, y: np.where(inner, 1.4 - (dx > half - 13) * 0.8, 3.6), 21)
    d = ImageDraw.Draw(back)
    for x in (52, 64, 76, 88, 100):
        d.line([x, 60 - abs(x - 75) // 3, x, 116], fill=WOOD[0])
    for y in (52, 86):
        k = 46.0 * (1 - (1 - min((y - 14) / 108.0 / 0.62, 1)) ** 2.2) - 5
        d.rectangle([75 - k, y, 75 + k, y + 9], fill=WOOD[3])
        d.line([75 - k, y, 75 + k, y], fill=WOOD[4])
        d.line([75 - k, y + 10, 75 + k, y + 10], fill=WOOD[0])
    stern = (ys > 117) & (ys <= 141) & (dx <= 39 - (ys - 117) * 0.42)
    front = planks(stern, lambda x, y: 2.9 - (y - 117) / 12.0, 31)
    d = ImageDraw.Draw(front)
    d.rectangle([36, 117, 114, 120], fill=WOOD[4])
    d.line([36, 121, 114, 121], fill=WOOD[0])
    d.line([40, 129, 110, 129], fill=WOOD[0])
    d.rectangle([72, 119, 78, 146], fill=WOOD[1])                # the rudder
    d.line([72, 119, 72, 146], fill=WOOD[3])
    return outlined(back), outlined(front)


# --- The island: its sea cliffs, the moor on them, the peaks behind, the cave at their foot ---------

def rock(w, h, offs, face="face_grey"):
    """A wall of the painted rock face, its 64-pixel courses laid over each other a little out of step."""
    face = load("highlands", "painted", face + ".png").crop((0, 3, 512, 58))
    im = Image.new("RGBA", (w, h))
    ragged = np.array(face)                                      # (each course's upper edge broken, so no line runs across)
    edge = np.minimum(noise(512, 1, 16, 77, True)[0] * 14 + noise(512, 1, 4, 78, True)[0] * 5, 16).astype(int)
    ragged[np.mgrid[0:55, 0:512][0] < edge[None, :], 3] = 0
    ragged = Image.fromarray(ragged)
    for k in reversed(range(h // 38 + 2)):
        for x in range(-512, w, 512):
            im.alpha_composite(ragged, (max(x + offs[k % len(offs)] % 512, 0), max(h - 55 - k * 38, 0)),
                               (max(-(x + offs[k % len(offs)] % 512), 0), max(-(h - 55 - k * 38), 0))) if x + offs[k % len(offs)] % 512 < w and h - k * 38 > 0 else None
    a = np.array(im).astype(int)
    g = a[..., 1] > a[..., 2] + 6                                # (no moor grass out at sea)
    m = a[..., :3].mean(axis=2) * 0.8
    a[..., :3] = np.where(g[..., None], np.dstack([m * 0.92, m, m * 1.1]), a[..., :3])
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def shape(points, w, h, ragged, seed):
    m = Image.new("L", (w, h))
    ImageDraw.Draw(m).polygon(points, fill=255)
    a = np.array(m) > 0
    n = (noise(w, h, 9, seed) - 0.5) * ragged
    ys, xs = np.mgrid[0:h, 0:w]
    return a[np.clip(ys + n.astype(int), 0, h - 1), np.clip(xs + np.roll(n, 31, axis=1).astype(int), 0, w - 1)]


ISLE_W, ISLE_H = 720, 420
CAVE_X, CAVE_W, CAVE_H = 360, 64, 50         # the sea cave's middle, how wide and how high its mouth is (at the foot)


def granite_blocks(w, h, seed, size, tone):
    """Granite in big blocks: cells drawn out up and down, each one tone with its own tilt to the light (upper left), dark
    cracks between them, the tops of some catching a little grass. Levels for `toned` (0 to 5) and where the grass is."""
    r = np.random.default_rng(seed)
    n = int(w * h / (size * size * 1.8)) + 8
    px = r.random(n) * (w + 40) - 20
    py = r.random(n) * (h + 40) - 20
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    best = np.full((h, w), 1e9, np.float32)
    second = np.full((h, w), 1e9, np.float32)
    owner = np.zeros((h, w), np.int32)
    for k in range(n):
        dd = ((xs - px[k]) * 1.0) ** 2 + ((ys - py[k]) * 0.42) ** 2
        closer = dd < best
        second = np.where(closer, best, np.minimum(second, dd))
        owner = np.where(closer, k, owner)
        best = np.where(closer, dd, best)
    edge = np.sqrt(second) - np.sqrt(best)                    # how far from the crack
    base = r.random(n) * 1.3
    tx, ty = r.normal(0, 0.012, n), r.normal(0, 0.03, n)       # each block's lean to the light
    level = tone + base[owner] + (xs - px[owner]) * -tx[owner] + (ys - py[owner]) * -ty[owner]
    level += np.where(edge < 1.3, -1.3, 0.0) + np.where((edge >= 1.3) & (edge < 2.4), 0.45, 0.0)
    level += (noise(w, h, 3, seed + 7) - 0.5) * 0.9 + (noise(w, h, 9, seed + 8) - 0.5) * 0.8
    # (a ledge: the top of a block, where the crack runs across above it)
    up = np.roll(owner, 2, axis=0) != owner
    grass = up & (noise(w, h, 5, seed + 3) > 0.55) & (r.random((h, w)) < 0.85)
    return level, grass, owner, px, py


def sea_cave(w, h, cx, cw, ch, seed, rough=1.0):
    """A sea cave's mouth at the foot (the bottom row) of a picture w x h, its middle at column cx, cw wide and ch high:
    an arch with a broken edge, dark at its rim, the fire deep in it. [where it is, its colours, how deep each pixel is]"""
    ys, xs = np.mgrid[0:h, 0:w]
    dx = (xs - cx) / (cw / 2.0)
    arch = (h - ys) / float(ch)
    step = max(int(4 * cw / 64), 2)
    broken = ((noise(w, h, step, seed) - 0.5) * 0.34 + (noise(w, h, max(step // 2, 2), seed + 1) - 0.5) * 0.16) * rough
    mouth = (np.abs(dx) <= 1.05) & (arch <= np.clip(1 - dx ** 2, 0, 1) ** 0.55 + broken)
    depth = np.hypot(dx * 1.1, np.clip(arch - 0.12, 0, 9) * 1.5)
    fire = np.array([(26, 12, 10), (64, 24, 14), (124, 46, 20), (190, 90, 34), (238, 150, 70), (255, 214, 140)], np.uint8)
    inside = toned((1.0 - depth) * 7.5 - 1.6 + (noise(w, h, step - 1 if step > 2 else 2, seed + 2) - 0.5) * 0.8, fire)
    return mouth, inside, depth


def cave_glow(w, h, cx, cw, ch, mouth, depth):
    """The cave's light by itself: its mouth, and its warmth on the rock round it, let down in dithered steps."""
    ys, xs = np.mgrid[0:h, 0:w]
    d = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    near = np.clip(1 - np.hypot((xs - cx) / (cw * 1.4), (ys - (h - ch * 0.4)) / (ch * 1.28)), 0, 1) ** 1.8
    a = np.clip(np.floor(near * 0.5 * 10 + d + 0.5) / 10, 0, 1)
    a[mouth] = np.clip(0.8 - depth[mouth] * 0.9, 0.0, 1.0)
    rgb = np.where(mouth[..., None], np.array([255, 206, 130]), np.array([214, 104, 44]))
    return Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8))


def fallen(w, h, put, spots, ramp):
    """Fallen rocks half in the sea at the foot of a picture: (middle, wide, high, seed) each."""
    ys, xs = np.mgrid[0:h, 0:w]
    for bx, bw, bh, seed in spots:
        rr = np.hypot((xs - bx) / (bw / 2.0), (ys - (h - 2)) / float(bh)) + (noise(w, h, 3, seed) - 0.5) * 0.35
        lv = 2.6 - (xs - bx) / bw * 1.2 - (ys - (h - bh)) / bh * 1.0 + (noise(w, h, 2, seed + 1) - 0.5) * 0.8
        put(toned(lv, ramp), (rr < 1.0) & (ys < h))


def island():
    """The island from the sea, 720 x 420, its foot (where the sea meets it) the bottom row: granite sea cliffs right
    across, nearer headlands at both sides running off the top and the sides, the Highlands' moor along the top of the
    cliffs between them, snowy peaks far behind, and the sea cave at the foot of the middle with fallen rocks before it.
    Wider and taller than the screen: the camera tilts over it. And the cave's light by itself: [the island, its glow].
    (Darren, 28 December: no giant sword, the island huge.)"""
    w, h = ISLE_W, ISLE_H
    ys, xs = np.mgrid[0:h, 0:w]
    col = np.arange(w)
    d = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    im = Image.new("RGBA", (w, h))

    def ridge(base, amp, step, seed, fine=0.35):
        return base - (noise(w, 1, step, seed)[0] - 0.5) * amp - (noise(w, 1, max(step // 4, 2), seed + 1)[0] - 0.5) * amp * fine

    def put(rgb, mask):
        im.alpha_composite(outlined(Image.fromarray(np.dstack([rgb, np.where(mask, 255, 0)]).astype(np.uint8))))

    # The peaks, far off and pale with snow, hazed by the rain. The side toward the left catches what light there is;
    # the line between light and shade wanders down from each top, and the light side is broken into facets.
    peaks = np.full(w, float(h))
    which = np.full(w, -1)
    tops = ((90, 96, 120), (260, 66, 150), (430, 92, 120), (610, 74, 140))
    for k, (cx, top, half) in enumerate(tops):
        y = top + (np.abs(col - cx) / half) ** 1.1 * 120 + (noise(w, 1, 6, cx)[0] - 0.5) * 8 + (noise(w, 1, 2, cx + 1)[0] - 0.5) * 3
        which = np.where(y < peaks, k, which)
        peaks = np.minimum(peaks, y)
    cxs = np.array([t[0] for t in tops])[np.clip(which, 0, 3)]
    split = cxs[None, :] + (noise(w, h, 5, 45) - 0.5) * 26 + (ys - 60) * 0.25 * (noise(w, h, 13, 46) - 0.5) * 2
    facets = noise(w, h, 7, 47)
    lit = np.where(xs < split, 1.0 + (facets > 0.55) * 0.5 - (facets < 0.3) * 0.6, -0.5)
    far = np.array([(28, 32, 42), (36, 41, 52), (46, 51, 62), (58, 63, 74), (72, 78, 90), (92, 98, 110)], np.uint8)
    snowy = ys < peaks[None, :] + 26 + (noise(w, h, 5, 41) - 0.5) * 24
    level = 1.2 + lit * 0.9 + (noise(w, h, 4, 43) - 0.5) * 0.7 + snowy * 2.1
    put(toned(level, far), ys >= peaks[None, :])

    # The moor along the top of the cliffs, rising toward the peaks: the Highlands' own grass, darkened for the storm,
    # seen far and flat, with heather in it.
    moor_top = ridge(174, 30, 50, 51)
    grass = np.array(load("highlands", "painted", "grass_a.png").convert("RGB").resize((512, 160), Image.NEAREST)).astype(float)
    g = np.tile(grass, (h // 160 + 1, w // 512 + 1, 1))[:h, :w] * 0.62
    g *= (1.0 - np.clip((ys - moor_top[None, :]) / 40.0, 0, 1) * 0.35)[..., None]
    heather = (noise(w, h, 3, 55) > 0.68) & (noise(w, h, 17, 56) > 0.45)
    g[heather] = np.where((noise(w, h, 2, 57) > 0.5)[heather][:, None], np.array([88, 48, 76]), np.array([54, 30, 50]))
    put(g.astype(np.uint8), ys >= moor_top[None, :])

    granite = np.array([(15, 17, 23), (23, 26, 33), (33, 36, 45), (45, 49, 59), (60, 64, 75), (78, 83, 93)], np.uint8)
    moss = np.array([(34, 46, 28), (52, 66, 36)], np.uint8)

    def face(top, tone, seed, size, warm=0.0):
        """Granite blocks under `top` (a row per column): darker toward the sea, black-wet and scoured low down where the
        surf reaches, its lip catching the sky, grass on its ledges."""
        level, ledge, owner, bx, by = granite_blocks(w, h, seed, size, tone)
        deep = np.clip((ys - top[None, :]) / 340.0, 0, 1)
        level = level - deep * 1.2 + warm
        wet = ys > h - 26 - noise(w, h, 6, seed + 4) * 14
        level = np.where(wet, level - 1.3, level)
        level = np.where(ys - top[None, :] < 3, level + 1.2, level)
        rgb = toned(level, granite).copy()
        green = ledge & ~wet & (ys - top[None, :] > 6)
        rgb[green] = moss[(noise(w, h, 2, seed + 6) > 0.5).astype(int)][green]
        return rgb, ys >= top[None, :], owner, bx, by

    wall_top = ridge(194, 24, 36, 61)
    rgb, m, _, _, _ = face(wall_top, 2.1, 63, 26)
    mouth, inside, depth = sea_cave(w, h, CAVE_X, CAVE_W, CAVE_H, 67)
    rgb = np.where(mouth[..., None], inside, rgb)
    put(rgb, m)

    # The headlands, nearer: bigger blocks, running off the top and the sides, their faces toward the middle turned
    # away and warmed a little by the cave. Where they meet the middle goes along the cracks between whole blocks, so
    # it wanders without teeth; the moor runs on behind them.
    for left, seed in ((True, 71), (False, 75)):
        top = np.full(w, -60.0)
        _, _, owner, bx, by = granite_blocks(w, h, seed, 40, 1.6)
        line = (208 if left else 524) + (noise(1, h + 80, 40, seed + 8)[:, 0] - 0.5) * 50
        at = line[np.clip(by.astype(int) + 20, 0, h + 79)] + (by - h) * (0.12 if left else -0.12)
        mine = (bx < at) if left else (bx > at)
        inside_h = mine[owner]
        edge_x = np.where(inside_h, xs, -9999 if left else 9999)
        edge_x = edge_x.max(axis=1) if left else edge_x.min(axis=1)
        off = np.abs(xs - edge_x[:, None])
        warm = np.clip(1 - off / 40.0, 0, 1) * (ys > 250) * 0.7
        rgb, m, _, _, _ = face(top, 1.6, seed, 40, warm)
        put(rgb, m & inside_h)

    # Fallen rocks before the cave's mouth, either side, half in the sea.
    fallen(w, h, put, ((CAVE_X - 52, 26, 18, 81), (CAVE_X - 34, 14, 10, 82), (CAVE_X + 44, 30, 20, 83), (CAVE_X + 66, 16, 11, 84)), granite)
    glow = cave_glow(w, h, CAVE_X, CAVE_W, CAVE_H, mouth, depth)
    return im, glow


def mast_away():
    """The mast from behind, 96 x 140, its foot (stepped by the front seat) at (48, 139): the yard across it with the sail
    furled along it, the lamp hung on its right. (The boat from the side has the same.)"""
    w, h = 96, 140
    m = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(m)
    d.rectangle([46, 3, 50, h - 1], fill=WOOD[2])
    d.line([46, 3, 46, h - 1], fill=WOOD[4])
    d.line([50, 3, 50, h - 1], fill=WOOD[0])
    for x in range(5, 92):
        k = (x - 5) / 86.0
        y = 16 + 4 * math.sin(k * math.pi) + (x * 7 % 5 == 0)
        c = [(150, 140, 122), (122, 112, 100), (96, 87, 82)]
        for j in range(10):
            d.point((x, y + j), fill=c[0 if j < 3 else 1 if j < 7 else 2])
        if x % 14 == 6:
            d.line([x, y - 1, x, y + 10], fill=WOOD[1])
    d.line([5, 15, 91, 15], fill=WOOD[3])                          # the yard over it
    d.rectangle([53, 44, 59, 53], fill=(58, 44, 36))              # the lamp
    d.rectangle([54, 46, 58, 51], fill=(246, 190, 104))
    d.line([51, 42, 56, 42], fill=WOOD[1])
    d.point((56, 43), fill=WOOD[1])
    return outlined(m)


NEAR_W, NEAR_H = 720, 170
NEAR_CAVE = (360, 130, 96)      # the near cliff's cave: its middle, how wide, how high


def near_cliff():
    """The foot of the island's cliffs close to, 720 x 170, the sea at its bottom row: the same granite in bigger blocks
    and the sea cave much bigger, for the shot of the wreck. [the cliff, its glow]"""
    w, h = NEAR_W, NEAR_H
    ys, xs = np.mgrid[0:h, 0:w]
    im = Image.new("RGBA", (w, h))
    granite = np.array([(15, 17, 23), (23, 26, 33), (33, 36, 45), (45, 49, 59), (60, 64, 75), (78, 83, 93)], np.uint8)
    moss = np.array([(34, 46, 28), (52, 66, 36)], np.uint8)

    def put(rgb, mask):
        im.alpha_composite(outlined(Image.fromarray(np.dstack([rgb, np.where(mask, 255, 0)]).astype(np.uint8))))

    level, ledge, _, _, _ = granite_blocks(w, h, 91, 54, 2.0)
    level = level - np.clip(ys / 300.0, 0, 1) * 0.6
    wet = ys > h - 40 - noise(w, h, 8, 94) * 20
    level = np.where(wet, level - 1.3, level)
    rgb = toned(level, granite).copy()
    green = ledge & ~wet
    rgb[green] = moss[(noise(w, h, 2, 96) > 0.5).astype(int)][green]
    cx, cw, ch = NEAR_CAVE
    mouth, inside, depth = sea_cave(w, h, cx, cw, ch, 97, 0.5)
    rgb = np.where(mouth[..., None], inside, rgb)
    put(rgb, ys >= 0)
    fallen(w, h, put, ((cx - 118, 58, 40, 101), (cx - 78, 30, 22, 102), (cx + 100, 64, 44, 103), (cx + 150, 34, 24, 104)), granite)
    return im, cave_glow(w, h, cx, cw, ch, mouth, depth)


def storm_sky():
    """One heavy sky for the storm, 640 x 360: cloud on cloud, no stars, a little lighter low down."""
    w, h = W, H
    ys = np.mgrid[0:h, 0:w][0]
    n = np.zeros((h, w))
    for k, (step, a) in enumerate(((60, 0.4), (30, 0.28), (14, 0.18), (6, 0.12))):
        short = noise(w // 2, h // 2, max(step // 2, 2), 301 + k * 3, True)
        n += a * np.array(Image.fromarray((short * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)) / 255.0
    lit = np.roll(n, 4, axis=0) - n
    return Image.fromarray(toned(1.0 + (n - 0.5) * 3.6 - lit * 10.0 + ys / h * 1.0, SKY))


def cave():
    """The foot of the hill from the beach, 640 x 360: rock across the top with the sea's own door in it, sand, wet at the
    bottom; and what comes down over the door."""
    im = Image.new("RGBA", (W, H))
    sand = [(47, 44, 48), (62, 57, 58), (80, 73, 70), (98, 90, 83)]
    ys, xs = np.mgrid[0:H, 0:W].astype(float)
    level = 1.5 + (fbm(W, H, 60, 41) - 0.5) * 3.0 + (noise(W, H, 4, 43) - 0.5) * 0.7 - np.clip((ys - 250) / 60, 0, 1.6)
    ground = toned(level, np.array(sand, np.uint8))
    im.paste(Image.fromarray(ground))
    wall = shape([(-9, -9), (650, -9), (650, 200), (560, 176), (470, 186), (420, 172), (220, 170), (150, 188), (70, 178), (-9, 204)], W, H, 10, 17)
    r = np.array(rock(W, 210, (30, 260, 410, 120, 330)))
    full = np.zeros((H, W, 4), np.uint8)
    full[:210] = r
    full[..., :3] = (full[..., :3] * (0.62 + 0.38 * np.clip((ys - 20) / 150, 0, 1))[..., None]).astype(np.uint8)
    full[..., 3] = np.where(wall, 255, 0)
    im.alpha_composite(outlined(Image.fromarray(full)))
    # The door: a rough arch, its stones round it, dark within.
    door = shape([(262, 181), (264, 120), (276, 92), (300, 76), (330, 72), (356, 80), (374, 100), (384, 130), (386, 181)], W, H, 9, 23)
    a = np.array(im)
    p = np.pad(door, 6)
    round_ = np.zeros_like(door)
    for dx in range(-6, 7):
        for dy in range(-6, 3):
            round_ |= p[6 + dy:6 + dy + H, 6 + dx:6 + dx + W]
    a[round_ & ~door & (ys < 178)] = (a[round_ & ~door & (ys < 178)] * np.array([1.28, 1.25, 1.2, 1])).clip(0, 255).astype(np.uint8)
    deep = np.clip((181 - ys) / 60, 0, 1)
    dark = toned(1.6 - deep * 1.8 + (noise(W, H, 5, 51) - 0.5) * 0.6, np.array([(8, 8, 12), (15, 15, 21), (26, 25, 31), (40, 38, 43)], np.uint8))
    a[door, :3] = dark[door]
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    px = im.load()
    for y in range(176, 214):                                    # the wall's shadow on the sand
        for x in range(W):
            if not wall[y, x] and not door[y, x]:
                k = 0.55 + 0.45 * min(max((y - 182) / 26, 0), 1)
                px[x, y] = tuple(int(v * k) for v in px[x, y][:3]) + (255,)
    # Weed, stones and a few of the boat's boards along the tide line.
    pieces = json.load(open(os.path.join(LAND, "painted.json")))["objects"]
    sheet = load("highlands", "painted", "objects.png")
    for n, x, y, s in (("boulder_b", 92, 236, 0.8), ("boulder", 548, 228, 0.9), ("boulder_c", 480, 206, 0.6), ("boulder_c", 180, 206, 0.5), ("boulder", 26, 262, 0.7)):
        rc = pieces[n]["rect"]
        b = sheet.crop((rc[0], rc[1], rc[0] + rc[2], rc[1] + rc[3]))
        b = b.resize((int(b.width * s), int(b.height * s)), Image.NEAREST)
        q = np.array(b).astype(float)
        q[..., :3] *= np.array([0.72, 0.74, 0.82])
        b = Image.fromarray(q.astype(np.uint8))
        d.ellipse([x - b.width * 0.52, y - 5, x + b.width * 0.55, y + 4], fill=(30, 29, 34, 255))
        im.alpha_composite(b, (x - b.width // 2, y - b.height))
    # What fell: a heap over the whole door, of the same stones.
    fall = Image.new("RGBA", (180, 150))
    r = np.random.default_rng(6)
    for y, xs_, s in ((40, (74, 104), 0.85), (60, (54, 90, 122), 0.9), (64, (60, 98, 128), 0.8), (86, (44, 78, 112, 140), 0.9), (110, (30, 62, 92, 122, 150), 1.0), (134, (20, 50, 84, 116, 146, 164), 0.95), (148, (36, 72, 104, 134), 0.8)):
        for x in xs_:
            n = ("boulder", "boulder_b", "boulder_c")[int(r.integers(0, 3))]
            rc = pieces[n]["rect"]
            b = sheet.crop((rc[0], rc[1], rc[0] + rc[2], rc[1] + rc[3]))
            k = s * (0.85 + r.random() * 0.3) * 44.0 / max(rc[2], 1)
            b = b.resize((max(int(b.width * k), 8), max(int(b.height * k), 8)), Image.NEAREST)
            if r.random() < 0.5:
                b = b.transpose(Image.FLIP_LEFT_RIGHT)
            q = np.array(b).astype(float)
            q[..., :3] *= np.array([0.74, 0.76, 0.82]) * (0.75 + 0.25 * y / 148)
            fall.alpha_composite(Image.fromarray(q.astype(np.uint8)), (max(x - b.width // 2, 0), max(y - b.height, 0)))
    return im.convert("RGB"), fall


def reef():
    """Rocks that break the sea, 320 x 160: the painted boulders, wet and dark, with foam at their feet."""
    pieces = json.load(open(os.path.join(LAND, "painted.json")))["objects"]
    sheet = load("highlands", "painted", "objects.png")
    im = Image.new("RGBA", (320, 160))
    for n, x, y, s in (("stone_a", 218, 90, 1.5), ("boulder_b", 140, 94, 1.5), ("boulder", 252, 116, 1.7), ("boulder_c", 180, 128, 1.7), ("boulder", 90, 134, 1.3), ("boulder_b", 230, 148, 1.4)):
        rc = pieces[n]["rect"]
        b = sheet.crop((rc[0], rc[1], rc[0] + rc[2], rc[1] + rc[3])).resize((int(rc[2] * s), int(rc[3] * s)), Image.NEAREST)
        q = np.array(b).astype(float)
        q[..., :3] = q[..., :3] * np.array([0.5, 0.56, 0.66])
        b = Image.fromarray(q.astype(np.uint8))
        im.alpha_composite(b, (max(x - b.width // 2, 0), max(y - b.height, 0)))
        r = np.random.default_rng(x)
        px = im.load()
        for i in range(-b.width // 2 - 5, b.width // 2 + 6):
            for j in range(int(r.integers(1, 5))):
                yy = y - 1 - j + int(3 * (i / (b.width / 2 + 5)) ** 2 * -1) + 2
                if 0 <= x + i < 320 and 0 <= yy < 160 and r.random() < 0.8:
                    px[x + i, yy] = tuple(SEA[6] if j < 2 else SEA[5]) + (255,)
    return im


def card(pics):
    """The picture on the "Shipwrecked" card, 320 x 112: the boat's bow, all that is left of it, on the reef in the storm.
    Of the opening's own pictures."""
    w, h = 320, 112
    im = pics["sea_reef"].crop((160, 120, 160 + w, 120 + h)).convert("RGBA")
    a = np.array(im).astype(float)
    a[..., :3] *= np.array([0.72, 0.78, 0.92])
    im = Image.fromarray(a.astype(np.uint8))

    def tinted(p, k):
        q = np.array(p.convert("RGBA")).astype(float)
        q[..., :3] *= np.array(k)
        return Image.fromarray(q.clip(0, 255).astype(np.uint8))

    def wet(piece, x, y, line, seed):
        """Laid in the water: what is below `line` (a row, higher at its left, lower end) is under it; foam where it breaks."""
        q = np.array(piece)
        edge = (line - 26 * np.clip(1 - np.arange(piece.width) / 52, 0, 1) + (noise(piece.width, 1, 13, seed)[0] - 0.5) * 9 + (noise(piece.width, 1, 4, seed + 1)[0] - 0.5) * 4).astype(int)
        ys = np.mgrid[0:piece.height, 0:piece.width][0]
        solid = q[..., 3] > 0
        breaks = noise(piece.width, 1, 9, seed + 2)[0] > 0.42
        top = solid & (ys >= edge) & (ys < edge + 1 + (noise(piece.width, 1, 5, seed + 3)[0] * 3).astype(int)) & breaks
        q[solid & (ys >= edge), 3] = 0
        q[top] = tuple(SEA[6]) + (255,)
        im.alpha_composite(Image.fromarray(q), (x, y))

    boat = pics["boat_back"].convert("RGBA")
    mast = Image.new("RGBA", boat.size)
    boat.paste(mast.crop((0, 0, 252, 100)), (0, 0))             # (the mast is gone)
    q = np.array(boat)
    q[100:124, 138:152] = q[100:124, 154:168]
    boat = Image.fromarray(q)
    boat.alpha_composite(pics["boat_front"].convert("RGBA"))
    q = np.array(boat)
    tear = 112 + ((noise(190, 1, 7, 61)[0] - 0.5) * 26 + (noise(190, 1, 2, 62)[0] - 0.5) * 12).astype(int)
    q[np.mgrid[0:190, 0:252][1] < tear[:, None], 3] = 0
    bow = outlined(tinted(Image.fromarray(q), (0.74, 0.78, 0.9)).rotate(17, Image.NEAREST, expand=False, center=(170, 130)))
    rocks = tinted(pics["reef"], (1.12, 1.15, 1.2))
    im.alpha_composite(rocks, (68, -36))
    box = bow.getbbox()
    bow = bow.crop((box[0] - 2, box[1] - 2, box[2] + 2, box[3] + 2))
    wet(bow, 62, 14, bow.height - 24, 71)
    d = ImageDraw.Draw(im)
    for x, y, n, up in ((28, 38, 24, 2), (66, 92, 30, -3), (20, 78, 13, -1)):     # its boards
        d.line([x, y + 2, x + n, y + 2 + up], fill=(12, 14, 20), width=5)
        d.line([x + 1, y + 1, x + n - 1, y + 1 + up], fill=(70, 52, 42), width=3)
        d.line([x + 1, y, x + n - 1, y + up], fill=(104, 78, 60))
        d.line([x - 3, y + 5, x + n // 2, y + 5 + up], fill=tuple(SEA[5]))
    rain_ = pics["rain"].crop((100, 60, 100 + w, 60 + h))
    im.alpha_composite(rain_)
    return im.convert("RGB")


# --- The dream, the sketch, the forge -----------------------------------------------------------

def anvil():
    pieces = json.load(open(os.path.join(LAND, "painted.json")))["objects"]
    rc = pieces["anvil"]["rect"]
    return load("highlands", "painted", "objects.png").crop((rc[0], rc[1], rc[0] + rc[2], rc[1] + rc[3]))


def dream_anvil():
    """The anvil of the dream, near: 210 x 120, seen from the front and a little above like everything else."""
    w, h = 210, 120
    iron = [(18, 18, 24), (30, 31, 38), (45, 47, 55), (64, 67, 74), (90, 94, 98), (124, 126, 124)]
    ys, xs = np.mgrid[0:h, 0:w]

    def part(pts, tone, seed, rough=1.1):
        m = Image.new("L", (w, h))
        ImageDraw.Draw(m).polygon(pts, fill=255)
        n = fbm(w, h, 12, seed) - 0.5
        rgb = toned(tone(xs, ys) + n * rough * 1.6 + (noise(w, h, 2, seed + 4) - 0.5) * 0.5, np.array(iron, np.uint8))
        return Image.fromarray(np.dstack([rgb, np.array(m)]))
    im = Image.new("RGBA", (w, h))
    # foot, waist, body's front, the horn, then the top of all of it
    im.alpha_composite(part([(44, 116), (166, 116), (160, 98), (134, 92), (76, 92), (50, 98)], lambda x, y: 2.3 - (y - 92) / 14, 2))
    im.alpha_composite(part([(50, 98), (76, 92), (134, 92), (160, 98), (150, 90), (60, 90)], lambda x, y: 3.0 + 0 * x, 3))
    im.alpha_composite(part([(76, 94), (134, 94), (126, 72), (134, 54), (74, 54), (84, 72)], lambda x, y: 2.4 - np.abs(x - 98) / 22, 4))
    im.alpha_composite(part([(62, 28), (186, 28), (186, 50), (150, 58), (72, 58), (60, 46)], lambda x, y: 2.5 - (y - 28) / 20, 5))
    im.alpha_composite(part([(4, 20), (30, 26), (64, 28), (64, 50), (40, 44), (18, 32)], lambda x, y: 2.6 - (y - 22) / 16, 6))
    im.alpha_composite(part([(4, 20), (28, 11), (64, 8), (190, 8), (186, 28), (62, 28), (30, 26)], lambda x, y: 3.7 + (y < 11) * 0.7 + (y > 25) * 0.9, 7))
    d = ImageDraw.Draw(im)
    d.rectangle([164, 13, 174, 20], fill=iron[0])                # the square hole
    d.line([164, 21, 174, 21], fill=iron[5])
    d.line([64, 9, 64, 27], fill=iron[2])
    for x, y in ((90, 16), (112, 21), (133, 14), (78, 22), (146, 19)):
        d.line([x, y, x + 5, y - 1], fill=iron[2])
    return outlined(im)


def flames(w=72, h=84, wide=31, grain=(12, 6), seed=4, low=0.0):
    """Fire standing on the anvil, 8 pictures side by side: tongues that lean and part, dark at their tips."""
    ramp = np.array([(74, 24, 20), (132, 44, 24), (190, 78, 32), (226, 128, 52), (244, 188, 98), (252, 226, 160)], np.uint8)
    strip = Image.new("RGBA", (w * 8, h))
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    up = (h - 1 - ys) / h
    n1, n2 = np.tile(noise(h, w, grain[0], seed, True).T, (2, 1)), np.tile(noise(h, w, grain[1], seed + 4, True).T, (2, 1))
    for f in range(8):
        s = int(f * h / 8)
        a = n1[s:s + h], n2[s:s + h]
        lean = np.sin(up * 5 + f * math.pi / 4) * up * 6
        body = 1.0 - np.abs(xs - w / 2 - lean) / (wide * (1 - up * 0.6) + 2)
        hot = body * 0.95 + a[0] * 1.35 + a[1] * 0.6 - up * (1.75 + low * 2.2) - 0.72 - low * 0.35 - np.clip(14 - np.minimum(xs, w - 1 - xs), 0, 14) * 0.09
        level = hot * 6.5
        level[(np.abs(xs - w / 2) / (w / 2)) ** 2 * 9 > h - 1 - ys] = 0  # (round at its foot, not a ruled line)
        rgb = toned(np.clip(level, 0, 5), ramp)
        im = Image.fromarray(np.dstack([rgb, np.where(level > 0.2, 255, 0).astype(np.uint8)]))
        strip.paste(im, (f * w, 0))
    return strip


def halo(size, col):
    """A round light, its edge let down in dithered steps, never cut off."""
    ys, xs = np.mgrid[0:size, 0:size].astype(float)
    q = np.clip(1 - np.hypot(xs - size / 2, ys - size / 2) / (size / 2 - 2), 0, 1) ** 1.7
    d = np.tile(BAYER, (size // 4 + 1, size // 4 + 1))[:size, :size]
    a = np.clip(np.floor(q * 12 + d + 0.5) / 12, 0, 1)
    return Image.fromarray(np.dstack([np.full((size, size, 3), col), a * 255]).astype(np.uint8))


def sketch():
    """The anvil on a torn sheet, in charcoal, 118 x 104."""
    w, h = 118, 104
    paper = [(150, 132, 104), (170, 152, 122), (188, 171, 140), (202, 187, 158)]
    m = shape([(5, 9), (60, 5), (112, 8), (113, 60), (110, 97), (52, 99), (7, 95), (4, 50)], w, h, 5, 61)
    im = Image.fromarray(np.dstack([toned(2.0 + (fbm(w, h, 26, 62) - 0.5) * 3, np.array(paper, np.uint8)), np.where(m, 255, 0).astype(np.uint8)])).copy()
    a = np.array(anvil().crop((0, 0, 49, 27)).resize((84, 46), Image.NEAREST))
    s = a[..., 3] > 0
    grey = a[..., :3].astype(float).mean(axis=2)
    p = np.pad(s, 1)
    edge = s & ~(p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:])
    r = np.random.default_rng(3)
    px = im.load()
    ox, oy = 17, 40
    for y in range(a.shape[0]):
        for x in range(a.shape[1]):
            if not s[y, x]:
                continue
            stroke = (x + y) % 4 == 0 and grey[y, x] < 90 or (x + y) % 6 == 0 and grey[y, x] < 130
            if (edge[y, x] and r.random() < 0.93) or (stroke and r.random() < 0.8):
                dx, dy = int(r.integers(0, 2)), 0
                px[ox + x + dx, oy + y + dy] = (44, 38, 38, 255) if edge[y, x] else (92, 80, 70, 255)
    for k in range(9):                                           # flames, in a few loose strokes, and a thumb's smudge
        x, y = 34 + k * 6, 36 + (k * 5) % 7
        for j in range(16 - abs(k - 4) * 2):
            q = int(2 * math.sin(j * 0.9 + k))
            if r.random() < 0.8:
                px[x + q, y - j + 2] = (70, 58, 54, 255)
    for k in range(90):
        x, y = int(92 + r.normal() * 5), int(80 + r.normal() * 5)
        if 6 < x < 108 and 8 < y < 92:
            px[x, y] = (138, 120, 96, 255)
    return outlined(im)


def smith():
    """The smith on his knees' chains, 2 pictures of 200 x 150: head down, head lifted. The approved smith, darkened."""
    book = json.load(open(os.path.join(ROOT, "art", "folk", "new", "folk.json")))["actors"]["smith"]["strips"]["idle"]["box"]
    body = load("folk", "new", "folk.png").crop((book[0], book[1], book[0] + 64, book[1] + 64))
    strip = Image.new("RGBA", (400, 150))
    for f in range(2):
        im = Image.new("RGBA", (200, 150))
        d = ImageDraw.Draw(im)
        b = np.array(body)
        rows = np.where(b[..., 3].any(axis=1))[0]
        neck = rows[0] + 21
        if f == 0:                                               # the head sunk on the chest: its rows let down over the body
            head = b[rows[0]:neck].copy()
            b[rows[0]:neck] = 0
            low = b[rows[0] + 5:neck + 5]
            put = head[..., 3] > 0
            low[put] = head[put]
        for side in (-1, 1):                                     # two chains each side, up into the dark and down to the floor
            for tx, ty in ((94, -66), (90, 40)):
                n = 15
                for k in range(n):
                    q = k / (n - 1)
                    x = 100 + side * (15 + tx * 0.95 * q)
                    y = 88 + ty * q + 9 * math.sin(q * math.pi)
                    if k % 2:
                        d.ellipse([x - 3, y - 2, x + 3, y + 2], outline=(112, 112, 116, 255))
                    else:
                        d.rectangle([x - 2, y - 1, x + 2, y + 1], fill=(74, 74, 80, 255))
        im.alpha_composite(Image.fromarray(b), (68, 60))
        strip.alpha_composite(outlined(im), (f * 200, 0))
    return strip


def surf():
    """The sea's edge on the sand, 640 x 104 (its tide goes up and down, and it always reaches the bottom of the screen): ragged, foam along it."""
    strip = sea(-1, 0.7, 13, 2.2).crop((0, 0, W, 104)).convert("RGBA")
    a = np.array(strip)
    edge = (fbm(W, 1, 90, 5)[0] * 34 + noise(W, 1, 12, 6)[0] * 6).astype(int)
    ys = np.mgrid[0:104, 0:W][0] - edge[None, :]
    f = noise(W, 104, 3, 15)
    a[(ys >= 0) & (ys < 7) & (f > 0.25 + ys * 0.09), :3] = SEA[6]
    a[(ys >= 9) & (ys < 15) & (f > 0.7), :3] = SEA[5]
    a[ys < 0, 3] = 0
    a[(ys >= -3) & (ys < 0)] = (30, 30, 36, 130)
    return Image.fromarray(a)


def hearth():
    """The keepers' forge, asleep: a low hearth of stone, 132 x 84; and its coals alight, by themselves."""
    w, h = 132, 84
    m = shape([(6, h), (8, 40), (20, 30), (112, 30), (124, 40), (126, h)], w, h, 5, 33)
    ys, xs = np.mgrid[0:h, 0:w]
    r = np.array(rock(w, h, (70, 230))).astype(float)
    top = ys < 46
    r[..., :3] *= np.where(top, 0.95, 0.62)[..., None]
    r[..., 3] = np.where(m, 255, 0)
    bed = np.hypot((xs - 66) / 44.0, (ys - 38) / 9.0) < 1
    lumps_ = noise(w, h, 4, 35)
    r[bed, :3] = np.array([24, 21, 24]) + (lumps_[bed] * 26)[:, None]
    coals = toned(np.where(bed, (lumps_ - 0.38) * 9, 0), np.array([(48, 18, 18), (110, 36, 22), (178, 70, 30), (232, 134, 58), (250, 208, 130)], np.uint8))
    lit = bed & (lumps_ > 0.42)
    return outlined(Image.fromarray(r.clip(0, 255).astype(np.uint8))), Image.fromarray(np.dstack([coals, np.where(lit, 255, 0).astype(np.uint8)]))


def floor():
    """The ground round the hearth, 420 x 170: only as far as the coals could light it, let down in dithered steps."""
    w, h = 420, 170
    tile = load("highlands", "painted", "dug_floor.png")
    im = Image.new("RGBA", (w, h))
    for y in range(0, h, tile.height):
        for x in range(0, w, tile.width):
            im.paste(tile, (x, y))
    a = np.array(im)
    ys, xs = np.mgrid[0:h, 0:w]
    q = np.clip(1.15 - np.hypot((xs - w / 2) / (w / 2), (ys - h / 2) / (h / 2)) * 1.15, 0, 1)
    d = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
    a[..., 3] = (np.clip(np.floor(q * 14 + d + 0.5) / 14, 0, 1) * 255).astype(np.uint8)
    return Image.fromarray(a)


def rain():
    """Rain across the whole screen, 3 pictures: thin slanting strokes."""
    strip = Image.new("RGBA", (W, H * 3))
    for f in range(3):
        r = np.random.default_rng(70 + f)
        im = Image.new("RGBA", (W, H))
        d = ImageDraw.Draw(im)
        for k in range(230):
            x, y, n = int(r.integers(-20, W)), int(r.integers(-20, H)), int(r.integers(7, 17))
            d.line([x, y, x - n // 3, y + n], fill=(150, 166, 178, 70 if k % 3 else 120))
        strip.paste(im, (0, f * H))
    return strip


def main():
    os.makedirs(OUT, exist_ok=True)
    pics = {}
    pics["sea_calm"] = sea(-1, 0.12, 3, 2.1)
    pics["sea_far"] = sea(110, 0.3, 5, 2.3)      # (eight rows taller than the screen has room for: the picture bobs)
    pics["sea_storm"] = sea(150, 1.0, 7, 2.5)
    pics["sea_reef"] = sea(-1, 1.0, 9, 2.3)
    pics["sky"] = sky(2)
    pics["sky_storm"] = storm_sky()
    pics["cloud_a"] = clouds(31, 0.42, 130)
    pics["cloud_b"] = clouds(37, 0.6, 150)
    pics["boat_back"], pics["boat_front"] = boat_side()
    pics["away_back"], pics["away_front"] = boat_away()
    pics["island"], pics["island_glow"] = island()
    pics["cliff_near"], pics["cliff_near_glow"] = near_cliff()
    pics["mast_away"] = mast_away()
    pics["cave"], pics["fall"] = cave()
    pics["reef"] = reef()
    pics["anvil"] = dream_anvil()
    # (five heights, catching to full, a row each)
    rows = [flames(168, 150, 70, (25, 10), 4, low) for low in (1.6, 1.0, 0.6, 0.28, 0.0)]
    pics["flames"] = Image.new("RGBA", (168 * 8, 150 * 5))
    for k, im in enumerate(rows):
        pics["flames"].paste(im, (0, k * 150))
    pics["halo"] = halo(240, (226, 116, 46))
    pics["sketch"] = sketch()
    pics["smith"] = smith()
    pics["rain"] = rain()
    pics["surf"] = surf()
    pics["floor"] = floor()
    pics["hearth"], pics["coals"] = hearth()
    pics["card"] = card(pics)
    for n, im in pics.items():
        im.save(os.path.join(OUT, n + ".png"))
    print("wrote %d pictures" % len(pics), {n: im.size for n, im in pics.items()})


if __name__ == "__main__":
    main()
