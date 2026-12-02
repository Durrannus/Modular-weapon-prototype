#!/usr/bin/env python3
"""Version 97's stand-in pictures (not part of the game; run from the repo's root: python3 tools/standins_v97/bake.py).

Claude's, until the Art builder draws them. Each one is made from art that is in the game already:
  - the bronze bar and the bronze pickaxe and axe: the copper ones with the copper's own colours swapped one for one
    for a yellower bronze (the handles' colours are left as they are);
  - the chest you carry: the land's shut chest (art/loot/loot.png, frame 0) in the middle of a 24 by 24 icon;
  - Pip's bronze blueprint: a small rolled sheet in the game's ink and the bronze, drawn here pixel by pixel.
Writes art/items/standins.png and .json (the bronze bar's bag and ground pictures: ItemArt's last book),
art/items/chest_icon.png, art/items/blueprint_bronze_icon.png, and art/tools/tools_bronze.png and .json.
"""
import json
from PIL import Image

# The copper's colours (art/loot/loot.png's copper bar, art/tools/tools_metal.png's copper tools) and the bronze's.
BRONZE = {
    (0xff, 0xf0, 0xb4): (0xfb, 0xf3, 0xc4),
    (0xf0, 0xc0, 0x70): (0xe6, 0xcf, 0x7a),
    (0xcf, 0x8a, 0x48): (0xc2, 0xa0, 0x50),
    (0xa0, 0x5a, 0x34): (0x8f, 0x7a, 0x3a),
    (0x6a, 0x34, 0x30): (0x5a, 0x4a, 0x2c),
}
INK = (0x19, 0x14, 0x2a, 255)


def recolour(img):
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a and (r, g, b) in BRONZE:
                px[x, y] = BRONZE[(r, g, b)] + (a,)
    return out


def main():
    loot = Image.open("art/loot/loot.png").convert("RGBA")
    book = json.load(open("art/loot/loot.json"))["sprites"]

    # The bronze bar: its 16 by 16 bag picture and its two-frame ground picture, on a small sheet of its own.
    sheet = Image.new("RGBA", (42, 18), (0, 0, 0, 0))
    bx, by, bw, bh = book["item_copper_bar"]["box"]
    sheet.paste(recolour(loot.crop((bx, by, bx + bw, by + bh))), (1, 1))
    dx, dy, dw, dh = book["drop_copper_bar"]["box"]
    sheet.paste(recolour(loot.crop((dx, dy, dx + dw, dy + dh))), (18, 1))
    sheet.save("art/items/standins.png")
    json.dump({"note": "Claude's stand-ins (version 97, tools/standins_v97/bake.py) until the Art builder draws them.",
        "sprites": {
            "item_bronze_bar": {"box": [1, 1, 16, 16], "size": [16, 16], "note": "A bronze bar: the copper bar in bronze."},
            "drop_bronze_bar": {"box": [18, 1, 24, 12], "frames": 2, "frame": [12, 12], "foot": [6, 12], "note": "Frame 1 has the copper bar's glint."},
        }}, open("art/items/standins.json", "w"), indent=1)

    # The chest you carry: the shut chest in the middle of a 24 by 24 icon.
    cx, cy = book["chest"]["box"][:2]
    fw, fh = book["chest"]["frame"]
    icon = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    icon.paste(loot.crop((cx, cy, cx + fw, cy + fh)), ((24 - fw) // 2, (24 - fh) // 2))
    icon.save("art/items/chest_icon.png")

    # Pip's bronze blueprint: a sheet rolled at both ends, with a pick drawn on it in bronze.
    bp = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    p = bp.load()
    paper, shade, line, roll = (0xe8, 0xe4, 0xbc, 255), (0xc8, 0xc0, 0x96, 255), (0x8f, 0x7a, 0x3a, 255), (0xb0, 0xa6, 0x7c, 255)
    for y in range(5, 19):
        for x in range(3, 21):
            p[x, y] = paper if y < 17 else shade
    for y in range(4, 20):
        p[2, y] = INK
        p[21, y] = INK
        for x in (3, 4):
            p[x, y] = roll
        for x in (19, 20):
            p[x, y] = roll
    for x in range(2, 22):
        p[x, 4] = INK
        p[x, 19] = INK
    for y in range(5, 19):
        p[5, y] = INK
        p[18, y] = INK
    # (the pick: a head across, a haft down)
    for x in range(8, 16):
        p[x, 8] = line
    p[7, 9] = line
    p[16, 9] = line
    for y in range(9, 16):
        p[12, y] = line
    for x in (7, 8):
        p[x, 15] = line
    for x in (15, 16):
        p[x, 13] = line
    bp.save("art/items/blueprint_bronze_icon.png")

    # The bronze pickaxe and axe: the copper ones' pictures, recoloured, at the same places on a sheet of their own.
    metal = Image.open("art/tools/tools_metal.png").convert("RGBA")
    mbook = json.load(open("art/tools/tools_metal.json"))["sprites"]
    copper = {k: v for k, v in mbook.items() if "_copper_" in k}
    left = min(v["box"][0] for v in copper.values()) - 1
    right = max(v["box"][0] + v["box"][2] for v in copper.values()) + 1
    tall = max(v["box"][1] + v["box"][3] for v in copper.values()) + 1
    tools = Image.new("RGBA", (right - left, tall), (0, 0, 0, 0))
    out = {}
    for name, info in copper.items():
        x, y, w, h = info["box"]
        tools.paste(recolour(metal.crop((x, y, x + w, y + h))), (x - left, y))
        new = dict(info)
        new["box"] = [x - left, y, w, h]
        out[name.replace("_copper_", "_bronze_")] = new
    tools.save("art/tools/tools_bronze.png")
    json.dump({"note": "Claude's stand-ins (version 97, tools/standins_v97/bake.py): the copper tools in bronze, until the Art builder draws bronze ones.",
        "sprites": out}, open("art/tools/tools_bronze.json", "w"), indent=1)
    print("baked: art/items/standins.png, chest_icon.png, blueprint_bronze_icon.png, art/tools/tools_bronze.png")


if __name__ == "__main__":
    main()
