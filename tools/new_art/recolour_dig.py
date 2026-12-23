#!/usr/bin/env python3
"""The cracks and the breaking rock in the painted rock's own colours (version 142).

The break's pictures (art/dig_fx/dig_fx.png) are from the look before the painted one: green-grey stones, and dust
drawn as a checked patch, which stood out on the new ground for a moment each time a tile broke. This writes the same
pictures, frame for frame, as art/dig_fx/dig_fx_painted.png: rock in the painted wall's greys, a tin or copper block's
break wholly in its ore (the blocks are too, tools/new_art/full_ore.py), and no checked dust. A STAND-IN, Claude's.

    python3 tools/new_art/recolour_dig.py
"""
import json
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parents[2] / "art" / "dig_fx"
OLD = [(25, 20, 42), (52, 72, 86), (68, 98, 100), (95, 128, 114), (139, 166, 136)]      # the old rock, dark to light
METAL = [(108, 122, 124), (168, 174, 152), (220, 214, 176), (160, 90, 52), (207, 138, 72), (240, 192, 112)]
NEW = {
    "rock": [(24, 25, 30), (50, 53, 58), (70, 73, 78), (95, 100, 108), (137, 146, 146)],
    "tin": [(40, 38, 34), (94, 90, 72), (133, 128, 98), (168, 152, 124), (198, 198, 192)],
    "copper": [(46, 28, 28), (86, 50, 48), (118, 69, 60), (134, 78, 61), (190, 131, 102)],
}
PALE = {"tin": [(133, 128, 98), (198, 198, 192), (220, 214, 200)], "copper": [(118, 69, 60), (190, 131, 102), (222, 164, 130)]}


def main():
    book = json.loads((HERE / "dig_fx.json").read_text())["sprites"]
    sheet = Image.open(HERE / "dig_fx.png").convert("RGBA")
    out = sheet.copy()
    a, b = sheet.load(), out.load()
    for name, info in book.items():
        kind = next((k for k in NEW if name.startswith((f"burst_{k}", f"crack_{k}"))), None)
        if kind is None:
            continue
        x0, y0, w, h = info["box"]
        inside = lambda x, y: x0 <= x < x0 + w and y0 <= y < y0 + h and a[x, y][3] > 0
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                p = a[x, y]
                if p[3] == 0:
                    continue
                if name.startswith("burst"):
                    sides = sum(inside(x + i, y + j) for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                    corners = sum(inside(x + i, y + j) for i, j in ((1, 1), (-1, 1), (1, -1), (-1, -1)))
                    if sides == 0 and corners >= 2:
                        b[x, y] = (0, 0, 0, 0)          # (a checked patch of dust)
                        continue
                if p[:3] in OLD:
                    b[x, y] = NEW[kind][OLD.index(p[:3])] + (p[3],)
                elif p[:3] in METAL and kind in PALE:
                    b[x, y] = PALE[kind][METAL.index(p[:3]) % 3] + (p[3],)
    out.save(HERE / "dig_fx_painted.png")
    lumps()


def lumps():
    """What is won, the same way: the lumps of stone and ore (on the ground and in the bag), cut from art/tools/tools.png
    into art/tools/lumps.png and lumps.json."""
    tools = HERE.parent / "tools"
    book = json.loads((tools / "tools.json").read_text())["sprites"]
    sheet = Image.open(tools / "tools.png").convert("RGBA")
    names = [f"{a}_{b}" for b in ("stone", "tin_ore", "copper_ore") for a in ("item", "drop")]
    out = Image.new("RGBA", (sum(book[n]["box"][2] + 1 for n in names), 17), (0, 0, 0, 0))
    said, at = {}, 0
    pale = {"rock": (166, 174, 172), "tin": (220, 214, 200), "copper": (222, 164, 130)}
    for n in names:
        kind = "rock" if "stone" in n else n.split("_")[1]
        x0, y0, w, h = book[n]["box"]
        for y in range(h):
            for x in range(w):
                p = sheet.getpixel((x0 + x, y0 + y))
                if p[3] == 0:
                    continue
                c = p[:3]
                if c in OLD:
                    c = NEW[kind][OLD.index(c)]
                elif c == (43, 50, 71):
                    c = NEW[kind][1]
                elif c == (194, 200, 160):
                    c = pale[kind]
                elif c in METAL and kind in PALE:
                    c = PALE[kind][METAL.index(c) % 3]
                out.putpixel((at + x, y), c + (p[3],))
        said[n] = dict(book[n], box=[at, 0, w, h])
        at += w + 1
    out.save(tools / "lumps.png")
    note = "Lumps of stone and ore in the painted rock's own colours (tools/new_art/recolour_dig.py, version 142). A stand-in."
    (tools / "lumps.json").write_text(json.dumps({"note": note, "sprites": said}, indent=1))


if __name__ == "__main__":
    main()
