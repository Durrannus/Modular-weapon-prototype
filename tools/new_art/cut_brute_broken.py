#!/usr/bin/env python3
"""The Scrap Brute without his shield, and the shield's pieces (version 141).

Darren approved the plain Scrap Brute's shieldless frames on 22 December 2026 ("yes hes good") and, the same evening,
the pieces his shield breaks into ("yeah go for it"). The art thread froze them, read only:
  /mnt/project-files/art/brute-broken-approved-v1/          33 strips and the book entry `brute_broken`
  /mnt/project-files/art/brute-shield-pieces-approved-v1/   the first crack (one frame a view) and the flying pieces
This copies the pictures as they are into art/foes/new/ and writes art/foes/enemies.json: the entry `brute_broken`
beside `brute` (its three `break` strips left out: the pieces took their place, and their later frames have the old
flat pieces painted in; `crack`, `crack_front`, `crack_back` added) and, at the book's top, "pieces" (the three
`brute_shards` strips). No pixel is changed.

Run it after cut_cast.py, cut_goblin_moves.py and cut_hounds.py (they write enemies.json afresh), then shrink_png.py.
`--check` changes nothing and says whether the game's files are the hand-offs'.

The Warlord (brute_elite) is NOT part of this: his shieldless frames and his crack are redone with PixelLab from
3 January. His `brute_elite_*` files in the pieces folder are left where they are.
"""
import json
import os
import shutil
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "..", ".."))
FROM = "/mnt/project-files/art/brute-broken-approved-v1"
PIECES = "/mnt/project-files/art/brute-shield-pieces-approved-v1"
UNUSED = ("break", "break_back", "break_front")
BOOK = os.path.join(GAME, "art", "foes", "enemies.json")
NAME = "brute_broken"


def same_pixels(a, b):
    """True if two pictures hold the same pixels (the packing of a PNG may differ)."""
    x = Image.open(a).convert("RGBA")
    y = Image.open(b).convert("RGBA")
    return x.size == y.size and x.tobytes() == y.tobytes()


def main():
    check = "--check" in sys.argv
    entry = json.load(open(os.path.join(FROM, "enemies_brute_broken.json")))[NAME]
    more = json.load(open(os.path.join(PIECES, "shield_pieces.json")))
    book = json.load(open(BOOK))
    plain = book["enemies"]["brute"]
    # The hand-off's promise, checked here too: every strip of `brute` has its shieldless twin with the same frames,
    # pace and picture size; the only extra ones are the three `break` strips.
    wrong = []
    for name, strip in plain["strips"].items():
        twin = entry["strips"].get(name)
        if twin is None:
            wrong.append("no %s" % name)
            continue
        for key in ("frames", "fps", "ms", "loop", "hold"):
            if strip.get(key) != twin.get(key):
                wrong.append("%s %s: %s, not %s" % (name, key, twin.get(key), strip.get(key)))
    extra = sorted(set(entry["strips"]) - set(plain["strips"]))
    if extra != sorted(UNUSED):
        wrong.append("extra strips %s" % extra)
    for key in ("frame", "origin_feet", "origin_feet_back", "px", "views", "stand_w", "drawn_big"):
        if plain.get(key) != entry.get(key):
            wrong.append("%s: %s, not %s" % (key, entry.get(key), plain.get(key)))
    if wrong:
        print("The hand-off does not match the brute's book:\n  " + "\n  ".join(wrong))
        return 1
    for name in UNUSED:
        del entry["strips"][name]
    entry["strips"].update(more["strips"][NAME])
    entry["note"] = entry["note"].split(" `break`")[0] + " `crack`, `crack_front`, `crack_back` = the shield's first crack (one frame, 70 ms), then the pieces fly as strips of their own (the book's \"pieces\"). Side strips face right, mirror for left, as for `brute`."
    pieces = {name: strip for name, strip in more["pieces"].items() if name.startswith("brute_shards")}
    changed = 0
    # [where from, the strip, its frame's size]
    todo = [(os.path.join(FROM, "strips"), strip, entry["frame"]) for name, strip in sorted(entry["strips"].items()) if not name.startswith("crack")]
    todo += [(os.path.join(PIECES, "dropin", "art", "foes", "new"), strip, entry["frame"]) for name, strip in sorted(more["strips"][NAME].items())]
    todo += [(os.path.join(PIECES, "dropin", "art", "foes", "new"), strip, strip["frame"]) for name, strip in sorted(pieces.items())]
    for folder, strip, frame in todo:
        src = os.path.join(folder, os.path.basename(strip["file"]))
        dst = os.path.join(GAME, "art", strip["file"])
        w, h = Image.open(src).size
        if (w, h) != (frame[0] * strip["frames"], frame[1]):
            print("%s is %d x %d, not %d frames of %s" % (src, w, h, strip["frames"], frame))
            return 1
        if os.path.exists(dst) and same_pixels(src, dst):
            continue
        changed += 1
        if not check:
            shutil.copyfile(src, dst)
    if book["enemies"].get(NAME) != entry or book.get("pieces") != pieces:
        changed += 1
        if not check:
            # (Beside `brute`: the book keeps its order.)
            fresh = {}
            for key, value in book["enemies"].items():
                if key == NAME:
                    continue
                fresh[key] = value
                if key == "brute":
                    fresh[NAME] = entry
            book["enemies"] = fresh
            book["pieces"] = pieces
            with open(BOOK, "w") as f:
                json.dump(book, f, indent=1)      # (as the other bakers write it)
    if check:
        print("%d pictures and the book: %s" % (len(todo), "as approved" if changed == 0 else "%d differ" % changed))
        return 0 if changed == 0 else 1
    print("%d pictures, %d written or changed" % (len(todo), changed))
    return 0


if __name__ == "__main__":
    sys.exit(main())
