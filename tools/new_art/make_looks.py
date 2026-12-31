#!/usr/bin/env python3
"""How a character looks (23 December): packs the art thread's hand-off into what scripts/look.gd reads.

    python3 tools/new_art/make_looks.py [--from /mnt/project-files/art/player-looks-v1] [--only _keg]

--only <words>: just the sheets with those words in their name are packed afresh; every other sheet's list stays as it is
(the keg's own sheets, 30 December: their hand-off's lists for the bow are not the ones the game has).
--given: just the sheets that are in the hand-off's regions.zip are packed afresh (31 December, for the grip's mended cells).
--like bronze iron: nothing is read but the game's own art: a tool of a new metal, drawn as the old one in other colours, gets
the old one's lists, its own colours in them (31 December; run it again after a run without it).

In (read only; every sheet has the name it has under art/, e.g. body/man_walk_down.png, or its own name alone):
    regions.zip     looks.json, and for each sheet a grey picture of the same size: a pixel's number is the piece it is
                    (0 leave alone, 1 hair, 2 skin, 3 scarf, 4 shirt, 5 trousers, 6 boots; the belt goes with the trousers)
    cut_*.zip       a haircut: the same sheets with that hair on, in today's colours, and their regions
Out:
    art/body/look/looks.json              the pieces, their colours, the haircuts
    art/body/look/<body>.json, .bin       {"sheets": {sheet: {at, bytes, count, size, colours: [["#rrggbbaa", piece], ...]}}};
                                          at `at` in the .bin: `count` numbers (deflate), each how far on from
                                          the last place * 1024 + colour
    art/body/look/<body>_<cut>.json, .bin the same, for the pixels a haircut changes
The approved sheets are read and never written.
"""
import json, os, sys, zlib

sys.dont_write_bytecode = True

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from clean_carry import clean      # (the scrap of a hand by the hip, taken out of the game's own carry sheets)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = f"{ROOT}/art/body/look"
BODIES = ["man", "woman"]
ONLY = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else ""
GIVEN = []      # (--given: these sheets and no others)


def fresh(sheet):
    return ONLY in sheet and (not GIVEN or sheet in GIVEN)


def sheets(body):
    """Every sheet the game draws this body from (held/ is the old whole pictures, kept as they are)."""
    out = []
    for sub in ["", "grabbed/", "tools/", "hand/"]:
        for f in sorted(os.listdir(f"{ROOT}/art/body/{sub}")):
            if f.startswith(body + "_") and f.endswith(".png") and "_fx" not in f:
                out.append(f"body/{sub}{f}")
    out += [f"body/new_fist{f}.png" for f in ["", "_grip", "_draw", "_flat"]]      # (the loose hands)
    return [f for f in out if fresh(f)]


def rgba(path):
    return np.array(Image.open(path).convert("RGBA"))


def packed(name, entries):
    """entries: {sheet: (places, pixels RGBA, pieces, size)} -> <name>.json and <name>.bin."""
    blob, index = b"", {}
    if ONLY or GIVEN:
        had = json.load(open(f"{OUT}/{name}.json"))["sheets"]
        old = open(f"{OUT}/{name}.bin", "rb").read()
        for sheet, e in had.items():
            if not fresh(sheet):
                index[sheet] = dict(e, at=len(blob))
                blob += old[e["at"]:e["at"] + e["bytes"]]
    for sheet, (at, px, piece, size) in entries.items():
        if len(at) == 0:
            continue
        full = np.concatenate([px, piece[:, None].astype(np.uint8)], axis=1)
        colours, which = np.unique(full, axis=0, return_inverse=True)
        assert len(colours) <= 1024, f"{sheet}: {len(colours)} colours"
        step = np.diff(at, prepend=0)
        assert step.max() < 1 << 21, f"{sheet}: too big"
        data = zlib.compress((step.astype("<i4") * 1024 + which.reshape(-1).astype("<i4")).tobytes(), 9)
        index[sheet] = {"at": len(blob), "bytes": len(data), "count": int(len(at)), "size": list(size),
                        "colours": [["#%02x%02x%02x%02x" % tuple(int(v) for v in c[:4]), int(c[4])] for c in colours]}
        blob += data
    with open(f"{OUT}/{name}.json", "w") as f:
        json.dump({"sheets": index}, f, separators=(",", ":"))
    with open(f"{OUT}/{name}.bin", "wb") as f:
        f.write(blob)
    return len(blob)


def body_lists(body, region_of):
    """region_of(sheet) -> the grey picture (H x W), or None."""
    out = {}
    for sheet in sheets(body):
        r = region_of(sheet)
        if r is None:
            print("no regions for", sheet)
            continue
        px = rgba(f"{ROOT}/art/{sheet}")
        assert r.shape == px.shape[:2], f"{sheet}: regions {r.shape}, sheet {px.shape[:2]}"
        clean(sheet, px, r)
        at = np.flatnonzero((r > 0) & (px[..., 3] > 0))
        out[sheet] = (at, px.reshape(-1, 4)[at], r.reshape(-1)[at], (px.shape[1], px.shape[0]))
    return out


