#!/usr/bin/env python3
"""The moor's small sites' STAND-IN pictures (Claude's, 23 December 2026; PixelLab is back on 3 January 2027): the
shepherd's bothy, the woodcutter's shelter, the broken cart, the hunter's hide, the goat's pen and the keepers' tongs.

Everything here is made to be drawn again properly: it is on the Bible's "needs proper art" list.
  - the bothy's walls are built as blocks on a plan and drawn from it, with the ruined Watchpost's own stone
    (make_watchpost.py), so it stands at the floor's own angle; its roof is the approved moor grass laid over a slope;
  - its chest is the approved chest (art/loot/chest_new.png: shut, and open and emptied), copied as it is;
  - the woodcutter's stump is the approved stump, copied as it is, with an axe drawn standing in it.

Writes art/sites/sites.png and sites.json: {"px": 1, "pieces": {name: {"box", "foot", ("at": where that foot stands on
the bothy's plan)}}, "bothy": {"size", "solid", "door", "chest", "bed", "hearth"}, "pen": {...}}, and
art/items/keepers_tongs_icon.png. Run it from the repo's top, then Godot's --import.
    python3 tools/new_art/make_sites.py [--preview DIR]
"""
import json, math, os, random, sys
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import make_watchpost as mw
from make_watchpost import h2, outline, INK, STONE, MOSS, WOOD, IRON, COURSE

ROOT = mw.ROOT
OUT = os.path.join(ROOT, "art", "sites")
PAINTED = os.path.join(ROOT, "art", "highlands", "painted")

PLAN = (190, 132)                 # the bothy's ground (pixels, 40 a tile)
THICK = 19
DOOR = (73, 46)                   # where its doorway starts along the front, and how wide it is
WALL = 6 * COURSE                 # how high the walls stand
RIDGE = 30                        # how much higher the roof's ridge is
EAVE = 5                          # the roof hangs this far over the walls
HAY = [(70, 56, 28), (104, 84, 38), (138, 112, 52), (170, 142, 72)]
TIMBER = [(38, 27, 20), (62, 44, 31), (88, 63, 43), (112, 82, 56), (138, 104, 72)]      # freshly cut wood
CUT = [(120, 88, 54), (160, 122, 78), (190, 152, 102), (212, 178, 128)]                 # a log's cut end
HIDE = [(74, 60, 48), (108, 90, 70), (142, 122, 96), (176, 158, 130)]
BRACKEN = [(44, 34, 20), (72, 52, 27), (98, 70, 34), (124, 92, 45), (70, 78, 38)]


