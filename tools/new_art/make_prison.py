#!/usr/bin/env python3
"""The smith's prison, STAND-IN pictures (Claude's, 23 December 2026; PixelLab is back on 3 January 2027): the keepers'
chamber east of the forge room, its four pillars, the carved chains, the band round the smith and the posts that shut the
way in. On the Bible's "needs proper art" list.

The chamber's ground is painted to join the cave's approved ground picture (art/cave/cave_ground.png, which is only read):
its walls are that picture's own north wall, its floor is laid of flagstones in the same tones and sizes. The hard things
are solid models (Darren's rule of 22 December for whatever turns): each is a shape in space seen by the one camera of all
our art (a step away from the eye is 0.65 of a step up the screen, height a full step), lit from the upper left, in the
cave's own tones. A chain's link is drawn at every heading and slope it can hang or tumble at.

Writes art/cave/prison_ground.png, prison_pillar.png, prison_post.png, prison_links.png, prison_band_back.png,
prison_band_front.png (each solid thing with its _glow.png: the keepers' marks alone) and prison.json.
    python3 tools/new_art/make_prison.py [--preview FILE]
"""
import json, math, os, random, sys
import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
CAVE = os.path.join(ROOT, "art", "cave")


def rgb(h):
    return tuple(int(h[k:k + 2], 16) for k in (0, 2, 4))


ROCK, HATCH, INK, EARTH, EARTH2, SLATE, STONE, PALE, LIGHT, CREST = [rgb(c) for c in (
    "19142a", "1e1830", "232238", "2b3247", "2f3d4f", "344856", "446264", "5f8072", "8ba688", "c2c8a0")]
DEEP, TEAL0, TEAL1, TEAL2, TEAL3 = [rgb(c) for c in ("10222e", "12383e", "1a5654", "2a7f70", "4aa888")]
PIT = rgb("13161f")
BRONZE = [rgb(c) for c in ("3e1c28", "483126", "6a3430", "a05a34", "cf8a48", "f0c070")]
STONES = [EARTH, SLATE, STONE, PALE, LIGHT, CREST]

T = 16                                       # a tile, in map pixels
X0, Y0, X1, Y1 = 34 * T, 1 * T, 52 * T, 19 * T      # the picture's corner of the map
WALL = 40                                    # how tall a wall's face stands
CHAMBER = (38, 5, 13, 12)                    # as cave.gd's: tiles x, y, wide, tall
WAY = (34, 10, 4, 3)
MID = (44.5, 11.4)
PILLARS = [(40.9, 8.3), (48.1, 8.3), (40.9, 14.9), (48.1, 14.9)]


# --- The ground --------------------------------------------------------------------------------------

def floor_cells():
    cells = set()
    x, y, w, h = CHAMBER
    for cx in range(x, x + w):
        for cy in range(y, y + h):
            dx, dy = min(cx - x, x + w - 1 - cx), min(cy - y, y + h - 1 - cy)
            if dx + dy >= 2:
                cells.add((cx, cy))
    x, y, w, h = WAY
    cells |= {(cx, cy) for cx in range(x, x + w) for cy in range(y, y + h)}
    return cells