def cut_lists(body, region_of, sheet_of, own_region):
    """Only the pixels that are not as they are with today's hair, in colour or in the piece they belong to."""
    out = {}
    for sheet in sheets(body):
        now = sheet_of(sheet)
        if now is None:
            print("no", sheet, "for this haircut: today's hair stays there")
            continue
        was = rgba(f"{ROOT}/art/{sheet}")
        r, r0 = region_of(sheet), own_region(sheet)
        if r is not None and clean(sheet, now, r)[2]:
            print("not as expected, left as it is:", sheet)
        now[now[..., 3] == 0] = 0
        differs = np.any(now != np.where(was[..., 3:] == 0, 0, was), axis=2) | ((r != r0) & (now[..., 3] > 0))
        at = np.flatnonzero(differs)
        out[sheet] = (at, now.reshape(-1, 4)[at], np.where(now[..., 3] > 0, r, 0).reshape(-1)[at], (was.shape[1], was.shape[0]))
    return out


class Zip:
    """A hand-off's zip: its pictures by the sheet's name, however the folders in it are laid."""

    def __init__(self, path):
        import zipfile
        self.zip = zipfile.ZipFile(path)
        self.names = sorted({n for n in self.zip.namelist() if n.endswith(".png")})

    def find(self, sheet, under=""):
        tails = [sheet, sheet[len("body/"):]]
        if sheet.endswith("_clean.png"):      # (cut_stride.py's: the same sheet with loose pixels taken out)
            tails += [t.replace("_clean.png", ".png") for t in tails]
        for t in tails:
            got = [n for n in self.names if (n == t or n.endswith("/" + t)) and (under == "" or f"/{under}/" in "/" + n)]
            got = [n for n in got if under != "" or "/regions/" not in "/" + n or len(got) == 1]
            if got:
                return min(got, key=len)
        return None

    def picture(self, sheet, mode, under=""):
        n = self.find(sheet, under)
        if n is None:
            return None
        with self.zip.open(n) as f:
            return np.array(Image.open(f).convert(mode))

    def text(self, name):
        for n in self.zip.namelist():
            if os.path.basename(n) == name:
                return json.loads(self.zip.read(n))
        return {}


def like(old, new):
    """The lists of every tool of metal `new` from those of metal `old`: the same picture but for the tool's colours."""
    for f in sorted(os.listdir(OUT)):
        if not f.endswith(".bin"):
            continue
        name = f[:-4]
        index = json.load(open(f"{OUT}/{name}.json"))["sheets"]
        blob = open(f"{OUT}/{f}", "rb").read()
        end = max(e["at"] + e["bytes"] for s, e in index.items() if f"_{new}_" not in s)
        blob = blob[:end]
        for sheet in [s for s in index if s.startswith("body/tools/") and f"_{old}_" in s]:
            twin = sheet.replace(f"_{old}_", f"_{new}_")
            was, now = rgba(f"{ROOT}/art/{sheet}"), rgba(f"{ROOT}/art/{twin}")
            differs = np.any(was != now, axis=2)
            turned = {tuple(a): tuple(b) for a, b in zip(was[differs].tolist(), now[differs].tolist())}
            assert all(turned[tuple(a)] == tuple(b) for a, b in zip(was[differs].tolist(), now[differs].tolist())), twin
            assert not set(map(tuple, was[~differs].tolist())) & set(turned), twin
            e = index[sheet]
            colours = []
            for c, piece in e["colours"]:
                rgb = tuple(int(c[k:k + 2], 16) for k in (1, 3, 5, 7))
                colours.append(["#%02x%02x%02x%02x" % turned.get(rgb, rgb) if piece == 0 else c, piece])
            index.pop(twin, None)
            index[twin] = dict(e, at=len(blob), colours=colours)
            blob += blob[e["at"]:e["at"] + e["bytes"]]
            print(name, twin, sum(a != b for a, b in zip(colours, e["colours"])), "colours turned")
        json.dump({"sheets": index}, open(f"{OUT}/{name}.json", "w"), separators=(",", ":"))
        open(f"{OUT}/{f}", "wb").write(blob)


def main():
    if "--like" in sys.argv:
        return like(*sys.argv[sys.argv.index("--like") + 1:][:2])
    src = sys.argv[sys.argv.index("--from") + 1] if "--from" in sys.argv else "/mnt/project-files/art/player-looks-v1"
    os.makedirs(OUT, exist_ok=True)
    regions = Zip(f"{src}/regions.zip")
    book = regions.text("looks.json")
    if "--given" in sys.argv:
        GIVEN.extend(n[n.index("body/"):] for n in regions.names)
    if not (ONLY or GIVEN):
        json.dump(book, open(f"{OUT}/looks.json", "w"), indent=1)
    own = {}
    for body in BODIES:
        def region_of(sheet):
            if sheet not in own:
                own[sheet] = regions.picture(sheet, "L")
            return own[sheet]
        print(body, packed(body, body_lists(body, region_of)), "bytes")
        for cut in book["bodies"][body].get("cuts", []):
            z = Zip(f"{src}/cut_{body}_{cut['id']}.zip")
            n = packed(f"{body}_{cut['id']}", cut_lists(body, lambda s: z.picture(s, "L", "regions"), lambda s: z.picture(s, "RGBA", "sheets"), region_of))
            print(" ", cut["id"], n, "bytes")


if __name__ == "__main__":
    main()
