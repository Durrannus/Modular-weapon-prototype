#!/usr/bin/env python3
"""The Hound Den's STAND-IN pictures, drawn by code until proper art can be made (PixelLab, 3 January 2027):
    art/den/den.png, den.json      the mouth in the rock (the art thread's stand-in hound-den-mouth-v1, copied as it
                                   is), the fallen adventurer, the pile of loose bones, disturbed earth, a dug hole
    art/den/nib.png, nib.json      Nib the pup: the approved snow hound's own frames (art/foes/new/, never changed),
                                   made small a block of pixels at a time with a fresh one-pixel outline
    art/items/meat_icon.png, bone_icon.png, shovel_icon.png
    art/items/den_small.png, den_small.json (the bone and the shovel at 16 and 12 px)

    python3 tools/new_art/make_den.py [--preview DIR]
Run tools/new_art/shrink_png.py on art/den afterwards.
"""
import json, os, random, sys
from collections import Counter
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MOUTH = "/mnt/project-files/art/hound-den-mouth-v1/pieces/den_mouth_narrow.png"
INK = (24, 20, 26, 255)
DUST = [(74, 72, 78, 255), (58, 57, 64, 255), (46, 45, 53, 255)]
BONE = [(225, 214, 186, 255), (191, 177, 148, 255), (139, 124, 105, 255), (92, 80, 74, 255)]
LEATHER = [(150, 104, 66, 255), (116, 76, 50, 255), (82, 54, 42, 255)]
CLOTH = [(98, 108, 112, 255), (72, 80, 88, 255), (50, 55, 66, 255)]
IRON = [(176, 182, 186, 255), (124, 130, 138, 255), (80, 84, 94, 255)]
EARTH = [(124, 92, 66, 255), (98, 70, 52, 255), (72, 51, 42, 255), (50, 37, 34, 255)]
MEAT = [(196, 92, 78, 255), (158, 60, 56, 255), (112, 40, 46, 255), (232, 196, 170, 255)]


