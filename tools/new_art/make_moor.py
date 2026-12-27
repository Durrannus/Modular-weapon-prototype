#!/usr/bin/env python3
"""The moor's last old pictures, painted (Claude's, 23 December 2026): fallen stone ("rubble"), gnawed bones and the
goblins' barrel, which until now were the 16 px kit's pictures made big, teal heaps on a strip of old yellow grass.

  - rubble_a, rubble_b, rubble_c: a few loose stones each, STAND-INS put together from the three approved boulders made
    small (a block of pixels at a time, the approved pictures are never changed);
  - bones_a, bones_b, bones_c: a gnawed long bone, a skull, a rib or two: STAND-INS drawn by code (make_den.py's bones,
    without the tunnel's dust);
  - big_ribs, big_skull: what is left of something big, and an antlered skull, along the way to the Hound Den: STAND-INS
    drawn by code (the Den's own ribs and stag's skull, make_den.py, without its dust; the skull drawn bigger);
  - each with its snowy picture "<piece>_snow" (the same size and foot, snow lying on what faces up);
  - scrap_a, scrap_b, scrap_c: the scrap heaps before the Scrapyard's gate, STAND-INS piled up from the eight approved
    lumps of falling scrap (art/scrapyard/new/chunk_*.png, each as it is);
  - post: the keepers' marker post, a STAND-IN: an approved standing stone made small;
  - signpost_w, signpost_e, signpost_b: an old signpost where the main ways part (version 168), its boards pointing west,
    east or both ways: STAND-INS drawn by code;
  - shard_0 to shard_3: the Fault's crystals (art/fault/fault.png, make_fault.py's stand-ins, copied as they are), two
    small and two tall, which stand along the way to it (version 168);
  - barrel: the approved barrel of the Roost's camp (art/folk/new/folk.png), copied as it is.

They go on the painted objects' sheet (art/highlands/painted/objects.png and painted.json), after what cut_world.py put
there. Run it after cut_world.py, from the repo's top; running it again changes nothing. Then tools/shrink_png.py and
Godot's --import.
    python3 tools/new_art/make_moor.py [--preview DIR]
"""
import json, os, random, sys
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
from make_den import BONE, long_bone, outlined, rib_cage, small

ROOT = os.path.dirname(os.path.dirname(HERE))
PAINTED = os.path.join(ROOT, "art", "highlands", "painted")
INK = (30, 31, 38, 255)
INK_BONE = (62, 52, 46, 255)
DARK = (38, 40, 56)                                      # the shade under a big bone: it must read on snow and on grass
SNOW = [(232, 238, 246, 255), (201, 211, 226, 255)]
# Each heap: [which boulder, how big, where its foot stands (x, y), turned over], the farthest first.
HEAPS = {
    "rubble_a": [("boulder_c", 0.40, 24, 13, False), ("boulder", 0.32, 43, 16, True), ("boulder_b", 0.36, 13, 20, False),
                 ("boulder", 0.22, 33, 24, False), ("boulder_c", 0.18, 53, 24, True)],
    "rubble_b": [("boulder_b", 0.44, 38, 14, True), ("boulder_c", 0.24, 13, 15, True), ("boulder", 0.26, 24, 21, False),
                 ("boulder_b", 0.22, 50, 22, False)],
    "rubble_c": [("boulder", 0.40, 17, 18, True), ("boulder_c", 0.28, 38, 15, False), ("boulder_b", 0.24, 34, 24, True)],
}

# Each scrap heap: rows of lumps, the farthest and highest first: [which lump, x of its middle, y of its bottom, turned over].
SCRAP = {
    "scrap_a": [(7, 62, 32, False), (6, 88, 36, True), (3, 38, 42, False), (5, 70, 50, False), (1, 104, 52, True), (2, 20, 58, False),
                (8, 48, 62, True), (4, 78, 66, False), (7, 118, 66, True), (6, 26, 72, False), (3, 98, 74, True), (8, 60, 74, False)],
    "scrap_b": [(5, 52, 34, True), (4, 76, 40, False), (2, 30, 46, True), (6, 56, 52, False), (3, 86, 58, True), (1, 20, 60, False),
                (7, 42, 66, True), (8, 70, 68, False), (4, 96, 68, False)],
    "scrap_c": [(6, 44, 34, False), (8, 24, 44, True), (7, 60, 46, False), (1, 40, 54, False), (5, 72, 60, True), (3, 20, 60, False), (2, 52, 64, False)],
}


