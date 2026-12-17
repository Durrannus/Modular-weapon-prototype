#!/usr/bin/env python3
"""Batch 4's picture checks (Darren, 17 December 2026: "Get the bot to look for visual errors also like when mining,
does it look right etc"). Reads the windowed bot run (play.gd -- look, in a window) and writes beside it:

  sheets/<film>.png   a contact sheet of each filmed action, its frames numbered, for Claude to look at
  look.json           what the automatic checks found: flashes (one frame unlike both its neighbours), blank frames,
                      pictures mostly black or too dark, old-look pictures on the screen, a felled pine's old picture

    python3 tests/bot/look_check.py /tmp/bot/pictures
"""
import glob
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

COLS = 8
CELL = 1.0          # each frame at half size on the sheet (the frames are cut from a 1280 x 720 window)

# Picture files of the look before PixelLab (kept here so the census can say which on-screen pictures are still old).
# A path is "old" if it starts with one of these and is not under a NEW one.
OLD = ["res://art/highlands/", "res://art/dig_fx/", "res://art/cave/", "res://art/folk/", "res://art/smoke/",
       "res://art/foes/wildlife.png", "res://art/foes/moor", "res://art/foes/hounds.png", "res://art/loot/chest.png",
       "res://art/scrapyard/scrapyard", "res://art/tools/"]
NEW = ["res://art/highlands/painted/", "res://art/highlands/objects", "res://art/scrapyard/new/", "res://art/foes/new/",
       "res://art/foes/painted_wild"]
KNOWN = {
    "res://art/dig_fx/dig_fx.png": "the old pine's shake and fall frames (logged bug: chopping a painted pine shows the old pine)",
    "res://art/folk/folk.png": "Pip and his cage, old code art (new art drawn, waiting for Darren's picks)",
    "res://art/cave/smith_idle.png": "the smith, old art (new art drawn, Darren picked number 12)",
}


def grey(im, k=4):
    a = np.asarray(im.convert("L"), dtype=np.int16)
    return a[::k, ::k]


def film(dirp, out_dir):
    frames = sorted(glob.glob(os.path.join(dirp, "*.png")))
    if not frames:
        return None
    ims = [Image.open(f).convert("RGB") for f in frames]
    w, h = ims[0].size
    k = min(CELL, 240.0 / w)
    cw, ch = int(w * k), int(h * k)
    rows = (len(ims) + COLS - 1) // COLS
    sheet = Image.new("RGB", (cw * COLS, (ch + 14) * rows), (25, 20, 42))
    d = ImageDraw.Draw(sheet)
    for i, im in enumerate(ims):
        x, y = (i % COLS) * cw, (i // COLS) * (ch + 14)
        sheet.paste(im.resize((cw, ch), Image.NEAREST), (x, y + 14))
        d.text((x + 3, y + 1), str(i), fill=(255, 200, 80))
    name = os.path.basename(dirp.rstrip("/"))
    os.makedirs(out_dir, exist_ok=True)
    sheet_path = os.path.join(out_dir, name + ".png")
    sheet.save(sheet_path)
    # Flashes: a frame unlike the frame before AND the frame after, while those two are alike.
    g = [grey(im) for im in ims]
    diff = [float(np.abs(g[i + 1] - g[i]).mean()) for i in range(len(g) - 1)]
    flashes, blanks = [], []
    if len(diff) > 2:
        med = float(np.median(diff))
        t = max(6.0, med * 3.0)
        for i in range(1, len(g) - 1):
            a, b = diff[i - 1], diff[i]
            if a > t and b > t:
                across = float(np.abs(g[i + 1] - g[i - 1]).mean())
                if across < 0.35 * min(a, b):
                    flashes.append({"frame": i, "jump": round(min(a, b), 1), "across": round(across, 1)})
    for i, a in enumerate(g):
        if a.std() < 3.0 or (a < 8).mean() > 0.85:
            blanks.append(i)
    return {"name": name, "sheet": sheet_path, "frames": len(ims), "flashes": flashes, "blank": blanks}


def still(path):
    im = Image.open(path).convert("RGB")
    a = np.asarray(im, dtype=np.int16)
    black = float((a.sum(axis=2) < 24).mean())
    bright = float(a.mean())
    probs = []
    if black > 0.35:
        probs.append("%d%% of the picture is black" % round(black * 100))
    if bright < 35 and not os.path.basename(path).startswith("menu_"):     # (a menu dims the game behind it)
        probs.append("very dark (average brightness %d of 255)" % bright)
    if a.std() < 4:
        probs.append("the picture is one flat colour")
    return {"picture": os.path.basename(path), "black": round(black, 3), "bright": round(bright, 1), "problems": probs}


def main():
    run = sys.argv[1].rstrip("/")
    rep = json.load(open(os.path.join(run, "report.json")))
    look = rep.get("look", {})
    out = {"films": [], "stills": [], "census": [], "blank_sprites": [], "problems": []}
    titles = {f["name"]: f for f in look.get("films", [])}
    for d in sorted(glob.glob(os.path.join(run, "film", "*"))):
        r = film(d, os.path.join(run, "sheets"))
        if r is None:
            continue
        r["title"] = titles.get(r["name"], {}).get("title", r["name"])
        r["every"] = titles.get(r["name"], {}).get("every", 1)
        out["films"].append(r)
        for f in r["flashes"]:
            out["problems"].append("\"%s\": frame %d looks unlike the frames either side of it (a one-frame flash?)" % (r["title"], f["frame"]))
        if r["blank"]:
            out["problems"].append("\"%s\": %d blank frame(s) (%s)" % (r["title"], len(r["blank"]), ", ".join(map(str, r["blank"][:8]))))
    for p in sorted(glob.glob(os.path.join(run, "*.png"))):
        s = still(p)
        out["stills"].append(s)
        for pr in s["problems"]:
            out["problems"].append("picture %s: %s" % (s["picture"], pr))
    for path, c in sorted(look.get("census", {}).items(), key=lambda kv: -kv[1]["n"]):
        old = any(path.startswith(o) for o in OLD) and not any(path.startswith(n) for n in NEW)
        out["census"].append({"path": path, "n": c["n"], "steps": c["steps"], "old": old, "known": KNOWN.get(path, "")})
    fell = [c for c in out["census"] if c["path"] == "res://art/dig_fx/dig_fx.png" and any("Fell" in s for s in c["steps"])]
    if fell:
        out["problems"].append("felling a pine: the old pine's shake/fall picture (art/dig_fx/dig_fx.png) was on the screen (the logged bug, seen again)")
    for k, c in sorted(look.get("blank", {}).items(), key=lambda kv: -kv[1]["n"]):
        out["blank_sprites"].append({"node": k, "n": c["n"], "steps": c["steps"]})
    json.dump(out, open(os.path.join(run, "look.json"), "w"), indent=1)
    print("look checks: %d sheets, %d pictures, %d problems, %d picture files on screen (%d old)" % (
        len(out["films"]), len(out["stills"]), len(out["problems"]), len(out["census"]), sum(1 for c in out["census"] if c["old"])))
    for p in out["problems"]:
        print("  " + p)


if __name__ == "__main__":
    main()
