#!/usr/bin/env python3
"""The Old Quarry's STAND-IN pictures (Claude's, 22 December 2026; PixelLab is back on 3 January 2027).

Everything here is made to be drawn again properly: it is on the Bible's "needs proper art" list.
Made from APPROVED pieces where there is one, never changing them:
  - the rockfall is the world look's own approved boulders (art/highlands/painted/objects.png), piled, at their own
    size (one of their pixels to one of the new look's); the cracks and the chips are drawn here;
  - the blasting keg is the Roost camp's approved barrel (art/folk/new/folk.png) made smaller, in its own colours,
    with a fuse and a red goblin daub drawn here;
  - the hut's timbers, the foreman's hook and the key are drawn here in the barrel's wood colours.

Writes art/quarry/quarry.png and quarry.json: {"px": 1 (one picture pixel to one of the new look's), "pieces":
{name: {"box": [x, y, w, h], "foot": [x, y]}}}. Run it from the repo's top, then Godot's --import.
    python3 tools/new_art/make_quarry.py [--preview DIR]
"""
import json, os, random, sys
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "art", "quarry")

INK = (5, 2, 1, 255)                 # the approved pieces' outline
WOOD = [(31, 26, 24), (45, 41, 37), (73, 62, 46), (85, 73, 58), (94, 81, 64), (118, 103, 82)]
IRON = [(36, 34, 25), (69, 62, 54), (94, 86, 77), (172, 163, 147)]
RED = [(92, 26, 20), (148, 38, 26), (196, 62, 38)]      # the goblins' daub
CORD = [(120, 104, 78), (172, 163, 147)]
BRASS = [(108, 78, 30), (176, 136, 52), (228, 196, 104)]
CRACK = (9, 8, 12, 255)
CRACK_LIT = (150, 158, 160, 255)
TILE = 40


def approved_boulders():
    sheet = Image.open(os.path.join(ROOT, "art", "highlands", "painted", "objects.png")).convert("RGBA")
    book = json.load(open(os.path.join(ROOT, "art", "highlands", "painted", "painted.json")))["objects"]
    out = {}
    for name in ["boulder", "boulder_b", "boulder_c"]:
        x, y, w, h = book[name]["rect"]
        out[name] = sheet.crop((x, y, x + w, y + h))
    return out


