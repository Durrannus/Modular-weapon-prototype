#!/usr/bin/env python3
"""The Ore Mite's STAND-IN pictures, drawn by code until proper art can be made (PixelLab, 3 January 2027):
    art/foes/new/ore_mite.png, ore_mite.json      every strip on one sheet, facing right, seen from above at the land's angle

    python3 tools/new_art/make_mites.py [--preview FILE]
A low beetle as heavy as the rock it lives in: a plated slate shell that sheds the light from its top left, crumbs of
ore stuck in the plates, six short legs, and a blunt head with two chisel jaws. Drawn at four times its size and
brought down to a few flat colours, as the other stand-ins are.
"""
import json, math, os, sys
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
W, H, UP = 40, 30, 4
FOOT = (19, 25)
INK = (24, 20, 30, 255)
SHELL = [(158, 160, 172), (116, 118, 136), (82, 82, 104), (56, 54, 76), (38, 34, 52)]
LEG = [(92, 78, 74), (58, 47, 50)]
HEAD = [(136, 116, 100), (98, 80, 74), (64, 52, 54)]
JAW = [(206, 190, 160), (150, 128, 104)]
ORE = [(232, 176, 112), (190, 112, 70)]
STRIPS = {"idle": (4, 3), "move": (4, 12), "gnaw": (4, 9), "windup": (2, 6), "bite": (3, 12), "hit": (2, 12), "death": (4, 9)}


def dot(d, x, y, r, col, ry=None):
    ry = r if ry is None else ry
    d.ellipse([(x - r) * UP, (y - ry) * UP, (x + r) * UP, (y + ry) * UP], fill=col)


def line(d, pts, w, col):
    d.line([(x * UP, y * UP) for x, y in pts], fill=col, width=int(w * UP), joint="curve")


def mite(legs=0.0, bob=0.0, jaw=0.35, lean=0.0, dip=0.0, flat=0.0, legs_in=0.0):
    """legs: the turn of the walk (0 to 1); bob: how far up the shell rides; jaw: how far open; lean: forward; dip: the head down; flat: sunk; legs_in: folded."""
    im = Image.new("RGBA", (W * UP, H * UP))
    d = ImageDraw.Draw(im)
    cx, cy = 18 + lean, 17 - bob + flat * 3
    ground = 25.5 - 2.5 * legs_in
    # Three legs a side: the far ones shorter and darker, the near ones over the ground in front.
    for near in (0, 1):
        for k in range(3):
            turn = math.sin(math.tau * (legs + (k % 2) * 0.5 + near * 0.5))
            lift = max(turn, 0.0) * 1.6
            x0 = cx - 6.5 + k * 6.2
            out = (k - 1) * 4.2 + turn * 1.6
            reach = 1.0 - 0.75 * legs_in
            if near:
                knee = (x0 + out * 0.6 * reach, cy + 5.2)
                foot = (x0 + out * 1.25 * reach, ground - lift)
            else:
                knee = (x0 + out * 0.6 * reach, cy - 4.4)
                foot = (x0 + out * 1.5 * reach, cy - 7.0 - lift * 0.6)
            line(d, [(x0, cy + (3 if near else -2)), knee, foot], 2.0 if near else 1.6, (LEG[0] if near else LEG[1]) + (255,))
    # The head, under the front of the shell, and its jaws.
    hx, hy = cx + 10.2, cy + 2.4 + dip
    for s in (-1, 1):
        a = jaw * s * 0.9
        root = (hx + 2.4, hy + s * 1.5)
        tip = (root[0] + 4.4 * math.cos(a), root[1] + 4.4 * math.sin(a) - s * 0.6)
        line(d, [root, (root[0] + 2.6 * math.cos(a + s * 0.5), root[1] + 2.6 * math.sin(a + s * 0.5)), tip], 1.6, JAW[0 if s < 0 else 1] + (255,))
    dot(d, hx, hy, 3.7, HEAD[2] + (255,), 3.3)
    dot(d, hx - 0.2, hy - 0.5, 3.2, HEAD[1] + (255,), 2.7)
    dot(d, hx - 0.2, hy - 1.4, 2.0, HEAD[0] + (255,), 1.1)
    dot(d, hx + 1.7, hy + 0.3, 0.75, INK)
    # The shell: a dome, darkest where it meets its own shade, lit on its top left; two seams across and one along.
    rx, ry = 10.4, 6.3 - flat * 2.2
    for k, (sx, sy, share) in enumerate(((0, 0, 1.0), (-0.5, -0.8, 0.9), (-1.2, -1.7, 0.72), (-2.2, -2.7, 0.48), (-3.2, -3.5, 0.2))):
        dot(d, cx + sx, cy + sy * ry / 7.0, rx * share, SHELL[4 - k] + (255,), ry * share)
    for off in (-3.6, 3.4):
        pts = [(cx + off + 1.7 * (1 - (v / 6.0) ** 2), cy + v * ry / 7.0) for v in range(-6, 7)]
        line(d, pts, 1.05, SHELL[4] + (255,))
    line(d, [(cx - rx + 1.4, cy - ry * 0.16), (cx, cy - ry * 0.34), (cx + rx - 1.4, cy - ry * 0.1)], 1.05, SHELL[4] + (255,))
    for x, y, r in ((-6.4, -2.6, 1.1), (-0.6, -4.3, 1.25), (1.2, 2.2, 1.15), (6.2, -2.0, 0.95), (-4.8, 3.0, 0.9)):
        dot(d, cx + x, cy + y * ry / 7.0, r, ORE[1] + (255,))
        dot(d, cx + x - 0.3, cy + y * ry / 7.0 - 0.4, r * 0.6, ORE[0] + (255,))
    return outlined(small(im))


