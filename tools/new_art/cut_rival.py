"""The goblin who has somebody's Memory (scripts/highlands/memory_rival.gd): the Goblin Warrior's own frames with every red
cloth and a sash across the chest in that player's colour (Art.PLAYER_COLORS), and once undyed (4), for one who is not playing. A STAND-IN, 31 December 2026.

    python3 tools/new_art/cut_rival.py

Writes art/foes/new/goblin_sash_<player>.png (a strip in each line) and art/foes/rival.json.
"""
import colorsys
import json
import os

from PIL import Image

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art")
COLS = ["#f06a40", "#78c0cc", "#86d4a4", "#a878d0", "#b4a88c"]
INK = (25, 20, 42, 255)
# How far over the loincloth's top the sash ends, and how far to the side, by view: over the shoulder away from the spear.
RISE = {"side": 9, "front": 13, "back": 12}
LEAN = {"side": -3, "front": 6, "back": -6}
WIDE = 2


def shades(hexed):
    r, g, b = (int(hexed[i:i + 2], 16) for i in (1, 3, 5))
    out = []
    for share in (0.42, 0.66, 0.86, 1.0):
        out.append((round(r * share), round(g * share), round(b * share), 255))
    return out


def red(p):
    if p[3] < 128:
        return False
    h, s, v = colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)
    return (h < 0.045 or h > 0.93) and s > 0.45 and v > 0.25


def skin(p):
    if p[3] < 128:
        return False
    h, s, v = colorsys.rgb_to_hsv(p[0] / 255, p[1] / 255, p[2] / 255)
    return 0.13 < h < 0.42 and s > 0.15 and v > 0.2


def dress(cell, cols, view, flat):
    px = cell.load()
    w, h = cell.size
    cloth = [(x, y) for y in range(h) for x in range(w) if red(px[x, y])]
    for x, y in cloth:
        v = max(px[x, y][:3]) / 255
        px[x, y] = cols[0 if v < 0.38 else 1 if v < 0.5 else 2 if v < 0.65 else 3]
    if flat:
        return
    # The loincloth: the most of the cloth in one row of five, below the middle of the body.
    box = cell.getbbox()
    body = [(x, y) for x, y in cloth if y > box[1] + (box[3] - box[1]) * 0.5]
    if len(body) < 6:
        return
    top = min(y for _, y in body)
    hip = sorted(x for x, y in body if y < top + 7)
    x0 = hip[len(hip) // 2]
    lean = LEAN[view]
    rise = RISE[view]
    for k in range(rise + 1):
        y = top - k
        mid = x0 - lean * 0.5 + lean * 1.5 * k / rise
        for d in range(-WIDE - 1, WIDE + 2):
            x = round(mid) + d
            if 0 <= x < w and 0 <= y < h and (skin(px[x, y]) or (px[x, y][3] > 128 and max(px[x, y][:3]) > 40 and abs(d) <= WIDE and px[x, y] not in cols and k < rise - 2 and not pale(px[x, y]))):
                px[x, y] = INK if abs(d) == WIDE + 1 else cols[3 if d < 0 else 2 if d < WIDE else 1]


def pale(p):
    return min(p[:3]) > 120


def main():
    book = json.load(open(os.path.join(ART, "foes/enemies.json")))["enemies"]["goblin"]
    w, h = book["frame"]
    names = list(book["strips"])
    most = max(book["strips"][n]["frames"] for n in names)
    out = {}
    for i, col in enumerate(COLS):
        cols = shades(col)
        sheet = Image.new("RGBA", (most * w, len(names) * h))
        strips = {}
        for row, n in enumerate(names):
            s = book["strips"][n]
            src = Image.open(os.path.join(ART, s["file"])).convert("RGBA")
            view = "front" if n.endswith("_front") else "back" if n.endswith("_back") else "side"
            for f in range(s["frames"]):
                cell = src.crop((f * w, 0, f * w + w, h))
                dress(cell, cols, view, n.startswith("death") and f >= s["frames"] // 2)
                sheet.paste(cell, (f * w, row * h))
            strips[n] = {k: v for k, v in s.items() if k not in ("file", "box")} | {"file": "foes/new/goblin_sash_%d.png" % i, "row": row}
        sheet.save(os.path.join(ART, "foes/new/goblin_sash_%d.png" % i), optimize=True)
        out["sash_%d" % i] = {k: v for k, v in book.items() if k not in ("strips", "note")} | {
            "drawn_big": True, "note": "Stand-in, 31 Dec 2026 (tools/new_art/cut_rival.py): the Goblin Warrior in %s." % ("player %d's colour" % (i + 1) if i < 4 else "undyed cloth"), "strips": strips}
    json.dump({"note": "The goblin who has somebody's Memory (memory_rival.gd). Baked by tools/new_art/cut_rival.py.", "enemies": out},
              open(os.path.join(ART, "foes/rival.json"), "w"), indent=1)


main()
