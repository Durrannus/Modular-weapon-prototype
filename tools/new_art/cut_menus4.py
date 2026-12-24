"""The forge, station and shop menus' pieces (version 160) from the menus thread's kits into art/ui/stations/.

    python3 tools/new_art/cut_menus4.py [--check]

Darren, 24 December 2026, of the mock-ups: "The ideas are decent but need new visuals eventually", "But put them in".
So EVERY PICTURE HERE IS A STAND-IN; proper art comes after 3 January under the same names. The kits are read only:
  /mnt/project-files/art/menus-v3/build-kit-stations/   the stations and Pip's shop
  /mnt/project-files/art/menus-v3/build-kit-forge/      the forge's pages, the waystones, the map 
The pictures are copied as they are; layout.json keeps what the game asks of each one ("pieces": {name: {size, nine:
[left, top, right, bottom] or null, shadow}}, "inks": {name: [r, g, b]}), which scripts/ui/crafted.gd reads. The inks are
read out of the words of the kits' own layout.json (INKS: where each stands and the words just before it), so a colour
mended there is mended here by running this again. --check: the copies are the kits' own.
"""
import json, os, re, shutil, sys

ART = "/mnt/project-files/art/menus-v3/"
KITS = ["build-kit-stations/", "build-kit-forge/"]
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "art", "ui", "stations")


# Each ink: the kit, the way to the words that name it, and what stands before its (r,g,b).
INKS = {
    "ink": (0, "stations/slips/name", "ink "), "pale": (0, "stations/slips/mark", "have it "),
    "good": (0, "stations/slips/mark", "ready "), "bad": (0, "stations/slips/mark", "need 3 "),
    "lent": (0, "stations/tag/rows/each_need", "from chest\" Galmuri7 8 "), "plate": (0, "stations/plate/words", "ink "),
    "tab_on": (0, "stations/tabs/words", " on "), "tab_off": (0, "stations/tabs/words", " off "),
    "on_board": (0, "stations/what_it_makes/colour", ""), "coins": (0, "shop/coins/words", "Galmuri9 10 "),
    "gold": (1, "forge/waystones/cursor", "dark gold "), "on_board_dim": (1, "forge/hall/forge_words", "Silkscreen 8 "),
    "groove_cut": (1, "forge/hall/groove/steps", "colour "), "roll_label": (1, "forge/weapon_forge/roll/rows", "Silkscreen 8 "),
    "common": (1, "forge/sub_pages/rarity_on_paper/common", ""), "rare": (1, "forge/sub_pages/rarity_on_paper/rare", ""),
    "epic": (1, "forge/sub_pages/rarity_on_paper/epic", ""), "legendary": (1, "forge/sub_pages/rarity_on_paper/legendary", ""),
    "quest": (1, "forge/sub_pages/rarity_on_paper/quest", ""),
}


# Pip's frame was drawn round his old 48 px portrait; the approved one in the game is 64 px, so the frame is stretched
# to it (its even middle repeats) as a nine-slice of its own 8 px border. The map's frame throws a shade 16 and 17 px
# in, past the kit's 14: with 14 the shade was tiled over the whole map as lines.
NINE = {"pip_frame": [8, 8, 13, 13], "map_frame": [17, 18, 14, 14]}

# "There is something to do here" on a slip: the hand-off's list of changes says it (layout.json still has the first one).
SAID = {"to_do": [110, 58, 0]}


def ink(books, kit, way, before):
    at = books[kit]
    for step in way.split("/"):
        at = at[step]
    if isinstance(at, list):
        return at
    got = re.search(re.escape(before) + r"\((\d+), ?(\d+), ?(\d+)\)", at)
    if got is None:
        raise SystemExit("no colour after %r in %s: %s" % (before, way, at))
    return [int(n) for n in got.groups()]


def main():
    check = "--check" in sys.argv
    os.makedirs(OUT, exist_ok=True)
    pieces, bad, books = {}, 0, []
    for kit in KITS:
        book = ART + kit + "layout.json"
        books.append(json.load(open(book)))
        for name, info in books[-1]["pieces"].items():
            src = ART + kit + "pieces/" + name + ".png"
            pieces[name] = {"size": info["size"], "nine": NINE.get(name, info["nine"]), "shadow": info["shadow"]}
            dst = os.path.join(OUT, name + ".png")
            if check:
                from PIL import Image
                same = os.path.exists(dst) and Image.open(src).convert("RGBA").tobytes() == Image.open(dst).convert("RGBA").tobytes()
                bad += not same
                if not same:
                    print("differs:", name)
            else:
                shutil.copyfile(src, dst)
    inks = {k: ink(books, *v) for k, v in INKS.items()}
    inks.update(SAID)
    if not check:
        with open(os.path.join(OUT, "layout.json"), "w") as f:
            f.write("{\n \"stand_ins\": true,\n \"pieces\": {\n" + ",\n".join("  %s: %s" % (json.dumps(k), json.dumps(v)) for k, v in sorted(pieces.items())) + "\n },\n \"inks\": {\n" + ",\n".join("  %s: %s" % (json.dumps(k), json.dumps(v)) for k, v in inks.items()) + "\n }\n}\n")
    print(len(pieces), "pieces", "checked, %d bad" % bad if check else "copied")


main()
