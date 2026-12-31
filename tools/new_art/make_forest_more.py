"""Hollowoak Forest's ancient roots and four small sites (30 December 2026). ALL STAND-INS, drawn by code with the art
thread's own brushes and colours for the forest (read only: /mnt/project-files/art/hollowoak-land-v2/code/), so that they
sit beside its trees. After its picture of the roots (/mnt/project-files/art/hollowoak-thick-woods-v1/3_ancient_roots.jpg).

Writes PNGs and more.json (each piece's foot and what it is) into a folder; tools/new_art/cut_forest.py packs them onto
the forest's sheet behind the pieces it had.       python tools/new_art/make_forest_more.py [out folder] [code folder]"""
import json, math, os, sys
sys.dont_write_bytecode = True
OUT = sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/art/hollowoak-sites-v1/pieces'
sys.path.insert(0, sys.argv[2] if len(sys.argv) > 2 else '/mnt/project-files/art/hollowoak-land-v2/code')
import numpy as np
from scipy import ndimage as nd
import kit
import trees
from kit import Pic, tube, mass, noise, hexs, INK, BARK, GREY, MOSS, LEAF, LEAF2

ROOT = hexs("100d0c 1d1814 2f271f 463b2f 5f5243 7b6c5a 978872 b3a58d")       # old wood that has lain in the ground
PALE = hexs("3a2a1c 6b4c30 8f6a43 b48a5a cda673 dfc08e")
HONEY = hexs("2a1507 4a270b 6d3d10 8d5516 ab7224 cf9d4e")
DARK = np.array([12, 11, 11])
BRIAR = hexs("0b0a0b 151315 221e22 322c31 463e43 5e5459 7d7275 a59a99")       # the thorn wall's own (redo.py)


def root(q, pts, r, seed, z, light=0., tip=.16, moss=.62):
    """One great root: out of the ground, over, and down again; thick in the middle of its run, thin where it goes in."""
    n = len(pts)
    P = [(x, y, max(r * (tip + (1 - tip) * math.sin(math.pi * min(max((i + .35) / (n - .3), 0), 1)) ** .55), .8)) for i, (x, y) in enumerate(pts)]
    tube(q, P, ROOT, seed, MOSS, zb=z, mossup=moss, groove=1.25, light=light)


def arch(x0, x1, y0, y1, up, lean=0.):
    """The line of a root from (x0, y0) to (x1, y1) that rises `up` between."""
    out = []
    for i in range(9):
        t = i / 8
        out.append((x0 + (x1 - x0) * t + lean * math.sin(math.pi * t), y0 + (y1 - y0) * t - up * math.sin(math.pi * t) ** .75))
    return out


def under(q, cx, f, rx, ry, seed):
    """The dark between and beneath them: nobody sees through."""
    yy, xx = np.mgrid[0:q.h, 0:q.w]
    m = ((xx - cx) / rx) ** 2 + ((yy - f) / ry) ** 2 + noise(q.w, q.h, 7, 5, seed) * .10 < 1
    m &= yy <= f + 3
    q.rgb[m] = DARK
    q.a |= m
    q.hgt[m] = -90