def put(canvas, piece, cx, foot_y, flip=False):
    """A piece with the middle of its bottom edge at (cx, foot_y)."""
    if flip:
        piece = piece.transpose(Image.FLIP_LEFT_RIGHT)
    canvas.alpha_composite(piece, (int(cx - piece.width // 2), int(foot_y - piece.height + 1)))


def crack(d, pts, rnd, lit=True, wide=False):
    """A jagged dark line through the points, with a pale edge on its lower right (light from the upper left).
    `wide`: a crack that has opened, two pixels of dark."""
    path = [pts[0]]
    for a, b in zip(pts, pts[1:]):
        n = max(int(max(abs(b[0] - a[0]), abs(b[1] - a[1])) / 4), 1)
        for i in range(1, n + 1):
            t = i / n
            path.append((round(a[0] + (b[0] - a[0]) * t + rnd.choice([-1, 0, 0, 1])), round(a[1] + (b[1] - a[1]) * t + rnd.choice([-1, 0, 1]))))
    if lit:
        d.line([(x + (2 if wide else 1), y + 1) for x, y in path], fill=CRACK_LIT, width=1)
    d.line(path, fill=CRACK, width=1)
    if wide:
        d.line([(x + 1, y) for x, y in path], fill=CRACK, width=1)
    return path


def rockfall():
    """Five frames of 104 x 108: whole, cracked, cracked through, and what is left once it is open (seen with the way
    going up or down the screen, and going across it). The ground it fills is the square (12, 24) to (92, 104)."""
    B = approved_boulders()
    W, H = 104, 108
    X0, Y0 = 12, 24

    def heap():
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        # The dark between the boulders, so no floor shows through the heap.
        d.rounded_rectangle((X0 + 3, Y0 + 6, X0 + 77, Y0 + 78), 9, fill=(9, 8, 12, 255))
        put(im, B["boulder"], X0 + 24, Y0 + 40)
        put(im, B["boulder_c"], X0 + 58, Y0 + 36, True)
        put(im, B["boulder_b"], X0 + 52, Y0 + 52, True)
        put(im, B["boulder_c"], X0 + 16, Y0 + 62)
        put(im, B["boulder"], X0 + 56, Y0 + 70, True)
        put(im, B["boulder_b"], X0 + 30, Y0 + 80)
        put(im, B["boulder_c"], X0 + 66, Y0 + 81)
        return im

    whole = heap()
    frames = [whole]
    rnd = random.Random(7)
    lines1 = [[(30, 30), (36, 44), (33, 58)], [(70, 60), (62, 72), (66, 86)], [(42, 78), (50, 90), (46, 100)]]
    lines2 = [[(22, 44), (30, 52), (26, 66)], [(58, 28), (64, 42), (74, 50)], [(80, 70), (72, 82), (78, 98)], [(36, 44), (46, 50), (52, 62), (62, 72)],
        [(20, 80), (30, 92), (28, 102)], [(50, 90), (58, 96), (60, 104)]]
    for stage in (1, 2):
        im = whole.copy()
        mask = whole.getchannel("A")
        d = ImageDraw.Draw(im)
        for pts in lines1:
            crack(d, pts, rnd, wide=stage == 2)       # (the first blast's cracks have opened by the second)
        for pts in (lines2 if stage == 2 else []):
            crack(d, pts, rnd)
        if stage == 2:
            # Chips gone from the edges (broken, cornered bites, not round ones), and fallen stone at the foot.
            for cx, cy, r in [(34, 31, 4), (86, 62, 4), (16, 74, 3), (60, 26, 3)]:
                d.polygon([(cx - r, cy - r + 1), (cx + r - 2, cy - r), (cx + r, cy - 1), (cx + 1, cy + 1), (cx + r - 1, cy + r), (cx - r + 1, cy + r - 1), (cx - 2, cy)], fill=(0, 0, 0, 0))
            for k in range(9):
                x = rnd.randrange(X0 + 2, X0 + 78); y = rnd.randrange(Y0 + 76, Y0 + 82)
                d.rectangle((x, y, x + rnd.choice([2, 3]), y + 1), fill=rnd.choice([(96, 104, 108, 255), (124, 134, 138, 255), (70, 78, 84, 255)]))
                d.point((x, y + 2), fill=INK)
        im.putalpha(Image.composite(im.getchannel("A"), Image.new("L", im.size, 0), mask))
        frames.append(im)
    # Open: broken stone lying along the rock either side of the way, small pieces of the boulders' own colours, each
    # with its top lit from the upper left, its front in shade and a dark outline, the nearer over the further.
    def lump(im, cx, foot, w, h, moss):
        """One broken stone, w wide and h high, its foot at (cx, foot)."""
        d = ImageDraw.Draw(im)
        x0, x1, y1, y0 = cx - w // 2, cx - w // 2 + w - 1, foot, foot - h + 1
        cut = rnd.randint(1, max(w // 4, 1)); cut2 = rnd.randint(1, max(w // 3, 1)); fold = y0 + max(h * 2 // 5, 2)
        d.polygon([(x0 + cut, y0), (x1 - cut2, y0), (x1, fold), (x1 - 1, y1), (x0 + 1, y1), (x0, fold + 1)], fill=(70, 78, 86, 255), outline=INK)
        d.polygon([(x0 + cut + 1, y0 + 1), (x1 - cut2 - 1, y0 + 1), (x1 - 2, fold), (x0 + 1, fold)], fill=(150, 160, 166, 255))
        d.line((x0 + cut + 1, y0 + 1, x1 - cut2 - 1, y0 + 1), fill=(190, 199, 203, 255))
        d.line((x0 + w // 2, fold + 1, x0 + w // 2 - 1, y1 - 1), fill=(48, 54, 62, 255))
        d.rectangle((x0 + 1, fold + 1, x0 + w // 2 - 2, y1 - 1), fill=(98, 107, 114, 255))
        if moss:
            d.line((x0 + cut + 1, y0 + 1, x0 + cut + max(w // 3, 2), y0 + 1), fill=(140, 134, 48, 255))
            d.line((x0 + cut, y0 + 2, x0 + cut + max(w // 4, 1), y0 + 2), fill=(108, 106, 40, 255))
    for across in (False, True):
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        if not across:
            # the way goes up or down the screen: rock to the left and right
            row = [(5, 14, 16, 13), (75, 17, 17, 14), (12, 24, 10, 8), (68, 29, 9, 7), (3, 34, 14, 12), (77, 42, 14, 12), (9, 46, 17, 14), (69, 52, 12, 9),
                (3, 60, 12, 10), (76, 64, 18, 15), (14, 66, 9, 7), (6, 78, 19, 16), (66, 73, 9, 7), (74, 79, 13, 10)]
        else:
            # the way goes across the screen: rock above (its face) and below
            row = [(6, 13, 15, 12), (22, 11, 18, 11), (38, 13, 12, 10), (54, 11, 17, 11), (72, 14, 15, 13), (30, 19, 9, 7), (64, 20, 9, 7),
                (8, 76, 17, 13), (25, 79, 14, 10), (42, 77, 18, 13), (60, 79, 12, 9), (74, 77, 14, 12), (34, 70, 8, 6), (54, 69, 9, 7)]
        for k, (x, foot_y, w, h) in enumerate(sorted(row, key=lambda r: r[1])):
            lump(im, X0 + x, Y0 + foot_y, w, h, k % 3 == 0)
        # stone scattered on the floor between them
        for k in range(26):
            x = rnd.randrange(X0 + 6, X0 + 74); y = rnd.randrange(Y0 + 8, Y0 + 76)
            if im.getpixel((x, y))[3] > 0:
                continue
            w = rnd.choice([1, 2, 2, 3])
            d.rectangle((x, y, x + w, y + 1), fill=rnd.choice([(96, 104, 108, 255), (124, 134, 138, 255), (70, 78, 84, 255)]))
            d.line((x, y + 2, x + w, y + 2), fill=(20, 18, 22, 255))
        frames.append(im)
    return frames, (W, H), (W // 2, Y0 + 80)


def keg():
    """The approved barrel, 0.62 of its size, snapped back to its own colours, outlined again; a bung, a fuse and the
    goblins' red daub. Frames: standing, and standing with the fuse lit shorter (the spark is drawn by the game)."""
    sheet = Image.open(os.path.join(ROOT, "art", "folk", "new", "folk.png")).convert("RGBA")
    barrel = sheet.crop((0, 1728, 41, 1728 + 56))
    pal = [c for c, n in sorted(((c, n) for n, c in barrel.getcolors(4096) if c[3] == 255), key=lambda t: -t[1])[:22]]
    w, h = 25, 34
    small = barrel.resize((w, h), Image.LANCZOS)
    body = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y in range(h):
        for x in range(w):
            r, g, b, a = small.getpixel((x, y))
            if a < 128:
                continue
            best = min(pal, key=lambda c: (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2)
            body.putpixel((x, y), best)
    # its outline again, one pixel
    a = body.getchannel("A")
    for y in range(h):
        for x in range(w):
            if a.getpixel((x, y)) == 0:
                continue
            edge = x == 0 or y == 0 or x == w - 1 or y == h - 1 or 0 in (a.getpixel((x - 1, y)), a.getpixel((x + 1, y)), a.getpixel((x, y - 1)), a.getpixel((x, y + 1)))
            if edge:
                body.putpixel((x, y), INK)
    frames = []
    for lit in (False, True):
        im = Image.new("RGBA", (w + 6, h + 8), (0, 0, 0, 0))
        im.alpha_composite(body, (3, 8))
        d = ImageDraw.Draw(im)
        # the red daub: a rough flame on the front staves
        for x, y in [(12, 26), (13, 25), (14, 24), (15, 23), (16, 24), (17, 25), (18, 26), (15, 25), (15, 26), (15, 27), (13, 27), (17, 27), (14, 28), (16, 28), (15, 29)]:
            im.putpixel((x, y), RED[1] + (255,))
        for x, y in [(15, 24), (14, 26), (16, 26)]:
            im.putpixel((x, y), RED[2] + (255,))
        for x, y in [(12, 27), (18, 27), (15, 30)]:
            im.putpixel((x, y), RED[0] + (255,))
        # the bung in the lid, and the fuse out of it
        d.rectangle((14, 10, 17, 11), fill=IRON[1] + (255,))
        d.point((14, 10), fill=IRON[2] + (255,))
        fuse = [(16, 9), (17, 8), (18, 7), (19, 6), (20, 5), (21, 5), (22, 4), (23, 3)]
        if lit:
            fuse = fuse[:5]
        for i, (x, y) in enumerate(fuse):
            im.putpixel((x, y), CORD[i % 2] + (255,))
            if im.getpixel((x, y + 1))[3] == 0:
                im.putpixel((x, y + 1), INK)
        frames.append(im)
    tip = [(26, 11), (23, 13)]         # where the spark sits, from the picture's corner
    return frames, (w + 6, h + 8), (15, h + 6), tip


def timbers():
    """The collapsed hut, against the rock's face: shut (a snapped lintel and planks out of the rock) and dug open
    (the two posts left standing). 52 x 56, foot in the middle of the bottom edge."""
    W, H = 52, 56
    frames = []
    rnd = random.Random(3)

    def plank(d, x0, y0, x1, y1, wide, tone):
        d.line((x0, y0, x1, y1), fill=INK, width=wide + 2)
        d.line((x0, y0, x1, y1), fill=WOOD[tone] + (255,), width=wide)
        d.line((x0, y0 - (wide // 2), x1, y1 - (wide // 2)), fill=WOOD[min(tone + 1, 5)] + (255,), width=1)

    for opened in (False, True):
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        if not opened:
            # two posts leaning in, a lintel snapped in the middle, planks fanned out of the rock, stone packed between
            d.rounded_rectangle((12, 18, 40, 53), 4, fill=(22, 20, 24, 255))
            for k in range(14):
                x = rnd.randrange(13, 38); y = rnd.randrange(22, 50)
                d.rectangle((x, y, x + rnd.choice([2, 3, 4]), y + rnd.choice([1, 2])), fill=rnd.choice([(70, 78, 84, 255), (96, 104, 108, 255), (52, 58, 64, 255)]))
            plank(d, 10, 54, 13, 14, 4, 3)
            plank(d, 42, 54, 38, 16, 4, 2)
            plank(d, 9, 15, 25, 20, 4, 4)
            plank(d, 27, 22, 43, 15, 4, 3)
            plank(d, 18, 52, 30, 30, 3, 2)
            plank(d, 24, 53, 36, 40, 3, 4)
            plank(d, 14, 44, 24, 47, 2, 3)
        else:
            plank(d, 8, 54, 9, 12, 4, 3)
            plank(d, 44, 54, 43, 14, 4, 2)
            plank(d, 7, 13, 18, 15, 4, 4)
            plank(d, 36, 16, 45, 13, 4, 3)
            plank(d, 3, 53, 12, 50, 2, 2)
            plank(d, 40, 52, 49, 54, 2, 4)
        # iron nails
        for x, y in ([(12, 20), (40, 21), (24, 20)] if not opened else [(9, 18), (43, 19)]):
            im.putpixel((x, y), IRON[3] + (255,))
        frames.append(im)
    return frames, (W, H), (W // 2, H - 2)


def hook():
    """The foreman's hook: a board on the rock with an iron hook, the cellar key on it or not. 20 x 22; its "foot" is
    the middle of the board's top edge (the game hangs it on the rock's face by that)."""
    W, H = 20, 22
    frames = []
    for has_key in (True, False):
        im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        d.rectangle((1, 1, 18, 7), fill=INK)
        d.rectangle((2, 2, 17, 6), fill=WOOD[3] + (255,))
        d.line((2, 2, 17, 2), fill=WOOD[5] + (255,))
        d.line((2, 6, 17, 6), fill=WOOD[1] + (255,))
        d.point((3, 4), fill=IRON[3] + (255,)); d.point((16, 4), fill=IRON[3] + (255,))
        # the hook
        for x, y in [(10, 5), (10, 6), (10, 7), (10, 8), (10, 9), (9, 10), (8, 10), (7, 9)]:
            im.putpixel((x, y), IRON[2] + (255,))
        for x, y in [(11, 6), (11, 7), (11, 8), (11, 9), (10, 10), (9, 11), (8, 11)]:
            im.putpixel((x, y), INK)
        if has_key:
            # the key: a ring on the hook, the shank down, two teeth
            ring = [(8, 9), (9, 9), (7, 10), (10, 10), (7, 11), (10, 11), (8, 12), (9, 12)]
            for x, y in ring:
                im.putpixel((x, y), BRASS[1] + (255,))
            im.putpixel((8, 9), BRASS[2] + (255,))
            for y in range(13, 20):
                im.putpixel((8, y), BRASS[1] + (255,)); im.putpixel((9, y), BRASS[0] + (255,))
            for x, y in [(10, 17), (11, 17), (10, 19), (11, 19)]:
                im.putpixel((x, y), BRASS[2] + (255,))
            # its outline
            a = im.getchannel("A")
            for y in range(8, H):
                for x in range(5, 14):
                    if a.getpixel((x, y)) == 0 and any(0 <= x + dx < W and 0 <= y + dy < H and im.getpixel((x + dx, y + dy))[:3] in BRASS for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                        im.putpixel((x, y), INK)
        frames.append(im)
    return frames, (W, H), (W // 2, 1)


def main():
    os.makedirs(OUT, exist_ok=True)
    sets = []
    f, size, foot = rockfall()
    # What is left once open is drawn as two halves, each sorted by its own foot, so you walk between them: `split`
    # is the row where the further half ends and `back_foot` the row its foot is on.
    halves = {"rockfall_open": {"split": 72, "back_foot": 72}, "rockfall_open_across": {"split": 64, "back_foot": 46}}
    for name, im in zip(["rockfall_0", "rockfall_1", "rockfall_2", "rockfall_open", "rockfall_open_across"], f):
        sets.append((name, im, foot, halves.get(name, {})))
    f, size, foot, tip = keg()
    sets.append(("keg", f[0], foot, {"spark": tip[0]}))
    sets.append(("keg_lit", f[1], foot, {"spark": tip[1]}))
    f, size, foot = timbers()
    sets.append(("hut_shut", f[0], foot, {}))
    sets.append(("hut_open", f[1], foot, {}))
    f, size, foot = hook()
    sets.append(("hook_key", f[0], foot, {}))
    sets.append(("hook", f[1], foot, {}))
    W = sum(im.width + 1 for _, im, _, _ in sets) + 1
    H = max(im.height for _, im, _, _ in sets) + 2
    sheet = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    book = {"note": "STAND-IN pictures made by tools/new_art/make_quarry.py (Claude's). One picture pixel to one of the new look's.", "px": 1, "pieces": {}}
    x = 1
    for name, im, foot, more in sets:
        sheet.alpha_composite(im, (x, 1))
        entry = {"box": [x, 1, im.width, im.height], "foot": list(foot)}
        entry.update(more)
        book["pieces"][name] = entry
        x += im.width + 1
    sheet.save(os.path.join(OUT, "quarry.png"))
    json.dump(book, open(os.path.join(OUT, "quarry.json"), "w"), indent=1)
    if "--preview" in sys.argv:
        to = sys.argv[sys.argv.index("--preview") + 1]
        os.makedirs(to, exist_ok=True)
        bg = Image.new("RGBA", sheet.size, (86, 84, 80, 255))
        bg.alpha_composite(sheet)
        bg.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(os.path.join(to, "quarry_sheet.png"))
    print("wrote", os.path.join(OUT, "quarry.png"), sheet.size, len(sets), "pieces")


if __name__ == "__main__":
    main()
