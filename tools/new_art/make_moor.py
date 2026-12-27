#!/usr/bin/env python3
"""The moor's last old pictures, painted (Claude's, 23 December 2026): fallen stone ("rubble"), gnawed bones and the
goblins' barrel, which until now were the 16 px kit's pictures made big, teal heaps on a strip of old yellow grass.

  - rubble_a, rubble_b, rubble_c: a few loose stones each, STAND-INS put together from the three approved boulders made
    small (a block of pixels at a time, the approved pictures are never changed);
  - bones_a, bones_b, bones_c: a gnawed long bone, a skull, a rib or two: STAND-INS drawn by code (make_den.py's bones,
    without the tunnel's dust);
  - each with its snowy picture "<piece>_snow" (the same size and foot, snow lying on what faces up);
  - scrap_a, scrap_b, scrap_c: the scrap heaps before the Scrapyard's gate, STAND-INS piled up from the eight approved
    lumps of falling scrap (art/scrapyard/new/chunk_*.png, each as it is);
  - post: the keepers' marker post, a STAND-IN: an approved standing stone made small;
  - shard_2, shard_3: two of the Fault's tall crystals (art/fault/fault.png, make_fault.py's stand-ins, copied as they
    are), which stand on the ground before it (version 168);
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
from make_den import BONE, long_bone, outlined, small

ROOT = os.path.dirname(os.path.dirname(HERE))
PAINTED = os.path.join(ROOT, "art", "highlands", "painted")
INK = (30, 31, 38, 255)
INK_BONE = (62, 52, 46, 255)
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


SHARDS = {"shard_2": "crystal_1_0", "shard_3": "crystal_1_1"}
LIGHT_SNOW = ("bones", "shard")                          # one row of snow, no more, or their shape is lost under it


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
    mine = [a + b for a in list(HEAPS) + ["bones_a", "bones_b", "bones_c"] + list(SCRAP) + ["post"] + list(SHARDS) for b in ("", "_snow")] + ["barrel"]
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
    for n, lumps in SCRAP.items():
        pics[n] = scrap(lumps)
    pics["post"] = cropped(outlined(small(cropped(piece("stone_b")), 0.56), INK))
    fault = json.load(open(os.path.join(ROOT, "art", "fault", "fault.json")))["pieces"]
    rock = Image.open(os.path.join(ROOT, "art", "fault", "fault.png")).convert("RGBA")
    for n, crystal in SHARDS.items():
        x, y, w, h = fault[crystal]["box"]
        pics[n] = cropped(rock.crop((x, y, x + w, y + h)))
    for k, n in enumerate(list(pics)):
        pics[n + "_snow"] = snowed(pics[n], 70 + k, 1 if n.startswith(LIGHT_SNOW) else 3)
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
                      "kind": "low" if n.startswith(("rubble", "bones")) else "thing"}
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
