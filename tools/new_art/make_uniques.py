#!/usr/bin/env python3
"""The four uniques' STAND-IN pictures (Claude's, 23 December 2026; PixelLab is back on 3 January 2027): the Geode
Crystal's stone golem and the Faultline Blade's falling rocks. On the Bible's "needs proper art" list.

The golem is put together from lumps of the land's own grey stone (the tones of make_watchpost.py's STONE, read off the
approved rock) with amethyst growing out of its shoulders and back, seen from the front, the side and behind; a hammer
fist passes behind its body when it faces away. Lumps are cut into flat faces, lit from the upper left like the land.

Writes art/uniques/golem.png + golem.json ({"cell", "foot", "views", "strips": {name: {"from", "frames", "fps"}}}: a
row a view (front, side facing right, back), the strips one after another along it) and art/uniques/rocks.png + rocks.json.
Run it from the repo's top, then Godot's --import, then tools/shrink_png.py art/uniques.
    python3 tools/new_art/make_uniques.py [--preview FILE]
"""
import json, math, os, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
from make_watchpost import h2, STONE, INK  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "..", "art", "uniques"))
VIOLET = [(48, 26, 72), (82, 48, 122), (124, 80, 172), (168, 124, 212), (206, 172, 238), (240, 222, 252)]
CELL = 88
FOOT = (44, 74)
LIGHT = (-0.5, -0.68, 0.54)


def lump(w, h, seed, dark=0):
    """A stone of flat faces: every pixel takes the tone of the nearest of a handful of points on a rounded block."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    n = max(5, w * h // 34)
    pts = []
    for k in range(n):
        u, v = h2(k, 1, seed) * 2 - 1, h2(k, 2, seed) * 2 - 1
        z = math.sqrt(max(0.05, 1 - min(0.95, (u * u + v * v) * 0.62)))
        d = u * LIGHT[0] + v * LIGHT[1] + z * LIGHT[2] + (h2(k, 3, seed) - 0.5) * 0.3
        pts.append(((u + 1) * w / 2, (v + 1) * h / 2, d))

    def inside(x, y):
        u, v = (x + 0.5) / w * 2 - 1, (y + 0.5) / h * 2 - 1
        a = math.atan2(v, u)
        r = 1.0 - 0.10 * math.sin(a * 3 + seed) - 0.07 * math.sin(a * 5 + seed * 1.7)
        return (abs(u) ** 2.6 + abs(v) ** 2.6) ** (1 / 2.6) <= r
    for y in range(h):
        for x in range(w):
            if not inside(x, y):
                continue
            if not all(inside(x + a, y + b) and 0 <= x + a < w and 0 <= y + b < h for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = INK + (255,)
                continue
            near = sorted(pts, key=lambda p: (p[0] - x) ** 2 + (p[1] - y) ** 2)[:2]
            c = 2.4 + near[0][2] * 2.6
            gap = math.dist(near[1][:2], (x, y)) - math.dist(near[0][:2], (x, y))
            if gap < 0.9:
                c -= 1.0 if near[0][2] < near[1][2] else -0.4       # the edge between two faces: a dark side, a worn one
            px[x, y] = STONE[max(0, min(len(STONE) - 1, int(round(c)) - dark))] + (255,)
    return im


def spike(im, x, y, w, h, lean):
    """An amethyst, its foot's middle at x, y."""
    px = im.load()
    for j in range(h + 1):
        t = j / h
        half = w / 2.0 if j < h * 0.6 else w / 2.0 * (1 - t) / 0.4
        mid = x + lean * t
        for i in range(math.floor(mid - half) - 1, math.ceil(mid + half) + 2):
            if not (0 <= i < im.width and 0 <= y - j < im.height):
                continue
            f = (i - mid) / max(0.6, half)
            if abs(f) > 1.0:
                if abs(i - mid) <= half + 1.0:
                    px[i, y - j] = INK + (255,)
                continue
            c = 4 if f < -0.3 else (3 if f < 0.35 else 1)
            px[i, y - j] = VIOLET[max(0, c - (1 if t < 0.25 else 0)) + (1 if t > 0.75 and f < 0.3 else 0)] + (255,)


TORSO = {v: lump(30, 24, s) for v, s in (("front", 11), ("side", 12), ("back", 13))}
HEAD = {v: lump(15, 13, s) for v, s in (("front", 21), ("side", 22), ("back", 23))}
HIPS = lump(20, 11, 31, 1)
SHOULDER = [lump(14, 13, 41), lump(14, 13, 42)]
FIST = [lump(15, 14, 51), lump(15, 14, 52)]
ARM = [lump(10, 10, 81, 1), lump(10, 10, 82, 1)]
FEET = [lump(13, 10, 61, 1), lump(13, 10, 62, 1)]
SIDE_TORSO = lump(24, 24, 12)


