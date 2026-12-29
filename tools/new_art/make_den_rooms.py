#!/usr/bin/env python3
"""The Hound Den's maze, STAND-IN pictures drawn by code until proper art can be made (PixelLab, 3 January 2027):
    art/den/floor_<place>.png      what lies on the floor of each place: the approved ground paintings' own pixels
                                   (art/highlands/painted/, only read) in other colours, and what is strewn over them.
                                   den_floor.gd cuts each to its place with a ragged edge.
    art/den/rooms.png, rooms.json  what stands and lies in there: a heap of skulls, glowing caps, hides, ice, a burnt-out
                                   fire, loose bones, cracks in the ice, packed snow, paw prints, scratches, and the
                                   things to find

    python3 tools/new_art/make_den_rooms.py [--preview DIR]
Run tools/new_art/shrink_png.py on art/den afterwards.
"""
import json, math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_den import BONE, CLOTH, DUST, INK, IRON, LEATHER, MEAT, ROOT, bones, long_bone, outlined, settle, stag

PAINTED = ROOT + "/art/highlands/painted/"
W, H = 640, 520                      # a floor's size: more than the biggest place and what spills out of it
CX, CY = W // 2, H // 2
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
SOFT = (46, 41, 46, 255)             # the outline of what lies on the floor

# from dark to light: what each ground painting is turned into
EARTH = [(44, 32, 34), (64, 44, 42), (84, 56, 48), (104, 71, 57), (126, 92, 72)]
STRAW = [(70, 52, 40), (106, 80, 52), (142, 110, 68), (176, 142, 90), (206, 176, 122)]
FUR = [(58, 52, 62), (88, 81, 90), (124, 117, 124), (164, 158, 160), (206, 201, 198)]
MOSS = [(22, 46, 46), (34, 66, 58), (52, 90, 68), (80, 118, 78), (122, 150, 92)]
ASH = [(40, 38, 44), (58, 55, 60), (82, 78, 80), (108, 102, 100), (140, 132, 126)]
ICE = [(66, 118, 140), (92, 146, 164), (120, 172, 186), (156, 200, 210), (206, 232, 236)]


def noise(w, h, period, seed):
    """Smooth lumps between 0 and 1."""
    rng = np.random.default_rng(seed)
    gw, gh = int(w / period) + 3, int(h / period) + 3
    g = rng.random((gh, gw))
    y, x = np.mgrid[0:h, 0:w] / period
    i, j = x.astype(int), y.astype(int)
    u, v = x - i, y - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    a = g[j, i] * (1 - u) + g[j, i + 1] * u
    b = g[j + 1, i] * (1 - u) + g[j + 1, i + 1] * u
    return a * (1 - v) + b * v


def lumps(w, h, period, seed):
    return 0.6 * noise(w, h, period, seed) + 0.28 * noise(w, h, period / 2.3, seed + 1) + 0.12 * noise(w, h, period / 5.1, seed + 2)


def ground(name, at):
    """An approved ground painting, W by H of it from `at`. Three of them do not meet themselves where they repeat: there
    another part of the same painting is laid over the join, with an uneven edge."""
    im = np.asarray(Image.open(PAINTED + name + ".png").convert("RGB"))
    n = 256 if name in ("path_earth", "water", "snow") else im.shape[0]
    im = im[:n, :n]
    y, x = np.mgrid[0:H, 0:W]
    out = im[(y + at[1]) % n, (x + at[0]) % n].copy()
    if n == 256:
        near = 42 + 40 * (lumps(W, H, 26, 3) - 0.5)
        bad = lambda dx, dy: np.minimum(np.minimum((x + dx) % n, n - 1 - (x + dx) % n), np.minimum((y + dy) % n, n - 1 - (y + dy) % n)) < near
        left = bad(*at)
        for i, j in ((121, 109), (63, 57), (178, 60), (128, 60), (60, 128), (190, 128), (128, 190), (96, 96), (160, 96), (96, 160), (160, 160)):
            dx, dy = at[0] + i, at[1] + j
            other = im[(y + dy) % n, (x + dx) % n]
            here = left & ~bad(dx, dy)
            out[here] = other[here]
            left &= ~here
        assert not left.any(), name
    return out