def outlined(img, ink=INK):
    """A one-pixel dark line round what is drawn (four ways)."""
    w, h = img.size
    out = Image.new("RGBA", (w + 2, h + 2))
    out.paste(img, (1, 1))
    src, dst = out.copy().load(), out.load()
    for y in range(h + 2):
        for x in range(w + 2):
            if src[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if 0 <= x + dx < w + 2 and 0 <= y + dy < h + 2 and src[x + dx, y + dy][3]:
                    dst[x, y] = ink
                    break
    return out


def long_bone(d, x0, y0, x1, y1):
    """A bone lying: lit along the top, its two knuckles a pixel wider than the shaft."""
    d.line((x0, y0 + 1, x1, y1 + 1), fill=BONE[2])
    d.line((x0, y0, x1, y1), fill=BONE[1])
    for x, y in ((x0, y0), (x1, y1)):
        d.line((x, y - 1, x, y + 1), fill=BONE[1])
        d.point((x, y - 1), fill=BONE[0])
        d.point((x, y + 1), fill=BONE[3])


def settle(im, seed, rows=4, reach=3):
    """Sets a piece into the floor: dust drifted over its lowest rows, thinning upwards and out to the sides."""
    rnd = random.Random(seed)
    w, h = im.size
    out = Image.new("RGBA", (w + reach * 2, h + 1))
    out.paste(im, (reach, 0))
    px = out.load()
    low = {}
    for x in range(out.width):
        for y in range(out.height - 1, -1, -1):
            if px[x, y][3]:
                low[x] = y
                break
    for x in range(out.width):
        near = [low[k] for k in range(x - reach, x + reach + 1) if k in low]
        if not near:
            continue
        foot = max(near)
        side = min(abs(x - k) for k in low)
        for y in range(foot - rows + 1, min(foot + 2, out.height)):
            if foot < h - 7:
                continue
            thick = (y - (foot - rows)) / (rows + 1.0) - side * 0.22 + rnd.uniform(-0.25, 0.2)
            if thick > 0.62 or (thick > 0.4 and (x + y) % 2):
                px[x, y] = DUST[0 if rnd.random() < 0.25 else (1 if rnd.random() < 0.7 else 2)]
    return out


def remains(bare=False):
    """Somebody who came this far and sat down: a skull sunk in its hood, a cloak fallen open over the ribs, the legs
    out in front, a pack at their side with a snapped blade in it (`bare`: the pack gone through)."""
    im = Image.new("RGBA", (46, 36))
    d = ImageDraw.Draw(im)
    # the cloak, spread where they sat
    d.polygon([(6, 32), (9, 22), (12, 13), (17, 8), (24, 8), (28, 13), (30, 22), (33, 32)], fill=CLOTH[1])
    d.polygon([(6, 32), (9, 22), (12, 13), (15, 10), (14, 20), (11, 32)], fill=CLOTH[0])
    d.polygon([(27, 13), (30, 22), (33, 32), (28, 32), (26, 20)], fill=CLOTH[2])
    d.line((12, 24, 9, 32), fill=CLOTH[2]); d.line((30, 25, 31, 31), fill=INK)
    # open down the front: the dark inside, and the ribs
    d.polygon([(17, 14), (24, 14), (26, 27), (15, 27)], fill=INK)
    for k, (l, r) in enumerate(((17, 24), (16, 24), (16, 25), (17, 25))):
        y = 15 + k * 2
        d.line((l, y, r, y), fill=BONE[2 if k > 1 else 1])
        d.point((l, y + 1), fill=BONE[3]); d.point((r, y + 1), fill=BONE[3])
    d.line((20, 14, 20, 24), fill=BONE[2])
    # the hood, and the skull tipped to one side in it
    d.polygon([(14, 12), (13, 6), (17, 1), (23, 0), (27, 4), (27, 11), (23, 14), (17, 14)], fill=CLOTH[1])
    d.line((14, 7, 17, 2), fill=CLOTH[0]); d.line((17, 2, 22, 1), fill=CLOTH[0])
    d.ellipse((15, 3, 25, 13), fill=INK)
    d.ellipse((16, 4, 23, 10), fill=BONE[1])
    d.arc((16, 4, 23, 10), 180, 290, fill=BONE[0])
    d.rectangle((17, 10, 21, 12), fill=BONE[2])
    d.rectangle((17, 7, 18, 8), fill=INK); d.rectangle((21, 7, 22, 8), fill=INK)
    d.point((19, 9), fill=BONE[3]); d.point((18, 12), fill=INK); d.point((20, 12), fill=INK)
    # the legs, out in front, one boot still on
    long_bone(d, 17, 27, 9, 32); long_bone(d, 23, 27, 27, 32)
    d.rectangle((26, 31, 31, 34), fill=LEATHER[2]); d.line((26, 31, 30, 31), fill=LEATHER[1])
    # the pack: soft leather, slumped over against them, its mouth folded down and a strap trailing on the ground
    d.polygon([(33, 32), (31, 28), (32, 23), (34, 20), (36, 18), (40, 19), (43, 23), (45, 28), (44, 32)], fill=LEATHER[1])
    d.line([(33, 31), (32, 28), (33, 23), (35, 20)], fill=LEATHER[0]); d.line([(43, 24), (44, 28), (43, 32)], fill=LEATHER[2])
    d.line([(36, 25), (35, 28), (36, 31)], fill=LEATHER[2]); d.line([(40, 26), (41, 29), (40, 31)], fill=LEATHER[2])      # (its sags)
    if bare:
        d.polygon([(33, 21), (35, 19), (40, 19), (43, 21), (41, 24), (36, 24)], fill=INK)                  # (pulled open)
        d.line([(33, 20), (35, 18), (40, 18), (43, 20)], fill=LEATHER[2])
        d.line([(33, 21), (36, 24), (41, 24), (43, 21)], fill=LEATHER[0]); d.line([(41, 24), (45, 27)], fill=LEATHER[2])
    else:
        d.polygon([(32, 23), (33, 18), (36, 16), (40, 17), (43, 21), (44, 25), (41, 27), (36, 25)], fill=LEATHER[1])      # (the flap, fallen to one side)
        d.line([(33, 20), (34, 18), (36, 17), (40, 18)], fill=LEATHER[0]); d.line([(32, 23), (36, 25), (41, 27), (44, 25)], fill=LEATHER[2])
        d.line([(38, 18), (39, 22), (40, 29)], fill=LEATHER[2]); d.point((40, 28), fill=BONE[1]); d.point((40, 27), fill=BONE[1])      # (its strap and buckle)
        d.line((38, 16, 41, 9), fill=IRON[1]); d.line((39, 16, 42, 9), fill=IRON[2]); d.point((41, 9), fill=IRON[0])
    d.line([(33, 30), (30, 33), (34, 34), (38, 33)], fill=LEATHER[2])
    return settle(outlined(im, (30, 27, 34, 255)), 5)


def bone_pile():
    im = Image.new("RGBA", (28, 13))
    d = ImageDraw.Draw(im)
    long_bone(d, 13, 4, 23, 6); long_bone(d, 6, 5, 15, 9); long_bone(d, 3, 10, 12, 10); long_bone(d, 15, 10, 24, 9)
    return settle(outlined(im, (46, 41, 46, 255)), 8, 3)


def bones(which):
    """What lies about in the tunnels: gnawed bones, half sunk in the floor. Three kinds."""
    im = Image.new("RGBA", (22, 11))
    d = ImageDraw.Draw(im)
    if which == 0:
        long_bone(d, 3, 7, 12, 4); d.point((16, 7), fill=BONE[1]); d.line((15, 8, 18, 8), fill=BONE[2])
    elif which == 1:                                     # a skull of something that was hunted
        d.ellipse((4, 2, 11, 7), fill=BONE[1]); d.arc((4, 2, 11, 7), 180, 300, fill=BONE[0])
        d.rectangle((10, 5, 15, 7), fill=BONE[1]); d.line((10, 8, 15, 8), fill=BONE[3])
        d.point((8, 5), fill=INK); d.point((9, 5), fill=INK); d.point((14, 6), fill=INK)
    else:                                                # two crossed, and a splinter
        long_bone(d, 3, 3, 13, 8); long_bone(d, 5, 8, 12, 3); d.line((16, 6, 19, 5), fill=BONE[2])
    return settle(outlined(im, (46, 41, 46, 255)), 20 + which, 3)


def earth(dug):
    """Loose earth on the moor (or the hole it was dug out of), with an uneven edge: no straight sides, no oval."""
    rnd = random.Random(11 if dug else 7)
    w, h = 34, 20
    im = Image.new("RGBA", (w, h))
    px = im.load()
    edge = [rnd.uniform(-0.16, 0.1) for _ in range(24)]
    from math import atan2, pi
    for y in range(h):
        for x in range(w):
            u, v = (x - w / 2 + 0.5) / (w / 2), (y - h / 2 + 0.5) / (h / 2)
            a = (atan2(v, u) / (2 * pi) + 0.5) * 24
            k = int(a) % 24
            r = (u * u + v * v) ** 0.5 - (edge[k] * (1 - a % 1) + edge[(k + 1) % 24] * (a % 1)) + rnd.uniform(-0.05, 0.05)
            if r > 0.86:
                if r < 1.0 and rnd.random() < 0.3:
                    px[x, y] = EARTH[2]
                continue
            tone = 1 if rnd.random() < 0.62 else (0 if v < 0 else 2)
            if dug and r < 0.6:
                tone = 3 if v < 0.15 or r < 0.42 else 2
            elif r > 0.74:
                tone = 2
            px[x, y] = EARTH[tone]
    if not dug:                                          # a few turned clods, lit from above
        for _ in range(9):
            x, y = rnd.randint(7, w - 9), rnd.randint(4, h - 7)
            px[x, y] = px[x + 1, y] = EARTH[0]
            px[x, y + 1] = px[x + 1, y + 1] = EARTH[3]
    return im


def small(frame, share):
    """A frame made small: every block's commonest colour if half the block or more is drawn on, then a new outline.
    The old outline (its darkest pixels against nothing) counts for little, or the pup would be all ink."""
    w, h = frame.size
    sw, sh = round(w * share), round(h * share)
    src = frame.load()
    out = Image.new("RGBA", (sw, sh))
    dst = out.load()
    for y in range(sh):
        for x in range(sw):
            votes, n, full = Counter(), 0, 0
            for j in range(int(y / share), max(int((y + 1) / share + 0.999), int(y / share) + 1)):
                for i in range(int(x / share), max(int((x + 1) / share + 0.999), int(x / share) + 1)):
                    n += 1
                    if i < w and j < h and src[i, j][3] > 127:
                        c = src[i, j]
                        full += 1
                        votes[c] += 1.0 if sum(c[:3]) > 170 else 0.55
            if full * 2 >= n and votes:
                c = votes.most_common(1)[0][0]
                dst[x, y] = c[:3] + (255,)
    return out


def nib(preview):
    book = json.load(open(f"{ROOT}/art/foes/enemies.json"))["enemies"]["hound"]
    fw, fh = book["frame"]
    share = 0.56
    cw, ch = round(fw * share) + 2, round(fh * share) + 2
    strips = [s for s in book["strips"] if s.split("_")[0] in ("idle", "move", "liedown", "sleep", "wake", "crouch")]
    sheet = Image.new("RGBA", (cw * 8, ch * len(strips)))
    rows = {}
    for r, name in enumerate(strips):
        e = book["strips"][name]
        strip = Image.open(f"{ROOT}/art/{e['file']}").convert("RGBA")
        for k in range(e["frames"]):
            f = strip.crop((k * fw, 0, k * fw + fw, fh))
            sheet.paste(outlined(small(f, share), (38, 34, 46, 255)), (k * cw, r * ch))
        rows[name] = {"row": r, "frames": e["frames"], "fps": round(e["fps"] * (1.35 if name.startswith("move") else 1.0), 3)}
    sheet.save(f"{ROOT}/art/den/nib.png")
    o = book["origin_feet"]
    json.dump({"note": "STAND-IN by tools/new_art/make_den.py: Nib the pup, the approved snow hound's frames made small.",
               "cell": [cw, ch], "feet": [round(o[0] * share) + 1, round(o[1] * share) + 1], "rows": rows},
              open(f"{ROOT}/art/den/nib.json", "w"), indent=1)


def icon(name, draw):
    im = Image.new("RGBA", (22, 22))
    draw(ImageDraw.Draw(im))
    outlined(im).save(f"{ROOT}/art/items/{name}_icon.png")


def small_sheet(names):
    """The 16 px picture of each (a bag's row, a quest's line) and the 12 px one that lies on the ground, two frames,
    the second with a glint: made small from the icons above, so there is one drawing of each thing."""
    def less(im, n):
        im = im.crop(im.getbbox())
        k = max(im.size) / n
        w, h = max(1, round(im.width / k)), max(1, round(im.height / k))
        out = Image.new("RGBA", (n, n))
        for y in range(h):
            for x in range(w):
                box = (int(x * k), int(y * k), max(int(x * k) + 1, int((x + 1) * k)), max(int(y * k) + 1, int((y + 1) * k)))
                cols = [c for c in im.crop(box).getdata()]
                solid = [c for c in cols if c[3] > 128]
                if len(solid) * 2 >= len(cols):
                    out.putpixel((x + (n - w) // 2, y + n - h - (n - h) // 2), max(set(solid), key=solid.count))
        return out
    sheet = Image.new("RGBA", (44, 1 + 17 * len(names)))
    book = {"note": "Bone and shovel, small: STAND-INS by tools/new_art/make_den.py.", "sprites": {}}
    for i, name in enumerate(names):
        im = Image.open(f"{ROOT}/art/items/{name}_icon.png").convert("RGBA")
        y = 1 + 17 * i
        sheet.paste(less(im, 16), (1, y))
        low = less(im, 12)
        sheet.paste(low, (18, y))
        lit = low.copy()
        put = [(x, yy) for yy in range(12) for x in range(12) if low.getpixel((x, yy))[3]]
        gx, gy = put[len(put) // 3]
        for q in [(gx, gy), (gx + 1, gy), (gx, gy + 1)]:
            if q in put:
                lit.putpixel(q, (244, 236, 214, 255))
        sheet.paste(lit, (30, y))
        book["sprites"]["item_" + name] = {"box": [1, y, 16, 16], "size": [16, 16]}
        book["sprites"]["drop_" + name] = {"box": [18, y, 24, 12], "frames": 2, "frame": [12, 12], "foot": [6, 12]}
    sheet.save(f"{ROOT}/art/items/den_small.png")
    json.dump(book, open(f"{ROOT}/art/items/den_small.json", "w"), indent=1)


def meat(d):
    d.line((14, 13, 19, 18), fill=BONE[0], width=3); d.ellipse((17, 15, 20, 18), fill=BONE[0]); d.ellipse((15, 18, 18, 21), fill=BONE[1])
    d.ellipse((2, 2, 16, 15), fill=MEAT[1]); d.ellipse((3, 2, 14, 12), fill=MEAT[0])
    d.arc((2, 2, 16, 15), 20, 130, fill=MEAT[2]); d.arc((5, 4, 12, 10), 170, 300, fill=MEAT[3]); d.line((8, 11, 12, 8), fill=MEAT[3])


def bone(d):
    d.line((5, 16, 16, 5), fill=BONE[1], width=4); d.line((5, 15, 15, 5), fill=BONE[0], width=2)
    for x, y in ((2, 13), (5, 16), (13, 2), (16, 5)):
        d.ellipse((x, y, x + 4, y + 4), fill=BONE[0])
        d.point((x + 3, y + 3), fill=BONE[2])


def shovel(d):
    d.line((14, 7, 7, 14), fill=LEATHER[1], width=2); d.line((14, 6, 6, 14), fill=LEATHER[0], width=1)
    d.line((13, 3, 18, 8), fill=LEATHER[0], width=2); d.line((14, 3, 19, 8), fill=LEATHER[2], width=1)
    d.polygon([(4, 11), (10, 17), (8, 20), (3, 20), (1, 18), (1, 13)], fill=IRON[1])
    d.polygon([(4, 11), (6, 13), (2, 18), (1, 17), (1, 13)], fill=IRON[0]); d.line((9, 18, 4, 20), fill=IRON[2])


def main():
    preview = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else ""
    pieces = {"mouth": (Image.open(MOUTH).convert("RGBA"), None), "remains": (remains(), None), "remains_bare": (remains(True), None),
              "bone_pile": (bone_pile(), None), "earth": (earth(False), None), "hole": (earth(True), None),
              "bones_0": (bones(0), None), "bones_1": (bones(1), None), "bones_2": (bones(2), None)}
    pad, x = 1, 0
    w = sum(p[0].width + pad for p in pieces.values())
    h = max(p[0].height for p in pieces.values())
    sheet = Image.new("RGBA", (w, h))
    book = {"note": "STAND-INS by tools/new_art/make_den.py until proper art can be made (3 January 2027).", "pieces": {}}
    for name, (im, _) in pieces.items():
        sheet.paste(im, (x, 0))
        foot = [44, 66] if name == "mouth" else [im.width // 2, im.height // 2 if name in ("earth", "hole") else im.height - 2]
        book["pieces"][name] = {"box": [x, 0, im.width, im.height], "foot": foot}
        x += im.width + pad
    os.makedirs(f"{ROOT}/art/den", exist_ok=True)
    sheet.save(f"{ROOT}/art/den/den.png")
    json.dump(book, open(f"{ROOT}/art/den/den.json", "w"), indent=1)
    nib(preview)
    icon("meat", meat); icon("bone", bone); icon("shovel", shovel)
    small_sheet(["bone", "shovel"])
    if preview:
        a = Image.open(f"{ROOT}/art/den/den.png"); b = Image.open(f"{ROOT}/art/den/nib.png")
        out = Image.new("RGBA", (max(a.width, b.width) + 90, a.height + b.height + 10), (112, 124, 116, 255))
        out.alpha_composite(a, (0, 0)); out.alpha_composite(b, (0, a.height + 10))
        for k, n in enumerate(("meat", "bone", "shovel")):
            out.alpha_composite(Image.open(f"{ROOT}/art/items/{n}_icon.png"), (b.width + 10, a.height + 20 + 30 * k))
        out.convert("RGB").resize((out.width * 2, out.height * 2), 0).save(f"{preview}/den_art.png")


if __name__ == "__main__":
    main()