def blank(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


SIGNPOSTS = {"signpost_w": [(8, -1, 23), (20, -1, 20)], "signpost_e": [(8, 1, 23), (20, 1, 20)], "signpost_b": [(8, -1, 23), (20, 1, 22)]}


def cropped(im):
    return im.crop(im.getbbox())


def heap(boulders, stones, seed):
    rnd = random.Random(seed)
    im = blank(66, 32)
    for name, share, x, y, flip in stones:
        s = outlined(small(boulders[name], share), INK)
        s = cropped(s)
        if flip:
            s = s.transpose(Image.FLIP_LEFT_RIGHT)
        im.alpha_composite(s, (max(x - s.width // 2, 0), max(y - s.height + 2, 0)))
    d = ImageDraw.Draw(im)
    for _ in range(5):                                   # chips broken off them: two lit pixels over a dark one
        x, y = rnd.randint(4, 58), rnd.randint(18, 26)
        if im.getpixel((x, y))[3] or im.getpixel((x + 1, y))[3]:
            continue
        d.line((x, y, x + 1, y), fill=(150, 150, 156, 255))
        d.line((x, y + 1, x + 2, y + 1), fill=(74, 76, 84, 255))
    return cropped(im)


def scrap(lumps):
    im = blank(150, 84)
    for k, x, y, flip in lumps:
        c = Image.open(os.path.join(ROOT, "art", "scrapyard", "new", "chunk_%d.png" % k)).convert("RGBA")
        if flip:
            c = c.transpose(Image.FLIP_LEFT_RIGHT)
        im.alpha_composite(c, (max(x - c.width // 2, 0), max(y - c.height, 0)))
    return cropped(im)


def bones(which):
    im = blank(24, 13)
    d = ImageDraw.Draw(im)
    if which == 0:
        long_bone(d, 3, 8, 13, 4)
        long_bone(d, 16, 9, 20, 7)
    elif which == 1:                                     # a skull of something that was hunted, and a rib by it
        d.ellipse((4, 2, 11, 8), fill=BONE[1])
        d.arc((4, 2, 11, 8), 180, 300, fill=BONE[0])
        d.rectangle((10, 5, 15, 8), fill=BONE[1])
        d.line((9, 9, 15, 9), fill=BONE[3])
        for p in ((8, 5), (9, 5), (9, 6), (14, 6)):
            d.point(p, fill=INK_BONE)
        d.arc((17, 5, 22, 11), 180, 320, fill=BONE[2])
    else:                                                # ribs standing out of the ground, and a long bone before them
        for x in (5, 9, 13):
            d.arc((x, 1, x + 7, 13), 180, 275, fill=BONE[1])
            d.point((x + 3, 1), fill=BONE[0])
        long_bone(d, 7, 10, 18, 9)
    return cropped(outlined(im, INK_BONE))


def shade(im, box, seed):
    """Shade lying under a thing, heaviest in the middle, its edge uneven: no clean oval."""
    rnd = random.Random(seed)
    x0, y0, x1, y1 = box
    px = im.load()
    off = 0.0
    for y in range(max(y0, 0), min(y1, im.height)):
        off = min(max(off + rnd.uniform(-0.12, 0.12), -0.18), 0.18)
        for x in range(max(x0, 0), min(x1, im.width)):
            u, v = (x + 0.5 - (x0 + x1) / 2) / ((x1 - x0) / 2), (y + 0.5 - (y0 + y1) / 2) / ((y1 - y0) / 2)
            r = (u * u + v * v) ** 0.5 + off + rnd.uniform(-0.05, 0.05)
            if r < 1.0:
                px[x, y] = DARK + (190 if r < 0.55 else (130 if r < 0.8 else 70),)


def big_ribs():
    """The Den's ribs as they stand out of the ground, the dark under them drawn in, so they read on snow too."""
    im = rib_cage()
    out = blank(im.width + 2, im.height + 3)
    shade(out, (3, 15, im.width - 3, im.height + 1), 81)
    out.alpha_composite(im, (1, 0))
    return cropped(out)


def big_skull():
    """An antlered skull lying where it fell, seen from the front, two thirds of a tile across the antlers."""
    im = blank(46, 40)
    d = ImageDraw.Draw(im)
    for m in (1, -1):
        def at(*pts):
            return [(22 + m * x + (1 if m > 0 else 0), y) for x, y in pts]
        d.line(at((4, 20), (9, 14), (14, 9), (16, 2)), fill=BONE[2], width=2)
        d.line(at((9, 14), (18, 13), (20, 9)), fill=BONE[2], width=2)
        d.line(at((12, 11), (10, 4)), fill=BONE[1], width=2)
        d.line(at((4, 20), (9, 14)), fill=BONE[1])
    d.polygon([(16, 20), (29, 20), (31, 26), (27, 31), (26, 37), (19, 37), (18, 31), (14, 26)], fill=BONE[1])
    d.line([(16, 20), (29, 20)], fill=BONE[0]); d.line([(16, 21), (28, 21)], fill=BONE[0])
    d.line([(15, 26), (18, 30), (19, 36)], fill=BONE[0]); d.line([(30, 26), (27, 31), (26, 36)], fill=BONE[3])
    d.rectangle((16, 25, 18, 27), fill=INK_BONE); d.rectangle((27, 25, 29, 27), fill=INK_BONE)
    d.line((21, 33, 21, 35), fill=INK_BONE); d.line((24, 33, 24, 35), fill=INK_BONE)
    im = outlined(im, INK_BONE)
    out = blank(im.width, im.height + 2)
    shade(out, (8, 29, 40, 42), 82)
    out.alpha_composite(im, (0, 0))
    return cropped(out)


WOOD = [(41, 33, 30, 255), (73, 58, 46, 255), (101, 82, 63, 255), (128, 107, 83, 255), (158, 136, 107, 255)]


def signpost(boards):
    """A weathered post with a pointed board for each (row, way: -1 west, 1 east, length), seen as the land is: the
    post's sawn top shows, and each board's upper edge. The post stands in the picture's middle (its foot)."""
    im = blank(55, 56)
    d = ImageDraw.Draw(im)
    d.rectangle((25, 5, 29, 54), fill=WOOD[2])
    d.line((25, 5, 25, 54), fill=WOOD[3]); d.line((28, 5, 28, 54), fill=WOOD[1]); d.line((29, 5, 29, 54), fill=WOOD[1])
    d.line((27, 34, 27, 41), fill=WOOD[1]); d.line((26, 45, 26, 49), fill=WOOD[1])
    d.polygon([(25, 4), (27, 2), (29, 4), (27, 6)], fill=WOOD[4]); d.point((27, 4), fill=WOOD[2])
    for top, way, long in boards:
        def x(k):
            return 27 + way * k
        d.polygon([(x(-6), top + 2), (x(long - 5), top + 2), (x(long), top + 6), (x(long - 5), top + 10), (x(-6), top + 10)], fill=WOOD[3])
        d.line((x(-6), top + 1, x(long - 5), top + 1), fill=WOOD[4])                   # the board's upper edge, in the light
        d.line((x(-6), top + 10, x(long - 5), top + 10), fill=WOOD[1])
        d.line((x(long - 4), top + 9, x(long - 1), top + 7), fill=WOOD[1])
        d.line((x(-4), top + 5, x(long - 9), top + 5), fill=WOOD[2]); d.line((x(2), top + 8, x(long - 6), top + 8), fill=WOOD[2])
        for k in (4, 7, 11, 14):                                                      # what was cut into it, worn past reading from afar
            d.line((x(k), top + 4, x(k), top + 7), fill=WOOD[1])
        d.point((x(0), top + 4), fill=WOOD[0]); d.point((x(0), top + 8), fill=WOOD[0])
    im = outlined(im, WOOD[0])
    top = im.getbbox()
    return im.crop((0, top[1], im.width, top[3]))


SHARDS = {"shard_0": "crystal_0_0", "shard_1": "crystal_0_1", "shard_2": "crystal_1_0", "shard_3": "crystal_1_1"}
LIGHT_SNOW = ("bones", "big_", "signpost", "shard")          # one row of snow, no more, or their shape is lost under it
TIP = 6                                                  # and none on a board's last pixels: its point says where to go


def snowed_post(im, boards, seed):
    """A signpost in the snow: one row along the boards and on the post's top, none on a board's point."""
    out = snowed(im, seed, 1)
    ends = [27 + way * long for _, way, long in boards]
    for end, way in zip(ends, [way for _, way, _ in boards]):
        for x in range(im.width):
            if (x - (end - way * TIP)) * way >= 0:
                out.paste(im.crop((x, 0, x + 1, im.height)), (x, 0))
    return out


def snowed(im, seed, most=3):
    """The same picture with snow lying on it: the top drawn rows of each column, uneven (at least `most` - 1)."""
    rnd = random.Random(seed)
    out = im.copy()
    px = out.load()
    deep = most
    for x in range(im.width):
        deep = min(max(deep + rnd.choice((-1, 0, 0, 1)), max(most - 1, 0)), 1 if most == 1 else max(most, im.height // 5))
        last = -9
        for y in range(im.height):
            if px[x, y][3] and not (y and im.getpixel((x, y - 1))[3]) and y - last > deep + 2:
                last = y
                for k in range(deep):
                    if y + k < im.height and im.getpixel((x, y + k))[3]:
                        px[x, y + k] = SNOW[0] if k < deep - 1 or deep == 1 else SNOW[1]
    return out


def main():
    preview = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else ""
    path = os.path.join(PAINTED, "painted.json")
    book = json.load(open(path))
    objects = book["objects"]
    mine = [a + b for a in list(HEAPS) + ["bones_a", "bones_b", "bones_c", "big_ribs", "big_skull"] + list(SCRAP) + ["post"] + list(SIGNPOSTS) + list(SHARDS) for b in ("", "_snow")] + ["barrel"]
    for n in mine:
        objects.pop(n, None)
    end = max(e["rect"][0] + e["rect"][2] for e in objects.values()) + 1
    old = Image.open(os.path.join(PAINTED, "objects.png")).convert("RGBA")
    old = old.crop((0, 0, end, old.height))

    def piece(n):
        x, y, w, h = objects[n]["rect"]
        return old.crop((x, y, x + w, y + h))

    boulders = {n: piece(n) for n in ("boulder", "boulder_b", "boulder_c")}
    pics = {}
    for k, (n, stones) in enumerate(HEAPS.items()):
        pics[n] = heap(boulders, stones, 40 + k)
    for k in range(3):
        pics["bones_" + "abc"[k]] = bones(k)
    pics["big_ribs"], pics["big_skull"] = big_ribs(), big_skull()
    for n, lumps in SCRAP.items():
        pics[n] = scrap(lumps)
    pics["post"] = cropped(outlined(small(cropped(piece("stone_b")), 0.56), INK))
    for n, boards in SIGNPOSTS.items():
        pics[n] = signpost(boards)
    fault = json.load(open(os.path.join(ROOT, "art", "fault", "fault.json")))["pieces"]
    rock = Image.open(os.path.join(ROOT, "art", "fault", "fault.png")).convert("RGBA")
    for n, crystal in SHARDS.items():
        x, y, w, h = fault[crystal]["box"]
        pics[n] = cropped(rock.crop((x, y, x + w, y + h)))
    for k, n in enumerate(list(pics)):
        pics[n + "_snow"] = snowed_post(pics[n], SIGNPOSTS[n], 70 + k) if n in SIGNPOSTS else snowed(pics[n], 70 + k, 1 if n.startswith(LIGHT_SNOW) else 3)
    folk = json.load(open(os.path.join(ROOT, "art", "folk", "new", "folk.json")))["actors"]["barrel"]
    x, y, w, h = folk["strips"]["still"]["box"]
    cell = Image.open(os.path.join(ROOT, "art", "folk", "new", "folk.png")).convert("RGBA").crop((x, y, x + w, y + h))
    pics["barrel"] = cropped(cell)
    sheet = blank(end + sum(p.width + 1 for p in pics.values()), max([old.height] + [p.height + 2 for p in pics.values()]))
    sheet.paste(old, (0, 0))
    x = end
    for n in mine:
        p = pics[n]
        sheet.paste(p, (x, 1))
        ys, xs = np.nonzero(np.array(p)[..., 3] > 0)
        fy = int(ys.max())
        low = xs[ys >= fy - (9 if n.startswith(("rubble", "scrap")) else 3)]      # (a heap's foot is every stone of its front)
        objects[n] = {"rect": [x, 1, p.width, p.height], "foot": [p.width // 2, fy], "stands_x": p.width // 2,
                      "ground_shadow": True, "low": [int(low.min()), int(low.max()), fy],
                      "kind": "low" if n.startswith(("rubble", "bones", "big_")) else "thing"}
        x += p.width + 1
    sheet.save(os.path.join(PAINTED, "objects.png"))
    json.dump(book, open(path, "w"), indent=1)
    if preview:
        g = Image.open(os.path.join(PAINTED, "grass_a.png")).convert("RGBA").crop((0, 0, 512, 260))
        s = Image.open(os.path.join(PAINTED, "snow.png")).convert("RGBA").crop((0, 0, 512, 120))
        g.paste(s, (0, 140))
        x = 4
        for n in mine:
            if n.endswith("_snow"):
                continue
            g.alpha_composite(pics[n], (x, 8))
            if n + "_snow" in pics:
                g.alpha_composite(pics[n + "_snow"], (x, 150))
            x += pics[n].width + 3
        g.resize((1536, 780), Image.NEAREST).convert("RGB").save(os.path.join(preview, "moor.png"))
    print("wrote", len(mine), "pieces")


main()
