#!/usr/bin/env python3
"""The Hound Den's STAND-IN pictures, drawn by code until proper art can be made (PixelLab, 3 January 2027):
    art/den/den.png, den.json      the fallen adventurer, the pile of loose bones, disturbed earth, a dug hole, what
                                   the hounds dragged in (a ribcage, a stag's skull) and what they lie on
    art/den/mouth.png, mouth.json  the cave's mouth (26 December): rock bridged over an opening level with the ground,
                                   in the approved rock face's own pixels (art/highlands/painted/face_grey.png, only
                                   read), for an opening of three, two or one tile; and the dark in under each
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
FACE = ROOT + "/art/highlands/painted/face_grey.png"
SNOW = [(247, 250, 252, 255), (222, 232, 243, 255), (190, 206, 226, 255), (150, 170, 199, 255)]
TALL = 78                            # the opening's height in the middle (picture pixels; a player stands 62) ...
BROW = 36                            # ... the rock over it ...
JAMB = 46                            # ... and each side of it
DOWN = 40                            # (room for its feet under the foot line)
LAID = (210, 220, 234, 255)           # what the snow's light makes the colour of the ground before the mouth
BAYER = [[(v + 0.5) / 16 for v in row] for row in ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))]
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


def wave(seed, n, big):
    """A line that wanders between -big and big: n numbers, smooth."""
    rnd = random.Random(seed)
    marks = [rnd.uniform(-big, big) for _ in range(n // 9 + 3)]
    out = []
    for k in range(n):
        a = k / 9.0
        i, t = int(a), a - int(a)
        t = t * t * (3 - 2 * t)
        out.append(marks[i] * (1 - t) + marks[i + 1] * t)
    return out


def mouth(tiles):
    """The way in: rock bridged over an opening `tiles` wide. What is in the opening is left clear, so the land's own
    floor runs out through it level with the snow. Its legs run on down past the foot line, over the rock's own face where
    that comes farther forward and into the snow where it does not, and end in uneven stones with snow blown against
    them. Returns (the rock, the dark in under it, the snow blown in over the sill, and their feet)."""
    a = tiles * 20.0                                     # (half the opening: its sides stand on the rock's own edges)
    w, h = int(2 * a) + 2 * JAMB + 16, TALL + BROW + 16 + DOWN
    cx, ground = w // 2, h - 7 - DOWN
    face = Image.open(FACE).convert("RGB")
    fp = face.load()
    im = Image.new("RGBA", (w, h))
    px = im.load()
    inner, outer = wave(3 + tiles, w, 2.6), wave(11 + tiles, w, 4.0)
    side_in, side_out = wave(23 + tiles, h, 2.2), wave(31 + tiles, h, 4.0)
    ledge = wave(41 + tiles, w, 5.0)
    lumps = wave(53 + tiles, w * 2, 5.0)                 # (its top is a few big stones, not one smooth bow)
    crust = wave(47 + tiles, w, 3.5)
    tall = TALL if tiles > 1 else TALL - 6

    def arch(x):
        """How high the opening is over this column (0: rock down to the ground)."""
        u = abs(x + 0.5 - cx) / (a + 1.5)
        return 0.0 if u >= 1 else tall * (1 - u ** 3.2) ** (1 / 2.2) + inner[x]

    def brow(x):
        """... and how high the rock stands."""
        u = abs(x + 0.5 - cx) / (a + JAMB + 3)
        return 0.0 if u >= 1 else (tall + BROW) * (1 - u ** 2.3) ** (1 / 2.0) + outer[x] + lumps[x // 2 + 7]

    toes = wave(61 + tiles, w, 5.0)

    def toe(x):
        """How far under the foot line a leg's stones reach here: least by the opening and where it runs into the rock."""
        t = (abs(x + 0.5 - cx) - a) / JAMB               # (0 by the opening, 1 at its outer edge)
        if t < -0.1 or t > 1.0:
            return -99.0
        stone = ((x + (4 if x < cx else 13)) % 19 - 9) / 9.5             # (stones side by side, a dip between them)
        round_ = (1 - min(1.0, abs(t - 0.45) / 0.55) ** 2.6) ** 0.5
        return 4 + (17 if x < cx else 14) * round_ + 3.5 * (1 - stone * stone) ** 0.5 + toes[x] * 0.4

    top = [brow(x) for x in range(w)]
    hole = [arch(x) for x in range(w)]
    rnd = random.Random(5)
    for x in range(w):
        for y in range(h):
            up = ground - y                              # (rows over the ground)
            if up < -max(0.0, toe(x)) or up > top[x]:
                continue
            u = abs(x + 0.5 - cx)
            if up < hole[x] and u < a - 3 + side_in[min(y, ground)] * 0.6:
                continue
            if up < 0 and u < a - 2:
                continue
            out = a + JAMB - 4 + side_out[y] - u         # (its outer sides run into the rock they grow out of)
            if up <= 6 and out < 3 + (6 - up) * 0.2:
                continue
            if 6 < up < 70 and out < 12 and (x * 7 + y * 5) % 11 > out * 0.95:
                continue
            split = 42 + ledge[x]                        # (two heights of the painted face, a ledge between them)
            if up < split:
                r, g, b = fp[(x + 37) % 512, 63 - max(0, min(63, int(up + 20)))]
            else:
                r, g, b = fp[(x + 251) % 512, 63 - max(0, min(63, int((up - split) * 0.86 + 2)))]
            if g > r and g > b + 14:                     # (no summer grass on it)
                r, g, b = (r + b) // 2, (r + b) // 2 + 3, (r + b) // 2 + 8
            k = 1.06 - 0.16 * (x + 0.5 - cx) / (a + JAMB)      # lit from the left
            k *= 0.9 + 0.2 * max(up, 0) / (tall + BROW)
            if up < 8:                                   # (darker down in the cracks between its lowest stones)
                k *= 0.74 + 0.26 * min(1.0, (up + max(0.0, toe(x))) / 9.0)
            near = 99.0                                  # how far from the opening: its edge turns in, out of the light
            if up < hole[x] + 14:
                for d in range(1, 13):
                    if any(0 <= x + i < w and 0 <= ground - (up + j) and up + j < hole[x + i] and abs(x + i + 0.5 - cx) < a + 1.5 for i, j in ((d, 0), (-d, 0), (0, -d), (d * 7 // 10, -d * 7 // 10), (-d * 7 // 10, -d * 7 // 10))):
                        near = d
                        break
            if near < 11:
                under = up > hole[x] or x > cx           # (the right side and the underside see no sky)
                k *= (0.42 if under else 0.66) + (0.58 if under else 0.34) * near / 11.0
            px[x, y] = tuple(max(0, min(255, int(c * k))) for c in (r, g, b)) + (255,)
    # its own edge against the rock behind it, and the opening's
    src = im.copy().load()
    for x in range(w):
        for y in range(h):
            if src[x, y][3]:
                for dx, dy in ((1, 0), (-1, 0), (0, 1)):
                    if 0 <= x + dx < w and 0 <= y + dy < h and not src[x + dx, y + dy][3] and ground - y > 2:
                        if ground - y < hole[x] + 3 and abs(x + 0.5 - cx) < a + 6:
                            px[x, y] = INK
    # snow: a crust along the brow, some on the ledge, drifts at the outer feet
    for x in range(w):
        if top[x] <= 0:
            continue
        steep = abs(top[min(w - 1, x + 5)] - top[max(0, x - 5)]) / 10.0
        thick = (9 + crust[x]) * max(0.0, 1.25 - 0.55 * steep)      # (none lies where it is steep)
        for y in range(h):
            up = ground - y
            if not px[x, y][3]:
                continue
            deep = top[x] - up
            if deep < thick:
                t = deep / max(thick, 1)
                px[x, y] = SNOW[0] if t < 0.42 else (SNOW[1] if t < 0.74 else (SNOW[2] if (x + y) % 2 or t < 0.86 else SNOW[3]))
            elif deep < thick + 1.5 and thick > 1:
                px[x, y] = (58, 64, 80, 255)
            else:
                on = up - (42 + ledge[x])
                if 0 <= on < 3.2 + crust[(x * 3) % w] * 0.5 and up > hole[x] + 6:
                    px[x, y] = SNOW[1 if on > 1.4 else 2]
    # snow blown against its lowest stones: deep in the dips, hardly any where a stone stands out, gone into the
    # snow before it without an edge
    lie, thin = wave(71 + tiles, w, 6.0), wave(83 + tiles, w, 4.0)
    for x in range(w):
        low_ = toe(x)
        if low_ < -50 or abs(x + 0.5 - cx) < a + 2:
            continue
        near = min(1.0, (abs(x + 0.5 - cx) - a - 2) / 9.0) * min(1.0, max(0.0, (a + JAMB - abs(x + 0.5 - cx)) / 7.0))
        thick = (6 + lie[x] + 4 * abs((x + (4 if x < cx else 13)) % 19 - 9) / 9.5) * near
        for up in range(int(-low_) - 9, int(-low_) + 16):
            y, over = ground - up, up + low_             # (`over`: over the stones' own foot)
            if not 0 <= y < h or over >= thick:
                continue
            dots = BAYER[y % 4][x % 4]
            if over < -1 and (over + 8 + thin[x] * 0.5) / 7.0 < dots:
                continue
            if thick - over < 1.6 and dots > 0.6:
                continue
            px[x, y] = SNOW[0] if thick - over < 2.6 and over > 0 else (SNOW[1] if over > thick * 0.35 or dots > 0.55 else LAID)
    # icicles under the brow
    for k in range(3 + tiles * 3):
        x = int(cx - a * 0.8 + 1.6 * a * rnd.random())
        long = rnd.randint(4, 12)
        y0 = ground - int(hole[x])
        for i in range(long):
            if 0 <= y0 + i < h:
                px[x, y0 + i] = SNOW[1] if i < long - 3 else SNOW[2]
                if i < long // 2 and x + 1 < w:
                    px[x + 1, y0 + i] = SNOW[2]
    # a gnawed bone in each drift, half under
    d = ImageDraw.Draw(im)
    for x0, x1, fall in ((22, 31, -2), (w - 34, w - 26, 2)):
        y0 = ground + int(toe((x0 + x1) // 2)) - 4
        long_bone(d, x0, y0, x1, y0 + fall)
    # the dark in under it: none at the threshold, deep under the brow, and gone again past it
    dark = Image.new("RGBA", (w, h + 60))
    dp = dark.load()
    low = ground + 60
    for y in range(dark.height):
        up = low - y
        k = max(0.0, min(1.0, (up - 6) / 58.0)) * max(0.0, min(1.0, (tall + BROW + 44 - up) / 56.0))
        for x in range(w):
            u = abs(x + 0.5 - cx)
            if u < a + 4 and up > 0:
                m = k * (1.0 - 0.25 * max(0.0, 1 - u / a))
                if up > tall:                            # (past the brow it lies on the floor only, and has no edge)
                    m *= max(0.0, min(1.0, (a - 2 - u) / 16.0))
                m += ((x * 5 + y * 3) % 8 - 3.5) / 160.0
                dp[x, y] = (10, 9, 18, max(0, min(255, int(176 * m)))) if k > 0.02 else (0, 0, 0, 0)
    # Snow blown in over the sill, trodden through in the middle: what lies on the floor of the way in and runs out
    # into the snow before it, so that neither ends in a line.
    sw, up_most, down = int(2 * a) + 8, 40, 20
    sill = Image.new("RGBA", (sw, up_most + down))
    sp = sill.load()
    far, near_, trod = wave(91 + tiles, sw, 8.0), wave(97 + tiles, sw, 5.0), wave(101 + tiles, up_most + down, 3.5)
    for x in range(sw):
        u = abs(x + 0.5 - sw / 2)
        reach = 9 + 17 * min(1.0, u / a) ** 1.6 + far[x]        # (farther in along the sides)
        for y in range(up_most + down):
            up = up_most - y
            dots = BAYER[y % 4][x % 4]
            much = min((reach - up) / 9.0, (up + down - 4 + near_[x]) / 9.0)
            path = 1 - (abs(x + 0.5 - sw / 2 - trod[y]) - 6) / 9.0        # (1 where everybody walks)
            if much <= dots or path * 1.15 > dots + 0.1:
                continue
            sp[x, y] = LAID if much > 0.9 or dots < 0.5 else SNOW[2]
    return im, dark, sill, [cx, ground], [cx, low], [sw // 2, up_most]


def mouths(preview):
    parts = []
    for tiles in (3, 2, 1):
        im, dark, sill, foot, low, at = mouth(tiles)
        parts += [("mouth_%d" % tiles, im, foot), ("dark_%d" % tiles, dark, low), ("sill_%d" % tiles, sill, at)]
    sheet = Image.new("RGBA", (sum(p[1].width + 1 for p in parts), max(p[1].height for p in parts)))
    book, x = {"note": "STAND-INS by tools/new_art/make_den.py until proper art can be made (3 January 2027).", "pieces": {}}, 0
    for name, im, foot in parts:
        sheet.paste(im, (x, 0))
        book["pieces"][name] = {"box": [x, 0, im.width, im.height], "foot": foot}
        x += im.width + 1
    sheet.save(f"{ROOT}/art/den/mouth.png")
    json.dump(book, open(f"{ROOT}/art/den/mouth.json", "w"), indent=1)
    if preview:
        out = Image.new("RGBA", sheet.size, (112, 124, 136, 255))
        out.alpha_composite(sheet)
        out.convert("RGB").resize((sheet.width * 2, sheet.height * 2), 0).save(f"{preview}/den_mouth.png")


def rib_cage():
    """What is left of something big: a spine along the ground and the ribs standing out of it, seen from above."""
    im = Image.new("RGBA", (54, 34))
    d = ImageDraw.Draw(im)
    for k in range(7):                                   # the far ribs, then the spine, then the near ones
        x = 10 + k * 5
        tall = 12 - abs(k - 2.6) * 1.6
        d.arc((x - 3, 16 - tall, x + 6, 18 + tall * 0.4), 170, 300, fill=BONE[2])
    for x in range(5, 47):
        y = 17 + round(1.5 * ((x - 26) / 21.0) ** 2)
        d.line((x, y, x, y + 2), fill=BONE[1] if x % 4 else BONE[3])
        d.point((x, y), fill=BONE[0] if x % 4 else BONE[2])
    for k in range(7):
        x = 9 + k * 5
        tall = 11 - abs(k - 2.6) * 1.5
        d.arc((x - 4, 17, x + 5, 19 + tall), 285, 80, fill=BONE[0])
        d.arc((x - 5, 17, x + 4, 19 + tall), 285, 70, fill=BONE[1])
    long_bone(d, 40, 26, 49, 29)
    return outlined(im, (46, 41, 46, 255))


def ribcage():
    """The same, set into the tunnels' floor."""
    return settle(rib_cage(), 31, 3)


def stag():
    """A stag's skull, its antlers up."""
    im = Image.new("RGBA", (30, 27))
    d = ImageDraw.Draw(im)
    for m in (1, -1):
        x = lambda v: 14 + m * v
        d.line([(x(3), 14), (x(7), 9), (x(9), 3)], fill=BONE[2]); d.line([(x(7), 9), (x(12), 8)], fill=BONE[2])
        d.line([(x(8), 6), (x(12), 3)], fill=BONE[3]); d.line([(x(5), 11), (x(4), 6)], fill=BONE[3])
    d.polygon([(10, 13), (18, 13), (19, 17), (16, 24), (12, 24), (9, 17)], fill=BONE[1])
    d.line([(10, 13), (18, 13)], fill=BONE[0]); d.line([(10, 14), (10, 17), (12, 23)], fill=BONE[0])
    d.rectangle((10, 16, 11, 17), fill=INK); d.rectangle((17, 16, 18, 17), fill=INK)
    d.line((13, 22, 13, 23), fill=INK); d.line((15, 22, 15, 23), fill=INK)
    return settle(outlined(im, (46, 41, 46, 255)), 33, 3)


def bed(which):
    """Where a hound lies: shed fur, torn hide and dry stalks trodden flat into the floor. No round edge."""
    rnd = random.Random(61 + which)
    w, h = 58 + which * 26, 34 + which * 12
    im = Image.new("RGBA", (w, h))
    px = im.load()
    edge = wave(63 + which, 200, 0.2)
    from math import atan2, pi
    FUR = [(116, 106, 100, 255), (92, 83, 80, 255), (70, 63, 65, 255), (52, 47, 53, 255)]
    for y in range(h):
        for x in range(w):
            u, v = (x + 0.5 - w / 2) / (w / 2), (y + 0.5 - h / 2) / (h / 2)
            r = (u * u + v * v) ** 0.5 - edge[int((atan2(v, u) / (2 * pi) + 0.5) * 198)]
            if r < 0.62 or (r < 0.86 and rnd.random() < (0.86 - r) * 3.4):
                px[x, y] = FUR[3 if r < 0.3 and rnd.random() < 0.6 else (2 if rnd.random() < 0.55 else 1)]
    for _ in range(int(w * h * 0.075)):                  # (hairs and stalks, lying round the hollow)
        x, y = rnd.uniform(4, w - 5), rnd.uniform(4, h - 5)
        u, v = (x - w / 2) / (w / 2), (y - h / 2) / (h / 2)
        r = (u * u + v * v) ** 0.5
        if r > 0.8 or r < 0.2:
            continue
        a = atan2(v, u) + pi / 2 + rnd.uniform(-0.5, 0.5)
        from math import cos, sin
        c = FUR[0] if rnd.random() < 0.5 else ((132, 112, 82, 255) if rnd.random() < 0.4 else FUR[1])
        for i in range(rnd.randint(2, 5)):
            X, Y = int(x + cos(a) * i), int(y + sin(a) * i * 0.7)
            if 0 <= X < w and 0 <= Y < h:
                px[X, Y] = c
    return im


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
    pieces = {"remains": (remains(), None), "remains_bare": (remains(True), None),
              "bone_pile": (bone_pile(), None), "earth": (earth(False), None), "hole": (earth(True), None),
              "bones_0": (bones(0), None), "bones_1": (bones(1), None), "bones_2": (bones(2), None),
              "ribs": (ribcage(), None), "stag": (stag(), None), "bed_0": (bed(0), None), "bed_1": (bed(1), None)}
    pad, x = 1, 0
    w = sum(p[0].width + pad for p in pieces.values())
    h = max(p[0].height for p in pieces.values())
    sheet = Image.new("RGBA", (w, h))
    book = {"note": "STAND-INS by tools/new_art/make_den.py until proper art can be made (3 January 2027).", "pieces": {}}
    for name, (im, _) in pieces.items():
        sheet.paste(im, (x, 0))
        foot = [im.width // 2, im.height // 2 if name in ("earth", "hole", "bed_0", "bed_1") else im.height - 2]
        book["pieces"][name] = {"box": [x, 0, im.width, im.height], "foot": foot}
        x += im.width + pad
    os.makedirs(f"{ROOT}/art/den", exist_ok=True)
    sheet.save(f"{ROOT}/art/den/den.png")
    json.dump(book, open(f"{ROOT}/art/den/den.json", "w"), indent=1)
    mouths(preview)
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
