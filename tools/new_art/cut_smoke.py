"""The Roost's smoke in the new look (version 134): the art thread's approved puffs into art/smoke/new/.

Reads (never writes) /mnt/project-files/art/highlands-smoke-pl-v1/approved/ ("Paint the Highlands world look",
18 December, Darren: "The smoke needs updated at pips cage area", then "Yep" to the light grey, pick A; its HANDOFF.md
the rules). The sheet is copied as it is (approved art is never changed): 3 shapes (rows) by 7 ages (columns) of one
puff, each cell 62 x 44 with the puff's middle at (31, 22), see-through, no outline. smoke.json is copied beside it
(the cell, the middle, the shapes and ages, and "ages_at_s": from which age of a puff in seconds each column shows);
folk.gd reads both (NEW_SMOKE, NEW_SMOKE_BOOK). It checks the sheet is whole cells before copying.
usage: python3 tools/new_art/cut_smoke.py [hand-off dir]
"""
import json, os, sys, shutil
from PIL import Image

HAND = sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/art/highlands-smoke-pl-v1/approved'
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'art', 'smoke', 'new')
os.makedirs(OUT, exist_ok=True)

book = json.load(open(os.path.join(HAND, 'smoke.json')))
sheet = Image.open(os.path.join(HAND, book['file']))
cw, ch = book['cell']
assert sheet.size == (cw * book['ages'], ch * book['shapes']), 'the sheet is not %d x %d cells of %d x %d' % (
    book['ages'], book['shapes'], cw, ch)
assert len(book['ages_at_s']) == book['ages'] and book['ages_at_s'] == sorted(book['ages_at_s']), 'ages_at_s'
shutil.copyfile(os.path.join(HAND, book['file']), os.path.join(OUT, 'smoke.png'))
book['file'] = 'smoke.png'
json.dump(book, open(os.path.join(OUT, 'smoke.json'), 'w'), indent=1)
print('smoke: %d shapes x %d ages of %d x %d, ages from %s s' % (book['shapes'], book['ages'], cw, ch, book['ages_at_s']))
