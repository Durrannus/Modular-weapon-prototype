"""The title screen's picture (version 135): the painted Highlands' cave clearing by day, taken from the game itself
(a 1280 x 720 picture with no HUD), darkened towards the left where the menu is, as the menus thread's mock-up does
(/mnt/project-files/art/menus-v2/code/batch2.py `title()`: the same numbers). Writes art/title/highlands.png.
usage: python3 tools/new_art/title_view.py <the game's picture, 1280 x 720>
The picture used for version 135 is kept in /mnt/project-files/prototype-shots/v135/title_view_raw.png (seed 424242,
the cave mouth's clearing, the lab's day held).
"""
import os, sys
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
base = Image.open(sys.argv[1]).convert('RGBA')
assert base.size == (1280, 720), base.size
ys, xs = np.mgrid[0:720, 0:1280]
v = np.clip(((xs - 900) / 900.0) ** 2 + ((ys - 360) / 520.0) ** 2, 0, 1)    # darker towards the edges and the left
sh = np.zeros((720, 1280, 4), np.uint8)
sh[..., :3] = (6, 5, 6)
sh[..., 3] = (110 + 120 * v).clip(0, 235).astype(np.uint8)
left = np.clip((520 - xs) / 520.0, 0, 1)
sh[..., 3] = np.maximum(sh[..., 3], (left * 215).astype(np.uint8))
base.alpha_composite(Image.fromarray(sh))
out = os.path.join(ROOT, 'art', 'title', 'highlands.png')
base.convert('RGB').save(out, optimize=True)
print('wrote', out, os.path.getsize(out))
