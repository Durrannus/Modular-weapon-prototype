"""The painted cow and crow, and the wild animals' real walks (version 180; Darren, 1 January 2027: "Yep").

Copies the art thread's finished pictures as they are; nothing is drawn or changed here:
  art/animals/herd_new.png + .json     the cow and the crow (scripts/highlands/herd_look.gd)
  art/foes/painted_wild.png + .json    the eight wild animals: what cut_wild.py made, with eight drawn frames in place of
                                       each walk (scripts/foes/creature.gd, bat.gd)
Run it AFTER cut_wild.py, which makes the wild animals anew from their stills and would put the old walks back. Then:
  python3 tools/shrink_png.py art/animals art/foes && godot --headless --path . --import

usage: python3 tools/new_art/cut_animals.py [hand-off dir]
"""
import os, shutil, sys

HAND = "/mnt/project-files/art/highlands-proper-art-v1/animals-v1/dropin"
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
FILES = ["art/animals/herd_new.png", "art/animals/herd_new.json", "art/foes/painted_wild.png", "art/foes/painted_wild.json"]

if __name__ == "__main__":
    hand = sys.argv[1] if len(sys.argv) > 1 else HAND
    for f in FILES:
        os.makedirs(os.path.dirname(os.path.join(ROOT, f)), exist_ok=True)
        shutil.copyfile(os.path.join(hand, f), os.path.join(ROOT, f))
        print(f)