def turned(name, tones, at=(0, 0), spread=2.1):
    """A ground painting in other colours: how light each of its pixels is picks the colour, dithered between two."""
    im = ground(name, at).astype(float)
    lum = im @ np.array([0.3, 0.59, 0.11])
    lum = (lum - lum.mean()) / (lum.std() + 1e-6) / (2 * spread) + 0.5
    k = np.clip(lum, 0, 0.999) * (len(tones) - 1)
    i = k.astype(int)
    up = (k - i) > np.tile(BAYER, (H // 4 + 1, W // 4 + 1))[:H, :W] * 0.55 + 0.22
    return np.array(tones)[np.minimum(i + up, len(tones) - 1)].astype(np.uint8)


def plain(name, at=(0, 0)):
    return ground(name, at)


def round_(rx, ry, wob, seed):
    """1 in the middle of the floor falling to 0 at an uneven edge about (rx, ry) out."""
    y, x = np.mgrid[0:H, 0:W]
    r = np.sqrt(((x - W / 2) / rx) ** 2 + ((y - H / 2) / ry) ** 2)
    return np.clip((1.15 - r + (lumps(W, H, 46, seed) - 0.5) * wob) * 1.6, 0, 1)


class Floor:
    def __init__(self):
        self.rgb = np.zeros((H, W, 3), np.uint8)
        self.a = np.zeros((H, W))

    def lay(self, rgb, cover, seed, cut=0.5):
        """`rgb` over what is there wherever `cover` is more than about `cut`: lumpy, its edge dithered a little."""
        k = cover + (lumps(W, H, 17, seed) - 0.5) * 0.5
        k += (np.tile(BAYER, (H // 4 + 1, W // 4 + 1))[:H, :W] - 0.5) * 0.1
        on = k > cut
        rim = on & (k < cut + 0.045)
        self.rgb[on] = rgb[on]
        self.rgb[rim] = (rgb[rim] * 0.8).astype(np.uint8)
        self.a = np.maximum(self.a, np.where(on, 1.0, 0.0))

    def stain(self, cover, colour, share):
        for c in range(3):
            v = self.rgb[..., c].astype(float)
            m = np.clip(cover, 0, 1) * share
            step = np.floor(m * 5 + np.tile(BAYER, (H // 4 + 1, W // 4 + 1))[:H, :W]) / 5
            self.rgb[..., c] = np.clip(v * (1 - step) + colour[c] * step, 0, 255).astype(np.uint8)

    def image(self):
        out = np.dstack([self.rgb, (self.a * 255).astype(np.uint8)])
        return Image.fromarray(out, "RGBA")


def strew(im, pieces, many, seed, lo=0.0, hi=1.0):
    """Small things strewn over a floor that has something on it, not on top of each other, between `lo` and `hi` out."""
    rnd = random.Random(seed)
    put = []
    for _ in range(many * 8):
        if len(put) >= many:
            break
        x, y = rnd.uniform(30, W - 40), rnd.uniform(26, H - 40)
        r = math.hypot((x - W / 2) / (W / 2), (y - H / 2) / (H / 2))
        if not lo <= r <= hi or any(math.hypot(x - a, (y - b) * 1.4) < 30 for a, b in put):
            continue
        p = rnd.choice(pieces)
        if rnd.random() < 0.5:
            p = p.transpose(Image.FLIP_LEFT_RIGHT)
        im.alpha_composite(p, (int(x) - p.width // 2, int(y) - p.height // 2))
        put.append((x, y))


# --- The floors -----------------------------------------------------------------------------------------------------

ALL = np.ones((H, W))                # (den_floor.gd cuts them to their places)


def blob(dx, dy, rx, ry, seed, wob=0.9, period=20):
    """1 round a spot (from the middle of the floor), falling to 0 at an uneven edge."""
    yy, xx = np.mgrid[0:H, 0:W]
    return np.clip(1.2 - np.hypot((xx - CX - dx) / rx, (yy - CY - dy) / ry) + (lumps(W, H, period, seed) - 0.5) * wob, 0, 1)


def hall():
    """Snow blown in through a crack high up, drifted in the middle of the room."""
    f = Floor()
    f.lay(turned("path_earth", ASH, (90, 40)), ALL, 6)
    f.lay(plain("snow", (20, 10)), round_(118, 84, 1.1, 7), 8)
    return f.image()


def larder():
    """Earth trodden dark with what was eaten there, and bones everywhere."""
    f = Floor()
    f.lay(turned("path_earth", EARTH), ALL, 12)
    for k, (x, y, r) in enumerate(((-50, -30, 66), (60, 35, 52), (10, -72, 44), (-120, 40, 40), (130, -40, 40), (-10, 90, 38))):
        f.stain(blob(x, y, r, r * 0.7, 40 + k, 1.3, 22), (54, 22, 26), 0.75)
    im = f.image()
    strew(im, [bones(0), bones(1), bones(2)], 34, 13, 0.1)
    return im


def pool():
    """Round the ice: frost on the stone."""
    f = Floor()
    f.lay(turned("dug_floor", [(56, 74, 88), (74, 96, 110), (100, 124, 136), (138, 160, 168), (184, 202, 206)]), ALL, 22)
    f.lay(plain("snow", (200, 60)), round_(330, 260, 1.5, 23) * 0.9, 24, 0.6)
    return f.image()


def pool_shore():
    """Round the lake: the same frost, the snow lying all about it."""
    f = Floor()
    f.lay(turned("dug_floor", [(56, 74, 88), (74, 96, 110), (100, 124, 136), (138, 160, 168), (184, 202, 206)]), np.full((H, W), 1.0), 22)
    f.lay(plain("snow", (200, 60)), lumps(W, H, 90, 27) * 1.15, 24, 0.6)
    return f.image()


def nest():
    """Dead bracken and stalks, dragged in and lain on, the earth showing where it is worn through."""
    f = Floor()
    f.lay(turned("path_earth", EARTH, (200, 90)), ALL, 32)
    f.lay(turned("grass_b", STRAW), np.clip(1.28 - 1.5 * np.clip(lumps(W, H, 58, 33) - 0.36, 0, 1) * np.clip(np.hypot((np.mgrid[0:H, 0:W][1] - CX) / 120, (np.mgrid[0:H, 0:W][0] - CY) / 90), 0.2, 1.6), 0, 1), 34)
    for k, (x, y) in enumerate(((-60, -25), (65, 15))):
        f.stain(blob(x, y, 52, 34, 60 + k, 0.5), (92, 66, 46), 0.65)
    return f.image()


def lair():
    """Black earth, and in the middle a deep bed of her own shed fur."""
    f = Floor()
    f.lay(turned("path_earth", [(30, 25, 34), (44, 35, 44), (60, 47, 54), (80, 62, 64), (104, 82, 78)], (40, 200)), ALL, 42)
    f.lay(turned("grass_c", FUR), round_(138, 92, 1.3, 43), 44)
    f.stain(blob(-2, 6, 70, 40, 66, 0.4, 24), (74, 66, 78), 0.6)
    im = f.image()
    strew(im, [bones(0), bones(1), bones(2)], 30, 45, 0.42, 1.1)
    return im


def grotto():
    """Wet stone with low moss grown over it in cushions, and tiny caps in the moss, each in its own small light."""
    f = Floor()
    f.lay(turned("dug_floor", [(26, 36, 44), (36, 50, 56), (48, 66, 68), (66, 88, 84), (92, 116, 104)], (30, 90)), ALL, 52)
    lum = lumps(W, H, 40, 53)
    fine = 0.55 * noise(W, H, 5, 54) + 0.45 * noise(W, H, 2.4, 55)      # (cushions: rounded, no blades)
    gy, gx = np.gradient(noise(W, H, 13, 56) * 5 + fine * 1.6)
    k = np.clip(0.46 - gy * 0.42 - gx * 0.26 + (fine - 0.5) * 0.5, 0, 0.999) * (len(MOSS) - 1)
    i = k.astype(int)
    up = (k - i) > np.tile(BAYER, (H // 4 + 1, W // 4 + 1))[:H, :W] * 0.6 + 0.2
    f.lay(np.array(MOSS)[np.minimum(i + up, len(MOSS) - 1)].astype(np.uint8), np.clip(0.5 + (lum - 0.44) * 3.2, 0, 1), 57)
    rnd = random.Random(58)
    spots = []
    while len(spots) < 46:
        x, y = rnd.randint(12, W - 12), rnd.randint(12, H - 12)
        if lum[y, x] > 0.46 and all(math.hypot(x - a, y - b) > 34 for a, b in spots):
            spots.append((x, y))
    yy, xx = np.mgrid[0:H, 0:W]
    for x, y in spots:
        d = np.clip(1 - np.hypot((xx - x) / 17.0, (yy - y) / 11.0), 0, 1)
        f.stain(d, (214, 178, 92), 0.42)
    im = f.image()
    d = ImageDraw.Draw(im)
    for x, y in spots:
        for _ in range(rnd.randint(2, 4)):
            a, b, r = x + rnd.randint(-6, 6), y + rnd.randint(-3, 3), rnd.randint(1, 2)
            d.line((a, b, a, b + 2), fill=(204, 192, 158, 255))
            d.line((a - r, b, a + r, b), fill=(232, 184, 92, 255)); d.point((a, b - 1), fill=(250, 226, 146, 255)); d.point((a - r + 1, b - 1), fill=(250, 226, 146, 255))
    return im


def store():
    f = Floor()
    f.lay(plain("snow", (90, 220)), ALL, 62)
    return f.image()


def wall():
    """Ash, trodden about, round somebody's burnt-out fire."""
    f = Floor()
    f.lay(turned("path_earth", ASH, (10, 130)), ALL, 72)
    f.stain(blob(0, -4, 60, 40, 73, 0.9, 18), (22, 20, 26), 0.8)
    return f.image()


def camp():
    f = Floor()
    f.lay(turned("path_earth", [(62, 55, 54), (80, 70, 65), (100, 87, 78), (122, 106, 92), (150, 132, 112)], (300, 30)), ALL, 82)
    return f.image()


def hole():
    f = Floor()
    f.lay(turned("path_earth", EARTH, (120, 10)), ALL, 90)
    f.lay(turned("grass_b", STRAW, (60, 200)), round_(92, 62, 0.9, 91), 92)
    return f.image()


def ice():
    """The frozen pool itself: the pond's own painting gone pale, long cracks healed white in it, frost along its edge."""
    y, x = np.mgrid[0:H, 0:W]
    flat = 0.55 * noise(W, H, 74, 101) + 0.25 * noise(W // 3 + 1, H, 21, 102).repeat(3, 1)[:, :W] + 0.2 * noise(W, H, 19, 104)      # (clear and dark here, cloudy there)
    k = np.clip((flat - 0.22) * 1.7, 0, 0.999) * (len(ICE) - 1)
    i = k.astype(int)
    up = (k - i) > np.tile(BAYER, (H // 4 + 1, W // 4 + 1))[:H, :W] * 0.7 + 0.15
    base = np.array(ICE)[np.minimum(i + up, len(ICE) - 1)]
    im = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    d = ImageDraw.Draw(im)
    rnd = random.Random(103)
    for _ in range(15 * W * H // 332800):                                  # (healed cracks: pale, thin, here and there forking)
        px, py, a = rnd.uniform(0, W), rnd.uniform(0, H), rnd.uniform(0, math.tau)
        for k in range(rnd.randint(5, 12)):
            nx, ny = px + math.cos(a) * rnd.uniform(9, 20), py + math.sin(a) * rnd.uniform(6, 13)
            d.line((px, py, nx, ny), fill=(186, 220, 226, 255) if k % 3 else (214, 238, 240, 255))
            if rnd.random() < 0.3:
                b = a + rnd.choice((-1, 1)) * rnd.uniform(0.6, 1.1)
                d.line((nx, ny, nx + math.cos(b) * 14, ny + math.sin(b) * 9), fill=(168, 208, 216, 255))
            px, py, a = nx, ny, a + rnd.uniform(-0.6, 0.6)
    for _ in range(60 * W * H // 332800):                                  # (air caught under it)
        bx, by = rnd.randint(4, W - 8), rnd.randint(4, H - 8)
        d.ellipse((bx, by, bx + rnd.randint(1, 3), by + rnd.randint(1, 2)), outline=(150, 196, 208, 255))
    for _ in range(26 * W * H // 332800):                                  # (light lying on it)
        bx, by, n = rnd.randint(4, W - 40), rnd.randint(4, H - 8), rnd.randint(8, 26)
        d.line((bx, by, bx + n, by - n // 4), fill=(176, 214, 220, 255))
    return im


def great(what):
    """The same floor for the lake (29 December): wider than the others."""
    global W, H, CX, CY
    was = W, H
    W, H = 1120, 880
    CX, CY = W // 2, H // 2
    im = what()
    W, H = was
    CX, CY = W // 2, H // 2
    return im


# --- What stands and lies there ------------------------------------------------------------------------------------

def heap():
    """Skulls and long bones thrown together against the wall."""
    im = Image.new("RGBA", (62, 34))
    d = ImageDraw.Draw(im)
    d.polygon([(3, 32), (8, 22), (18, 13), (30, 8), (42, 12), (53, 21), (59, 32)], fill=BONE[3])
    rnd = random.Random(5)
    for k in range(17):
        x = 8 + k * 2.9
        top = 30 - 20 * (1 - ((x - 31) / 29.0) ** 2)
        y = rnd.uniform(top + 2, 30)
        a = rnd.uniform(-0.5, 0.5)
        long_bone(d, int(x - 6 * math.cos(a)), int(y - 6 * math.sin(a)), int(x + 6 * math.cos(a)), int(y + 6 * math.sin(a)))
    for x, y, r in ((20, 20, 5), (32, 13, 6), (43, 21, 5), (30, 26, 5)):
        d.ellipse((x - r, y - r + 1, x + r, y + r - 1), fill=BONE[1])
        d.arc((x - r, y - r + 1, x + r, y + r - 1), 180, 300, fill=BONE[0])
        d.rectangle((x - 2, y + r - 2, x + 3, y + r), fill=BONE[1])
        d.rectangle((x - 3, y, x - 2, y + 1), fill=INK)
        d.rectangle((x + 2, y, x + 3, y + 1), fill=INK)
        d.point((x, y + 3), fill=INK)
    return settle(outlined(im, SOFT), 77, 4)


def caps(which):
    """Glowing caps on pale stalks, grown out of the foot of the wall."""
    im = Image.new("RGBA", (40, 34))
    d = ImageDraw.Draw(im)
    CAP = [(250, 226, 146, 255), (232, 184, 92, 255), (188, 132, 66, 255), (122, 84, 58, 255)]
    STALK = [(226, 214, 180, 255), (178, 164, 138, 255)]
    rows = ([(12, 14, 6), (23, 8, 8), (31, 19, 5), (17, 22, 4)], [(10, 19, 5), (20, 12, 7), (29, 16, 6), (25, 24, 3)], [(14, 10, 7), (26, 15, 7), (19, 22, 4), (8, 22, 3)])[which]
    for x, y, r in sorted(rows, key=lambda t: t[1]):
        foot = 32 - (1 if x % 2 else 0)
        lean = (x - 20) // 7
        for yy in range(y, foot):
            t = (yy - y) / max(foot - y, 1)
            cx = x - round(lean * t * t)
            d.line((cx - 1, yy, cx + 1, yy), fill=STALK[1])
            d.point((cx - 1, yy), fill=STALK[0])
        h = max(2, round(r * 0.62))
        d.pieslice((x - r, y - h, x + r, y + h), 180, 360, fill=CAP[1])
        d.arc((x - r, y - h, x + r, y + h), 190, 300, fill=CAP[0])
        d.line((x - r, y, x + r, y), fill=CAP[2])
        d.line((x - r + 1, y + 1, x + r - 1, y + 1), fill=CAP[3])
        d.point((x - r // 2, y - h // 2), fill=CAP[0]); d.point((x + r // 3, y - h // 2 - 1), fill=CAP[0])
    return settle(outlined(im, (44, 36, 40, 255)), 80 + which, 2)


def hides():
    """Hides thrown over each other, frost on them."""
    im = Image.new("RGBA", (58, 30))
    d = ImageDraw.Draw(im)
    for pts, c in (([(4, 28), (7, 18), (18, 12), (30, 14), (34, 28)], (112, 82, 62, 255)), ([(24, 28), (26, 14), (36, 8), (48, 12), (55, 28)], (134, 104, 80, 255)), ([(12, 28), (18, 19), (30, 17), (41, 21), (44, 28)], (92, 66, 54, 255))):
        d.polygon(pts, fill=c)
        d.line(pts[1:4], fill=tuple(min(255, v + 34) for v in c[:3]) + (255,))
        for k in range(9):
            x = pts[0][0] + 3 + k * (pts[-1][0] - pts[0][0] - 5) // 9
            d.line((x, 25 - k % 3 * 3, x - 1, 28 - k % 3 * 3), fill=tuple(int(v * 0.74) for v in c[:3]) + (255,))
    for x, y, n in ((9, 17, 7), (28, 14, 8), (38, 9, 8), (22, 18, 6)):
        d.line((x, y, x + n, y - 1), fill=(222, 232, 243, 255)); d.line((x + 1, y + 1, x + n - 2, y), fill=(190, 206, 226, 255))
    return settle(outlined(im, SOFT), 85, 4)


def larder_heap(whole):
    """The pack's larder: a ribcage of meat, a haunch, hides and horns in one lump of ice; or what is left when it is broken."""
    im = Image.new("RGBA", (76, 50))
    d = ImageDraw.Draw(im)
    if whole:
        d.polygon([(5, 46), (8, 24), (20, 9), (40, 4), (58, 11), (69, 27), (72, 46)], fill=ICE[1])
        d.polygon([(8, 45), (12, 27), (23, 13), (40, 8), (55, 14), (65, 29), (68, 45)], fill=ICE[2])
        # (what is in it, dimmed by the ice over it)
        inside = Image.new("RGBA", im.size)
        e = ImageDraw.Draw(inside)
        e.polygon([(16, 43), (18, 30), (29, 24), (42, 26), (46, 43)], fill=(120, 88, 70, 255)); e.line([(18, 30), (29, 24), (42, 26)], fill=(168, 132, 104, 255))
        e.ellipse((36, 14, 57, 31), fill=(150, 62, 56, 255)); e.ellipse((39, 15, 54, 25), fill=(190, 92, 78, 255)); e.line((54, 28, 64, 38), fill=BONE[3], width=3); e.ellipse((61, 36, 66, 41), fill=BONE[3])
        for k in range(4):
            e.arc((20 + k * 5, 14, 32 + k * 5, 34), 200, 330, fill=BONE[2 + k % 2], width=2)
        e.line([(48, 42), (53, 35), (60, 33)], fill=(206, 190, 156, 255), width=2)
        a = np.asarray(inside).astype(float)
        base = np.asarray(im).astype(float)
        m = (a[..., 3:] > 0) * 0.74
        out = base.copy(); out[..., :3] = base[..., :3] * (1 - m) + a[..., :3] * m
        im = Image.fromarray(out.astype(np.uint8), "RGBA")
        d = ImageDraw.Draw(im)
        d.line([(12, 27), (23, 13), (40, 8), (55, 14)], fill=ICE[4]); d.line([(13, 29), (24, 15), (38, 10)], fill=ICE[4])
        for x, y, n in ((28, 16, 9), (50, 20, 6), (17, 34, 8), (58, 34, 7), (38, 34, 10)):
            d.line((x, y, x + n // 2, y - n), fill=ICE[4])
        for x in range(8, 70, 5):
            d.line((x, 45, x + 2, 42 - x % 3), fill=(232, 242, 246, 255))
    else:
        for x, y, r, c in ((14, 40, 9, 1), (34, 43, 6, 2), (57, 39, 10, 1), (25, 45, 5, 3), (46, 46, 5, 3), (67, 45, 5, 2)):
            d.polygon([(x - r, y + r // 2), (x - r // 2, y - r), (x + r // 3, y - r // 2 - 2), (x + r, y + r // 2)], fill=ICE[c])
            d.line([(x - r // 2, y - r), (x + r // 3, y - r // 2 - 2)], fill=ICE[4]); d.line([(x - r // 2, y - r), (x - 1, y + r // 2)], fill=ICE[3])
        long_bone_like = [(40, 40), (50, 35)]
        d.line(long_bone_like, fill=BONE[3], width=2)
    return settle(outlined(im, SOFT), 88, 4)


def ripple(k):
    """The water closing round somebody in it to the waist: rings by code, two steps of light, the nearest broken."""
    im = Image.new("RGBA", (64, 34))
    y, x = np.mgrid[0:34, 0:64]
    r = np.sqrt(((x - 31.5) / 30.0) ** 2 + ((y - 16.5) / 15.0) ** 2)
    a = np.arctan2(y - 16.5, x - 31.5)
    out = np.zeros((34, 64, 4), np.uint8)
    out[r < 0.62 + 0.03 * np.sin(a * 5 + k)] = (24, 58, 78, 255)
    for ring, c, w in ((0.62 + k * 0.09, (150, 206, 216, 255), 0.045), (0.5 + (k * 0.09) % 0.27, (92, 152, 170, 255), 0.04)):
        on = np.abs(r - ring - 0.02 * np.sin(a * 4 + k * 2)) < w
        on &= np.sin(a * 3 + k * 1.7 + ring * 9) > -0.55
        out[on] = c
    return Image.fromarray(out, "RGBA")


def icicles(which):
    """Ice standing up out of the floor where it dripped."""
    im = Image.new("RGBA", (34, 40))
    d = ImageDraw.Draw(im)
    T = [(236, 248, 250, 255), (176, 212, 222, 255), (122, 168, 190, 255), (82, 122, 152, 255)]
    rows = ([(8, 18, 3), (17, 3, 5), (26, 14, 4)], [(10, 9, 4), (20, 17, 4), (28, 23, 2)], [(7, 24, 2), (15, 11, 5), (25, 6, 4)])[which]
    for x, top, r in rows:
        d.polygon([(x - r, 37), (x - r + 1, (37 + top) // 2), (x, top), (x + r - 1, (37 + top) // 2 + 2), (x + r, 37)], fill=T[2])
        d.polygon([(x - r, 37), (x - r + 1, (37 + top) // 2), (x, top), (x, 37)], fill=T[1])
        d.line((x - r + 1, 35, x - 1, top + 3), fill=T[0])
        d.line((x + r - 1, 36, x + r - 2, (37 + top) // 2 + 3), fill=T[3])
    d.ellipse((2, 34, 31, 39), fill=T[1]); d.arc((2, 34, 31, 39), 180, 300, fill=T[0])
    return outlined(im, (48, 70, 92, 255))


def embers():
    """A fire long out: black stones, charred ends, grey ash."""
    im = Image.new("RGBA", (36, 22))
    d = ImageDraw.Draw(im)
    d.ellipse((6, 6, 29, 18), fill=(30, 27, 32, 255)); d.ellipse((10, 8, 25, 15), fill=(112, 106, 106, 255)); d.ellipse((13, 9, 21, 13), fill=(146, 139, 134, 255))
    d.line((9, 7, 24, 14), fill=(52, 40, 40, 255), width=2); d.line((25, 7, 13, 15), fill=(66, 48, 44, 255), width=2); d.line((9, 6, 22, 12), fill=(94, 70, 58, 255))
    for x, y in ((5, 9), (9, 4), (17, 2), (25, 4), (29, 9), (27, 15), (19, 18), (10, 17), (5, 13)):
        d.ellipse((x - 2, y - 1, x + 3, y + 3), fill=(92, 92, 102, 255)); d.line((x - 1, y - 1, x + 1, y - 1), fill=(138, 138, 146, 255))
    return outlined(im, SOFT)


def loose(which):
    """One loose bone to step round (a long one, a rib, a small skull, a jaw, a knuckle, a splintered end): bleached nearly
    white, so that it shows on straw and earth alike."""
    im = Image.new("RGBA", (24, 18))
    d = ImageDraw.Draw(im)
    P = [(250, 244, 226, 255), (226, 214, 188, 255), (170, 154, 132, 255)]

    def knob(x, y):
        d.ellipse((x - 2, y - 1, x + 1, y + 2), fill=P[1]); d.point((x - 1, y - 1), fill=P[0]); d.point((x, y), fill=P[0])

    if which in (0, 1):
        x0, y0, x1, y1 = ((4, 11, 19, 5), (6, 5, 17, 12))[which]
        d.line((x0, y0 + 2, x1, y1 + 2), fill=P[2]); d.line((x0, y0, x1, y1), fill=P[0]); d.line((x0, y0 + 1, x1, y1 + 1), fill=P[1])
        knob(x0, y0); knob(x0 + 1, y0 + 2); knob(x1, y1); knob(x1 + 1, y1 + 2)
    elif which == 2:
        for k in range(3):                               # (ribs still side by side)
            d.arc((3 + k * 5, 3 + k, 13 + k * 5, 17 + k), 175, 275, fill=P[0]); d.arc((3 + k * 5, 4 + k, 13 + k * 5, 18 + k), 175, 265, fill=P[2])
    elif which == 3:
        d.ellipse((5, 4, 14, 12), fill=P[1]); d.arc((5, 4, 14, 12), 170, 310, fill=P[0]); d.rectangle((13, 8, 18, 11), fill=P[1]); d.line((13, 8, 18, 9), fill=P[0])
        d.rectangle((10, 7, 12, 8), fill=INK); d.point((17, 10), fill=INK); d.line((13, 12, 17, 12), fill=P[2])
    elif which == 4:
        d.line([(4, 5), (6, 11), (12, 13), (19, 11)], fill=P[1], width=2); d.line([(4, 5), (6, 10), (12, 12), (19, 10)], fill=P[0])
        for x in (9, 11, 13, 15, 17):
            d.point((x, 10), fill=P[0])
        knob(5, 4)
    else:
        for x, y in ((6, 7), (12, 5), (16, 10), (10, 12)):
            d.ellipse((x - 2, y - 1, x + 1, y + 1), fill=P[1]); d.point((x - 1, y - 1), fill=P[0]); d.point((x, y + 1), fill=P[2])
        d.line((15, 5, 20, 3), fill=P[0]); d.line((15, 6, 20, 4), fill=P[2])
    return outlined(im, (58, 48, 48, 255))


def broken(which):
    im = Image.new("RGBA", (24, 14))
    d = ImageDraw.Draw(im)
    rnd = random.Random(90 + which)
    for _ in range(8):
        x, y = rnd.randint(4, 17), rnd.randint(3, 9)
        d.line((x, y, x + rnd.randint(1, 4), y + rnd.randint(-1, 1)), fill=BONE[rnd.randint(1, 2)])
    return outlined(im, SOFT)


def claw(which):
    """Where something raked the rock's face as it went by: three or four strokes, pale where the stone is fresh."""
    im = Image.new("RGBA", (26, 24))
    d = ImageDraw.Draw(im)
    rnd = random.Random(170 + which)
    n = 4 if which < 2 else 3
    lean = (-5, 6, -8)[which]
    for k in range(n):
        x, y, long = 5 + k * 5, 3 + abs(k - 1) * 2 + rnd.randint(0, 1), rnd.randint(12, 16)
        d.line((x + 1, y, x + lean + 1, y + long), fill=(28, 28, 38, 220)); d.line((x, y, x + lean, y + long), fill=(172, 176, 186, 235))
        d.point((x, y - 1), fill=(210, 212, 218, 235))
    return im


def tuft(which):
    """Shed fur, pale, caught on the stones."""
    im = Image.new("RGBA", (18, 12))
    d = ImageDraw.Draw(im)
    rnd = random.Random(180 + which)
    for k in range(13):
        x, y, a = rnd.randint(4, 12), rnd.randint(4, 9), rnd.uniform(-0.6, 0.6) + (0.4 if which else -0.3)
        d.line((x, y, x + 4 * math.cos(a), y - 3 * abs(math.sin(a)) - 1), fill=FUR[rnd.randint(1, 4)] + (255,))
    return im


def glow():
    """The light the caps throw on the floor round them: see-through, dithered, gone well before it ends."""
    w, h = 150, 104
    y, x = np.mgrid[0:h, 0:w].astype(float)
    r = np.hypot((x - w / 2) / (w / 2), (y - h / 2) / (h / 2))
    a = np.clip(1 - r, 0, 1) ** 1.5
    a = np.floor(a * 9 + np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]) / 9
    out = np.zeros((h, w, 4), np.uint8)
    out[..., :3] = (236, 194, 104)
    out[..., 3] = (np.clip(a, 0, 1) * 92).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def crack(stage):
    """What the ice shows under somebody's feet: pale stars, then a web."""
    im = Image.new("RGBA", (52, 40))
    d = ImageDraw.Draw(im)
    rnd = random.Random(7)
    arms = 5 if stage == 1 else 9
    for k in range(arms):
        a = k * math.tau / arms + rnd.uniform(-0.3, 0.3)
        x, y = 26.0, 20.0
        for n in range(2 if stage == 1 else 4):
            nx, ny = x + math.cos(a) * rnd.uniform(4, 7), y + math.sin(a) * rnd.uniform(3, 5)
            d.line((x, y + 1, nx, ny + 1), fill=(74, 126, 148, 255))
            d.line((x, y, nx, ny), fill=(244, 252, 252, 255) if stage == 2 or n == 0 else (208, 234, 238, 255))
            if stage == 2 and n in (1, 2):
                b = a + math.pi / 2
                d.line((nx, ny, nx + math.cos(b) * 7, ny + math.sin(b) * 5), fill=(222, 242, 244, 255))
            x, y, a = nx, ny, a + rnd.uniform(-0.5, 0.5)
    return im


def gave_way(which, rim):
    """Where the ice gave way: its pale broken edge (`rim`), and the black water with floes in it. Two pictures, so that
    holes side by side run into one: every edge is drawn before any water."""
    im = Image.new("RGBA", (64, 50))
    d = ImageDraw.Draw(im)
    rnd = random.Random(70 + which)
    n = 11 + which
    pts = [(32 + math.cos(k * math.tau / n) * 26 * rnd.uniform(0.74, 1.06), 25 + math.sin(k * math.tau / n) * 19 * rnd.uniform(0.74, 1.06)) for k in range(n)]
    if rim:
        d.polygon(pts, fill=(206, 234, 238, 255))
        d.line(pts + pts[:1], fill=(236, 248, 248, 255))
        return im
    d.polygon([(32 + (x - 32) * 0.9, 26 + (y - 25) * 0.87) for x, y in pts], fill=(26, 52, 74, 255))
    d.polygon([(32 + (x - 32) * 0.74, 28 + (y - 25) * 0.68) for x, y in pts], fill=(14, 32, 52, 255))
    for x, y, w in ([(22, 18, 9), (38, 28, 7)], [(36, 17, 10), (24, 30, 5)], [(27, 25, 8), (42, 20, 5)])[which]:
        q = [(x - w / 2, y + rnd.uniform(-1, 1)), (x + w / 2, y - 2), (x + w / 2 - 1, y + w * 0.45), (x - w / 2 + 2, y + w * 0.6)]
        d.polygon(q, fill=(150, 198, 210, 255)); d.line(q[:2], fill=(226, 244, 246, 255)); d.line(q[2:], fill=(84, 134, 156, 255))
    return im


def pack(which):
    """One shoulder of the drift that shuts the store: the snow's own painting heaped up, wider than its tile, so that two
    or three of them run together into one bank. No line round it; it thins out into the floor at its foot."""
    w, h = 88, 74
    y, x = np.mgrid[0:h, 0:w].astype(float)
    u = (x[0] - w / 2 - (which - 1) * 5) / (w / 2)
    crest = 66 - 48 * np.clip(1 - np.abs(u) ** 2.2, 0, 1) ** 0.8 + 8 * (noise(w, 1, 15, 190 + which)[0] - 0.5) + 3 * (noise(w, 1, 5, 195 + which)[0] - 0.5)
    foot = 69 - 7 * np.abs(u) ** 3 + 5 * (noise(w, 1, 9, 200 + which)[0] - 0.5)
    on = (y >= crest) & (y <= foot)
    v = np.clip((y - crest) / np.maximum(foot - crest, 1), 0, 1)
    folds = noise(w, h, 24, 205 + which)                     # (a few soft hollows)
    gy = np.gradient(folds)[0]
    lit = 1.1 - 0.26 * np.clip((v - 0.22) / 0.78, 0, 1) - 0.12 * np.clip(u, 0, 1)[None, :] - gy * 2.2
    lit = np.floor(lit * 14 + np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]) / 14
    snow = ground("snow", (30 + which * 90, 120))[:h, :w].astype(float)
    cold = np.array([0.72, 0.86, 1.12])                      # (darker is bluer)
    out = np.zeros((h, w, 4), np.uint8)
    for c in range(3):
        out[..., c] = np.clip(snow[..., c] * (lit if c == 2 else lit * (1 - (1 - cold[c]) * np.clip(1 - lit, 0, 1) * 1.6)), 0, 255)
    out[(y - crest < 1.5) & on] = (250, 252, 254, 255)
    out[..., 3] = np.where(on, 255, 0)
    im = Image.fromarray(out, "RGBA")
    d = ImageDraw.Draw(im)
    if which == 0:
        long_bone(d, 30, 50, 40, 46)
    elif which == 1:
        long_bone(d, 52, 54, 60, 57); d.line((32, 42, 37, 40), fill=BONE[2])
    return im


def spill():
    """Snow trodden and blown out round the foot of the drift."""
    f = np.asarray(ground("snow", (40, 60)))[:70, :110].copy()
    y, x = np.mgrid[0:70, 0:110].astype(float)
    k = 1.25 - np.hypot((x - 55) / 52, (y - 35) / 32) + (lumps(110, 70, 17, 220) - 0.5) * 1.1
    a = np.where(k > 0.42, 255, 0).astype(np.uint8)
    f[(k > 0.42) & (k < 0.5)] = (176, 194, 220)
    return Image.fromarray(np.dstack([f, a]), "RGBA")


def paw(way):
    """A paw print with blood in it, dark and small, its toes the way the hound went."""
    im = Image.new("RGBA", (13, 13))
    d = ImageDraw.Draw(im)
    a = way * math.tau / 8
    c, s = math.cos(a), math.sin(a)
    dark = (84, 30, 36, 235)

    def dot(f, r, big):
        x, y = 6 + c * f - s * r, 6 + s * f + c * r
        if big:
            d.ellipse((x - 1.6, y - 1.4, x + 1.6, y + 1.4), fill=dark)
        else:
            d.point((round(x), round(y)), fill=dark)
            d.point((round(x + 0.6 * abs(c)), round(y + 0.6 * abs(s))), fill=dark)
    dot(-1.4, 0, True)
    for r in (-2.8, -1.0, 1.0, 2.8):
        dot(2.0 if abs(r) > 2 else 3.2, r, False)
    return im


def drops(which):
    """Blood she lost: old and dark, splashed the way she ran (never the danger marks' bright red)."""
    im = Image.new("RGBA", (19, 13))
    d = ImageDraw.Draw(im)
    rnd = random.Random(160 + which)
    r = 3 - which % 2
    d.ellipse((9 - r - 1, 6 - r + 1, 9 + r + 1, 6 + r - 1), fill=(116, 28, 34, 250)); d.line((8 - r, 6, 9 + r, 6), fill=(140, 40, 42, 255)); d.point((8, 5), fill=(170, 66, 60, 255))
    for _ in range(6):
        x, y = rnd.randint(1, 16), rnd.randint(1, 10)
        d.rectangle((x, y, x + rnd.randint(0, 1), y + rnd.randint(0, 1) * (which != 1)), fill=(118, 30, 36, 245))
    return im


def scratches(wide):
    """Marks cut deep in the rock's face: eleven days counted, and (`wide`) a hound with a small one beside it."""
    im = Image.new("RGBA", (78 if wide else 36, 34))
    d = ImageDraw.Draw(im)
    light, mid, dark = (222, 222, 220, 255), (150, 152, 166, 255), (22, 22, 32, 255)

    def cut(*p):
        d.line([(x + 1, y + 1) for x, y in p], fill=dark, width=2)
        d.line([(x + 1, y) for x, y in p], fill=mid)
        d.line(p, fill=light)

    def days(x, y, n=4):
        for k in range(n):
            cut((x + k * 4, y + (k * 5) % 3), (x + k * 4 - 1, y + 10 + (k * 7) % 3))
        if n == 4:
            cut((x - 3, y + 9), (x + 14, y + 2))
    days(5, 2)
    if not wide:
        days(5, 18)
        days(26, 3, 1)
        return im
    days(24, 3)
    days(6, 18, 1)
    # the hound: back, neck and head, belly, legs, tail
    cut((44, 14), (38, 9))
    cut((44, 14), (58, 13), (62, 8), (65, 5), (70, 8), (64, 11), (61, 16), (46, 19), (44, 14))
    cut((46, 19), (45, 28)); cut((50, 18), (50, 27)); cut((58, 17), (57, 27)); cut((61, 16), (62, 27))
    # the pup under its nose
    cut((66, 22), (71, 21), (74, 18), (76, 20)); cut((67, 22), (67, 28)); cut((71, 22), (71, 28))
    return im


def icon(draw, size=(18, 16)):
    im = Image.new("RGBA", size)
    draw(ImageDraw.Draw(im))
    return outlined(im, INK)


def collar(d):
    d.ellipse((2, 4, 14, 12), outline=LEATHER[1]); d.ellipse((3, 5, 13, 11), outline=LEATHER[2]); d.arc((2, 4, 14, 12), 180, 300, fill=LEATHER[0])
    d.rectangle((6, 11, 10, 14), fill=(206, 164, 92, 255)); d.line((6, 11, 9, 11), fill=(244, 214, 142, 255)); d.point((8, 13), fill=(122, 84, 52, 255))


def knife(d):
    d.polygon([(6, 8), (15, 2), (16, 3), (9, 11)], fill=IRON[1]); d.line((7, 8, 15, 2), fill=IRON[0])
    d.line((2, 13, 7, 9), fill=LEATHER[0], width=2); d.line((5, 7, 9, 12), fill=IRON[2])


def page(d):
    d.polygon([(3, 3), (13, 2), (14, 12), (4, 13)], fill=(226, 212, 176, 255)); d.line((3, 3, 13, 2), fill=(246, 238, 212, 255)); d.polygon([(11, 13), (14, 12), (14, 9)], fill=(178, 158, 122, 255))
    for y in (5, 7, 9):
        d.line((5, y, 11, y), fill=(120, 98, 84, 255))


def wrapped(d):
    d.polygon([(2, 9), (5, 4), (12, 3), (16, 8), (14, 13), (4, 13)], fill=(188, 168, 128, 255)); d.line([(2, 9), (5, 4), (12, 3)], fill=(222, 206, 168, 255))
    d.line((4, 12, 13, 5), fill=(112, 82, 58, 255)); d.line((6, 4, 11, 13), fill=(112, 82, 58, 255)); d.rectangle((7, 7, 9, 9), fill=(92, 62, 48, 255)); d.line((13, 9, 15, 8), fill=MEAT[1])


def purse(d):
    d.ellipse((3, 5, 14, 14), fill=LEATHER[1]); d.arc((3, 5, 14, 14), 160, 280, fill=LEATHER[0]); d.polygon([(5, 5), (8, 2), (12, 5)], fill=LEATHER[2]); d.line((5, 6, 12, 6), fill=(214, 184, 112, 255))
    d.ellipse((13, 11, 16, 14), fill=(236, 190, 84, 255))


def beam():
    """Daylight falling from a crack high in the rock: see-through, widest at the floor, gone before it gets there."""
    w, h = 190, 230
    y, x = np.mgrid[0:h, 0:w].astype(float)
    t = y / h
    mid, half = 128 - 38 * t, 9 + 62 * t
    u = np.abs(x - mid) / half
    a = np.clip(1 - u, 0, 1) ** 0.8 * np.clip(t * 5, 0, 1) * np.clip((1 - t) * 1.9, 0, 1) * (0.72 + 0.28 * np.sin((x - mid) / half * 7 + 1.2))
    a = np.floor(a * 7 + np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]) / 7
    out = np.zeros((h, w, 4), np.uint8)
    out[..., :3] = (214, 232, 250)
    out[..., 3] = (np.clip(a, 0, 1) * 62).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def main():
    preview = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else ""
    floors = {n: globals()[n]() for n in ("hall", "larder", "pool", "nest", "lair", "grotto", "store", "wall", "camp", "hole", "ice")}
    floors["pool_great"], floors["ice_great"] = great(pool_shore), great(ice)
    for name, im in floors.items():
        im.save(f"{ROOT}/art/den/floor_{name}.png")
    flat = ("loose", "broken", "crack", "hole", "rim", "paw", "drops", "embers", "tuft", "glow", "spill", "claw", "ripple")
    pieces = {"heap": heap(), "larder": larder_heap(True), "larder_open": larder_heap(False), "hides": hides(), "embers": embers(), "scratches": scratches(True), "scratches_few": scratches(False), "beam": beam(), "glow": glow(), "spill": spill(), "crack_1": crack(1), "crack_2": crack(2),
              "collar": icon(collar), "knife": icon(knife), "page": icon(page), "meat": icon(wrapped), "purse": icon(purse)}
    for k in range(3):
        pieces.update({f"caps_{k}": caps(k), f"icicles_{k}": icicles(k), f"loose_{k}": loose(k), f"broken_{k}": broken(k), f"hole_{k}": gave_way(k, False), f"rim_{k}": gave_way(k, True), f"pack_{k}": pack(k), f"drops_{k}": drops(k)})
        pieces.update({f"loose_{k + 3}": loose(k + 3), f"claw_{k}": claw(k), f"tuft_{k}": tuft(k)})
    for k in range(4):
        pieces[f"ripple_{k}"] = ripple(k)
    for k in range(8):
        pieces[f"paw_{k}"] = paw(k)
    sheet_w, x, y, tall, spots = 640, 0, 0, 0, {}
    for name, im in sorted(pieces.items(), key=lambda p: -p[1].height):
        if x + im.width > sheet_w:
            x, y, tall = 0, y + tall + 1, 0
        spots[name] = (x, y)
        x, tall = x + im.width + 1, max(tall, im.height)
    sheet = Image.new("RGBA", (sheet_w, y + tall))
    book = {"note": "STAND-INS by tools/new_art/make_den_rooms.py until proper art can be made (3 January 2027).", "pieces": {}}
    for name, im in pieces.items():
        sheet.paste(im, spots[name])
        low = name.split("_")[0] in flat or name in ("collar", "knife", "page", "meat", "purse", "scratches", "scratches_few")
        foot = [im.width // 2, im.height // 2 if low else im.height - (6 if name.startswith("pack") else 0 if name == "beam" else 2)]
        book["pieces"][name] = {"box": [spots[name][0], spots[name][1], im.width, im.height], "foot": foot}
    sheet.save(f"{ROOT}/art/den/rooms.png")
    json.dump(book, open(f"{ROOT}/art/den/rooms.json", "w"), indent=1)
    if preview:
        floors = {n: im for n, im in floors.items() if im.width == W}
        out = Image.new("RGBA", (W * 4, H * 3 + sheet.height * 2), (62, 60, 68, 255))
        for k, im in enumerate(floors.values()):
            out.alpha_composite(im, (k % 4 * W, k // 4 * H))
        out.alpha_composite(sheet.resize((sheet.width * 2, sheet.height * 2), 0), (0, H * 3))
        out.convert("RGB").save(f"{preview}/den_rooms.png")


if __name__ == "__main__":
    main()
