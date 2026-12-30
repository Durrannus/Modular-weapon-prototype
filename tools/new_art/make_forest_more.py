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
HONEY = hexs("5a2c08 8f4a0c c4720f e79a1c f7c23c ffe682")
DARK = np.array([12, 11, 11])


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
        for i, (off, up, ln, r, dy) in enumerate([(112, 34, 34, 9, -14), (118, 26, 44, 10.5, -4), (106, 14, 32, 8, 3)]):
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
    """A long hollow in a trunk; `full`: a comb hangs in it, and honey has run out of it down the bark."""
    yy, xx = np.mgrid[0:q.h, 0:q.w]
    mid, half = (y0 + y1) / 2, (y1 - y0) / 2
    wob = noise(q.w, q.h, 4, 5, seed) * 1.0
    u = np.clip(1 - ((yy - mid) / half) ** 2, 0, 1) ** .6
    hole = (np.abs(xx - cx + wob) < w * u) & (yy > y0) & (yy < y1) & q.a
    lip = nd.binary_dilation(hole, iterations=2) & ~hole & q.a
    q.rgb[lip & (xx < cx)] = BARK[1]
    q.rgb[lip & (xx >= cx)] = BARK[6]
    q.rgb[hole] = DARK
    if not full:
        few = hole & (yy < y0 + half * .55)
        q.rgb[few & ((xx + yy) % 3 > 0)] = HONEY[0]
        return
    comb = hole & (yy < y1 - half * .30)
    cell = ((xx + (yy // 3 % 2) * 2) % 4 < 2) & (yy % 3 < 2)
    lev = np.clip(np.round(3.4 - (xx - cx) / max(w, 1) * 1.1 - (yy - y0) / (y1 - y0) * 1.2), 1, 5).astype(int)
    q.rgb[comb] = HONEY[lev[comb]]
    q.rgb[comb & cell] = HONEY[1]
    rs = np.random.RandomState(seed)
    for k, (dx, ln) in enumerate([(-w * .5, 15), (0, 30), (w * .45, 20)]):
        x = cx + dx
        for j in range(int(ln)):
            Y, X = int(y1 - half * .3 + j), int(round(x + math.sin(j * .35 + k) * .8))
            t = 2 if j < ln - 4 else 3
            for i in range(-t // 2, t // 2 + 1):
                if 0 <= Y < q.h and 0 <= X + i < q.w and (q.a[Y, X + i]):
                    q.rgb[Y, X + i] = HONEY[4 if i <= 0 else 2]
        q.rgb[int(y1 - half * .3 + ln - 3), int(round(x))] = HONEY[5]


def honey(full):
    """An old single tree, not tall, with a comb in a split of its trunk at the height of a hand."""
    cx, f = 92, 184
    def bare(q):
        split(q, cx + 1, f - 72, f - 26, 9, 5, full)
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
    """A trunk come down so long ago that it is a tunnel, end to end: [what is seen over whoever is in it, what they walk on].
    Two tiles of floor run through it, from 104 to 24 pixels behind its foot."""
    W, H = 420, 206
    f = 188                                    # the foot of its near side
    x0, x1, cy, r = 58, 362, 110, 74           # its ends, its middle line, how thick
    q = Pic(W, H)
    tube(q, [(x0 - 34, cy + 4, r), (x0 + 70, cy + 2, r - 1), (210, cy, r - 2), (x1 - 40, cy, r - 3), (x1 + 36, cy - 1, r - 4)], GREY, 77, MOSS, zb=0, mossup=.30, groove=1.35)
    for P in ([(140, 50, 15), (130, 26, 10), (114, 8, 5)], [(276, 52, 12), (292, 30, 8), (298, 12, 4)], [(236, 146, 11), (244, 168, 8), (254, 182, 3)]):
        tube(q, P, GREY, 80 + P[0][0], MOSS, zb=36, mossup=.62, groove=1.1)
    yy, xx = np.mgrid[0:H, 0:W]
    for x, y, rx, ry, s in ((x0, cy + 4, 25, r - 1, -1), (x1, cy - 1, 22, r - 4, 1)):      # its two open ends, seen at a slant
        jag = noise(W, H, 3, 6, 31 + s) * .05
        q.a[((xx - x) * s > 0) & (((xx - x) / rx) ** 2 + ((yy - y) / ry) ** 2 + jag * 2 > 1)] = False
        d = np.sqrt(((xx - x) / rx) ** 2 + ((yy - y) / ry) ** 2) + jag
        if s < 0:                              # (the left end looks our way: its broken wood shows; the right one turns from us)
            rim = d <= 1
            ring = np.clip(np.round(2.6 + np.sin(d * 40) * .8 - (yy - y) / ry * .9), 0, 5).astype(int)
            wood = hexs("2a211b 4d3d30 6d5a46 8a755b a08b6d b5a182")
            q.rgb[rim] = wood[ring[rim]]; q.a |= rim
            hole = d <= .82
            q.rgb[hole] = DARK
            q.rgb[(d <= .86) & ~hole] = wood[0]
        else:
            rim = (d <= 1) & ((xx - x) > 0)
            q.rgb[rim] = np.array([26, 22, 20]); q.a |= rim
            q.rgb[rim & (d > .88)] = hexs("4d3d30")[0]
    rs = np.random.RandomState(9)              # what grows along its back
    for x, y, rx, ry in ((176, 46, 38, 12), (96, 54, 22, 9), (316, 54, 26, 9)):
        mass(q, x, y, rx, ry, MOSS, rs, .1, sub=6, wob=.3, loose=4)
    q.outline()
    # What is left when its near side goes thin: the floor of the tunnel, soft and brown, and its far wall.
    p = Pic(W, H)
    top, mid, bot = f - 136, f - 100, f - 22
    rag = noise(W, H, 5, 4, 41) * 7                                    # (its ends are broken off, not sawn: rounded and ragged)
    bow = np.sqrt(np.clip(1 - ((yy - (top + bot) / 2) / ((bot - top) / 2 + 1)) ** 2, 0, 1)) * 20
    inn = (xx >= x0 + 4 - bow + rag) & (xx <= x1 - 6 + bow + rag) & (yy > top + rag * .3) & (yy < bot + rag * .3)
    inn = nd.binary_fill_holes(nd.binary_opening(inn, iterations=5))
    wall = yy < mid
    n = noise(W, H, 14, 1.2, 5); m = noise(W, H, 3, 2, 6)
    wd = hexs("17120f 231b16 33281f 46382b 5a4836 6d5943")
    lev = np.where(wall, 1.3 + n * .7 + (yy - top) / 36 * .9, 2.7 + m * .6 - (yy - mid) / 78 * .5 - .8 * (yy < mid + 5))
    lev = lev + 1.2 * np.clip(1 - np.minimum(np.abs(xx - x0), np.abs(xx - x1)) / 60, 0, 1)       # (light comes in at the ends)
    p.rgb[inn] = wd[np.clip(np.round(lev), 0, 5).astype(int)][inn]; p.a |= inn
    for step, ink in ((1, "17120f"), (2, "6a5642"), (3, "46382b")):       # (the broken wood round the edge of it)
        less = inn.copy()
        for _ in range(step):
            less = less & np.roll(less, 1, 0) & np.roll(less, -1, 0) & np.roll(less, 1, 1) & np.roll(less, -1, 1)
        more = inn.copy()
        for _ in range(step - 1):
            more = more & np.roll(more, 1, 0) & np.roll(more, -1, 0) & np.roll(more, 1, 1) & np.roll(more, -1, 1)
        p.rgb[more & ~less] = hexs(ink)[0]
    fall = np.random.RandomState(12)
    for _ in range(90):
        x, y = int(fall.uniform(x0 + 6, x1 - 6)), int(fall.uniform(mid + 6, bot - 8))
        p.rgb[y, x:x + 2] = hexs("5b3823 84552f 6a6a31 4f5227")[fall.randint(4)]
    return q, p, (210, f)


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
    return q, (32, 50)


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
    over, inside, foot = log()
    keep('log_great', over, foot, solid=[[-146, -24, 146, 16], [-146, -144, 146, -104]])
    keep('log_great_in', inside, foot, flat=True)
    keep('mush_great', *big_mushroom(True))
    keep('mush_great_bare', *big_mushroom(False))
    json.dump(book, open(f'{OUT}/more.json', 'w'), indent=1)
    print({n: b['foot'] for n, b in book.items()})


main()
