#!/usr/bin/env python3
"""Echo Gorge's STAND-IN pictures (Claude's, 23 December 2026; PixelLab is back on 3 January 2027).

Everything here is made to be drawn again properly: it is on the Bible's "needs proper art" list.
  - the keepers' great bell in its frame of cut stone, the four signs carved on its beam, and each sign lit;
  - the four bells along the walls: a timber post with an arm, a bell of one of four sizes, and a stone at its foot with
    that bell's sign;
  - each bell hanging still and swung to either side (turned from the one drawing, nearest pixel);
  - the sealed alcove's stone, shut and open.
The keeper stone, the moss, the timber and the ink are make_watchpost.py's colours, read off the approved waystone.

Writes art/gorge/gorge.png and gorge.json: {"pieces": {name: {"box": [x, y, w, h], "foot": [x, y]}}, "great": {"hang",
"signs"}, "post": {"hang", "sign"}}; a bell's "foot" is where it hangs from. Run it from the repo's top, then Godot's
--import, then tools/shrink_png.py art/gorge.
    python3 tools/new_art/make_gorge.py [--preview FILE]
"""
import json, math, os, sys
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
from make_watchpost import h2, STONE, MOSS, WOOD, IRON, INK, outline  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "..", "art", "gorge"))
JOINT = (24, 27, 33)
# old bronze, dark to light, and the green it has weathered to
BRONZE = [(37, 27, 20), (61, 44, 27), (89, 65, 36), (119, 90, 47), (149, 117, 62), (182, 149, 86), (212, 184, 122)]
GREEN = [(34, 52, 45), (52, 80, 68), (76, 110, 93), (104, 139, 117)]
LIT = [(150, 98, 40), (214, 160, 78), (248, 216, 140)]
# The keepers' four signs, nine pixels square: a hill, the moon, water, a pine.
SIGNS = {
    "hill": ["....#....", "...#.#...", "..#...#..", ".#.....#.", "#...#...#", "...#.#...", "..#...#..", ".#.....#.", "#########"],
    "moon": ["...####..", "..##.....", ".##......", ".##......", ".##......", ".##......", ".###....#", "..######.", "...####.."],
    "water": [".........", ".##...##.", "#..#.#..#", "....#....", ".........", ".##...##.", "#..#.#..#", "....#....", "........."],
    "pine": ["....#....", "...###...", "..#.#.#..", "....#....", "..#####..", ".#..#..#.", "....#....", "....#....", "...###..."],
}
ORDER = ["hill", "moon", "water", "pine"]


def tone(ramp, k):
    return ramp[max(0, min(len(ramp) - 1, int(k)))]


def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def sign(im, name, x, y, lit=False):
    """A sign cut into stone: the cut dark with a lighter lower lip; lit, the cut glows."""
    px = im.load()
    rows = SIGNS[name]
    for j, r in enumerate(rows):
        for i, c in enumerate(r):
            if c != "#":
                continue
            if lit:
                px[x + i, y + j] = LIT[2 if h2(i, j, 4) > 0.45 else 1] + (255,)
            else:
                px[x + i, y + j] = JOINT + (255,)
                if j + 1 >= len(rows) or rows[j + 1][i] != "#":
                    if px[x + i, y + j + 1][3]:
                        px[x + i, y + j + 1] = STONE[5] + (255,)


