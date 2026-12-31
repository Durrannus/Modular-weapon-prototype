#!/usr/bin/env python3
"""STEEL'S PICTURES (31 December 2026): STAND-INS, all of them, until proper art is made (the Bible's list, "Art status and still to
make"). Made as iron's were (make_iron.py): every one is the bronze picture of the same thing with bronze's ramp swapped for steel's,
bronze's verdigris trim for a dark blue one. Darren, 31 December, of how steel is to look when it is drawn: "similar to tin, can u add
a darker edge": so its two darkest tones, which run round every shape, are nearly black blue, and the rest is a bright cool grey.
    art/swing/new/       everything the anvil makes in one metal: four weapons' heads and fittings, arrows and a crystal
    art/items/           steel_*_icon.png (seven pieces of armour) and steel_small.png/.json (them and the bar, small)
    art/swing/bow/arrows/ steel_arrows_fly.png, _stuck.png
    art/tools/           tools_steel.png/.json; art/body/tools/ <body>_steel_<axe|pickaxe>{,_up,_carry}.png

    python3 tools/new_art/make_steel.py      (then make_looks.py --like bronze steel, then Godot's --import)
"""
import json, sys

sys.dont_write_bytecode = True
import make_iron as iron

STEEL = ["151c2a", "2b384d", "5c7186", "778ca1", "93a7b9", "c8d6e0", "f3f8fb"]      # (dark to light)
TRIM = {"1a5654": "1c2742", "2a7f70": "31466f", "4aa888": "6582a8"}                 # verdigris: dark blue
MORE = {"b68e48": "93a7b9", **TRIM,
        "4a3e26": "151c2a", "6e5c2c": "2b384d", "9a7a30": "6a7f94", "b4963a": "9db0c1", "e0c86c": "d2dfe8", "fff0b4": "f3f8fb", "f6f0d4": "ffffff",
        "1f6068": "2a3e66", "2f8584": "48659a",                                                                    # the arrows' feathers
        "b07a2c": "4d6c98", "e0b050": "86aace", "f8e0a0": "d6e8f4"}                                                 # the crystal

iron.RAMP = {iron.rgb(a): iron.rgb(b) for a, b in list(zip(iron.BRONZE, STEEL)) + list(MORE.items())}
iron.PARTS = {"sword/blades": ["sabre", "broadsword", "falchion"], "sword/grips": ["grip"], "sword/pommels": ["knob"],
              "bow/limbs": ["shortbow", "flatbow", "warbow"], "bow/grips": ["bow_grip"], "bow/arrows": ["arrows"],
              "hammer/blades": ["maul", "warhammer", "spiked"], "hammer/grips": ["haft"], "hammer/pommels": ["weight"],
              "staff/blades": ["apprentice", "fork", "knot"], "staff/grips": ["shaft"], "staff/pommels": ["cap"], "staff/crystals": ["crystal"]}
iron.NAME = "steel"

# An arrow as it flies and as it sticks (iron's, whose feathers and point are other tones than its big picture's).
FLIGHT = {"2a7f70": "48659a", "86d4a4": "86aace", "d0dcd8": "93a7b9", "f6faf0": "d2dfe8"}


def flight():
    from PIL import Image
    here = iron.ROOT + "/art/swing/bow/arrows/"
    swap = {iron.rgb(a): iron.rgb(b) for a, b in FLIGHT.items()}
    for what in ["fly", "stuck"]:
        im = Image.open(here + "iron_arrows_%s.png" % what).convert("RGBA")
        im.putdata([(*swap.get(p[:3], p[:3]), p[3]) for p in im.getdata()])
        im.save(here + "steel_arrows_%s.png" % what)


if __name__ == "__main__":
    flight()
    iron.parts()
    iron.items()
    iron.tools()