def ground():
    rnd = random.Random(20261223)
    src = Image.open(os.path.join(CAVE, "cave_ground.png")).convert("RGB")
    s = src.load()
    im = Image.new("RGBA", (X1 - X0, Y1 - Y0), (0, 0, 0, 0))
    px = im.load()
    cells = floor_cells()

    def is_floor(mx, my):
        return (mx // T, my // T) in cells

    # Flagstones: rows of the approved floor's heights, stones of its widths, some lost to the earth, most near a wall.
    tone = {}
    y = Y0
    row = 0
    while y < Y1:
        tall = rnd.choice([10, 12, 13, 15, 17, 18])
        x = X0 - rnd.randrange(20)
        while x < X1:
            wide = rnd.randrange(15, 36)
            mx, my = x + wide // 2, y + tall // 2
            near = min(abs(mx / T - (CHAMBER[0] + CHAMBER[2] / 2)) / (CHAMBER[2] / 2), 1.2), abs(my / T - MID[1]) / (CHAMBER[3] / 2)
            lost = 0.05 + 0.55 * max(0.0, max(near) - 0.72) / 0.28
            if mx < CHAMBER[0] * T:
                lost = 0.12
            if rnd.random() >= lost:
                c = rnd.choices([STONE, SLATE, PALE], [0.70, 0.23, 0.07])[0]
                hi = {STONE: PALE, SLATE: STONE, PALE: LIGHT}[c]
                lo = {STONE: SLATE, SLATE: EARTH2, PALE: STONE}[c]
                for yy in range(y, y + tall - 2):
                    for xx in range(x, x + wide - 2):
                        k = c
                        if yy == y:
                            k = hi if rnd.random() < 0.86 else c
                        elif xx == x:
                            k = hi if rnd.random() < 0.7 else c
                        elif yy == y + tall - 3 or xx == x + wide - 3:
                            k = lo if rnd.random() < 0.55 else c
                        tone[(xx, yy)] = k
                for _ in range(rnd.choice([0, 1, 1, 2])):            # tool marks
                    a, b = x + rnd.randrange(3, max(4, wide - 6)), y + rnd.randrange(3, max(4, tall - 4))
                    for n in range(rnd.choice([2, 3])):
                        if (a + n, b - n) in tone:
                            tone[(a + n, b - n)] = lo
                if rnd.random() < 0.10:                              # a crack
                    a, b = x + rnd.randrange(4, wide - 4), y
                    while b < y + tall - 2:
                        tone[(a, b)] = EARTH
                        b += 1
                        a += rnd.choice([-1, 0, 0, 1])
            x += wide
        y += tall
        row += 1
    # Damp earth under them, in soft blocks.
    earth = {}
    for _ in range(70):
        a, b = rnd.randrange(X0, X1), rnd.randrange(Y0, Y1)
        for yy in range(b, b + rnd.randrange(6, 16)):
            for xx in range(a, a + rnd.randrange(8, 26)):
                earth[(xx, yy)] = EARTH2
    for my in range(Y0, Y1):
        for mx in range(X0, X1):
            if is_floor(mx, my):
                px[mx - X0, my - Y0] = tone.get((mx, my), earth.get((mx, my), EARTH)) + (255,)

    def put(mx, my, c):
        if X0 <= mx < X1 and Y0 <= my < Y1 and is_floor(mx, my):
            px[mx - X0, my - Y0] = c + (255,)

    # The keepers' ring round the prisoner, and a groove from it to each pillar: the casting circle's own look.
    cx, cy = MID[0] * T, MID[1] * T
    for p in PILLARS:
        ex, ey = p[0] * T, p[1] * T
        dx, dy = ex - cx, ey - cy
        n = int(max(abs(dx), abs(dy)) * 2)
        for k in range(n):
            u = k / n
            gx, gy = cx + dx * u, cy + dy * u
            for o, c in ((-4, LIGHT), (-3, TEAL1), (-2, TEAL2), (-1, PIT), (0, PIT), (1, PIT), (2, TEAL2), (3, INK), (4, INK)):
                put(int(gx), int(gy + o), c)
    rx, ry = 40.0, 23.0
    for my in range(int(cy - ry - 2), int(cy + ry + 3)):
        for mx in range(int(cx - rx - 2), int(cx + rx + 3)):
            d = math.hypot((mx + 0.5 - cx) / rx, (my + 0.5 - cy) / ry)
            if d <= 1.0:
                e = (1.0 - d) * ry
                c = None
                if e < 1.2:
                    c = LIGHT if my < cy else PALE
                elif e < 2.2:
                    c = INK
                elif e < 8.6:
                    c = SLATE
                    if abs((math.atan2((my - cy) / ry, (mx - cx) / rx) * 12 / math.pi) % 1.0) < 0.07:
                        c = EARTH2
                elif e < 9.6:
                    c = INK
                elif e < 10.6:
                    c = TEAL2
                elif e < 12.4:
                    c = PIT
                elif e < 13.2:
                    c = TEAL1
                else:
                    c = STONE if (mx * 7 + my * 13) % 41 else SLATE
                    if abs(mx + 0.5 - cx) < 0.6 or (my % 6 == 0):
                        c = SLATE
                put(mx, my, c)
    for k in range(12):                                      # a mark in every stone of the ring
        a = (k + 0.5) * math.pi / 6
        gx, gy = int(round(cx + math.cos(a) * (rx - 9.4))), int(round(cy + math.sin(a) * (ry - 5.4)))
        for (u, v) in MARKS[k % len(MARKS)]:
            put(gx - 2 + u, gy - 2 + v, LIGHT if k % 2 else PALE)

    # Walls. A floor's north edge has a wall's face standing on it, taken column by column from the forge room's own
    # north wall: its dressed stones and marks in the chamber's middle, its bare rock at the corners and in the way.
    def face(mx, foot, sx):
        for n in range(-3, WALL + 7):                        # 3 under the foot (the wall's shade), 6 over the top
            my = foot - 1 - n
            sy = 176 + 64 - 1 - n
            if my < Y0 or (n < 0 and not is_floor(mx, foot + 2)):
                continue
            c = s[sx, sy]
            if n < 0:
                if c in (PIT, INK, rgb("151b23"), rgb("1e2c2d")):
                    px[mx - X0, my - Y0] = c + (255,)
            elif c != ROCK or n < WALL - 2:
                if not is_floor(mx, my):
                    px[mx - X0, my - Y0] = c + (255,)
    x, _, w, _ = CHAMBER
    for cx_ in range(X0 // T, X1 // T):
        for cy_ in range(Y0 // T, Y1 // T):
            if (cx_, cy_) in cells and (cx_, cy_ - 1) not in cells:
                for n in range(T):
                    mx = cx_ * T + n
                    if x + 2 <= cx_ < x + w - 2 and cy_ == CHAMBER[1]:
                        sx = 287 + mx - (x + 2) * T if mx - (x + 2) * T < 135 else 503 + mx % 9     # dressed stone, with the marks
                    elif cx_ < x:
                        sx = 505 + (mx - WAY[0] * T) % 70
                    else:
                        sx = 505 + (mx * 5 // 5) % 66
                    if mx >= 35 * T:
                        face(mx, cy_ * T, sx)
    # The other three sides: a worn lip along the edge, and the rock's shade outside it.
    for my in range(Y0 + 1, Y1 - 1):
        for mx in range(X0 + 1, X1 - 1):
            if not is_floor(mx, my):
                continue
            if mx < 35 * T:
                continue
            if not is_floor(mx, my + 1):
                put(mx, my, PALE if rnd.random() < 0.9 else SLATE)
                for k, c in ((1, SLATE), (2, INK)):
                    if px[mx - X0, my + k - Y0][3] == 0:
                        px[mx - X0, my + k - Y0] = c + (255,)
            for side in (-1, 1):
                if not is_floor(mx + side, my):
                    v = (my * 37 + (3 if side > 0 else 11)) % 23
                    put(mx, my, PALE if v < 4 else (PIT if v in (7, 8) else SLATE))
                    put(mx - side, my, EARTH2 if v < 12 else SLATE)
                    if v > 5 and px[mx + side - X0, my - Y0][3] == 0:
                        px[mx + side - X0, my - Y0] = INK + (255,)
    return im


MARKS = [[(0, 0), (4, 0), (0, 1), (4, 1), (0, 2), (2, 2), (4, 2), (0, 3), (4, 3), (0, 4), (1, 4), (2, 4), (3, 4), (4, 4)],
         [(2, 0), (1, 1), (2, 1), (3, 1), (0, 2), (2, 2), (4, 2), (2, 3), (2, 4)],
         [(0, 0), (4, 0), (0, 1), (1, 1), (4, 1), (0, 2), (2, 2), (4, 2), (0, 3), (3, 3), (4, 3), (0, 4), (4, 4)],
         [(2, 0), (1, 1), (3, 1), (0, 2), (4, 2), (1, 3), (3, 3), (2, 4)],
         [(0, 0), (1, 0), (2, 0), (3, 0), (4, 0), (0, 1), (4, 1), (0, 2), (2, 2), (4, 2), (0, 3), (2, 3), (4, 3), (2, 4)],
         [(0, 0), (0, 1), (0, 2), (2, 2), (4, 2), (0, 3), (4, 3), (0, 4), (1, 4), (2, 4), (3, 4), (4, 4), (2, 0), (3, 0)]]


# --- Solid things ------------------------------------------------------------------------------------
# A shape is how far a point (x right, y away, z up) is from its skin; it is seen along (0, 1, -0.65).

KY = 0.65
EYE = np.array([0.0, 1.0, -KY]) / math.hypot(1.0, KY)
SUN = np.array([-0.58, -0.26, 0.77]) / np.linalg.norm([-0.58, -0.26, 0.77])


def march(shape, size, foot, reach=60.0):
    """Where each pixel's line of sight first meets the shape: hit, point, normal."""
    w, h = size
    xs, ys = np.meshgrid(np.arange(w) + 0.5 - foot[0], np.arange(h) + 0.5 - foot[1])
    p = np.stack([xs, np.zeros_like(xs), -ys], -1) - EYE * reach
    t = np.zeros(xs.shape)
    d = np.full(xs.shape, 9.0)
    for _ in range(90):
        d = shape(p + EYE * t[..., None])
        t = np.where(d > 0.02, np.minimum(t + d * 0.85, reach * 2.2), t)
    hit = d < 0.12
    q = p + EYE * t[..., None]
    e = 0.15
    n = np.stack([shape(q + np.eye(3)[k] * e) - shape(q - np.eye(3)[k] * e) for k in range(3)], -1)
    n = n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-6)
    return hit, q, n


def paint(hit, n, ramp, lift=0.0, ink=rgb("151121")):
    """The tones of a ramp by the light on each face, and a dark line round the whole."""
    h, w = hit.shape
    lit = np.clip((n @ SUN) * 0.62 + 0.42 + lift, 0, 0.999)
    out = np.zeros((h, w, 4), np.uint8)
    tones = np.array(ramp, np.uint8)
    out[..., :3] = tones[(lit * len(ramp)).astype(int)]
    out[..., 3] = hit * 255
    pad = np.pad(hit, 1)
    near = pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:]
    edge = near & ~hit
    out[edge] = ink + (255,)
    return out


def box(p, at, half, r=0.6):
    q = np.abs(p - np.array(at)) - (np.array(half) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r


def ring(p, at, big, small):
    """A band lying flat."""
    q = p - np.array(at)
    a = np.hypot(q[..., 0], q[..., 1]) - big
    return np.hypot(a, q[..., 2] * 0.8) - small


STONE_RAMP = [EARTH, SLATE, SLATE, STONE, STONE, PALE, LIGHT]
CHAIN_RAMP = [BRONZE[0], BRONZE[1], BRONZE[2], BRONZE[2], BRONZE[3], BRONZE[3], BRONZE[4]]


def marks_on(out, glow, hit, q, n, face_y, spots, dark=TEAL0, lit=TEAL3):
    """The keepers' marks on the face that looks at the eye: a sunk teal field, and the mark itself (in the glow)."""
    for (cx, cz, mark) in spots:
        for y, x in zip(*np.nonzero(hit)):
            if n[y, x, 1] > -0.6 or q[y, x, 1] > face_y + 1.2:
                continue
            u, v = q[y, x, 0] - cx + 2.5, cz + 2.5 - q[y, x, 2]
            if -1.2 <= u < 6.2 and -1.2 <= v < 6.2:
                out[y, x] = dark + (255,)
                if (int(math.floor(u)), int(math.floor(v))) in MARKS[mark]:
                    out[y, x] = lit + (255,)
                    glow[y, x] = TEAL3 + (255,)


def pillar():
    """A keepers' pillar: a stepped foot, a tapered shaft with two marks one over the other, a heavy head with the
    chain's eye of bronze under it."""
    size, foot = (36, 92), (18, 80)

    def shape(p):
        z = p[..., 2]
        thin = 7.6 - np.clip(z, 0, 60) * 0.03
        q = np.stack([np.abs(p[..., 0]) - thin, np.abs(p[..., 1]) - thin, np.abs(z - 30) - 30], -1)
        shaft = np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0)
        cut = 2.2 - np.abs(np.abs(p[..., 0]) - thin) * 0.7071 - np.abs(np.abs(p[..., 1]) - thin) * 0.7071      # cut corners
        shaft = np.maximum(shaft, cut * 0.8)
        out = np.minimum(shaft, box(p, (0, 0, 2.4), (11.6, 10.0, 2.6), 0.8))
        out = np.minimum(out, box(p, (0, 0, 6.6), (9.6, 8.6, 2.0), 0.8))
        out = np.minimum(out, box(p, (0, 0, 57.5), (8.8, 7.6, 2.0), 0.7))
        return np.minimum(out, box(p, (0, 0, 62.0), (10.6, 8.8, 3.0), 1.0))
    hit, q, n = march(shape, size, foot)
    out = paint(hit, n, STONE_RAMP)
    rnd = random.Random(5)
    for y, x in zip(*np.nonzero(hit)):                       # worn stone: a few chips and the courses' joints
        z = q[y, x, 2]
        if n[y, x, 1] < -0.5 and 9 < z < 55 and min(abs(z - 21), abs(z - 34), abs(z - 53)) < 0.5:
            out[y, x] = (SLATE if out[y, x, 0] > 60 else EARTH) + (255,)
        elif rnd.random() < 0.02:
            out[y, x] = SLATE + (255,)
    glow = np.zeros_like(out)
    marks_on(out, glow, hit, q, n, -5.0, [(0, 27.5, 1), (0, 14.5, 5), (0, 62, 3)])
    ehit, _, en = march(lambda p: np.maximum(np.hypot(np.hypot(p[..., 0], p[..., 2] - 43.5) - 3.6, p[..., 1] + 7.4) - 1.4, -99), size, foot)
    eye = paint(ehit, en, CHAIN_RAMP)
    out = np.where(eye[..., 3:] > 0, eye, out)
    return out, glow, foot


def post():
    """One of the three posts that stand up out of the way in while the guardian fights."""
    size, foot = (22, 40), (11, 32)

    def shape(p):
        z = p[..., 2]
        r = np.hypot(p[..., 0], p[..., 1])
        a = np.arctan2(p[..., 1], p[..., 0])
        side = r * np.cos((a + math.pi / 8) % (math.pi / 4) - math.pi / 8)        # eight sides
        shaft = np.maximum(side - 5.6, np.abs(z - 11) - 11) * 0.9
        head = np.maximum(side - 7.0 + np.maximum(z - 22, 0) * 0.9, np.abs(z - 22.5) - 3.4) * 0.75
        return np.minimum(shaft, head)
    hit, q, n = march(shape, size, foot)
    out = paint(hit, n, STONE_RAMP)
    glow = np.zeros_like(out)
    marks_on(out, glow, hit, q, n, -3.6, [(0, 12.5, 3)])
    return out, glow, foot


LINK = 26                     # a link's cell
HEADINGS = 16                 # a half turn's: a link looks the same from its other end
SLOPES = 11                   # -75 to 75 degrees
LONG, WIDE_, BAR = 7.4, 4.6, 1.55          # half a link's length and width, and its bar


def link(heading, slope, roll):
    a, b, c = heading, slope, roll
    along = np.array([math.cos(a) * math.cos(b), math.sin(a) * math.cos(b), math.sin(b)])
    flat = np.array([-math.sin(a), math.cos(a), 0.0])
    up = np.cross(along, flat)
    side = flat * math.cos(c) + up * math.sin(c)
    top = np.cross(along, side)

    def shape(p):
        u, v, w = p @ along, p @ side, p @ top
        s_ = LONG - WIDE_
        du = np.maximum(np.abs(u) - s_, 0)
        r = np.hypot(du, v) - (WIDE_ - BAR)
        # The bar is cut square with worn corners, as carved stone and bronze is.
        q = np.stack([np.abs(r), np.abs(w)], -1) - (BAR - 0.7)
        return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - 0.7
    hit, q, n = march(shape, (LINK, LINK), (LINK / 2, LINK / 2), 30.0)
    out = paint(hit, n, CHAIN_RAMP)
    glow = np.zeros_like(out)
    u, w = q @ along, q @ top
    face = np.abs(n @ top)
    groove = hit & (np.abs(u) < 3.0) & ((face > 0.75) & (np.abs(np.abs(q @ side) - (WIDE_ - BAR)) < 0.62))
    out[groove] = TEAL1 + (255,)
    glow[groove] = TEAL3 + (255,)
    return out, glow


def links():
    w, h = LINK * HEADINGS, LINK * SLOPES * 2
    sheet, glow = np.zeros((h, w, 4), np.uint8), np.zeros((h, w, 4), np.uint8)
    for r in range(2):
        for b in range(SLOPES):
            for a in range(HEADINGS):
                o, g = link(a * math.pi / HEADINGS, math.radians(-75 + 15 * b), r * math.pi / 2 + 0.18)
                y, x = (r * SLOPES + b) * LINK, a * LINK
                sheet[y:y + LINK, x:x + LINK] = o
                glow[y:y + LINK, x:x + LINK] = g
    return sheet, glow


def band():
    """The band round the smith: its far half goes behind him, its near half in front."""
    size, foot = (34, 26), (17, 14)
    out = []
    for near in (False, True):
        def shape(p):
            d = ring(p, (0, 0, 0), 9.4, 1.35)
            for sx in (-1, 1):
                for sy in (-1, 1):
                    d = np.minimum(d, box(p, (sx * 7.0, sy * 7.0, 0), (1.9, 1.9, 2.0), 0.7))
            return np.maximum(d, p[..., 1] if near else -p[..., 1])
        hit, q, n = march(shape, size, foot, 40.0)
        pic = paint(hit, n, CHAIN_RAMP)
        g = np.zeros_like(pic)
        if near:
            for y, x in zip(*np.nonzero(hit)):
                a = math.atan2(q[y, x, 1], q[y, x, 0])
                if abs(q[y, x, 2]) < 0.6 and n[y, x, 1] < -0.4 and int((a + 7) * 5) % 2 == 0:
                    pic[y, x] = TEAL1 + (255,)
                    g[y, x] = TEAL3 + (255,)
        out.append((pic, g))
    return out, foot


def save(name, pic, glow=None):
    Image.fromarray(pic).save(os.path.join(CAVE, name + ".png"))
    if glow is not None:
        Image.fromarray(glow).save(os.path.join(CAVE, name + "_glow.png"))


def main():
    g = ground()
    g.save(os.path.join(CAVE, "prison_ground.png"))
    p, pg, pf = pillar()
    save("prison_pillar", p, pg)
    o, og, of = post()
    save("prison_post", o, og)
    s, sg = links()
    save("prison_links", s, sg)
    b, bf = band()
    save("prison_band_back", b[0][0])
    save("prison_band_front", b[1][0], b[1][1])
    json.dump({"note": "tools/new_art/make_prison.py writes this. Map pixels (16 a tile); a stand-in.",
               "ground_at": [X0, Y0], "pillar_feet": list(pf), "eye": 43.5, "post_feet": list(of), "band_feet": list(bf),
               "links": {"cell": LINK, "headings": HEADINGS, "slopes": SLOPES, "pitch": round((LONG - BAR) * 2 - 1.3, 2)}},
              open(os.path.join(CAVE, "prison.json"), "w"), indent=1)
    if "--preview" in sys.argv:
        z = 4
        W = Image.new("RGBA", (X1 - X0 + 10, (Y1 - Y0) + 90), ROCK + (255,))
        W.alpha_composite(g, (0, 0))
        for a, b_ in PILLARS:
            W.alpha_composite(Image.fromarray(p), (int(a * T) - X0 - pf[0], int(b_ * T) - Y0 - pf[1]))
        W.alpha_composite(Image.fromarray(o), (4, 300))
        W.alpha_composite(Image.fromarray(b[0][0]), (30, 300))
        W.alpha_composite(Image.fromarray(b[1][0]), (30, 300))
        for k in range(8):
            W.alpha_composite(Image.fromarray(s[LINK * 5:LINK * 6, k * 2 * LINK:(k * 2 + 1) * LINK]), (70 + k * 26, 300))
            W.alpha_composite(Image.fromarray(s[LINK * 18:LINK * 19, k * 2 * LINK:(k * 2 + 1) * LINK]), (70 + k * 26, 330))
        W.resize((W.width * z, W.height * z), 0).save(sys.argv[sys.argv.index("--preview") + 1])


main()