def blank(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


# --- The bothy ----------------------------------------------------------------------------------------------

def bothy_blocks():
    out = []
    W, D = PLAN
    x = 0
    for w in (24, 21, 26, 23, 25, 22, 27, 22):
        out.append(("back", x, 0, w, THICK, 6))
        x += w
    y = THICK
    for d in (22, 24, 21, D - THICK - 67):
        out.append(("left", 0, y, THICK, d, 6))
        out.append(("right", W - THICK, y, THICK, d, 6))
        y += d
    # the front with the roof off is cut down to its lowest course, so the room can be seen
    for x, w in ((THICK, 27), (THICK + 27, DOOR[0] - THICK - 27)):
        out.append(("front_l", x, D - THICK, w, THICK, 1))
    e = DOOR[0] + DOOR[1]
    for x, w in ((e, 26), (e + 26, W - THICK - e - 26)):
        out.append(("front_r", x, D - THICK, w, THICK, 1))
    return out


def bothy_floor():
    """Trodden earth and flat stones inside, worn out through the doorway."""
    earth = Image.open(os.path.join(PAINTED, "path_earth.png")).convert("RGB")
    W, D = PLAN
    w, d = W, D + 26
    im = blank(w, d)
    ep, px = earth.load(), im.load()
    flags = [(44, 46, 17, 10), (78, 40, 21, 11), (120, 48, 19, 10), (60, 74, 19, 11), (98, 70, 22, 12), (140, 78, 17, 10), (88, 98, 22, 12), (100, 122, 20, 11), (90, 143, 15, 8)]
    for y in range(8, d):
        for x in range(6, w - 6):
            if y > D - 8:
                e = min(x - DOOR[0], DOOR[0] + DOOR[1] - x) + 4 - (y - D) * 0.3 - 6 * h2(x // 4, y // 3, 3)
                if e < 0 or y > d - 4 - 9 * h2(x // 5, 9):
                    continue
            r, g, b = ep[(x + 40) % 512, (y + 90) % 512]
            k = 0.62
            for n, (cx, cy, rx, ry) in enumerate(flags):
                q = ((x - cx) / rx) ** 4 + ((y - cy) / ry) ** 4 + 0.35 * (h2(x // 3, y // 3, n) - 0.5)
                if q < 1.0:
                    t = 1.6 + h2(n, 4) * 1.0 + (0.8 if (y - cy) < -ry * 0.55 else 0) - (1.2 if q > 0.72 and y > cy else 0)
                    if h2(x, y, 6) > 0.93:
                        t -= 1
                    r, g, b = mw.shade(t)
                    k = 0.95
                    break
                if q < 1.35:
                    k = 0.42
                    break
            # the walls' shadow along the back and the left
            if y < THICK + 12 or x < THICK + 7:
                k *= 0.72
            px[x, y] = (int(r * k), int(g * k), int(b * k), 255)
    return im, (0, 0)


def turf():
    """The approved moor grass, a little drier: what lies on the roof."""
    return Image.open(os.path.join(PAINTED, "grass_b.png")).convert("RGB")


def shell():
    """The front wall at its full height, the doorway in it, and the turf roof over it all: one picture, taken off (it
    fades) while somebody is inside."""
    W, D = PLAN
    grass = turf().load()
    up = WALL + RIDGE + EAVE + 8                 # room above the plan's back edge
    w, h = W + 2 * EAVE + 4, D + up
    im = blank(w, h)
    px = im.load()
    ox = EAVE + 2
    oy = up - 4                                  # the plan's (0, 0) lies here
    # the front wall's face
    for x in range(W):
        for z in range(WALL):
            sy = oy + D - z - 1
            if DOOR[0] <= x < DOOR[0] + DOOR[1] and z < WALL - 8:
                dx = min(x - DOOR[0], DOOR[0] + DOOR[1] - 1 - x)
                if dx < 4:                      # the frame
                    px[x + ox, sy] = WOOD[[0, 4, 3, 1][dx]] + (255,)
                else:                           # the dark inside, a little floor to be seen at its foot
                    t = max(0.0, 1.0 - z / 15.0)
                    px[x + ox, sy] = (int(12 + 40 * t), int(10 + 32 * t), int(11 + 22 * t), 255)
                continue
            if DOOR[0] - 4 <= x < DOOR[0] + DOOR[1] + 4 and WALL - 8 <= z < WALL - 1:   # the lintel
                px[x + ox, sy] = WOOD[4 if z == WALL - 2 else (0 if z == WALL - 8 else (2 if h2(x // 5, z, 2) > 0.5 else 3))] + (255,)
                continue
            px[x + ox, sy] = mw.face_px(x, z, 40) + (255,)
    # a little window
    for x in range(36, 54):
        for z in range(22, 38):
            edge = min(x - 36, 53 - x, z - 22, 37 - z)
            px[x + ox, oy + D - z - 1] = ((WOOD[4] if edge == 0 else WOOD[2]) if edge < 2 else (14, 12, 14)) + (255,)
    for z in range(22, 38):
        px[45 + ox, oy + D - z - 1] = WOOD[3] + (255,)
    # the roof: for each pixel of its ground, front eave to back eave, as high as the slope is there
    y0, y1 = -EAVE, D + EAVE
    mid = D * 0.5
    for x in range(-EAVE, W + EAVE):
        sag = 3.0 * math.sin((x + EAVE) / (W + 2 * EAVE) * math.pi)          # the ridge sags in its middle
        last = None
        for y in range(y0, y1):
            k = 1.0 - abs(y - mid) / (mid + EAVE)
            z = WALL - 4 + (RIDGE - sag) * k
            sy = int(round(oy + y - z))
            front = y >= mid
            n = h2(x // 3, y // 3, 7)
            r, g, b = grass[(x * 1 + 300) % 512, (y + 60) % 512]
            t = 1.02 - 0.16 * (y - mid) / (mid + EAVE) if front else 0.70                                     # the far slope faces away from the light
            if abs(y - mid) < 5:
                t += 0.16
            t -= 0.10 * h2(x // 9, 3) * (1 if front else 0)
            # sods laid in rows: a faint darker seam between them
            row = int((y - mid) // 21) if front else int((mid - y) // 14)
            if front and (int(y - mid) % 21 == 0 or (x + row * 17) % 38 == 0) and h2(x, y, 5) > 0.3:
                t *= 0.76
            # drier and browner than the moor's own grass, with bare thatch showing in places
            q = 0.30 + 0.16 * h2(row + 40, (x + row * 17) // 38, 8)
            m = (r + g + b) / 3.0
            r, g, b = r + (m * 1.02 - r) * q + 10, g + (m * 0.86 - g) * q, b + (m * 0.50 - b) * q
            if n > 0.90 and h2(x, y, 16) > 0.35:
                r, g, b = MOSS[1 if h2(x, y, 17) > 0.4 else 0]
            elif n < 0.035:
                r, g, b = HAY[1 + int(h2(x, y, 18) * 2)]
            c = (int(min(255, r * t)), int(min(255, g * t)), int(min(255, b * t)), 255)
            if 0 <= sy < h and 0 <= x + ox < w:
                px[x + ox, sy] = c
                if last is not None:
                    for q in range(last + 1, sy):
                        px[x + ox, q] = c
            last = sy
        # the sods' cut edge along the front eave, hanging grass over it
        eave = int(round(oy + y1 - 1 - (WALL - 4)))
        deep = 5 + int(h2(x // 2, 12) * 4)
        for q in range(eave, eave + deep):
            t = (q - eave) / deep
            c = (58, 44, 28) if t > 0.45 else (84, 88, 40)
            if h2(x, q, 15) > 0.7:
                c = (72, 76, 34)
            if q < h:
                px[x + ox, q] = c + (255,)
        # and its shadow on the wall
        for q in range(eave + deep, eave + deep + 5):
            if px[x + ox, q][3]:
                p = px[x + ox, q]
                px[x + ox, q] = (int(p[0] * 0.55), int(p[1] * 0.55), int(p[2] * 0.6), 255)
    d = ImageDraw.Draw(im)
    # two ropes over the thatch with stones hanging from them, as on an island house
    for x in (18, 64, 127, 171):
        xx = x + ox
        top = oy + mid - (WALL - 4 + RIDGE) + 2
        eave = oy + D + EAVE - (WALL - 4)
        for q in range(int(top), int(eave) + 5):
            if h2(q, x) > 0.15:
                px[xx, q] = (132, 112, 72, 255)
            px[xx + 1, q] = (70, 58, 38, 255)
        sy = int(eave) + 5
        d.ellipse((xx - 5, sy, xx + 6, sy + 9), fill=STONE[3], outline=INK)
        d.line((xx - 3, sy + 2, xx + 2, sy + 2), fill=STONE[5])
        d.line((xx - 2, sy + 8, xx + 4, sy + 8), fill=STONE[1])
    # the smoke hole's flat stone on the ridge
    rx, ry = 132 + ox, int(oy + mid - (WALL - 4 + RIDGE) + 3)
    d.polygon([(rx - 9, ry), (rx - 4, ry - 7), (rx + 8, ry - 7), (rx + 12, ry), (rx + 11, ry + 5), (rx - 8, ry + 5)], fill=STONE[3], outline=INK)
    d.polygon([(rx - 6, ry - 1), (rx - 3, ry - 5), (rx + 7, ry - 5), (rx + 9, ry - 1)], fill=(20, 18, 18))
    outline(im)
    return im, (ox + W // 2, oy + D)


def bed():
    """A straw bed with a grey blanket thrown over its foot."""
    W, H = 58, 34
    im = blank(W, H)
    px = im.load()
    for y in range(H):
        for x in range(W):
            e = min(x, W - 1 - x, y, H - 1 - y) - 4 * h2(x // 3, y // 3, 1)
            if e < 1:
                continue
            t = 1 + int(h2(x // 4, y, 3) * 2.6) - (1 if y > H - 9 else 0)
            c = HAY[max(0, min(3, t))]
            if x > 32 + 3 * h2(y // 4, 8) and x < 54:
                t = 1.4 + (0.9 if y < 12 else 0) - (1.0 if y > H - 9 else 0) + (0.8 if x < 36 else 0) - (0.7 if (x + y // 2) % 9 == 0 else 0)
                c = [(58, 54, 58), (78, 74, 78), (100, 96, 98), (122, 118, 118)][max(0, min(3, int(t)))]
            px[x, y] = c + (255,)
    return outline(im), (W // 2, H - 1)


def hearth():
    im = blank(38, 26)
    d = ImageDraw.Draw(im)
    d.ellipse((5, 5, 32, 21), fill=(30, 27, 27))
    px = im.load()
    for y in range(6, 21):
        for x in range(6, 32):
            if px[x, y][3] and h2(x, y, 5) > 0.6:
                px[x, y] = [(70, 66, 64), (96, 92, 88), (48, 44, 42)][int(h2(x, y, 6) * 3)] + (255,)
    d.line((10, 15, 25, 10), fill=(24, 18, 16), width=3); d.line((13, 9, 27, 15), fill=(40, 28, 22), width=3)
    for k in range(9):
        a = k / 9.0 * math.tau
        cx, cy = 18.5 + math.cos(a) * 14.5, 13 + math.sin(a) * 9
        d.ellipse((cx - 5, cy - 4, cx + 4, cy + 3), fill=STONE[2 + k % 2], outline=INK)
        d.line((cx - 2, cy - 2, cx + 2, cy - 2), fill=STONE[4 + k % 2])
    return im, (19, 25)


def crook():
    """A shepherd's crook leaning on the wall."""
    im = blank(16, 56)
    d = ImageDraw.Draw(im)
    d.line((7, 8, 10, 53), fill=WOOD[3], width=2); d.line((7, 9, 10, 53), fill=WOOD[5])
    d.arc((1, 1, 9, 12), 150, 20, fill=(196, 178, 140), width=2)
    return outline(im), (10, 54)


def chest(col):
    book = json.load(open(os.path.join(ROOT, "art", "loot", "chest_new.json")))["chest"]
    im = Image.open(os.path.join(ROOT, "art", "loot", "chest_new.png")).convert("RGBA")
    w, h = book["frame"]
    return im.crop((w * col, 0, w * (col + 1), h)), tuple(book["foot"])


# --- The woodcutter's shelter --------------------------------------------------------------------------------

def shelter():
    """A lean-to: two forked posts at the front, a pole across them, and boughs and bracken laid back to the ground."""
    W, H = 124, 92
    im = blank(W, H)
    d = ImageDraw.Draw(im)
    px = im.load()
    # what is under it: dark, a bed of cut bracken to be seen
    for y in range(40, 88):
        for x in range(12, 112):
            t = (y - 40) / 48.0
            c = (int(16 + 22 * t), int(13 + 17 * t), int(12 + 10 * t))
            if y > 66 and h2(x // 4, y // 2, 2) > 0.45:
                c = BRACKEN[1 + int(h2(x, y // 2, 3) * 2)]
                c = tuple(int(v * (0.55 + 0.4 * t)) for v in c)
            if y > 83 - 0 and h2(x // 3, 4) > 0.6:
                continue
            px[x, y] = c + (255,)
    # back poles seen in the dark
    for x in range(20, 108, 13):
        d.line((x, 40, x + 2, 64), fill=(34, 27, 22), width=3)
    # the roof: boughs running down from the front pole to the ground behind, bracken over them
    for y in range(6, 44):
        slant = (44 - y) * 0.12
        for x in range(int(4 + slant), int(W - 4 - slant)):
            r = (y - 6) // 7
            t = 2 + int(h2(x // 2 + r * 13, r, 5) * 2.4) - (1 if (y - 6) % 7 > 4 else 0)
            c = BRACKEN[max(0, min(3, t))]
            if h2(x // 5, r, 9) > 0.80:
                c = BRACKEN[4]
            if (x + r * 3) % 17 < 2 and h2(r, x // 17) > 0.35:
                c = WOOD[4] if (x + r * 3) % 17 == 0 else WOOD[1]
            px[x, y] = c + (255,)
    # its ragged front edge
    for x in range(4, W - 4):
        for q in range(int(h2(x // 2, 31) * 8)):
            px[x, 44 + q] = BRACKEN[int(h2(x, q, 3) * 3)] + (255,)
    # the pole and its posts
    d.rectangle((1, 40, W - 2, 45), fill=TIMBER[2]); d.line((1, 40, W - 2, 40), fill=TIMBER[4]); d.line((1, 45, W - 2, 45), fill=TIMBER[0])
    for x in (10, W - 16):
        d.rectangle((x, 36, x + 6, 89), fill=TIMBER[2]); d.line((x + 1, 38, x + 1, 89), fill=TIMBER[4]); d.line((x + 6, 38, x + 6, 89), fill=TIMBER[0])
        d.line((x - 3, 33, x, 40), fill=TIMBER[3], width=3); d.line((x + 9, 33, x + 6, 40), fill=TIMBER[1], width=3)
        d.rectangle((x - 1, 41, x + 7, 43), fill=(150, 128, 84)); d.line((x - 1, 43, x + 7, 43), fill=(84, 68, 44))
    return outline(im), (W // 2, 89)


def log_end(d, cx, cy, r):
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TIMBER[1])
    d.ellipse((cx - r + 1, cy - r + 1, cx + r - 1, cy + r - 1), fill=CUT[2])
    if r > 4:
        d.ellipse((cx - r + 3, cy - r + 3, cx + r - 3, cy + r - 3), outline=CUT[0])
    d.point((cx, cy), fill=TIMBER[1])
    d.point((cx - 2, cy - r + 2), fill=CUT[3])


def logs():
    """Chopped logs stacked with their cut ends to you, between two stakes."""
    W, H = 74, 48
    im = blank(W, H)
    d = ImageDraw.Draw(im)
    rows = [(40, [9, 23, 37, 51, 65]), (28, [16, 30, 44, 58]), (17, [23, 37, 51])]
    for y, xs in rows:                            # the logs run back from you: their tops show behind the ends
        for x in xs:
            d.rectangle((x - 6, y - 13, x + 6, y), fill=TIMBER[1])
            d.line((x - 2, y - 13, x - 2, y - 5), fill=TIMBER[3]); d.line((x + 4, y - 12, x + 4, y - 3), fill=TIMBER[0])
    for y, xs in rows:
        for k, x in enumerate(xs):
            log_end(d, x + (k * 7 + y) % 2, y, 6)
    return outline(im), (W // 2, 46)


def chips():
    im = blank(74, 26)
    px = im.load()
    for y in range(26):
        for x in range(74):
            if h2(x // 3, y // 2, 4) > 0.78 + 0.5 * (((x - 37) / 37.0) ** 2 + ((y - 13) / 13.0) ** 2 - 0.45):
                px[x, y] = CUT[int(h2(x, y, 2) * 3)] + (255,)
    return im, (37, 22)


def stump(axe):
    e = json.load(open(os.path.join(PAINTED, "painted.json")))["objects"]["stump"]
    x, y, w, h = e["rect"]
    pic = Image.open(os.path.join(PAINTED, "objects.png")).convert("RGBA").crop((x, y, x + w, y + h))
    im = blank(w + 14, h + 24)
    im.alpha_composite(pic, (0, 24))
    if axe:
        d = ImageDraw.Draw(im)
        a = blank(w + 14, h + 24)
        d = ImageDraw.Draw(a)
        d.line((31, 32, 56, 5), fill=TIMBER[1], width=4); d.line((30, 31, 55, 4), fill=TIMBER[4], width=2)
        d.polygon([(22, 27), (31, 24), (38, 33), (30, 41), (24, 38)], fill=IRON[2])
        d.polygon([(22, 27), (24, 38), (28, 40), (26, 27)], fill=IRON[3])
        d.line((31, 24, 38, 33), fill=IRON[0])
        outline(a)
        # the blade's edge is in the wood: nothing of it shows below the cut
        ap = a.load()
        for yy in range(37, a.height):
            for xx in range(a.width):
                ap[xx, yy] = (0, 0, 0, 0)
        im.alpha_composite(a)
        d = ImageDraw.Draw(im)
        d.line((22, 37, 37, 37), fill=(60, 40, 26))
    return im, (e["foot"][0], e["foot"][1] + 24)


# --- The broken cart -----------------------------------------------------------------------------------------

def wheel(im, cx, cy, rx, ry, thick):
    """A spoked wheel: round, or lying flat (ry smaller), with its rim's thickness under it."""
    big = Image.new("RGBA", im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    for k in range(thick, -1, -1):
        d.ellipse((cx - rx, cy - ry + k, cx + rx, cy + ry + k), fill=WOOD[1] if k else WOOD[4])
    f = 5 if ry > rx * 0.7 else 3
    inner = (cx - rx + 5, cy - ry + f, cx + rx - 5, cy + ry - f)
    d.ellipse(inner, fill=(0, 0, 0, 0))
    for k in range(4):
        a = k / 4.0 * math.pi + 0.35
        x, y = math.cos(a) * (rx - 4), math.sin(a) * (ry - f + 1)
        d.line((cx - x, cy - y, cx + x, cy + y), fill=WOOD[3], width=3)
        d.line((cx - x, cy - y - 1, cx + x, cy + y - 1), fill=WOOD[5])
    d.ellipse((cx - 5, cy - 4, cx + 5, cy + 4), fill=WOOD[2], outline=INK); d.ellipse((cx - 2, cy - 2, cx + 2, cy + 2), fill=IRON[2])
    d.arc((cx - rx, cy - ry, cx + rx, cy + ry), 190, 300, fill=IRON[2])
    im.alpha_composite(outline(big))


def cart():
    """A trader's cart on its side: its floor boards towards you, one wheel in the air, a shaft snapped."""
    W, H = 128, 84
    im = blank(W, H)
    d = ImageDraw.Draw(im)
    # the shafts along the ground, one snapped off short
    d.line((86, 70, 122, 77), fill=WOOD[1], width=6); d.line((86, 68, 122, 75), fill=WOOD[4], width=3)
    d.line((84, 46, 104, 50), fill=WOOD[1], width=6); d.line((84, 44, 104, 48), fill=WOOD[4], width=3)
    for q in range(5):
        d.line((104 + q % 3 * 2, 46 + q, 109 - q % 2 * 3, 46 + q), fill=CUT[1])
    # the upper side of the bed, seen from above
    d.polygon([(12, 30), (22, 18), (94, 18), (88, 30)], fill=WOOD[4])
    for y in (22, 26):
        d.line((12 + (30 - y), y, 88 + (30 - y) // 2, y), fill=WOOD[2])
    d.line((22, 18, 94, 18), fill=WOOD[5])
    # its floor, stood on edge: boards along it, two bearers across
    for k in range(5):
        y = 30 + k * 9
        d.rectangle((12, y, 88, y + 8), fill=WOOD[[4, 3, 3, 2, 2][k]]); d.line((12, y, 88, y), fill=WOOD[[5, 4, 4, 3, 3][k]]); d.line((12, y + 8, 88, y + 8), fill=WOOD[0])
    px = im.load()
    for y in range(31, 74):
        for x in range(13, 88):
            if h2(x // 4, y, 81) > 0.91:
                px[x, y] = WOOD[1] + (255,)
    d.rectangle((30, 47, 46, 60), fill=(17, 14, 13)); d.polygon([(46, 47), (51, 52), (46, 56), (50, 60), (46, 60)], fill=(17, 14, 13))   # stove in
    d.line((30, 47, 34, 51), fill=WOOD[5]); d.line((30, 56, 35, 58), fill=WOOD[5])
    for x in (20, 74):
        d.rectangle((x, 28, x + 5, 75), fill=WOOD[1]); d.line((x, 28, x, 75), fill=WOOD[4])
        for y in (34, 52, 70):
            d.point((x + 2, y), fill=IRON[3])
    outline(im)
    # the wheel still on its axle, facing you, and off the ground
    wheel(im, 64, 36, 21, 21, 3)
    return im, (52, 76)


def cart_wheel():
    im = blank(56, 34)
    wheel(im, 27, 14, 24, 11, 4)
    return im, (27, 29)


def crate(opened):
    W, H = 38, 42
    im = blank(W, H)
    d = ImageDraw.Draw(im)
    top = 6
    if opened:
        d.rectangle((3, top, 34, top + 13), fill=(16, 13, 12)); d.rectangle((3, top, 34, top + 2), fill=WOOD[3])
        d.rectangle((3, top, 5, top + 13), fill=WOOD[3]); d.rectangle((32, top, 34, top + 13), fill=WOOD[2])
        for x in range(7, 31, 2):
            d.line((x, top + 9 + (x * 7) % 4, x + 2, top + 12), fill=HAY[1 + x % 3])
    else:
        for k in range(4):
            y = top + k * 3 + (1 if k > 1 else 0)
            d.rectangle((3, y, 34, y + 3), fill=WOOD[4 + k % 2]); d.line((3, y + 3, 34, y + 3), fill=WOOD[2])
    for k in range(3):
        y = top + 14 + k * 7
        d.rectangle((3, y, 34, y + 6), fill=WOOD[[4, 3, 3][k]]); d.line((3, y, 34, y), fill=WOOD[5]); d.line((3, y + 6, 34, y + 6), fill=WOOD[0])
    for x in (3, 29):
        d.rectangle((x, top + 14, x + 5, top + 34), fill=WOOD[2]); d.line((x, top + 14, x, top + 34), fill=WOOD[4])
        for y in (17, 31):
            d.point((x + 2, top + y), fill=IRON[3])
    return outline(im), (19, 40)


def coins():
    """A trader's spilled purse: coins in the grass."""
    im = blank(56, 30)
    d = ImageDraw.Draw(im)
    rnd = random.Random(4)
    for k in range(15):
        x = 28 + rnd.gauss(0, 11)
        y = 15 + rnd.gauss(0, 5.5)
        d.ellipse((x - 3, y - 2, x + 3, y + 3), fill=(94, 66, 24)); d.ellipse((x - 3, y - 2, x + 3, y + 1), fill=(204, 160, 66)); d.line((x - 1, y - 1, x + 1, y - 1), fill=(240, 208, 118))
    return im, (28, 15)


# --- The hunter's hide ---------------------------------------------------------------------------------------

def hide():
    """A low blind of bent boughs with bracken and heather thrown over it, and a long dark slit to look out of."""
    W, H = 128, 84
    im = blank(W, H)
    px = im.load()
    for x in range(4, W - 4):
        u = (x - W / 2) / (W / 2 - 4)
        top = 6 + 40 * (1 - math.sqrt(max(0.0, 1 - abs(u) ** 2.6)))
        foot = 78 - 8 * abs(u) ** 3
        for y in range(int(top + 3 * h2(x // 3, 1)), int(foot)):
            r = (y - 4) // 8
            t = 3.0 - 2.2 * (y - top) / 72.0 + (h2(x // 3 + r * 7, r, 5) - 0.5) * 2.4 - (0.9 if (y - 4) % 8 > 5 else 0)
            c = BRACKEN[max(0, min(3, int(t)))]
            q = h2(x // 6, r, 9)
            if q > 0.82:
                c = BRACKEN[4]
            if h2(x // 14, y // 11, 19) > 0.72 and h2(x // 2, y // 2, 3) > 0.55:
                c = (112, 76, 104) if h2(x, y, 3) > 0.4 else (82, 54, 78)
            px[x, y] = c + (255,)
    d = ImageDraw.Draw(im)
    # the way in: a dark mouth, boughs round it
    for y in range(36, 78):
        for x in range(38, 92):
            if ((x - 65) / 26.0) ** 2 + ((y - 78) / 41.0) ** 2 < 1.0:
                t = max(0.0, (y - 60) / 18.0)
                px[x, y] = (int(15 + 26 * t), int(12 + 20 * t), int(11 + 11 * t), 255)
    d.arc((37, 35, 93, 121), 180, 360, fill=TIMBER[1], width=5); d.arc((38, 35, 92, 121), 184, 330, fill=TIMBER[3], width=2)
    for x, y, x2, y2 in ((14, 44, 26, 8), (110, 46, 98, 10), (54, 22, 60, 2), (74, 22, 70, 3)):
        d.line((x, y, x2, y2), fill=TIMBER[1], width=4); d.line((x, y - 1, x2, y2 - 1), fill=TIMBER[3], width=1)
    for x in range(40, 92):                       # bracken hanging over the mouth's top
        for q in range(int(h2(x // 2, 31) * 9)):
            yy = 78 - int(41 * math.sqrt(max(0, 1 - ((x - 65) / 26.0) ** 2))) + q
            if yy < 74:
                px[x, yy] = BRACKEN[int(h2(x, q, 3) * 3)] + (255,)
    return outline(im), (W // 2, 77)


def rack(full):
    """A drying frame: two goat hides laced to it, or bare."""
    W, H = 84, 60
    im = blank(W, H)
    d = ImageDraw.Draw(im)
    for x in (5, 75):
        d.rectangle((x, 6, x + 4, 57), fill=TIMBER[2]); d.line((x, 6, x, 57), fill=TIMBER[4]); d.line((x + 4, 6, x + 4, 57), fill=TIMBER[0])
    for y in (8, 48):
        d.rectangle((2, y, 82, y + 4), fill=TIMBER[2]); d.line((2, y, 82, y), fill=TIMBER[4]); d.line((2, y + 4, 82, y + 4), fill=TIMBER[0])
    if full:
        for n, ox in enumerate((13, 43)):
            pts = [(6, 15), (12, 20), (16, 15), (22, 21), (27, 16), (25, 26), (24, 34), (27, 45), (20, 41), (14, 46), (9, 41), (3, 45), (5, 34), (4, 25), (1, 17)]
            a = blank(W, H)
            da = ImageDraw.Draw(a)
            da.polygon([(x + ox, y) for x, y in pts], fill=HIDE[2])
            ap = a.load()
            for y in range(H):
                for x in range(W):
                    if ap[x, y][3]:
                        u = abs(x - ox - 14) / 13.0
                        t = 2.6 - 1.3 * u + (h2(x // 2, y // 3, n) - 0.5) * 1.6 + (0.5 if n else 0)
                        ap[x, y] = HIDE[max(0, min(3, int(t)))] + (255,)
            outline(a)
            for x, y in ((1, 17), (27, 16), (3, 45), (27, 45)):
                da.line((x + ox, y, x + ox + (-2 if x < 9 else 2), 11 if y < 30 else 49), fill=(170, 150, 108))
            im.alpha_composite(a)
    return outline(im), (W // 2, 56)


# --- The pen ------------------------------------------------------------------------------------------------

PEN = (134, 96)                  # the pen's ground
GATE = (46, 44)                   # where its gate starts along the front, and how wide it is


def rail_run(w, gap=None):
    """A wattle fence seen from its front, `w` long: stakes and woven rods."""
    H = 34
    im = blank(w + 4, H)
    px = im.load()
    for x in range(w):
        for y in range(8, 29):
            r = (y - 8) // 4
            up = ((x // 11) + r) % 2 == 0
            t = 1 + (1 if (y - 8) % 4 == 0 else 0) + (1 if up else 0) - (1 if (y - 8) % 4 == 3 else 0) + (1 if h2(x // 5, r, 4) > 0.75 else 0)
            px[x + 2, y] = TIMBER[max(0, min(4, t))] + (255,)
    d = ImageDraw.Draw(im)
    n = max(1, round((w - 4) / 22.0))
    for x in [2 + (w - 4) * k // n for k in range(n + 1)]:
        d.rectangle((x, 2, x + 3, 32), fill=TIMBER[2]); d.line((x, 2, x, 32), fill=TIMBER[4]); d.line((x + 3, 2, x + 3, 32), fill=TIMBER[0]); d.line((x + 1, 2, x + 2, 2), fill=CUT[2])
    return outline(im), ((w + 4) // 2, 32)


def rail_side(depth):
    """The same fence running away from you: its top and its stakes."""
    H = depth + 32
    im = blank(12, H)
    d = ImageDraw.Draw(im)
    d.rectangle((3, 8, 8, H - 5), fill=TIMBER[1])
    px = im.load()
    for y in range(8, H - 4):
        for x in range(3, 9):
            px[x, y] = TIMBER[[2, 3, 3, 2, 1, 1][x - 3] - (1 if (y // 3) % 2 and x in (4, 6) else 0)] + (255,)
    for y in list(range(2, depth, 22)) + [depth - 2]:
        d.rectangle((4, y, 7, y + 30), fill=TIMBER[2]); d.line((4, y, 4, y + 30), fill=TIMBER[4]); d.line((7, y, 7, y + 30), fill=TIMBER[0]); d.line((5, y, 6, y), fill=CUT[2])
    return outline(im), (6, H - 2)


def gate(opened):
    if not opened:
        w = GATE[1]
        im = blank(w + 4, 36)
        d = ImageDraw.Draw(im)
        for y in (9, 17, 25):
            d.rectangle((2, y, w + 1, y + 4), fill=WOOD[4]); d.line((2, y, w + 1, y), fill=WOOD[5]); d.line((2, y + 4, w + 1, y + 4), fill=WOOD[1])
        d.line((5, 28, w - 2, 11), fill=WOOD[1], width=5); d.line((5, 27, w - 2, 10), fill=WOOD[4], width=2)
        for x in (2, w - 2):
            d.rectangle((x, 5, x + 3, 33), fill=WOOD[3]); d.line((x, 5, x, 33), fill=WOOD[5])
        d.rectangle((w - 9, 15, w, 18), fill=IRON[2])
        return outline(im), ((w + 4) // 2, 33)
    # swung open towards you: seen along its edge
    im = blank(14, 66)
    d = ImageDraw.Draw(im)
    for y in range(3):
        d.polygon([(4, 6 + y * 8), (8, 6 + y * 8), (10, 38 + y * 8), (5, 38 + y * 8)], fill=WOOD[4 - y])
    d.rectangle((3, 3, 7, 33), fill=WOOD[3]); d.line((3, 3, 3, 33), fill=WOOD[5]); d.rectangle((5, 34, 10, 63), fill=WOOD[3]); d.line((5, 34, 5, 63), fill=WOOD[5])
    return outline(im), (5, 33)


# --- The tongs ------------------------------------------------------------------------------------------------

def tongs_pic(d):
    d.line((3, 20, 13, 9), fill=IRON[1], width=3); d.line((3, 19, 13, 8), fill=IRON[3], width=1)
    d.line((8, 21, 12, 9), fill=IRON[1], width=3); d.line((7, 21, 11, 9), fill=IRON[2], width=1)
    d.arc((10, 1, 18, 11), 100, 300, fill=IRON[2], width=2); d.arc((12, 2, 21, 12), 250, 90, fill=IRON[2], width=2)
    d.point((12, 9), fill=IRON[3]); d.rectangle((11, 8, 13, 10), fill=IRON[3])


def tongs():
    im = blank(24, 24)
    tongs_pic(ImageDraw.Draw(im))
    return outline(im), (12, 21)


def tongs_ground(there=True):
    """The tongs leaning on the stub of an old stone anvil block, black with soot (the block alone once they are taken)."""
    im = blank(56, 50)
    d = ImageDraw.Draw(im)
    d.polygon([(6, 28), (12, 18), (38, 16), (48, 24), (49, 42), (41, 46), (12, 46), (5, 40)], fill=STONE[2])
    d.polygon([(8, 28), (13, 19), (38, 17), (46, 24), (41, 30), (14, 32)], fill=STONE[4])
    px = im.load()
    for y in range(50):
        for x in range(56):
            if px[x, y][3] and h2(x, y, 2) > 0.88:
                px[x, y] = STONE[1 + int(h2(x, y, 3) * 4)] + (255,)
            if px[x, y][3] and ((x - 24) / 13.0) ** 2 + ((y - 24) / 5.5) ** 2 < 0.7 + 0.5 * h2(x // 2, y, 8):
                px[x, y] = (38, 36, 39, 255)
    d.line((14, 32, 14, 45), fill=STONE[1]); d.line((41, 30, 42, 45), fill=STONE[1])
    outline(im)
    if not there:
        return im, (28, 45)
    t = blank(56, 50)
    d = ImageDraw.Draw(t)
    d.line((14, 47, 30, 18), fill=IRON[1], width=4); d.line((13, 47, 29, 18), fill=IRON[3])
    d.line((24, 48, 29, 18), fill=IRON[1], width=4); d.line((23, 48, 28, 18), fill=IRON[2])
    d.arc((22, 2, 33, 19), 110, 285, fill=IRON[2], width=3); d.arc((27, 2, 38, 19), 255, 70, fill=IRON[2], width=3)
    d.arc((22, 2, 33, 19), 160, 260, fill=IRON[3]); d.rectangle((27, 15, 31, 19), fill=IRON[3]); d.point((29, 17), fill=INK)
    im.alpha_composite(outline(t))
    return im, (28, 45)


# --- Together -------------------------------------------------------------------------------------------------

def main():
    os.makedirs(OUT, exist_ok=True)
    mw.PLAN = PLAN
    mw.blocks = bothy_blocks
    sets = []
    for name, (im, foot, at) in mw.ruin().items():
        sets.append(("bothy_" + name, im, foot, {"at": list(at)}))
    for name, (im, foot) in [("bothy_floor", bothy_floor()), ("bothy_shell", shell()), ("bed", bed()), ("hearth", hearth()), ("crook", crook()),
            ("chest", chest(0)), ("chest_open", chest(5)),
            ("shelter", shelter()), ("logs", logs()), ("chips", chips()), ("stump_axe", stump(True)), ("stump", stump(False)),
            ("cart", cart()), ("cart_wheel", cart_wheel()), ("crate", crate(False)), ("crate_open", crate(True)), ("coins", coins()),
            ("hide", hide()), ("rack", rack(True)), ("rack_bare", rack(False)),
            ("pen_back", rail_run(PEN[0])), ("pen_side", rail_side(PEN[1])), ("pen_front_l", rail_run(GATE[0])), ("pen_front_r", rail_run(PEN[0] - GATE[0] - GATE[1])),
            ("gate", gate(False)), ("gate_open", gate(True)), ("tongs", tongs_ground()), ("tongs_gone", tongs_ground(False))]:
        sets.append((name, im, foot, {}))
    W = 640
    x = y = 1
    row = 0
    places = []
    for name, im, foot, more in sets:
        if x + im.width + 1 > W:
            x, y, row = 1, y + row + 1, 0
        places.append((x, y))
        x += im.width + 1
        row = max(row, im.height)
    sheet = blank(W, y + row + 1)
    BW, BD = PLAN
    solid = [[0, 0, BW, THICK], [0, THICK, THICK, BD - THICK], [BW - THICK, THICK, THICK, BD - THICK],
             [THICK, BD - THICK, DOOR[0] - THICK, THICK], [DOOR[0] + DOOR[1], BD - THICK, BW - THICK - DOOR[0] - DOOR[1], THICK]]
    book = {"note": "STAND-IN pictures made by tools/new_art/make_sites.py (Claude's). One picture pixel to one of the new look's.", "px": 1,
            "bothy": {"size": list(PLAN), "solid": solid, "door": list(DOOR), "thick": THICK, "chest": [146, 38], "bed": [50, 54], "hearth": [100, 62], "crook": [88, 22]},
            "pen": {"size": list(PEN), "gate": list(GATE)}, "pieces": {}}
    for (name, im, foot, more), (x, y) in zip(sets, places):
        sheet.alpha_composite(im, (x, y))
        entry = {"box": [x, y, im.width, im.height], "foot": list(foot)}
        entry.update(more)
        book["pieces"][name] = entry
    sheet.save(os.path.join(OUT, "sites.png"))
    tongs()[0].save(os.path.join(ROOT, "art", "items", "keepers_tongs_icon.png"))
    # Memory's own picture for the smith's price: the approved mote that flies to you, twice its size.
    mote = json.load(open(os.path.join(ROOT, "art", "loot", "loot.json")))["sprites"]["memory_mote"]
    x, y = mote["box"][:2]
    pic = Image.open(os.path.join(ROOT, "art", "loot", "loot.png")).convert("RGBA").crop((x, y, x + 7, y + 7)).resize((14, 14), Image.NEAREST)
    icon = blank(24, 24)
    icon.alpha_composite(pic, (5, 5))
    icon.save(os.path.join(ROOT, "art", "items", "memory_icon.png"))
    json.dump(book, open(os.path.join(OUT, "sites.json"), "w"), indent=1)
    if "--preview" in sys.argv:
        to = sys.argv[sys.argv.index("--preview") + 1]
        os.makedirs(to, exist_ok=True)
        grass = Image.open(os.path.join(PAINTED, "grass_a.png")).convert("RGBA")
        bg = blank(max(sheet.width, 640), sheet.height + 260)
        for gy in range(0, bg.height, 512):
            for gx in range(0, bg.width, 512):
                bg.paste(grass, (gx, gy))
        bg.alpha_composite(sheet)
        P = {s[0]: s for s in sets}

        def at(name, x, y):
            s = P[name]
            bg.alpha_composite(s[1], (x - s[2][0], y - s[2][1]))
        for n, ox in enumerate((60, 330)):
            oy = sheet.height + 110
            at("bothy_floor", ox, oy)
            at("bothy_back", ox + BW // 2, oy + THICK)
            for key in ("crook", "chest", "bed", "hearth"):
                bx, by = book["bothy"][key]
                at(key, ox + bx, oy + by)
            for key in ("left", "right", "front_l", "front_r"):
                a = P["bothy_" + key][3]["at"]
                at("bothy_" + key, ox + a[0], oy + a[1])
            if n:
                at("bothy_shell", ox + BW // 2, oy + BD)
        bg.resize((bg.width * 2, bg.height * 2), Image.NEAREST).convert("RGB").save(os.path.join(to, "sites.png"))
    print("wrote", sheet.size, len(sets), "pieces")


if __name__ == "__main__":
    main()
