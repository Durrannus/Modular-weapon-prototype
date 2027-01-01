#!/usr/bin/env python3
"""IRON'S PICTURES (31 December 2026): STAND-INS, all of them, until proper art is made (the Bible's list, "Art status
and still to make"). Every one is the bronze picture of the same thing with bronze's ramp swapped for iron's; bronze's
verdigris trim becomes oak brown. The bronze pictures are only read, never changed.
    art/swing/new/       the anvil's parts that had no iron one: flatbow, warbow, fork, knot and the seven fittings, with
                         their numbers copied in parts.json, held_cells.json and held_nums.json (the made heads that the
                         test arena already had in iron wear those: SwingBuild "art")
    art/items/           iron_*_icon.png (seven pieces of armour) and iron_small.png/.json (them and the iron bar, small)
    art/tools/           tools_iron.png/.json (the pickaxe and the axe on the bar)
    art/body/tools/      <body>_iron_<axe|pickaxe>{,_up,_carry}.png: only where the tin and the bronze sheet differ is metal

    python3 tools/new_art/make_iron.py      (then Godot's --import)
"""
import glob, json, os, sys

sys.dont_write_bytecode = True
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_den import ROOT
from make_getabout import made_small

BRONZE = ["4a2c2a", "70482e", "83603a", "8d6838", "96703a", "dcba74", "f8e8b8"]      # (the parts' ramp, dark to light)
IRON = ["201e1b", "383531", "4f4c46", "605d56", "7a766d", "a19c91", "d0cabd"]        # (a dark, plain grey with a hint of brown: iron-set-v1)
VERDIGRIS = {"1a5654": "40281a", "2a7f70": "64401f", "4aa888": "86582e"}                 # verdigris: oak
MORE = {"b68e48": "87837a", **VERDIGRIS,                                                 # the armour's one step more
        "4a3e26": "201e1b", "6e5c2c": "383531", "9a7a30": "605d56", "b4963a": "8d887e",  # the bar's and the bar tools' ramp
        "e0c86c": "b5afa3", "fff0b4": "e0dacd", "f6f0d4": "e6e1d4"}                      # (a step lighter, for the dark slots)
PARTS = {"bow/limbs": ["flatbow", "warbow"], "bow/grips": ["bow_grip"], "staff/blades": ["fork", "knot"], "staff/grips": ["shaft"],
         "staff/pommels": ["cap"], "hammer/grips": ["haft"], "hammer/pommels": ["weight"], "sword/grips": ["grip"], "sword/pommels": ["knob"]}
ARMOUR = ["sword_helm", "hammer_helm", "bow_helm", "staff_helm", "guard_helm", "cuirass", "legplates"]
NEW = f"{ROOT}/art/swing/new"
NAME = "iron"                         # (make_steel.py makes steel's with the same three steps)


def rgb(h):
    return tuple(int(h[k:k + 2], 16) for k in (0, 2, 4))


RAMP = {rgb(a): rgb(b) for a, b in list(zip(BRONZE, IRON)) + list(MORE.items())}


def iron(im, where=None, keep=()):
    """The picture in iron's ramp (only `where` it is given; the colours in `keep` stay as they are)."""
    a = np.asarray(im.convert("RGBA")).copy()
    out = a.copy()
    for was, now in RAMP.items():
        if was in keep:
            continue
        at = (a[..., :3] == was).all(-1) & (a[..., 3] > 0)
        out[at if where is None else at & where, :3] = now
    return Image.fromarray(out)


def load(path):
    return json.load(open(path))


def save(path, book, like):
    """Written the way the file `like` is (one line, or lines indented by none or one)."""
    text = open(like).read()
    indent = None if not text.startswith("{\n") else 1 if text.startswith("{\n ") else 0
    if list(json.loads(text)) == sorted(json.loads(text)):      # (kept in the order of its names, as it was)
        book = dict(sorted(book.items()))
    with open(path, "w") as f:
        json.dump(book, f, indent=indent)
        f.write("\n" if text.endswith("\n") else "")