def eyes(im, view):
    px = im.load()
    if view == "front":
        for x in (4, 9):
            px[x, 6], px[x + 1, 6], px[x, 7], px[x + 1, 7] = [VIOLET[c] + (255,) for c in (5, 4, 4, 3)]
    elif view == "side":
        px[10, 6], px[11, 6], px[10, 7], px[11, 7] = [VIOLET[c] + (255,) for c in (5, 4, 4, 3)]


for _v in HEAD:
    eyes(HEAD[_v], _v)

# Where each piece's middle is, from the feet (x to the right, y up): (left foot, right foot, hips, torso, head,
# left shoulder, right shoulder, left fist, right fist). In the side view "left" is the far one.
REST = {
    "front": {"lf": (-8, 4), "rf": (8, 4), "hips": (0, 11), "torso": (0, 25), "head": (0, 38), "ls": (-16, 30), "rs": (16, 30), "lh": (-19, 15), "rh": (19, 15)},
    "side": {"lf": (4, 5), "rf": (-4, 4), "hips": (0, 11), "torso": (0, 25), "head": (7, 37), "ls": (5, 30), "rs": (-2, 29), "lh": (9, 17), "rh": (0, 14)},
    "back": {"lf": (-8, 4), "rf": (8, 4), "hips": (0, 11), "torso": (0, 25), "head": (0, 36), "ls": (-16, 30), "rs": (16, 30), "lh": (-19, 15), "rh": (19, 15)},
}
ORDER = {
    "front": ["lf", "rf", "hips", "torso", "head", "la", "ra", "ls", "rs", "lh", "rh"],
    "side": ["lf", "la", "lh", "ls", "rf", "hips", "torso", "head", "ra", "rs", "rh"],
    "back": ["la", "ra", "lh", "rh", "lf", "rf", "hips", "head", "torso", "ls", "rs"],      # (facing away its body is in front)
}
# (la and ra are the forearms: always half way between a shoulder and its fist)
# A heap on the ground, the same lumps.
PILE = {"lf": (-15, 4), "rf": (16, 4), "hips": (3, 6), "torso": (-3, 10), "head": (9, 14), "ls": (-13, 9), "rs": (17, 9), "lh": (-20, 6), "rh": (5, 5)}


def part(view, name):
    return {"lf": FEET[0], "rf": FEET[1], "hips": HIPS, "torso": SIDE_TORSO if view == "side" else TORSO[view], "head": HEAD[view],
            "ls": SHOULDER[0], "rs": SHOULDER[1], "lh": FIST[0], "rh": FIST[1], "la": ARM[0], "ra": ARM[1]}[name]


