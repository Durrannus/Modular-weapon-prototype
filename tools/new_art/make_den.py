#!/usr/bin/env python3
"""The Hound Den's STAND-IN pictures, drawn by code until proper art can be made (PixelLab, 3 January 2027):
    art/den/den.png, den.json      the mouth in the rock (the art thread's stand-in hound-den-mouth-v1, copied as it
                                   is), the fallen adventurer, the pile of loose bones, disturbed earth, a dug hole
    art/den/nib.png, nib.json      Nib the pup: the approved snow hound's own frames (art/foes/new/, never changed),
                                   made small a block of pixels at a time with a fresh one-pixel outline
    art/items/meat_icon.png, bone_icon.png, shovel_icon.png

    python3 tools/new_art/make_den.py [--preview DIR]
Run tools/new_art/shrink_png.py on art/den afterwards.
"""
import json, os, random, sys
from collections import Counter
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MOUTH = "/mnt/project-files/art/hound-den-mouth-v1/pieces/den_mouth_narrow.png"
INK = (24, 20, 26, 255)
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
    d.line((x0, y0, x1, y1), fill=BONE[1], width=2)
    d.line((x0, y0, x1, y1), fill=BONE[0], width=1)
    for x, y in ((x0, y0), (x1, y1)):
        d.rectangle((x - 1, y - 1, x + 1, y + 1), fill=BONE[0])
        d.point((x + 1, y + 1), fill=BONE[2])


def skull(d, x, y):
    d.ellipse((x, y, x + 8, y + 7), fill=BONE[0])
    d.rectangle((x + 2, y + 6, x + 7, y + 9), fill=BONE[1])
    d.arc((x, y, x + 8, y + 7), 60, 200, fill=BONE[1])
    for ex in (2, 6):
        d.rectangle((x + ex, y + 3, x + ex + 1, y + 5), fill=INK)
    d.point((x + 4, y + 6), fill=INK)
    d.point((x + 3, y + 9), fill=BONE[3])
    d.point((x + 5, y + 9), fill=BONE[3])


def remains():
    """Somebody who came this far, against the wall: a cloak, bones, a pack with its flap open and a snapped sword."""
    im = Image.new("RGBA", (54, 26))
    d = ImageDraw.Draw(im)
    d.polygon([(8, 20), (12, 11), (20, 8), (30, 9), (36, 14), (40, 21), (33, 24), (22, 22), (14, 24)], fill=CLOTH[1])
    d.polygon([(12, 12), (20, 8), (30, 9), (34, 13), (24, 12), (16, 15)], fill=CLOTH[0])
    d.line((17, 23, 21, 14), fill=CLOTH[2]); d.line((27, 22, 28, 13), fill=CLOTH[2]); d.line((34, 22, 31, 16), fill=CLOTH[2])
    for k in range(4):                                   # ribs through the cloak
        d.arc((17 + k * 4, 11, 23 + k * 4, 21), 190, 330, fill=BONE[0 if k % 2 else 1])
    skull(d, 8, 5)
    long_bone(d, 35, 20, 45, 23)
    long_bone(d, 10, 22, 4, 17)
    # the pack
    d.rounded_rectangle((38, 7, 50, 19), 3, fill=LEATHER[1])
    d.rectangle((39, 7, 49, 10), fill=LEATHER[0])
    d.line((38, 13, 50, 13), fill=LEATHER[2])
    d.rectangle((43, 12, 45, 15), fill=IRON[0])
    d.line((49, 9, 49, 18), fill=LEATHER[2])
    # what is left of a blade, stuck out of the pack
    d.line((44, 6, 47, 0), fill=IRON[0], width=2); d.line((45, 7, 48, 1), fill=IRON[2])
    return outlined(im)


def bone_pile():
    im = Image.new("RGBA", (28, 15))
    d = ImageDraw.Draw(im)
    long_bone(d, 3, 11, 13, 13); long_bone(d, 14, 12, 24, 10); long_bone(d, 6, 6, 17, 10)
    long_bone(d, 12, 4, 22, 7); d.arc((8, 2, 20, 13), 200, 320, fill=BONE[1])
    return outlined(im)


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
    pieces = {"mouth": (Image.open(MOUTH).convert("RGBA"), None), "remains": (remains(), None), "remains_bare": (remains(), None),
              "bone_pile": (bone_pile(), None), "earth": (earth(False), None), "hole": (earth(True), None)}
    # (searched: the pack is gone through, so its flap hangs and the blade is out of it)
    bare = pieces["remains_bare"][0]
    ImageDraw.Draw(bare).rectangle((43, 0, 52, 7), fill=(0, 0, 0, 0))
    ImageDraw.Draw(bare).rectangle((40, 8, 50, 11), fill=INK)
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
    if preview:
        a = Image.open(f"{ROOT}/art/den/den.png"); b = Image.open(f"{ROOT}/art/den/nib.png")
        out = Image.new("RGBA", (max(a.width, b.width) + 90, a.height + b.height + 10), (112, 124, 116, 255))
        out.alpha_composite(a, (0, 0)); out.alpha_composite(b, (0, a.height + 10))
        for k, n in enumerate(("meat", "bone", "shovel")):
            out.alpha_composite(Image.open(f"{ROOT}/art/items/{n}_icon.png"), (b.width + 10, a.height + 20 + 30 * k))
        out.convert("RGB").resize((out.width * 2, out.height * 2), 0).save(f"{preview}/den_art.png")


main()
