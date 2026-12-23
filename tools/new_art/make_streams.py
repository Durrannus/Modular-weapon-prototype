#!/usr/bin/env python3
"""The moor's little waterfalls and streams: STAND-IN pictures (Claude's, 23 December 2026; PixelLab is back on 3 January
2027), on the Bible's "needs proper art" list.

A stream is a picture lying on the ground at the foot of a grey rock face: the pool under the fall, the burn running down
from it over a few tiles, and the soft ground it ends in, with the approved reeds. The water, the wet bank and the soft
darker rim are made by the ponds' own rule (painted_land.gd `_water`) from the approved water and earth paintings, so it
reads as the same water. What moves is apart: the fall (`fall`, frames side by side) and the glints on the burn
(`shine_<n>`, frames side by side).

Writes art/streams/streams.png and streams.json: {"px": 1, "shapes": how many, "tiles": {n: [[x, y], ...]} (the tiles its
water lies on, from the tile at the foot of the fall, x across and y down), "cover": {n: ...} (every tile its picture reaches),
"pieces": {name: {"box" (one frame's), "foot"
(the foot of the face, in the middle of the fall), "frames"}}}. Run it from the repo's top, then Godot's --import.
    python3 tools/new_art/make_streams.py [--preview DIR]
"""
import json, math, os, random, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
from make_watchpost import h2, ROOT, STONE, MOSS, INK

OUT = os.path.join(ROOT, "art", "streams")
PAINTED = os.path.join(ROOT, "art", "highlands", "painted")
T = 40
W, H = 5 * T, 5 * T + 12               # a stream's picture; the fall comes down at its top, in the middle
FALL_W, FALL_H = 56, 92
FRAMES = 4
FALL_FRAMES = 6

# each shape: the burn's middle and half its width, from the pool to where it ends (pixels; the pool is the first)
SHAPES = [
    [(100, 24, 33), (103, 48, 21), (118, 72, 12), (128, 94, 11), (116, 118, 12), (98, 138, 12), (90, 158, 17), (98, 172, 24), (104, 178, 22)],
    [(100, 24, 34), (92, 48, 20), (72, 68, 12), (60, 90, 11), (68, 114, 12), (92, 132, 11), (114, 148, 14), (124, 168, 23), (116, 176, 20)],
    [(100, 24, 35), (106, 52, 24), (104, 78, 13), (88, 98, 11), (84, 120, 13), (100, 140, 12), (120, 154, 17), (124, 170, 21)],
]
STONES = [[(131, 47, 8), (68, 46, 7), (108, 104, 7), (84, 146, 6)], [(68, 48, 8), (133, 42, 6), (54, 104, 7), (104, 134, 6)], [(136, 47, 8), (66, 42, 6), (80, 108, 6), (110, 138, 6)]]
REEDS = [[(70, 176, "a"), (82, 198, "c"), (126, 188, "b"), (132, 170, "d"), (62, 40, "c")], [(150, 164, "b"), (140, 192, "a"), (92, 190, "d"), (90, 166, "c"), (138, 38, "a")],
         [(148, 166, "a"), (138, 192, "c"), (98, 184, "b"), (100, 164, "d"), (62, 36, "b")]]


def noise(x, y, s, k):
    """Smooth noise, -1 to 1."""
    gx, gy = x / s, y / s
    i, j = math.floor(gx), math.floor(gy)
    fx, fy = gx - i, gy - j
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = h2(i, j, k) * (1 - fx) + h2(i + 1, j, k) * fx
    b = h2(i, j + 1, k) * (1 - fx) + h2(i + 1, j + 1, k) * fx
    return (a * (1 - fy) + b * fy) * 2 - 1


def dense(path):
    out = []
    for (x0, y0, r0), (x1, y1, r1) in zip(path, path[1:]):
        n = max(2, int(math.hypot(x1 - x0, y1 - y0) / 3))
        for k in range(n):
            t = k / n
            out.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, r0 + (r1 - r0) * t))
    # rounded: each point the middle of those about it
    pts = out + [path[-1]]
    soft = []
    for i in range(len(pts)):
        near = pts[max(0, i - 5):i + 6]
        soft.append(tuple(sum(p[c] for p in near) / len(near) for c in range(3)))
    return soft


