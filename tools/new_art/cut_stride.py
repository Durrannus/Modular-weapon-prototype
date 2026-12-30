#!/usr/bin/env python3
"""Legs that keep walking under a blow (version 126).

Darren, 15 December: "ok the character attack animation makes them stop walking". The body always kept moving while a
blow was going, but the approved attack frames stand on planted feet, so the character slid along. The answer he said
yes to: his approved attack from the belt up, his approved walking legs under it. No new art, and no approved frame is
changed: this reads the game's own baked hand-track sheets (art/body/hand/, from cut_hand.py) and writes new ones beside
them. It is the cut at the belt the sprite thread made on 7 December for the walks seen from behind.

For each body:
  <body>_legs.png          3 rows (seen from the south, east, north) of the 8 walking frames, 96 x 96 cells: the
                           belt, legs and boots alone. They are the HAMMER's walk for every weapon: it is the one walk
                           whose hands are nowhere near the legs (every weapon's walk is the same stride).
  <body>_<kind>_up.png     3 rows of the blow's 10 frames (the flow's columns 8 to 17), the kind's own cell: the body
                           empty-handed (the `_under` sheet) without its legs.
  <body>_<kind>_up_over.png  the same of the `_over` sheet, only where a blow's `_over` frames hold any of the legs.
  stride.json              first, cols, and for each body: "legs" {file, cell, at}, and for each kind {off, at, back,
                           over}. `at` is the waist (the middle of the hips on the belt's top row) of every frame in
                           its own cell; `off` what is added to a legs cell to stand it in the kind's cell, for each
                           row. The game draws the legs at `off` and everything else of the frame moved by
                           legs.at + off - at, so the top half sits on the walking hips and rides their bob. `back` is
                           1 where the weapon passes behind the legs (the legs are then drawn after it).

  python3 tools/new_art/cut_stride.py [--preview DIR]     (then Godot's --import)
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
HAND = os.path.join(REPO, "art", "body", "hand")
HELD = os.path.join(REPO, "art", "body", "held", "held.json")
BODIES = ["man", "woman"]
KINDS = ["sword", "hammer", "bow", "staff"]
ROWS = ["south", "east", "north"]
FIRST, COLS = 8, 10            # the blow: the flow's columns 8 to 17
WALK, STEPS = 3, 8             # the walk's rows start at 3; 8 frames to a stride
BASE = 96                      # the body's own canvas; a bigger cell holds it at the kind's "box"
LEGS_FROM = "hammer"


def lum(a):
    return a[..., 0].astype(int) + a[..., 1].astype(int) + a[..., 2].astype(int)


def skin(a):
    r, g, b = (a[..., i].astype(int) for i in range(3))
    return (a[..., 3] > 0) & (r > 150) & (r - g > 25) & (r - b > 45) & (g > 90)


def red(a):
    """The scarf: its reds, and the shaded reds beside them (as dark as the trousers and the belt's leather, so only
    what lies against the scarf's own red is taken for it)."""
    r, g, b = (a[..., i].astype(int) for i in range(3))
    core = (a[..., 3] > 0) & (r > 70) & (r > 1.9 * g)
    shade = (a[..., 3] > 0) & (r >= 45) & (r > 1.4 * g) & (b >= g - 3)
    out = core
    for _ in range(2):
        out = out | (ndimage.binary_dilation(out, structure=np.ones((3, 3), bool)) & shade)
    return out


def grow(m):
    return ndimage.binary_dilation(m, structure=np.ones((3, 3), bool))


class Sheets:
    def __init__(self):
        self.book = json.load(open(os.path.join(HAND, "hand.json")))
        self.held = json.load(open(HELD))
        self.pics = {}

    def cell_size(self, body, kind):
        return self.book["bodies"][body][kind]["cell"]

    def box(self, kind):
        return self.held["kinds"][kind]["box"]

    def feet(self, body, kind, row):
        for item in self.held["bodies"][body].values():
            if tuple(item["cell"]) == tuple(self.cell_size(body, kind)) and self.held["items"]:
                pass
        for name, item in self.held["bodies"][body].items():
            if self.held["items"][name]["kind"] == kind:
                return item["feet"][ROWS[row]]
        raise KeyError(kind)

    def pic(self, body, kind, layer):
        key = (body, kind, layer)
        if key not in self.pics:
            self.pics[key] = np.array(Image.open(os.path.join(HAND, "%s_%s_%s.png" % (body, kind, layer))).convert("RGBA"))
        return self.pics[key]

    def cell(self, body, kind, layer, row, col):
        w, h = self.cell_size(body, kind)
        return self.pic(body, kind, layer)[row * h:(row + 1) * h, col * w:(col + 1) * w].copy()

    def whole(self, body, kind, row, col):
        u = self.cell(body, kind, "under", row, col)
        o = self.cell(body, kind, "over", row, col)
        return np.where(o[..., 3:4] > 0, o, u), u, o


def trousers(a, feet):
    """The trousers' and boots' cloth without its dark edges: the mid-toned pieces of some size that lie in the lower
    body (the hair is as brown, but it is far above)."""
    l = lum(a)
    mid = (a[..., 3] > 0) & ~skin(a) & ~red(a) & (l >= 110) & (l < 300)
    mid[:max(feet[1] - 34, 0)] = False        # (no belt is higher over the feet than that)
    marks, n = ndimage.label(mid)
    out = np.zeros_like(mid)
    for i in range(1, n + 1):
        piece = marks == i
        ys, xs = np.nonzero(piece)
        if len(ys) >= 12 and ys.mean() > feet[1] - 24 and abs(xs.mean() - feet[0]) < 26:
            out |= piece
    return out


def belt_top(a, feet):
    """The belt's top row: over each column of the trousers' top, the belt's rows above it end at the shirt. None when
    no trousers are found."""
    cloth = trousers(a, feet)
    if not cloth.any():
        return None
    l = lum(a)
    al = a[..., 3] > 0
    top = int(np.nonzero(cloth.any(1))[0].min())
    found = []
    for x in np.nonzero(cloth[top:top + 5].any(0))[0]:
        y = int(np.nonzero(cloth[:, x])[0].min())
        if y > top + 4:
            continue
        for _ in range(4):       # (the belt: a dark row, the leather, a dark row)
            if not (y > 1 and al[y - 1, x] and l[y - 1, x] < 300 and not skin(a)[y - 1, x] and not red(a)[y - 1, x]):
                break
            y -= 1
        found.append(y)
    return int(np.median(found)) if found else None


def legs_of(a, belt, feet):
    """The belt, legs and boots of a body whose belt's top row is `belt`: what is trouser, belt or boot coloured from
    there down and hangs together with the trousers, without the dark edge of a hand, sleeve or scarf lying over it."""
    rows = np.arange(a.shape[0])[:, None]
    solid = a[..., 3] > 0
    below = solid & (rows >= belt)
    arm = below & (skin(a) | red(a) | (lum(a) >= 300))
    cloth = below & ~arm
    marks, _ = ndimage.label(cloth, structure=np.ones((3, 3), bool))
    seeds = set(marks[trousers(a, feet) & below].ravel()) - {0}
    legs = np.isin(marks, list(seeds)) if seeds else np.zeros_like(cloth)
    # The shirt's hem and a sleeve's dark edge run out sideways along the belt: a pixel of the belt's first rows is
    # the legs' only when the legs go on under it.
    for y in range(min(belt + 3, a.shape[0] - 2), belt - 1, -1):
        under = legs[y + 1]
        legs[y] &= under | np.roll(under, 1) | np.roll(under, -1)
    legs &= ~(legs & (lum(a) < 110) & grow(arm))
    # ... and what is left of such an edge is a few loose specks: only the pieces of some size are legs.
    marks, n = ndimage.label(legs, structure=np.ones((3, 3), bool))
    if n > 1:
        sizes = ndimage.sum(legs, marks, range(1, n + 1))
        legs = np.isin(marks, [i + 1 for i, size in enumerate(sizes) if size >= 15])
    return legs, arm


def waist(legs, belt):
    """The middle of the hips on the belt's top rows."""
    mids = []
    for y in range(belt, min(belt + 4, legs.shape[0])):
        xs = np.nonzero(legs[y])[0]
        if len(xs):
            mids.append((xs.min() + xs.max()) / 2.0)
    return [int(round(float(np.mean(mids)))) if mids else 0, int(belt)]


def patch(a, legs, arm):
    """A walking frame's legs with whatever lay over them (a scarf's tip on the belt) painted out: each such pixel
    takes the nearest leg pixel of its own row."""
    out = np.zeros_like(a)
    out[legs] = a[legs]
    hole = grow(grow(legs)) & (arm | (grow(arm) & (a[..., 3] > 0) & ~legs))
    filled = ndimage.binary_fill_holes(legs | hole) & ~legs & hole
    # only what the legs' own outline closes in, or what sits between two leg pixels of a row
    for y, x in zip(*np.nonzero(hole)):
        xs = np.nonzero(legs[y])[0]
        if not len(xs) or not (xs.min() < x < xs.max() or filled[y, x]):
            continue
        near = xs[np.argmin(np.abs(xs - x))]
        out[y, x] = a[y, near]
    return out


HIP = 62          # rows of a legs cell above the thighs' middle, where the walk's hand hung
BIT = 6           # pixels: a loose piece this small up there is what was left of that hand's outline


def without_bits(sheet):
    """The sheet without what was left of the hand beside the hip: a few dark pixels that hung there loose under a blow
    or a tool's swing while walking (Darren, 30 December 2026: "that little hand dot is still there randomly")."""
    out = sheet.copy()
    for y in range(0, sheet.shape[0], BASE):
        for x in range(0, sheet.shape[1], BASE):
            cell = out[y:y + BASE, x:x + BASE]
            marks, n = ndimage.label(cell[..., 3] > 0)
            for i in range(1, n + 1):
                bit = marks == i
                if bit.sum() <= BIT and np.nonzero(bit)[0].max() < HIP:
                    cell[bit] = 0
    return out


def bake(preview=""):
    s = Sheets()
    book = {"note": "Legs that keep walking under a blow (version 126), baked by tools/new_art/cut_stride.py from the "
            "hand track's own sheets: <body>_legs.png is the hammer walk's belt, legs and boots (rows south, east, "
            "north; 8 frames), <body>_<kind>_up.png the blow's frames (the flow's columns from 'first') without "
            "their legs. 'at' is each frame's waist in its own cell, 'off' what stands a legs cell in the kind's "
            "cell; 'back' is 1 where the weapon passes behind the legs.",
            "first": FIRST, "cols": COLS, "bodies": {}}
    report = []
    for body in BODIES:
        entry = {}
        hx, hy = s.box(LEGS_FROM)
        sheet = np.zeros((3 * BASE, STEPS * BASE, 4), np.uint8)
        at = []
        ground = []
        for row in range(3):
            feet = s.feet(body, LEGS_FROM, row)
            line = []
            low = []
            for step in range(STEPS):
                a, _, _ = s.whole(body, LEGS_FROM, WALK + row, step)
                belt = belt_top(a, feet)
                if belt is None:
                    raise SystemExit("no belt found: %s walk %s %d" % (body, ROWS[row], step))
                legs, arm = legs_of(a, belt, feet)
                pic = patch(a, legs, arm)[hy:hy + BASE, hx:hx + BASE]
                sheet[row * BASE:(row + 1) * BASE, step * BASE:(step + 1) * BASE] = pic
                w = waist(pic[..., 3] > 0, belt - hy)
                line.append(w)
                low.append(int(np.nonzero((pic[..., 3] > 0).any(1))[0].max()))
            at.append(line)
            ground.append(max(low))
        Image.fromarray(sheet).save(os.path.join(HAND, "%s_legs.png" % body))
        entry["legs"] = {"file": "%s_legs.png" % body, "cell": [BASE, BASE], "at": at}
        clean = without_bits(sheet)
        if (clean != sheet).any():      # (the first sheet stays as it was approved; the game draws this one)
            entry["legs"]["file"] = "%s_legs_clean.png" % body
            Image.fromarray(clean).save(os.path.join(HAND, entry["legs"]["file"]))
        for kind in KINDS:
            w, h = s.cell_size(body, kind)
            bx, by = s.box(kind)
            up = np.zeros((3 * h, COLS * w, 4), np.uint8)
            up_over = np.zeros_like(up)
            ats, backs, offs = [], [], []
            any_over = False
            for row in range(3):
                feet = s.feet(body, kind, row)
                # the legs stand where this kind's own walk stands: its boots' lowest row and its hips' middle
                lows, mids = [], []
                for step in range(STEPS):
                    a, _, _ = s.whole(body, kind, WALK + row, step)
                    belt = belt_top(a, feet)
                    if belt is None:
                        continue
                    legs, _ = legs_of(a, belt, feet)
                    if not legs.any():
                        continue
                    lows.append(int(np.nonzero(legs.any(1))[0].max()))
                    xs = np.nonzero(legs[belt + 4:belt + 9].any(0))[0]
                    hl = np.nonzero((sheet[row * BASE:(row + 1) * BASE, step * BASE:(step + 1) * BASE, 3] > 0)[at[row][step][1] + 4:at[row][step][1] + 9].any(0))[0]
                    if len(xs) and len(hl):
                        mids.append((xs.min() + xs.max()) / 2.0 - (hl.min() + hl.max()) / 2.0)
                off = [int(round(float(np.median(mids)))) if mids else bx, (max(lows) if lows else feet[1]) - ground[row]]
                offs.append(off)
                stand, _, _ = s.whole(body, kind, row, 0)
                stand_belt = belt_top(stand, feet)
                line, back = [], []
                for c in range(COLS):
                    a, u, o = s.whole(body, kind, row, FIRST + c)
                    belt = belt_top(a, feet)
                    if belt is None:
                        belt = stand_belt
                        report.append("%s %s %s col %d: belt not seen, the standing one used" % (body, kind, ROWS[row], FIRST + c))
                    legs, _ = legs_of(a, belt, feet)
                    line.append(waist(legs, belt))
                    over_legs = legs & (o[..., 3] > 0)
                    back.append(1 if over_legs.sum() >= 12 else 0)
                    any_over = any_over or bool(over_legs.any())
                    u[legs] = 0
                    o[legs] = 0
                    up[row * h:(row + 1) * h, c * w:(c + 1) * w] = u
                    up_over[row * h:(row + 1) * h, c * w:(c + 1) * w] = o
                ats.append(line)
                backs.append(back)
            Image.fromarray(up).save(os.path.join(HAND, "%s_%s_up.png" % (body, kind)))
            over_path = os.path.join(HAND, "%s_%s_up_over.png" % (body, kind))
            if any_over:
                Image.fromarray(up_over).save(over_path)
            elif os.path.exists(over_path):
                report.append("stale: " + over_path)
            entry[kind] = {"off": offs, "at": ats, "back": backs, "over": any_over}
        book["bodies"][body] = entry
    with open(os.path.join(HAND, "stride.json"), "w") as f:
        json.dump(book, f, separators=(",", ":"))
        f.write("\n")
    for line in report:
        print(line)
    if preview:
        show(s, book, preview)
    return book


def joined(s, book, body, kind, row, c, step):
    """One frame as the game lays it (the body alone): the legs, then the top half moved onto them."""
    w, h = s.cell_size(body, kind)
    e = book["bodies"][body]
    k = e[kind]
    legs = np.array(Image.open(os.path.join(HAND, e["legs"]["file"])).convert("RGBA"))[row * BASE:(row + 1) * BASE, step * BASE:(step + 1) * BASE]
    out = Image.new("RGBA", (w + 16, h + 16))
    off = k["off"][row]
    out.alpha_composite(Image.fromarray(legs), (8 + off[0], 8 + off[1]))
    la = e["legs"]["at"][row][step]
    ta = k["at"][row][c]
    shift = (la[0] + off[0] - ta[0], la[1] + off[1] - ta[1])
    for name in ["up", "up_over" if k["over"] else None]:
        if name is None:
            top = s.cell(body, kind, "over", row, FIRST + c)
        else:
            top = np.array(Image.open(os.path.join(HAND, "%s_%s_%s.png" % (body, kind, name))).convert("RGBA"))[row * h:(row + 1) * h, c * w:(c + 1) * w]
        out.alpha_composite(Image.fromarray(top), (8 + shift[0], 8 + shift[1]))
    return out.crop((8, 8, 8 + w, 8 + h)), shift


def show(s, book, folder):
    os.makedirs(folder, exist_ok=True)
    for body in BODIES:
        for kind in KINDS:
            w, h = s.cell_size(body, kind)
            Z = 2
            cw, chh = 80, 76
            page = Image.new("RGB", (COLS * cw * Z, 6 * chh * Z), (70, 90, 70))
            for row in range(3):
                fx, fy = s.feet(body, kind, row)
                for c in range(COLS):
                    a, _, _ = s.whole(body, kind, row, FIRST + c)
                    j, _ = joined(s, book, body, kind, row, c, (c * 2 + 1) % STEPS)
                    for n, pic in enumerate([Image.fromarray(a), j]):
                        crop = pic.crop((fx - cw // 2, fy - chh + 8, fx + cw // 2, fy + 8)).resize((cw * Z, chh * Z), Image.NEAREST)
                        page.paste(crop, (c * cw * Z, (row * 2 + n) * chh * Z), crop)
            page.save(os.path.join(folder, "%s_%s.png" % (body, kind)))


if __name__ == "__main__":
    folder = ""
    if "--preview" in sys.argv:
        folder = sys.argv[sys.argv.index("--preview") + 1]
    made = bake(folder)
    for body in BODIES:
        for kind in KINDS:
            k = made["bodies"][body][kind]
            print(body, kind, "off", k["off"], "over", k["over"], "back", sum(sum(r) for r in k["back"]))