def small(im):
    """Down to its own size: each pixel the colour most of its sixteen have, none half clear."""
    out = Image.new("RGBA", (W, H))
    src, dst = im.load(), out.load()
    for y in range(H):
        for x in range(W):
            seen = {}
            for v in range(UP):
                for u in range(UP):
                    c = src[x * UP + u, y * UP + v]
                    seen[c] = seen.get(c, 0) + 1
            c = max(seen, key=seen.get)
            clear = sum(n for col, n in seen.items() if col[3] == 0)
            if clear <= UP * UP // 2:
                dst[x, y] = c if c[3] else max((k for k in seen if k[3]), key=seen.get)
    return out


def outlined(im):
    src = im.load()
    out = im.copy()
    dst = out.load()
    for y in range(H):
        for x in range(W):
            if src[x, y][3] == 0 and any(0 <= x + a < W and 0 <= y + b < H and src[x + a, y + b][3] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                dst[x, y] = INK
    return out


def frames(name):
    n = STRIPS[name][0]
    for k in range(n):
        t = k / n
        wave = math.sin(math.tau * t)
        if name == "idle":
            yield mite(bob=0.35 if k in (1, 2) else 0.0, jaw=0.35 if k != 3 else 0.6)
        elif name == "move":
            yield mite(legs=t, bob=0.5 * (k % 2), jaw=0.3)
        elif name == "gnaw":
            yield mite(legs=0.0, lean=(1.2, 2.0, 1.4, 0.8)[k], dip=(0.4, -0.8, -1.6, -0.6)[k], jaw=(0.9, 0.1, 0.1, 0.7)[k])
        elif name == "windup":
            yield mite(lean=-1.5 - k, dip=0.6, bob=-0.6, jaw=0.8 + 0.3 * k)
        elif name == "bite":
            yield mite(lean=(3.5, 3.0, 1.0)[k], dip=(-0.4, 0.0, 0.0)[k], jaw=(0.0, 0.0, 0.3)[k], bob=(1.0, 0.4, 0.0)[k])
        elif name == "hit":
            yield mite(lean=-2.0 + k, bob=0.8 - 0.4 * k, jaw=0.9)
        else:
            yield mite(flat=min(1.0, 0.35 * (k + 1)), legs_in=min(1.0, 0.4 * (k + 1)), dip=1.0 + 0.4 * k, jaw=0.9)


def main():
    most = max(n for n, _ in STRIPS.values())
    sheet = Image.new("RGBA", (W * most, H * len(STRIPS)))
    book = {}
    for row, (name, (n, fps)) in enumerate(STRIPS.items()):
        for k, im in enumerate(frames(name)):
            sheet.paste(im, (k * W, row * H))
        book[name] = {"frames": n, "fps": fps, "box": [0, row * H, n * W, H]}
    sheet.save(ROOT + "/art/foes/new/ore_mite.png")
    with open(ROOT + "/art/foes/new/ore_mite.json", "w") as f:
        json.dump({"note": "The Ore Mite (stand-in, tools/new_art/make_mites.py). Faces right.",
                   "actors": {"ore_mite": {"frame": [W, H], "origin_feet": list(FOOT), "px": 0.8, "sheet": "foes/new/ore_mite.png", "strips": book}}}, f, indent=1)
        f.write("\n")
    if "--preview" in sys.argv:
        big = Image.new("RGBA", sheet.size, (92, 118, 66, 255))
        big.alpha_composite(sheet)
        big.resize((sheet.width * 5, sheet.height * 5), Image.NEAREST).save(sys.argv[sys.argv.index("--preview") + 1])


main()
