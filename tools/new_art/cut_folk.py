"""Pip, the smith, Pip's cage and the Roost's camp in the new look (version 132): the art thread's approved hand-off
into art/folk/new/.

Reads (never writes) /mnt/project-files/art/highlands-folk-pl-v1/moves-v1/ ("Paint the Highlands world look",
18 December, Darren: "Smith portrait has to be 3 as the beards the same", "The rest fine"; its HANDOFF.md the rules)
and the still camp pieces beside it in ../picked/ (the barrel and the banner). The pictures are copied as they are
(approved art is never changed): every strip is laid on one sheet, folk.png, a strip to a row, and folk.json says where,
in the form folk.gd's Actor reads: for each actor its cell, "origin_feet" and its strips {box, frames, fps, loop, view}.
Besides that it works out from the pictures:
  pip_cage "cage_mid": the middle of the hanging cage (its drawn part right of the post) from the post's foot, and
    "pip_lands" from the post's foot (the hand-off gives it in the cell);
  camp_fire "smoke_from": the top of the flames over the fire's foot, where the camp's smoke rises from.
The two portraits are copied as pip_portrait.png and smith_portrait.png (64 px).
usage: python3 tools/new_art/cut_folk.py [hand-off dir]
"""
import json, os, sys, shutil
import numpy as np
from PIL import Image

HAND = sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/art/highlands-folk-pl-v1/moves-v1'
PICKED = os.path.join(os.path.dirname(HAND.rstrip('/')), 'picked')
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'art', 'folk', 'new')
os.makedirs(OUT, exist_ok=True)

book = json.load(open(os.path.join(HAND, 'moves.json')))
WHO = ['pip', 'smith', 'pip_cage', 'camp_fire', 'cook_pot']
STILLS = {'barrel': [20, 54], 'banner': [18, 60]}   # the still pieces and their feet (the bottom of the barrel, the pole's foot)

rows = []      # (actor, strip, image, info)
for who in WHO:
    a = book['who'][who]
    for name, s in a['strips'].items():
        im = Image.open(os.path.join(HAND, s['file'])).convert('RGBA')
        cw, ch = a['cell']
        assert im.size == (cw * s['frames'], ch), (who, name, im.size)
        rows.append((who, name, im, s))
for name in STILLS:
    im = Image.open(os.path.join(PICKED, name + '.png')).convert('RGBA')
    rows.append((name, 'still', im, {'frames': 1, 'fps': 1, 'loop': True, 'view': 'front'}))

W = max(r[2].width for r in rows)
H = sum(r[2].height for r in rows)
sheet = Image.new('RGBA', (W, H), (0, 0, 0, 0))
actors = {}
y = 0
for who, name, im, s in rows:
    sheet.paste(im, (0, y))
    if who in STILLS:
        e = actors.setdefault(who, {'cell': list(im.size), 'origin_feet': STILLS[who], 'strips': {}})
    else:
        a = book['who'][who]
        e = actors.setdefault(who, {'cell': a['cell'], 'origin_feet': a['feet'], 'strips': {}})
    e['strips'][name] = {'box': [0, y, im.width, im.height], 'frames': s['frames'], 'fps': s['fps'],
                         'loop': bool(s.get('loop', True)), 'view': s.get('view', 'front')}
    y += im.height
sheet.save(os.path.join(OUT, 'folk.png'))


def drawn(path, cell, frame=0, cols=None):
    a = np.array(Image.open(path).convert('RGBA'))[:, frame * cell[0]:(frame + 1) * cell[0], 3] > 0
    if cols:
        a[:, :cols[0]] = False
        a[:, cols[1]:] = False
    ys, xs = np.nonzero(a)
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


# The cage hangs right of its post: its middle is the middle of what is drawn right of the post's foot + 17.
c = book['who']['pip_cage']
fx, fy = c['feet']
x0, y0, x1, y1 = drawn(os.path.join(HAND, c['strips']['idle']['file']), c['cell'], 0, (fx + 17, c['cell'][0]))
actors['pip_cage']['cage_mid'] = [round((x0 + x1) / 2 - fx), round((y0 + y1) / 2 - fy)]
actors['pip_cage']['cage_size'] = [x1 - x0 + 1, y1 - y0 + 1]
actors['pip_cage']['pip_lands'] = [c['pip_lands'][0] - fx, c['pip_lands'][1] - fy]
# The smoke rises from the flames' top, the highest any frame reaches.
f = book['who']['camp_fire']
top = min(drawn(os.path.join(HAND, f['strips']['burn']['file']), f['cell'], k)[1] for k in range(f['strips']['burn']['frames']))
actors['camp_fire']['smoke_from'] = [0, top - f['feet'][1]]

for who in ['pip', 'smith']:
    shutil.copyfile(os.path.join(HAND, book['portraits'][who]), os.path.join(OUT, who + '_portrait.png'))

json.dump({'note': 'Pip, the smith, Pip\'s cage and the Roost\'s camp, APPROVED by Darren 18 December 2026 ("The rest fine"; '
                   'the smith\'s portrait his pick 3) and frozen: tools/new_art/cut_folk.py from the art thread\'s '
                   'highlands-folk-pl-v1/moves-v1. One picture pixel to one window pixel. Side views face right.',
           'actors': actors, 'portraits': {'pip': 'folk/new/pip_portrait.png', 'smith': 'folk/new/smith_portrait.png'}},
          open(os.path.join(OUT, 'folk.json'), 'w'), indent=1)
print('folk.png', sheet.size, 'cage_mid', actors['pip_cage']['cage_mid'], 'pip_lands', actors['pip_cage']['pip_lands'],
      'smoke_from', actors['camp_fire']['smoke_from'])
