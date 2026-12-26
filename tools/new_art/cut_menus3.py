"""The satchel inventory and the screens before play (version 141): the menus thread's two build kits into art/ui/.

Reads (never writes) /mnt/project-files/art/menus-v3/build-kit-satchel/ and build-kit-preplay/ ("Redesign the game's
menus"; Darren, 22 December 2026: "I like A but will need some proper art for it but as a placeholder it's good for
inventory", "Infact all the menus are good I select A", "Walker and all good"). Everything in them is a STAND-IN drawn
by code: proper art comes later under the same names, sizes and places, so every piece is copied as it is.

- build-kit-satchel/pieces/*.png and layout.json into art/ui/satchel/ (the bag for 4 to 10 rows, the pouch for every
  satchel size, the paper tag, the belt; layout.json holds where each goes and every pocket's box).
- build-kit-preplay/pieces/*.png and places.json into art/ui/preplay/ (the Aldervast logo and the title's shade, the
  clearing behind "Who is playing", its paper labels and the new character's outline, the map table, the map sheets
  and their islands, the loading screen's path strip).

- build-kit-chest/pieces/*.png and layout.json into art/ui/chest/ (version 166: the open chest, 4 by 2 and 5 by 4, and
  its "take all" plate; Darren, 26 December 2026: "opening chests uses old menu for transferring to inventory").

Then run tools/shrink_png.py on the folders (no pixel changes; the kits' PNGs are not packed).
usage: python3 tools/new_art/cut_menus3.py [menus-v3 dir]
"""
import os, sys, shutil
from PIL import Image

KIT = sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/art/menus-v3'
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
UI = os.path.join(ROOT, 'art', 'ui')

# What each kit must hold, with its size: a piece that changed size would be put in the wrong place by the game.
SATCHEL = {'belt': (554, 39), 'tag': (140, 247),
           'pouch_3x3': (114, 103), 'pouch_3x4': (114, 127), 'pouch_3x5': (114, 151), 'pouch_4x4': (138, 127),
           'pouch_4x5': (138, 151), 'pouch_5x5': (162, 151), 'pouch_5x6': (162, 175)}
for rows in range(4, 11):
    SATCHEL['bag_rows%d' % rows] = None            # (each its own height; all 239 wide)
PREPLAY = {'title_logo': (255, 51), 'title_shade_1280': (1280, 720), 'who_backdrop_1280': (1280, 720),
           'who_label_h58': (103, 62), 'who_label_h68': (103, 72), 'who_label_h78': (103, 82),
           'who_new_outline': (70, 68), 'which_table': (640, 360), 'which_sheet': (154, 208),
           'which_sheet_lifted': (156, 211), 'which_island_new': (130, 110), 'loading_path_strip': (256, 32)}
for n in range(4):
    PREPLAY['which_island_%d' % n] = (130, 110)


CHEST = {'chest_4x2': (129, 136), 'chest_5x4': (155, 188), 'take_all': (96, 23)}


def copy(kit, names, out, book):
    src = os.path.join(KIT, kit)
    dst = os.path.join(UI, out)
    os.makedirs(dst, exist_ok=True)
    for name, size in sorted(names.items()):
        f = os.path.join(src, 'pieces', name + '.png')
        got = Image.open(f).size
        assert size is None or got == size, '%s is %s, not %s' % (name, got, size)
        assert name[:3] != 'bag' or got[0] == 239, '%s is %s wide' % (name, got[0])
        shutil.copyfile(f, os.path.join(dst, name + '.png'))
    shutil.copyfile(os.path.join(src, book), os.path.join(dst, book))
    print('%s: %d pieces and %s into art/ui/%s/' % (kit, len(names), book, out))


copy('build-kit-satchel', SATCHEL, 'satchel', 'layout.json')
copy('build-kit-preplay', PREPLAY, 'preplay', 'places.json')
copy('build-kit-chest', CHEST, 'chest', 'layout.json')