def burn(n):
    """The ground picture of shape `n`, and how deep in its water each pixel lies."""
    water = Image.open(os.path.join(PAINTED, "water.png")).convert("RGB").load()
    earth = Image.open(os.path.join(PAINTED, "path_earth.png")).convert("RGB").load()
    path = dense(SHAPES[n])
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = im.load()
    deep = [[-99.0] * W for _ in range(H)]
    for y in range(H):
        near = [p for p in path if abs(p[1] - y) < p[2] + 22]
        for x in range(W):
            s = max((r - math.hypot(x - cx, (y - cy) * 1.12) for cx, cy, r in near), default=-99.0)
            if s > -24:
                s += 4.5 * noise(x, y, 17, n + 3) + 2.0 * noise(x, y, 6, n + 9)
            deep[y][x] = s
    for y in range(H):
        for x in range(W):
            s = deep[y][x]
            dither = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5][(y & 3) << 2 | (x & 3)] / 16.0
            if s > 0:
                r, g, b = water[(x + n * 90) % 512, (y + 30) % 512]
                if s < 1.6:
                    r, g, b = r + 44, g + 58, b + 48
                elif s < 4.0 + dither * 3:
                    r, g, b = r + 20, g + 30, b + 26
                k = 0.66 if y >= 4 and deep[y - 4][x] <= 0 else 1.0
                # the bed shows through where it is shallow
                if s < 11 and h2(x // 3, y // 2, n, 4) > 0.80:
                    e = earth[(x * 1) % 512, y % 512]
                    r, g, b = r * 0.7 + e[0] * 0.3, g * 0.7 + e[1] * 0.3, b * 0.7 + e[2] * 0.3
                px[x, y] = (min(255, int(r * k)), min(255, int(g * k)), min(255, int(b * k)), 255)
            elif s > -4.5 - 1.5 * h2(x // 2, y // 2, 5):
                r, g, b = earth[(x + 70) % 512, (y + 210) % 512]
                k = 0.60 if h2(x, y, 6) > 0.12 else 0.80
                px[x, y] = (int(r * k), int(g * k), int(b * k), 255)
            elif s > -13:
                a = 0.16 + 0.22 * (s + 13) / 8.5
                if a > 0.10 + dither * 0.16:
                    px[x, y] = (24, 34, 16, int(255 * a))
    # stones in it and on its bank
    for sx, sy, sr in STONES[n]:
        for y in range(sy - sr, sy + sr + 1):
            for x in range(sx - sr - 2, sx + sr + 3):
                q = ((x - sx) / (sr + 1.5)) ** 2 + ((y - sy) / (sr * 0.8)) ** 2 + 0.25 * (h2(x // 2, y // 2, sx) - 0.5)
                if 0 <= x < W and 0 <= y < H:
                    if q < 1.0:
                        t = 4.6 - 2.6 * (y - sy + sr) / (2 * sr) - (0.8 if q > 0.7 else 0) + (h2(x, y, 3) - 0.5)
                        px[x, y] = STONE[max(0, min(6, int(t)))] + (255,)
                        if y < sy and h2(x // 2, y // 2, 9) > 0.66:
                            px[x, y] = MOSS[1] + (255,)
                        deep[y][x] = -50.0
                    elif q < 1.45 and deep[y][x] > 0:
                        px[x, y] = (150, 186, 184, 255) if y > sy else (40, 62, 70, 255)
    book = json.load(open(os.path.join(PAINTED, "painted.json")))["objects"]
    objects = Image.open(os.path.join(PAINTED, "objects.png")).convert("RGBA")
    for x, y, kind in sorted(REEDS[n], key=lambda r: r[1]):
        e = book["reeds_" + kind]
        rx, ry, rw, rh = e["rect"]
        im.alpha_composite(objects.crop((rx, ry, rx + rw, ry + rh)), (max(0, x - e["foot"][0]), max(0, min(H - rh, y - e["foot"][1]))))
    return im, deep, path


def shine(n, deep, path, reeds):
    """The glints that run down the burn, and the rings under the fall."""
    out = Image.new("RGBA", (W * FRAMES, H), (0, 0, 0, 0))
    px = out.load()
    rp = reeds.load()
    pale, mid = (196, 222, 216), (126, 166, 170)
    step = 24.0
    # how far along the path each point is
    far = [0.0]
    for a, b in zip(path, path[1:]):
        far.append(far[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
    end = far[-1] - 26
    rnd = random.Random(n * 7 + 1)
    lanes = [(k * step, rnd.uniform(-0.72, 0.72), rnd.randint(5, 10)) for k in range(int(end / step))] + [(k * step + 11, rnd.uniform(-0.72, 0.72), rnd.randint(3, 7)) for k in range(int(end / step))]
    for f in range(FRAMES):
        def dot(x, y, c, a=255):
            x, y = int(x), int(y)
            if 0 <= x < W and 0 <= y < H and deep[y][x] > 2.0:
                px[f * W + x, y] = c + (a,)
        for at, side, long in lanes:
            for q in range(long):
                s = at + step * f / FRAMES + q
                i = min(range(len(far)), key=lambda j: abs(far[j] - s))
                if s < 44 or s > end:
                    continue
                a, b = path[max(0, i - 1)], path[min(len(path) - 1, i + 1)]
                L = math.hypot(b[0] - a[0], b[1] - a[1]) or 1.0
                nx, ny = -(b[1] - a[1]) / L, (b[0] - a[0]) / L
                x, y, r = path[i]
                back = s - far[i]
                x, y = x + (b[0] - a[0]) / L * back, y + (b[1] - a[1]) / L * back
                x, y = x + nx * side * r, y + ny * side * r
                dot(x, y, pale if q > long // 2 else mid)
        for k in range(3):                    # the rings
            r = 13 + (k + f / FRAMES) * 8.0
            for w in range(140):
                a = w / 140.0 * math.tau
                if noise(math.cos(a) * 30 + k * 40, math.sin(a) * 30, 9, 6) < 0.0:
                    continue
                dot(100 + math.cos(a) * r * 1.15, 16 + math.sin(a) * r * 0.62, pale if k == 0 else mid, 230 - 60 * k)
        # the far pool's own glint, slowly
        lx, ly = path[-6][0], path[-6][1]
        for q in range(9):
            dot(lx - 8 + q + (f % 2) * 2, ly - 6 + (f // 2), mid)
            if q < 6:
                dot(lx + 2 + q - (f % 2) * 2, ly + 6 - (f // 2), mid)
    return out


def fall():
    """Water coming over the rock's edge and down its face, with the spray at its foot. The rock is not in it."""
    out = Image.new("RGBA", (FALL_W * FALL_FRAMES, FALL_H), (0, 0, 0, 0))
    px = out.load()
    TOP, FOOT = 16, 82                          # the lip and the pool's surface
    dark, blue, pale, white = (52, 84, 98), (88, 128, 140), (150, 188, 190), (214, 234, 230)
    for f in range(FALL_FRAMES):
        for y in range(0, FALL_H):
            for x in range(FALL_W):
                u = x - FALL_W / 2 + 0.5
                c = None
                if y < TOP:                    # it wells up out of the rock's top and runs to the edge
                    k = (y + 2) / (TOP + 2.0)
                    half = 11 * math.sqrt(k) + 1.5 * noise(x + 7, y * 2, 5, 2)
                    if abs(u) < half:
                        c = blue if abs(u) > half - 2 or (y * 3 + x - f * 2) % 13 == 0 else dark
                        if y > TOP - 3:
                            c = pale
                    elif abs(u) < half + 2.5 and y > 3:
                        px[f * FALL_W + x, y] = (26, 30, 36, 200)
                        continue
                elif y < FOOT:
                    z = (y - TOP) / float(FOOT - TOP)
                    half = 12.5 + 3.5 * z + 1.6 * noise(0 if u < 0 else 50, y - f * 11, 11, 3)
                    if abs(u) < half:
                        lane = int((u + 20) // 3)
                        v = (y - f * 11 + int(h2(lane, 4) * 66)) % 66      # (six frames of eleven pixels: a whole turn)
                        q = 0.55 * noise(lane * 9, v, 22, 5) + 0.30 * noise(u * 3 + 60, v, 11, 9) + (0.34 if h2(lane, 8) > 0.55 else -0.08)
                        c = white if q > 0.50 else pale if q > 0.14 else blue if q > -0.34 else dark
                        if abs(u) > half - 1.5:
                            c = dark
                        # a ledge half way down breaks it
                        if 36 <= y <= 38 and abs(u) < half - 1:
                            c = white if (x + f) % 3 else pale
                    elif abs(u) < half + 3:
                        px[f * FALL_W + x, y] = (24, 30, 36, 150)
                        continue
                if y >= FOOT - 9:              # the spray
                    q = ((u) / 23.0) ** 2 + ((y - FOOT + 1) / 8.5) ** 2 + 0.75 * (h2(x // 2, y // 2, f, 7) - 0.4)
                    if q < 0.62:
                        c = white
                    elif q < 0.95 and h2(x, y, f, 8) > 0.35:
                        c = pale
                if c:
                    px[f * FALL_W + x, y] = c + (255,)
    return out, (FALL_W // 2, FOOT - 6)


def main():
    os.makedirs(OUT, exist_ok=True)
    sheet_w = W * (FRAMES + 1)
    sheet = Image.new("RGBA", (sheet_w, len(SHAPES) * H + FALL_H + 2), (0, 0, 0, 0))
    book = {"note": "STAND-IN pictures made by tools/new_art/make_streams.py (Claude's). One picture pixel to one of the new look's.", "px": 1, "shapes": len(SHAPES),
            "ms": 130, "fall_ms": 90, "tiles": {}, "cover": {}, "pieces": {}}
    made = []
    for n in range(len(SHAPES)):
        im, deep, path = burn(n)
        sh = shine(n, deep, path, im)
        made.append((im, sh))
        sheet.alpha_composite(im, (0, n * H)); sheet.alpha_composite(sh, (W, n * H))
        book["pieces"]["burn_%d" % n] = {"box": [0, n * H, W, H], "foot": [W // 2, 0], "frames": 1}
        book["pieces"]["shine_%d" % n] = {"box": [W, n * H, W, H], "foot": [W // 2, 0], "frames": FRAMES}
        # the fall's tile is the one its middle is in: its left edge lies at W/2 - 20
        tiles = {}
        for y in range(H):
            for x in range(W):
                if deep[y][x] > 0:
                    k = ((x - W // 2 + T // 2) // T, y // T)
                    tiles[k] = tiles.get(k, 0) + 1
        book["tiles"][str(n)] = [list(k) for k, v in sorted(tiles.items(), key=lambda e: (e[0][1], e[0][0])) if v > T * T * 0.12]
        over = {}
        pp = im.load()
        for y in range(H):
            for x in range(W):
                if pp[x, y][3] > 60:
                    k = ((x - W // 2 + T // 2) // T, y // T)
                    over[k] = over.get(k, 0) + 1
        book["cover"][str(n)] = [list(k) for k, v in sorted(over.items(), key=lambda e: (e[0][1], e[0][0])) if v > 25]
    im, foot = fall()
    sheet.alpha_composite(im, (0, len(SHAPES) * H + 1))
    book["pieces"]["fall"] = {"box": [0, len(SHAPES) * H + 1, FALL_W, FALL_H], "foot": list(foot), "frames": FALL_FRAMES}
    sheet.save(os.path.join(OUT, "streams.png"))
    json.dump(book, open(os.path.join(OUT, "streams.json"), "w"), indent=1)
    if "--preview" in sys.argv:
        to = sys.argv[sys.argv.index("--preview") + 1]
        os.makedirs(to, exist_ok=True)
        grass = Image.open(os.path.join(PAINTED, "grass_a.png")).convert("RGBA")
        face = Image.open(os.path.join(PAINTED, "face_grey.png")).convert("RGBA")
        view = Image.new("RGBA", (W * 3 + 40, H + 120), (12, 12, 15, 255))
        for gx in range(0, view.width, 512):
            view.paste(grass, (gx, 100)); view.paste(face, (gx, 36))
        for n, (b, sh) in enumerate(made):
            x = 10 + n * (W + 10)
            view.alpha_composite(b, (x, 100))
            view.alpha_composite(sh.crop((n * W, 0, n * W + W, H)), (x, 100))
            view.alpha_composite(im.crop((n * FALL_W, 0, (n + 1) * FALL_W, FALL_H)), (x + W // 2 - foot[0], 100 - foot[1] + 4))
        view.resize((view.width * 2, view.height * 2), Image.NEAREST).convert("RGB").save(os.path.join(to, "streams.png"))
    print("wrote", sheet.size, {k: len(v) for k, v in book["tiles"].items()})


if __name__ == "__main__":
    main()