def roots_shut(seed, flip=False):
    """A tangle six tiles wide and waist to head high, over a way three to four wide: arches behind, great limbs before."""
    W, H, f, cx = 272, 128, 106, 136
    q = Pic(W, H)
    rs = np.random.RandomState(seed)
    under(q, cx, f - 16, 108, 60, seed)
    lines = [
        (arch(22, 132, f - 20, f - 16, 62), 9.5, 0), (arch(118, 236, f - 18, f - 22, 66), 10, 2),          # the far ones, highest
        (arch(6, 92, f - 12, f - 6, 44), 10.5, 14), (arch(70, 190, f - 10, f - 8, 50, 6), 12.5, 18), (arch(164, 250, f - 8, f - 12, 46), 11, 16),
        (arch(34, 150, f - 2, f - 1, 27, -4), 11.5, 34), (arch(122, 222, f, f - 2, 30, 5), 10.5, 36), (arch(88, 140, f + 1, f, 13), 7.5, 50)]
    for i, (P, r, z) in enumerate(lines):
        P = [(x + 8 + rs.randn() * 2.2, y + rs.randn() * 1.6) for x, y in P]
        root(q, P, r, seed * 100 + i * 7, z, light=-.75 + .11 * i)
    # smaller ones that wind about them, and fingers into the ground
    for i in range(9):
        x = rs.uniform(32, 228); s = rs.choice([-1, 1]); ln = rs.uniform(26, 52)
        root(q, arch(x, x + s * ln, f - rs.uniform(-1, 9), f - rs.uniform(-3, 5), rs.uniform(10, 34)), rs.uniform(3, 5), seed * 100 + 80 + i, 40 + i, light=-.2)
    for i in range(14):
        x = 22 + i * 17 + rs.uniform(-6, 6); s = rs.choice([-1, 1]); y = f + rs.uniform(-6, 2)
        root(q, [(x, y - 8), (x + s * 4, y - 3), (x + s * 11, y + 1), (x + s * 19, y + 5 + rs.uniform(0, 4))], rs.uniform(2.4, 3.8), seed * 100 + 120 + i, 44, light=-.1, tip=.4)
    return q.outline(), (cx, f)


def roots_cut(seed):
    """What is left once an axe has been through: stumps of them at either side, their cut ends pale, the middle clear."""
    W, H, f, cx = 300, 100, 80, 150
    q = Pic(W, H)
    rs = np.random.RandomState(seed)
    ends = []
    for s in (-1, 1):
        # (No two alike, and none cut off above another: a high one, a thick one that lies out into the way, a thin low one)
        for i, (off, up, ln, r, dy) in enumerate([(120, 40, 14, 8.5, -16), (112, 25, 50, 11.5, -3), (124, 10, 24, 6.5, 5)] if s < 0 else
                [(106, 30, 40, 10, -13), (124, 34, 18, 7, -6), (110, 12, 26, 9, 4)]):
            x = cx + s * off
            tipx, tipy = x - s * ln, f + dy - up * .55
            P = [(x + s * 6, f + dy), (x, f + dy - up * .7), (x - s * ln * .4, f + dy - up), (tipx, tipy)]
            P = [(a + rs.randn() * 1.2, b + rs.randn()) for a, b in P]
            tube(q, [(a, b, r * k) for (a, b), k in zip(P, (.55, .95, 1, .92))], ROOT, seed * 90 + i * 5 + (s > 0), MOSS, zb=i * 14, mossup=.62, groove=1.25, light=-.35)
            ends.append((P[-1], r, s))
        for i in range(4):
            x = cx + s * (72 + i * 14 + rs.uniform(-4, 4)); y = f + rs.uniform(-8, 3)
            root(q, [(x + s * 6, y - 7), (x, y - 3), (x - s * 8, y + 1), (x - s * 15, y + 4)], rs.uniform(2.2, 3.4), seed * 90 + 40 + i + (s > 0) * 9, 30, light=-.1, tip=.4)
    for (x, y), r, s in ends:
        trees.cut_face(q, x - s * r * .25, y, r * .55, r * .92, seed + int(x), ramp=PALE)
    # chips on the ground
    for _ in range(26):
        x, y = int(cx + rs.randn() * 40), int(f - 4 + rs.randn() * 6)
        if 0 < x < W - 3 and 0 < y < H - 2 and not q.a[y, x]:
            q.rgb[y, x:x + 2] = PALE[rs.randint(1, 5)]
            q.a[y, x:x + 2] = True
    p = q.outline()
    return p, (cx, f)