def glow(name):
    """A lit sign by itself, laid over the carved one: the cut lit, and a one-pixel ember round it."""
    im = new(11, 11)
    px = im.load()
    rows = SIGNS[name]
    on = {(i, j) for j, r in enumerate(rows) for i, c in enumerate(r) if c == "#"}
    for i in range(-1, 10):
        for j in range(-1, 10):
            if (i, j) in on:
                px[i + 1, j + 1] = LIT[2 if h2(i, j, 4) > 0.35 else 1] + (255,)
            elif any((i + a, j + b) in on for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[i + 1, j + 1] = LIT[0] + (150,)
    return im, (0, 0)


def bell(w, h, seed):
    """A bell hanging from its loop, w wide at the lip and h high: seen a little from above, lit from the upper left."""
    W, H = w + 6, h + 8
    im = new(W, H)
    px = im.load()
    cx = W / 2.0 - 0.5
    top = 5
    for y in range(h):
        t = y / (h - 1.0)
        # shoulder, a long waist, and the lip flaring out
        if t < 0.22:
            r = 0.52 * math.sqrt(max(0.0, 1.0 - ((0.22 - t) / 0.22) ** 2)) + 0.06
        else:
            r = 0.58 + 0.10 * (t - 0.22) + 0.34 * max(0.0, (t - 0.55) / 0.45) ** 2.2
        r = min(r, 1.0) * w / 2.0
        for x in range(W):
            dx = x - cx
            if abs(dx) > r:
                continue
            nx = dx / max(r, 1.0)
            # (the bands follow the bell's roundness: lower in the middle, as seen from above)
            sag = 2.2 * math.sqrt(max(0.0, 1.0 - nx * nx)) * w / 40.0
            yy = y - sag
            tt = yy / (h - 1.0)
            k = 4.3 - 2.9 * (nx + 0.38) ** 2 - (0.5 if t > 0.8 else 0.0) + (0.8 if t < 0.16 else 0.0)
            if nx > 0.86:
                k += 0.7                                   # (light come round the far edge)
            band = None
            for at in (0.30, 0.36, 0.80, 0.95):
                if abs(yy - at * (h - 1)) < 0.6:
                    band = at
            if band is not None:
                k -= 1.5
            elif any(abs(yy + 1 - at * (h - 1)) < 0.6 for at in (0.30, 0.80)):
                k += 0.9
            n = h2(x, y, seed, 7)
            k += 0.5 if n > 0.90 else (-0.6 if n < 0.08 else 0.0)
            col = tone(BRONZE, k)
            # verdigris in streaks from the bands and in the shade
            g = h2(x // 2, seed, 9) * 0.55 + h2(x, y // 3, seed, 10) * 0.45
            wet = 0.58 - 0.07 * max(0.0, nx) - (0.14 if 0.36 < tt < 0.62 or tt > 0.8 else 0.0)
            if g > wet:
                col = tone(GREEN, k - 1.4)
            px[x, top + y] = col + (255,)
    # the lip's underside, a dark line that curves
    d = ImageDraw.Draw(im)
    # crown: the loop it hangs by
    m = int(round(cx))
    d.rectangle((m - 2, 1, m + 2, 5), fill=BRONZE[2]); d.line((m - 2, 1, m + 2, 1), fill=BRONZE[5]); d.point((m, 3), fill=INK); d.point((m, 2), fill=INK)
    # the clapper, just seen below the lip
    d.rectangle((m - 1, top + h, m + 1, top + h + 1), fill=IRON[1])
    return outline(im), (m, 2)


def swung(im, foot, deg):
    """The same bell swung about its loop (nearest pixel, as the held weapons are turned)."""
    if deg == 0:
        return im, foot
    W, H = im.size
    pad = int(H * math.sin(math.radians(abs(deg)))) + 3
    out = new(W + pad * 2, H + 4)
    src, dst = im.load(), out.load()
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    fx, fy = foot[0] + pad, foot[1] + 1
    for y in range(out.height):
        for x in range(out.width):
            dx, dy = x - fx, y - fy
            sx = int(math.floor(dx * c + dy * s + foot[0] + 0.5))
            sy = int(math.floor(-dx * s + dy * c + foot[1] + 0.5))
            if 0 <= sx < W and 0 <= sy < H:
                dst[x, y] = src[sx, sy]
    return out, (fx, fy)


def stone_block(im, x, y, w, h, seed, topped=0, rev=False):
    """A cut stone: its top (`topped` pixels of it, lighter) and its face. `rev`: lit from the other side (for a
    picture that is turned over afterwards)."""
    px = im.load()
    base = 2.3 + h2(seed, w, 2) * 1.1
    for j in range(h):
        for i in range(w):
            t = base + (1.7 if j < topped else 0.0)
            if i == (w - 1 if rev else 0) or j == 0 or j == topped:
                t += 1.0
            if i == (0 if rev else w - 1) or j == h - 2:
                t -= 1.0
            n = h2(x + i, y + j, seed, 21)
            t += 1.0 if n < 0.06 else (-1.0 if n > 0.92 else 0.0)
            col = JOINT if j == h - 1 else tone(STONE, t)
            px[x + i, y + j] = col + (255,)


def moss(im, spots, seed):
    px = im.load()
    for x0, y0, w, h in spots:
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                if 0 <= x < im.width and 0 <= y < im.height and px[x, y][3] and h2(x // 2, y // 2, seed) > 0.42:
                    px[x, y] = MOSS[2 if h2(x, y, seed, 3) > 0.8 else (1 if h2(x, y, seed, 4) > 0.4 else 0)] + (255,)


def ragged_foot(im, seed):
    """The bottom row broken by small notches of ground."""
    px = im.load()
    W, H = im.size
    for x in range(W):
        low = next((y for y in range(H - 1, -1, -1) if px[x, y][3]), -1)
        if low > H - 8 and h2(x // 2, seed, 61) > 0.5:
            for k in range(1 + int(h2(x, seed, 62) * 3)):
                px[x, low - k] = (0, 0, 0, 0)


def no_sole(im):
    """No dark line under what stands in the grass: the outline's own lowest pixels are taken off, column by column."""
    px = im.load()
    W, H = im.size
    for x in range(W):
        low = next((y for y in range(H - 1, -1, -1) if px[x, y][3]), -1)
        while low > H - 12 and px[x, low][:3] == tuple(INK[:3]):
            px[x, low] = (0, 0, 0, 0)
            low -= 1
    return im


def great():
    """The great bell's frame: two pillars of cut stone and a beam across with the four signs. The bell hangs from the
    middle of the beam's underside."""
    W, H = 98, 104
    im = new(W, H)
    # (the far side of the frame, in shade, seen under the beam)
    d = ImageDraw.Draw(im)
    for side, x in enumerate((6, 76)):
        y = 24
        for k, h in enumerate((13, 12, 14, 12, 13, 13)):
            stone_block(im, x + (0 if k % 2 else -1), y, 16 + (0 if k % 2 else 2), h, 31 + side * 17 + k)
            y += h
        stone_block(im, x - 4, y - 7, 24, 9, 71 + side, 3)       # its footing
    stone_block(im, 1, 5, 32, 20, 5, 6)
    stone_block(im, 33, 4, 33, 21, 6, 6)
    stone_block(im, 66, 6, 31, 19, 7, 6)
    d = ImageDraw.Draw(im)
    d.line((32, 11, 32, 24), fill=JOINT); d.line((65, 11, 65, 24), fill=JOINT)
    d.line((1, 25, 96, 25), fill=INK)
    for k, name in enumerate(ORDER):
        sign(im, name, 12 + 21 * k, 13)
    # an iron strap the bell hangs by
    d.rectangle((45, 22, 53, 29), fill=IRON[1]); d.line((45, 22, 53, 22), fill=IRON[2]); d.line((45, 29, 53, 29), fill=INK)
    d.point((49, 26), fill=IRON[3])
    moss(im, [(2, 4, 10, 4), (60, 4, 16, 3), (4, 86, 14, 12), (78, 90, 18, 8), (88, 6, 8, 5), (30, 5, 8, 3)], 12)
    ragged_foot(im, 9)
    return no_sole(outline(im)), (49, 100)


GREAT_HANG = (49, 29)
GREAT_SIGNS = [[11 + 21 * k, 12] for k in range(4)]


def post(right=False):
    """A bell's post on the left (its arm to the right): old timber, wedged with stones, and the sign stone at its foot.
    `right`: the other way round, still lit from the upper left."""
    W, H = 50, 76
    im = new(W, H)
    px = im.load()
    d = ImageDraw.Draw(im)
    # the post
    for y in range(6, 71):
        for x in range(7, 16):
            i = x - 7
            t = [3, 5, 4, 4, 3, 3, 2, 1, 1][8 - i if right else i]
            if h2(x, y // 6, 5) > 0.86:
                t -= 1
            if y < 9:
                t = 5 if i < 7 else 4                       # (its sawn top)
            px[x, y] = tone(WOOD, t) + (255,)
    # the arm, with a brace under it
    for x in range(12, 42):
        for j in range(7):
            t = [5, 4, 3, 3, 2, 2, 1][j]
            if h2(x // 5, j, 8) > 0.88:
                t -= 1
            px[x, 12 + j] = tone(WOOD, t) + (255,)
    for k in range(12):
        for j in range(4):
            px[16 + k, 30 - k + j] = tone(WOOD, [4, 3, 2, 0][j]) + (255,)
    d.rectangle((7, 11, 15, 13), fill=IRON[1]); d.line((7, 11, 15, 11), fill=IRON[2]); d.point((9, 12), fill=IRON[3]); d.point((13, 12), fill=IRON[3])
    d.rectangle((31, 17, 35, 21), fill=IRON[1]); d.line((31, 17, 35, 17), fill=IRON[2])
    # stones wedging the foot, and the sign stone leaning before it
    stone_block(im, 1, 62, 9, 10, 41, 3, right)
    stone_block(im, 10, 55, 19, 18, 45, 4, right)
    moss(im, [(1, 62, 5, 4), (24, 56, 5, 3), (10, 68, 6, 5)], 23)
    im = no_sole(outline(im))
    if right:
        return im.transpose(Image.FLIP_LEFT_RIGHT), (W - 1 - 12, 72)
    return im, (12, 72)


POST_HANG = (33, 21)
POST_SIGN = (15, 61)

SMALL = [(15, 15), (18, 18), (21, 21), (24, 25)]      # each bell's lip and height, the highest note first


def slab(opened):
    """The sealed alcove: cut jambs and a lintel in the rock's face, and one great stone in it with a bell cut in it.
    Open, only the frame, and you see in."""
    W, H = 50, 66
    im = new(W, H)
    d = ImageDraw.Draw(im)
    for side, x in enumerate((1, 40)):
        y = 17
        for k, h in enumerate((12, 11, 13, 11)):
            stone_block(im, x, y, 9, h, 81 + side * 9 + k)
            y += h
    stone_block(im, 0, 3, 17, 14, 91, 4); stone_block(im, 17, 2, 17, 15, 92, 4); stone_block(im, 34, 3, 16, 14, 93, 4)
    d.line((0, 17, 49, 17), fill=INK)
    if not opened:
        stone_block(im, 10, 18, 30, 45, 97)
        px = im.load()
        d.rectangle((10, 18, 39, 20), fill=(20, 20, 26))
        d.line((10, 18, 10, 62), fill=(20, 20, 26)); d.line((39, 18, 39, 62), fill=(20, 20, 26))
        # the bell cut in it
        cut = [(24, 27, 25, 27), (22, 28, 27, 28), (21, 29, 21, 31), (28, 29, 28, 31), (20, 32, 20, 38), (29, 32, 29, 38), (19, 39, 19, 41), (30, 39, 30, 41), (18, 42, 18, 43),
               (31, 42, 31, 43), (17, 44, 32, 44), (24, 46, 25, 47), (20, 36, 29, 36)]
        for a in cut:
            d.line(a, fill=JOINT)
        for a in [(17, 45, 23, 45), (26, 45, 32, 45), (21, 37, 28, 37)]:
            d.line(a, fill=STONE[5])
        for x, y in [(14, 24), (15, 25), (15, 26), (16, 27), (16, 28), (15, 29), (35, 50), (34, 51), (34, 52), (33, 53), (33, 54), (34, 55), (33, 56)]:
            px[x, y] = JOINT + (255,)
    else:
        d.rectangle((10, 18, 12, 58), fill=STONE[1]); d.line((12, 18, 12, 58), fill=STONE[3]); d.line((13, 18, 13, 58), fill=INK)
    moss(im, [(0, 14, 9, 4), (38, 3, 11, 3), (1, 54, 8, 10), (36, 56, 13, 8), (12, 56, 12, 6)], 37)
    ragged_foot(im, 15)
    return outline(im), (25, 63)


def main():
    pieces = {"great": great(), "slab": slab(False), "slab_open": slab(True), "post": post(), "post_r": post(True)}
    for name in ORDER:
        pieces["lit_" + name] = glow(name)
    for name in ORDER:                # each post's stone with its sign cut in it: laid over the post
        for which, x0 in (("sign_", POST_SIGN[0]), ("sign_r_", 50 - POST_SIGN[0] - 9)):
            big = pieces["post_r" if which == "sign_r_" else "post"][0].copy()
            sign(big, name, x0, POST_SIGN[1])
            pieces[which + name] = (big.crop((x0, POST_SIGN[1], x0 + 9, POST_SIGN[1] + 10)), (0, 0))
    b = bell(46, 48, 3)
    for n, deg in enumerate((-8, -4, 0, 4, 8)):
        pieces["great_bell_%d" % n] = swung(b[0], b[1], deg)
    for k, (w, h) in enumerate(SMALL):
        b = bell(w, h, 11 + k)
        for n, deg in enumerate((-22, -11, 0, 11, 22)):
            pieces["bell_%d_%d" % (k, n)] = swung(b[0], b[1], deg)
    wide = 512
    x = y = 1
    row = 0
    places = {}
    for name, (im, foot) in sorted(pieces.items(), key=lambda e: (-e[1][0].height, e[0])):
        if x + im.width + 1 > wide:
            x, y, row = 1, y + row + 1, 0
        places[name] = (x, y, im, foot)
        x += im.width + 1
        row = max(row, im.height)
    sheet = new(wide, y + row + 1)
    book = {"px": 1, "pieces": {}, "order": ORDER, "great": {"hang": GREAT_HANG, "signs": GREAT_SIGNS}, "post": {"hang": POST_HANG, "sign": POST_SIGN},
            "post_r": {"hang": [49 - POST_HANG[0], POST_HANG[1]], "sign": [50 - POST_SIGN[0] - 9, POST_SIGN[1]]}}
    for name in sorted(places):
        x, y, im, foot = places[name]
        sheet.paste(im, (x, y))
        book["pieces"][name] = {"box": [x, y, im.width, im.height], "foot": list(foot)}
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, "gorge.png"))
    with open(os.path.join(OUT, "gorge.json"), "w") as f:
        json.dump(book, f, indent=1)
        f.write("\n")
    if "--preview" in sys.argv:
        pv = Image.new("RGBA", (470, 120), (86, 104, 52, 255))

        def lay(name, x, y):
            im, foot = pieces[name]
            pv.alpha_composite(im, (x - foot[0], y - foot[1]))
        lay("great", 60, 110); lay("great_bell_2", 60 - 49 + GREAT_HANG[0], 110 - 100 + GREAT_HANG[1])
        im, foot = pieces["lit_moon"]
        pv.alpha_composite(im, (60 - 49 + GREAT_SIGNS[1][0], 110 - 100 + GREAT_SIGNS[1][1]))
        for k in range(4):
            fx = 130 + k * 55
            if k == 3:
                lay("post_r", fx + 25, 110); lay("bell_3_2", fx + 25 - 37 + 16, 110 - 72 + POST_HANG[1])
                pv.alpha_composite(pieces["sign_r_pine"][0], (fx + 25 - 37 + 26, 110 - 72 + POST_SIGN[1]))
                continue
            lay("post", fx, 110)
            lay("bell_%d_%d" % (k, 3 if k == 1 else 2), fx - 12 + POST_HANG[0], 110 - 72 + POST_HANG[1])
            pv.alpha_composite(pieces["sign_" + ORDER[k]][0], (fx - 12 + POST_SIGN[0], 110 - 72 + POST_SIGN[1]))
        lay("slab", 370, 110); lay("slab_open", 435, 110)
        pv.resize((1410, 360), Image.NEAREST).convert("RGB").save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
