#!/usr/bin/env python3
"""The carved stones where the ways part (version 168): an approved standing stone ("stone_a") with the map's own symbols cut
into its face, dressed flat for them: STAND-INS, to be redone as proper art (Darren, 27 December 2026: "The carvings will need
redone later but decent for now. Don't have arrows on them just the symbol"). No arrow, pointer or way mark is ever cut.

One picture for each symbol and for each two that can share a stone (world_gen.gd `CARVED`, the upper first), and its snowy
one: the approved snowy stone, the same symbols cut. The approved stones on the painted objects' sheet are only read, and a
carved stone is as big as they are and stands on the same foot. The symbols are the ones on the map (art/ui/map/icons.png);
the cave's is drawn here, its mouth left clear (the map's fire in it reads as an arrow head).

Writes art/highlands/painted/signstones.png and signstones.json {name: [x, y, w, h]}. After cut_world.py, from the repo's
top; then tools/shrink_png.py and Godot's --import.
    python3 tools/new_art/make_signstones.py [--preview DIR]
"""
import itertools, json, os, random, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PAINTED = os.path.join(ROOT, "art", "highlands", "painted")
CARVED = ["quarry", "watchpost", "roost", "den", "cairns", "gorge", "fault", "scrapyard"]
FACE = (15, 18, 41, 64)                                  # the part of the stone's face that is dressed: x0, y0, x1, y1
MIDDLE = 28                                              # the column the symbols stand on
TONES = [(116, 128, 136), (108, 120, 128), (122, 134, 141), (101, 112, 121)]
BIG = 2                                                  # stone pixels to one of the map's
GAP = 5
A_ROW = 12
CAVE = ["...####...", ".########.", "####..####", "###....###", "##......##", "##......##", "##......##"]


def symbols():
    """{place: {(x, y)}}: the dark pixels of each map icon's middle, from its own corner."""
    book = json.load(open(os.path.join(ROOT, "art", "ui", "map", "icons.json")))
    sheet = Image.open(os.path.join(ROOT, "art", "ui", "map", "icons.png")).convert("RGBA")
    out = {"cave": {(x, y) for y, row in enumerate(CAVE) for x, c in enumerate(row) if c == "#"}}
    for k, name in enumerate(book["order"]):
        if name not in CARVED:
            continue
        cell = sheet.crop((k * 16, 0, k * 16 + 16, 16)).load()
        dark = {(x, y) for y in range(4, 13) for x in range(3, 14) if cell[x, y][3] and sum(cell[x, y][:3]) < 430}
        x0, y0 = min(x for x, _ in dark), min(y for _, y in dark)
        out[name] = {(x - x0, y - y0) for x, y in dark}
    return out


def dressed(rock):
    """The face made flat where the symbols go, in the stone's own mid greys, ragged at its edge."""
    dice = random.Random(3)
    out = rock.copy()
    p = out.load()
    x0, y0, x1, y1 = FACE
    for y in range(y0, y1):
        for x in range(x0, x1):
            edge = min(x - x0, x1 - 1 - x, y - y0, y1 - 1 - y)
            if p[x, y][3] < 255 or (edge < 2 and dice.random() < 0.5 - 0.2 * edge):
                continue
            k = ((x // 3) * 7 + (y // 2) * 13 + (x + y) // 5) % 11
            tone = TONES[1] if k in (0, 5) else TONES[2] if k == 8 else TONES[0]
            if x > x1 - 5:
                tone = TONES[3] if (x + y) % 2 else TONES[1]
            p[x, y] = tone + (255,)
    return out


def carved(rock, marks):
    """The symbols cut into the stone, one under the other: a dark cut, darkest where its upper left edge shades it, with a
    lit lower right edge."""
    im = rock.copy()
    p = im.load()
    old = rock.load()
    high = [(max(y for _, y in m) + 1) * BIG for m in marks]
    top = (FACE[1] + FACE[3]) // 2 - (sum(high) + GAP * (len(marks) - 1)) // 2 - (0 if len(marks) > 1 else 4)
    for m, h in zip(marks, high):
        left = MIDDLE - (max(x for x, _ in m) + 1) * BIG // 2
        cut = {(left + x * BIG + i, top + y * BIG + j) for x, y in m for i in range(BIG) for j in range(BIG)}

        def tone(x, y, share, add=0):
            if 0 <= x < im.width and 0 <= y < im.height and old[x, y][3] == 255:
                p[x, y] = tuple(min(255, int(c * share) + add) for c in old[x, y][:3]) + (255,)

        for x, y in cut:
            for dx, dy in ((1, 0), (0, 1), (1, 1)):
                if (x + dx, y + dy) not in cut:
                    tone(x + dx, y + dy, 1.18, 14)
        for x, y in cut:
            tone(x, y, 0.30 if (x - 1, y) not in cut or (x, y - 1) not in cut else 0.46)
        top += h + GAP
    return im


def main():
    objects = json.load(open(os.path.join(PAINTED, "painted.json")))["objects"]
    sheet = Image.open(os.path.join(PAINTED, "objects.png")).convert("RGBA")

    def piece(n):
        x, y, w, h = objects[n]["rect"]
        return sheet.crop((x, y, x + w, y + h))

    bare, snowy = piece("stone_a"), piece("stone_a_snow")
    assert bare.size == snowy.size
    face = dressed(bare)
    marks = symbols()
    names = [("cave",)] + [(n,) for n in CARVED] + list(itertools.combinations(CARVED, 2))
    w, h = bare.width + 1, bare.height + 1
    out = Image.new("RGBA", (w * A_ROW, h * ((2 * len(names) + A_ROW - 1) // A_ROW)), (0, 0, 0, 0))
    book = {}
    k = 0
    for snow in ("", "_snow"):
        for on in names:
            im = carved(face, [marks[n] for n in on])
            if snow:                                     # the snow that lies on the stone lies on this one, but not in the cut
                a, b, p, f = bare.load(), snowy.load(), im.load(), face.load()
                for y in range(h - 1):
                    for x in range(w - 1):
                        if a[x, y] != b[x, y] and p[x, y] == f[x, y]:
                            p[x, y] = b[x, y]
            at = (k % A_ROW * w, k // A_ROW * h)
            out.paste(im, at)
            book["signstone_" + "_".join(on) + snow] = [at[0], at[1], im.width, im.height]
            k += 1
    out.save(os.path.join(PAINTED, "signstones.png"))
    json.dump(book, open(os.path.join(PAINTED, "signstones.json"), "w"), indent=1)
    if "--preview" in sys.argv:
        ground = Image.new("RGBA", out.size, (96, 112, 60, 255))
        ground.alpha_composite(out)
        ground.resize((out.width * 2, out.height * 2), Image.NEAREST).convert("RGB").save(os.path.join(sys.argv[sys.argv.index("--preview") + 1], "signstones.png"))
    print("wrote", len(book), "stones, sheet", out.size)


if __name__ == "__main__":
    main()