def split(q, cx, y0, y1, w, seed, full):
    """A hollow where an old trunk has split, its bark rolled in round it; `full`: combs hang in there, one behind another,
    in the dark of it, and a little honey has run over the lip and down the bark."""
    yy, xx = np.mgrid[0:q.h, 0:q.w]
    mid, half = (y0 + y1) / 2, (y1 - y0) / 2
    lean = (yy - mid) * .07 + noise(8, q.h, 1, 5, seed)[:, 4][:, None] * 1.4
    side = noise(8, q.h, 1, 3, seed + 1)[:, 4][:, None] * .9
    v = (yy - mid) / half
    wide = np.where(v < 0, np.clip(1 - np.abs(v) ** 1.7, 0, 1) ** .9, np.clip(1 - v ** 3, 0, 1) ** .7)     # (pointed above, round below)
    off = (xx - cx - lean)
    hole = (np.abs(off) < w * wide + side * wide) & (np.abs(v) < 1) & q.a
    roll = nd.distance_transform_edt(~hole)
    lip = (roll <= 4.2) & ~hole & q.a & (np.abs(v) < 1.12)
    lit = 3.6 + np.where(off > 0, 1.1, -1.5) - (roll - 2) * .5 + np.where(v > .55, 1.0, 0) + noise(q.w, q.h, 1, 4, seed + 2) * .5
    q.rgb[lip] = BARK[np.clip(np.round(lit), 0, 6).astype(int)][lip]
    q.rgb[(roll <= 1.0) & ~hole & q.a & (off < 0)] = BARK[0]
    into = nd.distance_transform_edt(hole)
    q.rgb[hole] = hexs("0b0908 120d0a 1b130e")[np.clip(np.round(2.2 - into * .35), 0, 2).astype(int)][hole]
    lobes = [(.56, .38, .34, 1.7), (-.50, .16, .36, 1.9), (.04, .60, .35, 3.0)] if full else [(-.3, -.52, .42, 1.2), (.35, -.6, .4, 1.2)]
    for dx, low, r, tone in lobes:                                 # (how far aside, how far down, how wide, how light)
        mx, rx = cx + dx * w, r * w
        t = np.clip((v + 1.0) / (low + 1.0), 0, 1)
        body = (np.abs(off - dx * w) < rx * np.sqrt(np.clip(1 - np.clip((t - .55) / .45, 0, 1) ** 2, 0, 1))) & (v < low) & (into > 1)
        round_ = (off - dx * w) / max(rx, 1)
        l = tone - round_ * .9 - np.abs(round_) ** 3 * 1.1 + (t - .5) * 1.1 - np.clip(4 - into, 0, 4) * .3 + (noise(q.w, q.h, 1.6, 1, seed + 5) * .3)
        cell = (yy % 4 < 2) & ((xx + yy // 4 % 2 * 2) % 4 == 0)
        l = l - np.where(cell, 1.1, 0)
        rim = nd.binary_dilation(body) & ~body & hole
        q.rgb[rim] = HONEY[0] * .55
        q.rgb[body] = HONEY[np.clip(np.round(l), 0, 5).astype(int)][body]
    if not full:
        return
    for dx, ln in ((-.30, 9), (.12, 21), (.52, 6)):
        x = cx + dx * w
        top = int(y1 - (3 if abs(dx) < .4 else 6))
        for j in range(ln):
            X, Y = int(round(x + lean[top, 0] + math.sin(j * .3 + dx * 5) * .7)), top + j
            if Y < q.h and q.a[Y, X]:
                q.rgb[Y, X] = HONEY[4 if j > ln - 4 else 3]
                q.rgb[Y, X + 1] = HONEY[2 if j < ln - 3 else 1]
                q.rgb[Y, X + 2] = q.rgb[Y, X + 2] * .6
        q.rgb[top + ln - 3, int(round(x + lean[top, 0]))] = HONEY[5]


def honey(full):
    """An old single tree, not tall, with a comb in a split of its trunk at the height of a hand."""
    cx, f = 92, 184
    def bare(q):
        split(q, cx + 1, f - 80, f - 24, 11.5, 5, full)
    p = trees.tree('honey', 188, 194, f, cx, [(92, 52, 62, 34)], [(66, 44, 44, 28), (124, 48, 44, 28), (94, 28, 42, 24), (40, 72, 26, 17), (150, 74, 26, 17)],
        [[(cx - 6, f - 76, 11), (cx - 26, f - 104, 8), (cx - 48, f - 118, 4)], [(cx + 7, f - 76, 11), (cx + 28, f - 108, 8), (cx + 50, f - 120, 4)]],
        dict(w=21, top=f - 90, spread=52, n=7, moss=.70), LEAF, BARK, 14, bare=bare, sub=13)
    return trees.LAY['honey'], (cx, f)


def owl():
    """The owl's tree: grey, tall in the trunk, its crown high over open ground; a round black hole up in it, and a perch."""
    cx, f = 150, 322
    def bare(q):
        yy, xx = np.mgrid[0:q.h, 0:q.w]
        hx, hy = cx + 2, f - 146
        d = np.hypot((xx - hx) / 11.5, (yy - hy) / 15) + noise(q.w, q.h, 3, 3, 8) * .03
        ring = (d < 1.32) & q.a
        q.rgb[ring] = np.where((d < 1.32)[..., None] & (yy < hy)[..., None], GREY[2], GREY[6])[ring]
        q.rgb[(d < 1.0)] = DARK
        q.a |= d < 1.0
        tube(q, [(cx + 20, f - 112, 6), (cx + 44, f - 118, 5), (cx + 74, f - 114, 3.2)], GREY, 901, MOSS, zb=30, mossup=.6)      # where it sits
        # what it lets fall: a pale streak or two on the bark
        for dx, y0, ln in ((-3, f - 128, 14), (3, f - 126, 22), (6, f - 129, 9)):
            for j in range(ln):
                q.rgb[y0 + j, hx + dx] = GREY[7] if j % 4 else GREY[6]
    trees.tree('owl', 300, 332, f, cx, [(150, 84, 104, 52), (74, 108, 48, 30), (232, 104, 50, 32)],
        [(108, 56, 66, 38), (194, 58, 64, 38), (150, 30, 58, 28), (52, 98, 42, 27), (252, 100, 40, 27), (122, 104, 40, 22), (190, 112, 36, 20)],
        [[(cx - 8, f - 168, 14), (cx - 40, f - 206, 10), (cx - 80, f - 220, 6), (cx - 104, f - 236, 3)], [(cx + 9, f - 170, 14), (cx + 44, f - 210, 10), (cx + 84, f - 226, 6), (cx + 106, f - 238, 3)],
         [(cx, f - 176, 13), (cx + 4, f - 230, 9), (cx - 4, f - 268, 5)]],
        dict(w=25, top=f - 184, spread=66, n=8, moss=.66, gn=1.2), LEAF2, GREY, 23, bare=bare, fork=True)
    return trees.LAY['owl'], (cx, f)


def shinies(full):
    """What an owl has brought home: a nest-heap of twigs and feathers with coins, a ring and a spoon in it."""
    W, H, f, cx = 64, 40, 31, 32
    q = Pic(W, H)
    rs = np.random.RandomState(4)
    under(q, cx, f - 4, 23, 9, 3)
    for i in range(44):
        a = rs.uniform(0, 6.28); x, y = cx + math.cos(a) * rs.uniform(9, 21), f - 5 + math.sin(a) * rs.uniform(3, 8); t = a + 1.57 + rs.randn() * .5
        ln = rs.uniform(5, 10)
        tube(q, [(x - math.cos(t) * ln, y - math.sin(t) * ln * .45, .9), (x + math.cos(t) * ln, y + math.sin(t) * ln * .45, .7)], BARK, i + 60, None, zb=y * .4, groove=.2, light=.2)
    q.outline()
    if full:
        G, S = hexs("6a4712 a9761f dba83a f6d873 fff3b8"), hexs("39424a 66737c 9aa8ae ccd8d8 f4fbf6")
        for i in range(17):
            x, y = int(cx + rs.randn() * 7), int(f - 7 + rs.randn() * 2.6)
            R = G if rs.rand() < .62 else S
            for dx, c in ((-2, 2), (-1, 3), (0, 3), (1, 2), (2, 1)):
                q.rgb[y, x + dx] = R[c]; q.a[y, x + dx] = True
                if abs(dx) < 2: q.rgb[y - 1, x + dx] = R[4 if dx < 0 else 3]; q.a[y - 1, x + dx] = True
                q.rgb[y + 1, x + dx] = R[0]; q.a[y + 1, x + dx] = True
        for j in range(12): q.rgb[f - 13 + j // 2, cx + 4 + j] = S[3]                                       # a spoon
        q.rgb[f - 14:f - 11, cx + 1:cx + 5] = S[2]; q.rgb[f - 14, cx + 2:cx + 4] = S[4]
    for i in range(3):                                                                                     # grey feathers
        x, y = cx + (-20, 17, 23)[i], f - (3, 1, 9)[i]
        for j in range(8): q.rgb[y - j // 3, x + j - 4] = GREY[7 if j % 3 else 5]; q.a[y - j // 3, x + j - 4] = True
    return q, (cx, f)


def log():
    """A trunk come down so long ago that it is a tunnel, end to end. It lies a little aslant, so that one mouth faces us and
    the other end is only broken bark. In four pieces, [what, foot, how it is kept], that lie over each other:
      log_great       all of it, as it is seen from outside: this goes away over whoever is inside
      log_great_rim   its near side, knee high, which stays
      log_great_far   the inside of its far side, which stays behind them
      log_great_in    its floor, and the earth it has pressed up along itself, on the ground
    Two tiles of floor run through it, from 104 to 24 pixels behind its foot."""
    W, H, f = 460, 236, 200
    x0, x1 = 74, 372                           # its ends
    yy, xx = np.mgrid[0:H, 0:W]
    slant = (xx - (x0 + x1) / 2) / (x1 - x0) * 14              # (how much lower a column of it lies)
    q = Pic(W, H)
    line = [(x0 - 40, 116, 60), (x0 + 30, 117, 66), (150, 119, 70), (222, 122, 68), (300, 126, 72), (x1 + 6, 130, 75), (x1 + 50, 132, 76)]
    tube(q, line, GREY, 77, MOSS, zb=0, mossup=.44, groove=1.2)
    # great ribs of bark that run with it and wander, with dark splits between
    rib = noise(W, 90, 34, 1.5, 12)
    lat = np.clip((yy - 122 - slant) / 72, -1, 1)
    deep = rib[np.clip(((np.arcsin(lat) / math.pi + .5) * 88).astype(int), 0, 89), np.clip(xx, 0, W - 1)]
    crack = q.a & (deep < -1.15)
    q.rgb[crack] = q.rgb[crack] * .45
    lit = q.a & np.roll(crack, 1, 0) & ~crack
    q.rgb[lit] = np.minimum(q.rgb[lit] * 1.22, 190)
    # its limbs, broken off, and a knot
    for P, z in (([(136, 60, 17), (122, 36, 12), (108, 24, 7)], 40), ([(292, 66, 14), (306, 44, 10), (326, 34, 5)], 40), ([(292, 158, 15), (298, 176, 12), (302, 187, 9)], 62)):
        tube(q, P, GREY, 80 + P[0][0], MOSS, zb=z, mossup=.62, groove=1.1)
    trees.cut_face(q, 302, 187, 8, 6, 4, ramp=GREY[1:7])
    kd = np.hypot((xx - 290) / 13, (yy - 126) / 9) + noise(W, H, 3, 3, 9) * .06
    q.rgb[(kd < 1.5) & q.a] = q.rgb[(kd < 1.5) & q.a] * .8 + GREY[7] * .3 * (yy > 128)[(kd < 1.5) & q.a][:, None]
    q.rgb[kd < 1.0] = GREY[0]
    # the far end: broken off in long splinters
    bite = noise(8, H, 1, 3.2, 31)[:, 4][:, None] * 9 + noise(8, H, 1, .8, 32)[:, 4][:, None] * 3.5
    gone = xx < x0 - 6 + bite - np.sqrt(np.clip(1 - lat ** 2, 0, 1)) * 16
    q.a[gone] = False
    ends = q.a & np.roll(gone, 4, 1)
    q.rgb[ends] = q.rgb[ends] * .62
    # the near mouth
    cx, cy, rx, ry = x1, 131, 30, 73
    jag = noise(W, H, 4, 5, 33) * .035
    d = np.sqrt(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2) + jag
    q.a[(xx > cx) & (d > 1)] = False
    ring = (d <= 1)
    wood = hexs("2a211b 45372b 63503e 7f6a52 98826a af9b82")
    lev = 2.6 - (yy - cy) / ry * 1.5 + np.sin(d * 46 + noise(W, H, 5, 5, 34)) * .7 - (xx - cx) / rx * .5
    q.rgb[ring] = wood[np.clip(np.round(lev), 0, 5).astype(int)][ring]; q.a |= ring
    dh = np.sqrt(((xx - cx - 1) / (rx - 8)) ** 2 + ((yy - cy + 2) / (ry - 10)) ** 2) + jag * 2
    hole = dh <= 1
    earth = hole & (yy > cy + 38 + noise(W, H, 5, 3, 35) * 1.5)
    back = np.clip(np.round(.4 + (xx - cx) / rx * 1.7 + (dh - .55) * 2.2 + noise(W, H, 6, 1.2, 36) * .5), 0, 3).astype(int)
    q.rgb[hole] = hexs("0c0b0b 17120f 261c17 382a20")[back][hole]
    q.rgb[earth] = hexs("1c1612 2d231b 41342a 57473a")[np.clip(np.round((yy - cy - 38) / 9 + (xx - cx) / rx + noise(W, H, 2, 1.4, 37) * .5), 0, 3).astype(int)][earth]
    edge = nd.binary_dilation(hole) & ~hole & ring
    q.rgb[edge] = wood[0]
    # moss along its back, hanging over its shoulder in tongues, and over the lip of the mouth
    rs = np.random.RandomState(9)
    for x, y, rx_, ry_, sub in ((182, 55, 46, 11, 6), (92, 60, 26, 9, 6), (250, 58, 20, 8, 5), (340, 60, 36, 10, 6), (160, 70, 13, 14, 5), (286, 76, 13, 17, 5), (352, 76, 11, 15, 5), (104, 74, 9, 12, 5)):
        mass(q, x, y, rx_, ry_, MOSS, rs, .05, sub=sub, wob=.42, loose=5)
    q.outline()

    # Its near side, knee high: the same bark up to a broken edge.
    top = f - 33 + slant * .8 + noise(W, 8, 9, 2, 41)[4][None, :] * 4 + noise(W, 8, 1.6, 1, 42)[4][None, :] * 1.6
    r = Pic(W, H)
    r.a = q.a & (yy >= top) & ~(hole & ~edge)
    r.a &= (xx < cx + 4) | (yy > cy + 40)
    r.rgb = q.rgb.copy()
    worn = r.a & ~np.roll(r.a, 3, 0) & (yy < top + 5)
    r.rgb[worn] = wood[3 + (noise(W, H, 3, 1, 43) > 0).astype(int)][worn]
    r.outline()
    # moss and litter heaped against its foot, all along it, thicker here and thinner there
    rs = np.random.RandomState(19)
    low = np.array([np.nonzero(r.a[:, x])[0].max() if r.a[:, x].any() else -1 for x in range(W)])
    x = x0 - 14
    while x < x1 + 14:
        if low[int(x)] > 0:
            mass(r, x, low[int(x)] - 1, rs.uniform(9, 20), rs.uniform(3.5, 7.5), MOSS if rs.rand() < .7 else LEAF2, rs, -.35, sub=5, wob=.4, loose=3)
        x += rs.uniform(13, 30)
    foot = r.a & (yy > f - 13 + slant)         # (its foot is the same seen from outside)
    q.rgb[foot] = r.rgb[foot]
    q.a |= foot

    # The inside of its far side: hollowed wood, darkest where it meets the floor, its broken edge pale and mossed.
    w = Pic(W, H)
    crest = f - 152 + slant * .8 + noise(W, 8, 11, 2, 44)[4][None, :] * 5 + noise(W, 8, 1.8, 1, 45)[4][None, :] * 1.6
    base = f - 97 + slant * .5 + noise(W, 8, 7, 2, 46)[4][None, :] * 1.5
    into = x0 - 4 + bite * .8
    w.a = (yy >= crest) & (yy <= base) & (xx > into) & (xx < cx + 12 - (yy - crest) * .12)
    up = np.clip((base - yy) / np.maximum(base - crest, 1), 0, 1)
    grain = noise(W, 90, 26, 1.1, 47)[np.clip((up * 60).astype(int), 0, 89), np.clip(xx, 0, W - 1)]
    light = 1.3 * np.clip(1 - np.minimum(np.abs(xx - x0), np.abs(xx - x1)) / 70, 0, 1)
    dark = hexs("120e0c 1d1612 2b211a 3c2f25 503f32 665240")
    w.rgb = dark[np.clip(np.round(.6 + up * 2.6 + grain * .55 + light), 0, 5).astype(int)]
    lip = w.a & (yy < crest + 5)
    w.rgb[lip] = wood[np.clip(np.round(3.6 + noise(W, H, 4, 1, 48) * .7 - (yy - crest) * .3), 1, 5).astype(int)][lip]
    rs = np.random.RandomState(29)
    for x, rx_ in ((104, 20), (150, 14), (196, 24), (262, 16), (322, 22), (356, 12)):
        mass(w, x, int(crest[0, x]) + 1, rx_, 6, MOSS, rs, .05, sub=5, wob=.4, loose=3)
    w.outline()

    # Its floor, trodden, and the earth it lies in.
    p = Pic(W, H)
    flat = noise(W, H, 6, 4, 49) * 5
    inn = (xx > x0 - 8 + flat + bite * .5) & (xx < x1 + 18 + flat) & (yy > base - 4) & (yy < f - 16 + slant)
    heap = np.hypot((xx - 223) / 186, (yy - f - slant + 6) / 20) + noise(W, H, 7, 4, 50) * .10 < 1
    n = noise(W, H, 2.6, 1.6, 51)
    soil = hexs("1a1410 281f18 382c22 4a3b2e 5d4b3b 715d4a")
    p.rgb[heap] = soil[np.clip(np.round(1.9 + n * .8), 0, 4).astype(int)][heap]; p.a |= heap
    lev = 2.9 + n * .65 - 1.6 * np.clip(1 - (yy - base) / 14, 0, 1) - .9 * np.clip((yy - f + 40) / 16, 0, 1) + light * .5
    p.rgb[inn] = soil[np.clip(np.round(lev), 0, 5).astype(int)][inn]; p.a |= inn
    p.a = nd.binary_opening(p.a, iterations=2)
    fall = np.random.RandomState(12)
    for _ in range(110):
        x, y = int(fall.uniform(x0, x1 + 8)), int(fall.uniform(f - 92, f - 20))
        if p.a[y, x]:
            p.rgb[y, x:x + 2] = hexs("5b3823 84552f 6a6a31 4f5227")[fall.randint(4)]
    return q, r, w, p, (223, f)


def big_mushroom(there):
    """One great odd mushroom, knee high, its cap the wrong colour; or the stalk's stub once somebody has eaten it."""
    cap = hexs("241630 432a58 6b4488 9a68ae c79acb f0d6ea")
    W, H = 64, 62
    if there:
        q = trees.mushrooms(W, H, 3, [(32, 50, 21, 25)], cap)[0]
        rs = np.random.RandomState(2)
        yy, xx = np.mgrid[0:H, 0:W]
        for x, y, r in ((24, 19, 3.2), (36, 15, 2.4), (43, 24, 2.8), (30, 27, 2.0), (17, 27, 2.0)):
            d = ((xx - x) / r) ** 2 + ((yy - y) / (r * .75)) ** 2 <= 1
            q.rgb[d & q.a] = cap[5]
            q.rgb[d & q.a & (yy > y)] = cap[4]
        for x in range(14, 51, 3):                 # its gills glow a little, green
            if q.a[32, x]: q.rgb[31:33, x] = [150, 206, 150]
    else:
        q = Pic(W, H)
        for j in range(5):
            for i in range(-6, 7): q.rgb[50 - j, 32 + i] = trees.STALK[2 if i < 0 else 1]; q.a[50 - j, 32 + i] = True
        q.rgb[45, 27:38] = trees.STALK[3]; q.a[45, 27:38] = True
        q.outline()
    rs = np.random.RandomState(6)              # grass and moss grown up round its foot
    mass(q, 32, 52, 13, 3.6, MOSS, rs, -.2, sub=4, wob=.4, loose=3)
    for i in range(17):
        x, tall, lean = 32 + (i - 8) * 1.7 + rs.randn(), rs.randint(4, 11 - abs(i - 8) // 2), rs.choice([-1, 0, 1])
        for j in range(tall):
            X, Y = int(round(x + lean * (j / tall) ** 2 * 3)), 53 - j
            q.rgb[Y, X] = LEAF[min(2 + j * 4 // tall + (i % 3 == 0), 6)]
            q.a[Y, X] = True
    return q, (32, 50)


def stray(seed, runs):
    """Runners of the thorn wall that have crept out over open ground and curl there, the way they go to the right of their
    foot: `runs` [(where it starts, how far it goes, which way it turns and how far round, how thick)]. Stepped over."""
    W, H, f, x0 = 104, 64, 34, 16
    q = Pic(W, H)
    rs = np.random.RandomState(seed)
    for k, (y, ln, turn, r) in enumerate(runs):
        x, yy, way, P = x0 - 12., f + float(y), 0., []
        n = 11
        for i in range(n):
            t = i / (n - 1)
            P.append((x, yy, max(r * (1 - t * .86), .7)))
            way += turn * (t ** 1.8) * .34 + math.sin(t * 7 + seed + k) * .16
            step = (ln + 12) / (n - 1)
            x += math.cos(way) * step; yy += math.sin(way) * step * .62
        for i in range(2, n - 1):              # hooked thorns here and there
            if rs.rand() < .5:
                (px, py, pr), s = P[i], rs.choice([-1, 1])
                tube(q, [(px, py + s * pr * .4, 1.7), (px + 1.2, py + s * (pr + 2.2), 1.1), (px + 4, py + s * (pr + 3.8), .5)], BRIAR, seed + i, None, zb=k * 3 - 2, groove=.1, light=.9)
        tube(q, P, BRIAR, seed + k, None, zb=k * 3, groove=1.0, light=.2)
    q.outline()
    low = np.roll(q.a, 2, 0) & ~q.a            # the ground under it is dark
    q.rgb[low] = np.array([24, 21, 18]); q.a |= low
    return q, (x0, f)


def main():
    os.makedirs(OUT, exist_ok=True)
    book = {}

    def keep(name, q, foot, **more):
        ys, xs = np.nonzero(q.a if not isinstance(q, tuple) else q[0].a | q[1].a)
        x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
        for part, tail in zip(q, ('_wood', '_leaves')) if isinstance(q, tuple) else [(q, '')]:
            part.image().crop((x0, y0, x1, y1)).save(f'{OUT}/{name}{tail}.png')
        book[name] = {'foot': [int(foot[0] - x0), int(foot[1] - y0)], **({'layers': True} if isinstance(q, tuple) else {}), **more}
    for n, s in (('roots_a', 21), ('roots_b', 34)):
        keep(n, *roots_shut(s))
        keep(n + '_cut', *roots_cut(s))
    keep('honey_tree', *honey(True), solid=[[-24, -24, 24, 8]])
    keep('honey_tree_bare', *honey(False), solid=[[-24, -24, 24, 8]])
    keep('owl_tree', *owl(), solid=[[-30, -28, 30, 8]])
    keep('owl_hoard', *shinies(True))
    keep('owl_hoard_bare', *shinies(False))
    whole, rim, far, floor, foot = log()
    keep('log_great', whole, foot, bare=True)
    keep('log_great_rim', rim, foot, solid=[[-146, -24, 146, 16], [-146, -144, 146, -104]])
    keep('log_great_far', far, (foot[0], foot[1] - 106), bare=True)
    keep('log_great_in', floor, foot, flat=True)
    keep('thorn_stray_a', *stray(3, [(3, 58, -1.9, 4.4), (-4, 34, -2.6, 3.0)]), flat=True)
    keep('thorn_stray_b', *stray(8, [(-2, 44, 2.4, 3.9)]), flat=True)
    keep('thorn_stray_c', *stray(14, [(-5, 66, -1.3, 4.2), (5, 48, 1.9, 3.4), (1, 24, 1.2, 2.6)]), flat=True)
    keep('mush_great', *big_mushroom(True))
    keep('mush_great_bare', *big_mushroom(False))
    json.dump(book, open(f'{OUT}/more.json', 'w'), indent=1)
    print({n: b['foot'] for n, b in book.items()})


main()
