#!/usr/bin/env python3
"""The Delver's STAND-IN picture (Claude's, 24 December 2026; PixelLab is back on 3 January 2027): the Field Anvil, on
the Bible's "needs proper art" list. It is the approved anvil (art/highlands/painted/objects.png, which is only read)
made smaller: each new pixel is the colour that covers most of the ones it stands for, so its outline stays.

Writes art/build/field_anvil.png (30 x 32) and art/items/field_anvil_icon.png (24 x 24). Run it from the repo's top, then Godot's
--import.   python3 tools/new_art/make_delver.py
"""
import json, os
from collections import Counter
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
ART = os.path.join(ROOT, "art")


def shrunk(im, w, h):
    out = Image.new("RGBA", (w, h))
    for y in range(h):
        for x in range(w):
            box = [(a, b) for b in range(y * im.height // h, max((y + 1) * im.height // h, y * im.height // h + 1))
                   for a in range(x * im.width // w, max((x + 1) * im.width // w, x * im.width // w + 1))]
            seen = Counter(p for p in (im.getpixel(q) for q in box) if p[3] > 127)
            if sum(seen.values()) * 2 >= len(box):
                out.putpixel((x, y), seen.most_common(1)[0][0])
    return out


book = json.load(open(os.path.join(ART, "highlands", "painted", "painted.json")))["objects"]["anvil"]["rect"]
sheet = Image.open(os.path.join(ART, "highlands", "painted", "objects.png")).convert("RGBA")
anvil = sheet.crop((book[0], book[1], book[0] + book[2], book[1] + book[3]))
shrunk(anvil, 30, 32).save(os.path.join(ART, "build", "field_anvil.png"))
icon = Image.new("RGBA", (24, 24))
icon.alpha_composite(shrunk(anvil, 21, 23), (2, 1))
icon.save(os.path.join(ART, "items", "field_anvil_icon.png"))