def draw(view, at, gems=1.0):
    im = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    at = dict(at)
    for arm, a, b in (("la", "ls", "lh"), ("ra", "rs", "rh")):
        at[arm] = ((at[a][0] + at[b][0]) / 2, (at[a][1] + at[b][1]) / 2)

    def spot(name, dx=0, dy=0):
        return int(round(FOOT[0] + at[name][0] + dx)), int(round(FOOT[1] - at[name][1] - dy))

    def grown(name):
        # Amethyst, drawn before the lump it grows out of so that its foot is in the stone.
        if gems <= 0:
            return
        s = lambda v: max(2, int(round(v * gems)))
        if name == "ls" and view != "side":
            spike(im, *spot("ls", -3, 3), 5, s(12), -5); spike(im, *spot("ls", 2, 4), 4, s(9), 0)
        if name == "rs":
            spike(im, *spot("rs", 3 if view != "side" else -3, 3), 5, s(13), 5 if view != "side" else -5)
        if name == "torso" and view == "side":
            spike(im, *spot("torso", -9, 5), 5, s(12), -7)
    for name in ORDER[view]:
        p = part(view, name)
        grown(name)
        x, y = spot(name)
        im.alpha_composite(p, (x - p.width // 2, y - p.height // 2))
        if view == "back" and name == "torso" and gems > 0:
            for dx, dy, w, h, lean in ((-5, -2, 5, 13, -3), (4, 0, 6, 16, 3), (0, -5, 4, 9, 0)):
                spike(im, *spot("torso", dx, dy), w, max(2, int(h * gems)), lean)
    return im


def moved(view, **by):
    at = dict(REST[view])
    for k, (dx, dy) in by.items():
        for name in {"up": ["hips", "torso", "head", "ls", "rs", "lh", "rh"]}.get(k, [k]):
            at[name] = (at[name][0] + dx, at[name][1] + dy)
    return at


def frames(view):
    out = {"stand": [], "walk": [], "punch": [], "form": [], "crumble": []}
    for k in range(4):
        dy = [0, 0, -1, -1][k]
        out["stand"].append(draw(view, moved(view, up=(0, dy), lh=(0, -dy * 0.5), rh=(0, -dy * 0.5))))
    for k in range(6):
        a = TAU * k / 6
        s, lift = math.sin(a), abs(math.sin(a))
        if view == "side":
            at = moved(view, up=(0, lift * 1.5), rf=(s * 7, max(0, math.cos(a)) * 3), lf=(-s * 7, max(0, -math.cos(a)) * 3), rh=(-s * 6, 0), lh=(s * 6, 0))
        else:
            at = moved(view, up=(s * 1.5, lift), rf=(0, max(0, s) * 4), lf=(0, max(0, -s) * 4), rh=(0, -s * 2.5), lh=(0, s * 2.5))
        out["walk"].append(draw(view, at))
    # Both fists up over the head, and down in front of it: two frames up, the blow (frame 3), held, back.
    up = {"front": (6, 28), "side": (-5, 27), "back": (6, 28)}[view]
    down = {"front": (9, -11), "side": (16, -6), "back": (9, 14)}[view]
    lean = {"front": (0, -3), "side": (4, -2), "back": (0, 1)}[view]
    for f, how in ((0.5, "up"), (1.0, "up"), (1.15, "up"), (1.0, "down"), (0.92, "down"), (0.4, "down")):
        d = up if how == "up" else down
        body = (0, 1 * f) if how == "up" else (lean[0] * f, lean[1] * f)
        at = moved(view, torso=body, head=body, ls=body, rs=body, rh=(-d[0] * f if view != "side" else d[0] * f, d[1] * f),
                   lh=(d[0] * f, d[1] * f))
        out["punch"].append(draw(view, at))
    for k in range(6):
        t = (k + 0.4) / 6.0
        t = t * t * (3 - 2 * t)
        at = {n: tuple(PILE[n][i] + (REST[view][n][i] - PILE[n][i]) * t for i in (0, 1)) for n in PILE}
        out["form"].append(draw(view, at, max(0.0, t * 1.4 - 0.4)))
    for k in range(6):
        t = min(1.0, ((k + 1) / 5.0) ** 1.6)
        at = {n: tuple(REST[view][n][i] + (PILE[n][i] - REST[view][n][i]) * t for i in (0, 1)) for n in PILE}
        out["crumble"].append(draw(view, at, max(0.0, 1.0 - t * 1.2)))
    return out


TAU = math.tau
FPS = {"stand": 4, "walk": 9, "punch": 10, "form": 10, "crumble": 12}


def main():
    views = ["front", "side", "back"]
    all_ = {v: frames(v) for v in views}
    book = {"px": 1, "cell": CELL, "foot": list(FOOT), "views": views, "strips": {}}
    n = 0
    for name in FPS:
        book["strips"][name] = {"from": n, "frames": len(all_["front"][name]), "fps": FPS[name]}
        n += len(all_["front"][name])
    book["strips"]["punch"]["hit"] = 3
    sheet = Image.new("RGBA", (CELL * n, CELL * 3), (0, 0, 0, 0))
    for r, v in enumerate(views):
        for name, s in book["strips"].items():
            for k, im in enumerate(all_[v][name]):
                sheet.paste(im, ((s["from"] + k) * CELL, r * CELL))
    # The falling rocks: three sizes, four ways up each.
    sizes = [(9, 8), (11, 10), (13, 11)]
    cell = 16
    rocks = Image.new("RGBA", (cell * 4, cell * 3), (0, 0, 0, 0))
    for r, (w, h) in enumerate(sizes):
        for k in range(4):
            im = lump(w, h, 71 + r).rotate(-90 * k, expand=True) if k % 2 == 0 else lump(h, w, 74 + r * 2 + k)
            rocks.paste(im, (k * cell + (cell - im.width) // 2, r * cell + (cell - im.height) // 2))
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, "golem.png"))
    rocks.save(os.path.join(OUT, "rocks.png"))
    for name, b in (("golem", book), ("rocks", {"px": 1, "cell": cell, "kinds": 3, "turns": 4})):
        with open(os.path.join(OUT, name + ".json"), "w") as f:
            json.dump(b, f, indent=1)
            f.write("\n")
    if "--preview" in sys.argv:
        pv = Image.new("RGBA", (CELL * 10, CELL * 9 + 20), (92, 108, 74, 255))
        for r, v in enumerate(views):
            row = [all_[v]["stand"][0]] + all_[v]["walk"][:3] + all_[v]["punch"]
            for k, im in enumerate(row):
                pv.alpha_composite(im, (k * CELL, r * CELL * 2))
            for k, im in enumerate(all_[v]["form"][:5] + all_[v]["crumble"][:5]):
                pv.alpha_composite(im, (k * CELL, r * CELL * 2 + CELL))
        pv.alpha_composite(rocks, (4, CELL * 6 + 4))
        for f, k in (("man", 1), ("woman", 2)):
            p = os.path.join(OUT, "..", "body", "new", f + ".png")
            if os.path.exists(p):
                pv.alpha_composite(Image.open(p).convert("RGBA").crop((0, 0, 200, 100)), (100 + 220 * (k - 1), CELL * 6))
        pv.crop((0, 0, CELL * 10, CELL * 6 + 60)).resize((CELL * 20, (CELL * 6 + 60) * 2), Image.NEAREST).convert("RGB").save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