def parts():
    book, cells, nums = (load(f"{NEW}/{n}.json") for n in ("parts", "held_cells", "held_nums"))
    for at, names in PARTS.items():
        kind, group = at.split("/")
        for name in names:
            was, now = "bronze_" + name, f"{NAME}_{name}"
            for path in glob.glob(f"{NEW}/{at}/{was}_*.png"):
                end = os.path.basename(path)[len(was):]
                if end.count("_") == 1:                     # (bronze_bow_grip_* is not a bronze_bow's)
                    iron(Image.open(path)).save(f"{NEW}/{at}/{now}{end}")
            iron(Image.open(f"{NEW}/icons/{was}.png")).save(f"{NEW}/icons/{now}.png")
            shelf = book if group == "crystals" else book[kind]
            shelf[group][now] = json.loads(json.dumps(shelf[group][was]))
            shelf[group] = dict(sorted(shelf[group].items()))
            book["icons"][now] = "stand-in"
            line = f"{kind} {group} {now}: the bronze one in {'an iron' if NAME == 'iron' else 'a ' + NAME} ramp (make_{NAME}.py)"
            if line not in book["standins"]:
                book["standins"].append(line)
            for table in (cells, nums):
                if f"{at}/{was}_held" in table:
                    table[f"{at}/{now}_held"] = table[f"{at}/{was}_held"]
    book["icons"] = dict(sorted(book["icons"].items()))
    for name, table in (("parts", book), ("held_cells", cells), ("held_nums", nums)):
        save(f"{NEW}/{name}.json", table, f"{NEW}/{name}.json")


def items():
    at = f"{ROOT}/art/items"
    for name in ARMOUR:
        gem = [rgb(c) for c in VERDIGRIS] if name == "staff_helm" else ()           # (its green is the gem)
        iron(Image.open(f"{at}/bronze_{name}_icon.png"), keep=gem).save(f"{at}/{NAME}_{name}_icon.png")
    sheet = Image.new("RGBA", (44, 1 + 17 * (len(ARMOUR) + 1)))
    book = {"note": "Small pictures: STAND-INS by tools/new_art/make_%s.py." % NAME, "sprites": {}}
    for k, name in enumerate(ARMOUR + ["bar"]):
        y = 1 + 17 * k
        if name == "bar":
            sheet.paste(iron(Image.open(f"{at}/standins.png")).crop((1, 1, 42, 17)), (1, y))
        else:
            im = Image.open(f"{at}/{NAME}_{name}_icon.png").convert("RGBA")
            low = made_small(im, 12)
            sheet.paste(made_small(im, 16), (1, y))
            sheet.paste(low, (18, y))
            sheet.paste(low, (30, y))
        book["sprites"][f"item_{NAME}_{name}"] = {"box": [1, y, 16, 16], "size": [16, 16]}
        book["sprites"][f"drop_{NAME}_{name}"] = {"box": [18, y, 24, 12], "frames": 2, "frame": [12, 12], "foot": [6, 12]}
    sheet.save(f"{at}/{NAME}_small.png")
    json.dump(book, open(f"{at}/{NAME}_small.json", "w"), indent=1)


def tools():
    at = f"{ROOT}/art/tools"
    iron(Image.open(f"{at}/tools_bronze.png")).save(f"{at}/tools_{NAME}.png")
    book = load(f"{at}/tools_bronze.json")
    book["note"] = f"The {NAME} tools: STAND-INS by tools/new_art/make_{NAME}.py (the bronze ones in {'an iron' if NAME == 'iron' else 'a ' + NAME} ramp)."
    book["sprites"] = {k.replace("bronze", NAME): v for k, v in book["sprites"].items()}
    save(f"{at}/tools_{NAME}.json", book, f"{at}/tools_bronze.json")
    at = f"{ROOT}/art/body/tools"
    for body in ("man", "woman"):
        for tool in ("axe", "pickaxe"):
            for end in ("", "_up", "_carry"):
                tin, bronze = (Image.open(f"{at}/{body}_{m}_{tool}{end}.png").convert("RGBA") for m in ("tin", "bronze"))
                metal = (np.asarray(tin) != np.asarray(bronze)).any(-1)
                iron(bronze, metal).save(f"{at}/{body}_{NAME}_{tool}{end}.png")


if __name__ == "__main__":
    parts()
    items()
    tools()
