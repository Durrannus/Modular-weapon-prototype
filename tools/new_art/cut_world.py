"""The painted Highlands world look (version 128): the art thread's hand-off into art/highlands/painted/.

Reads (never writes) /mnt/project-files/art/highlands-world-pl-v1/handoff-v1/ ("Paint the Highlands world look",
15 December): the ground, the rock's faces and tops, the dressing and the crisp objects. The pictures are copied as they
are (approved art is never changed). Besides them it writes:
  objects.png + the "objects" of painted.json: the eight crisp pieces on one sheet, each with its rect, foot, stands_x,
    ground_shadow and the span of its lowest rows (what its shadow oval is worked out from, as the thread's obj_place.py);
  noise_a.png, noise_b.png, noise_c.png: smooth value noise anchored to the world, 512 px and seamless, one kind in each
    of R, G, B (128 = 0; the amounts in painted.json's "noise"), the noises of the thread's compose.py worked out once
    here so the game only reads them.
usage: python3 tools/new_art/cut_world.py [handoff dir]
"""
import json, os, sys, shutil
import numpy as np
from PIL import Image

HAND = sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/art/highlands-world-pl-v1/handoff-v1'
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'art', 'highlands', 'painted')
os.makedirs(OUT, exist_ok=True)

COPY = ['ground/grass_a.png', 'ground/grass_b.png', 'ground/grass_c.png', 'ground/path_earth.png', 'ground/dug_floor.png',
        'rock/face_grey.png', 'rock/face_grey_foot.png', 'rock/top_grey.png', 'rock/top_copper.png', 'rock/top_tin.png',
        'rock/face_copper_a.png', 'rock/face_copper_b.png', 'rock/face_tin_a.png', 'rock/face_tin_b.png',
        'rock/face_copper_a_oremask.png', 'rock/face_copper_b_oremask.png', 'rock/face_tin_a_oremask.png',
        'rock/face_tin_b_oremask.png',
        'dressing/tufts.png', 'dressing/heather.png', 'dressing/gorse.png', 'dressing/rubble.png']
for f in COPY:
    shutil.copyfile(os.path.join(HAND, f), os.path.join(OUT, os.path.basename(f)))

# --- the objects on one sheet ---
book = json.load(open(os.path.join(HAND, 'objects', 'pieces.json')))['pieces']
order = ['smelter', 'anvil', 'workbench', 'pine', 'boulder', 'flowers_a', 'flowers_b', 'flowers_c']
pics = {n: Image.open(os.path.join(HAND, 'objects', n + '.png')).convert('RGBA') for n in order}
W = sum(p.size[0] + 1 for p in pics.values()) + 1
H = max(p.size[1] for p in pics.values()) + 2
sheet = Image.new('RGBA', (W, H), (0, 0, 0, 0))
objects = {}
x = 1
for n in order:
    p = pics[n]
    sheet.paste(p, (x, 1))
    a = np.array(p)[..., 3] > 0
    ys, xs = np.nonzero(a)
    fy = int(ys.max())
    low = xs[ys >= fy - 3]
    e = book[n]
    objects[n] = {'rect': [x, 1, p.size[0], p.size[1]], 'foot': e['foot'], 'stands_x': e['stands_x'],
                  'ground_shadow': bool(e['ground_shadow']), 'low': [int(low.min()), int(low.max()), fy]}
    x += p.size[0] + 1
sheet.save(os.path.join(OUT, 'objects.png'))

# --- the noises: periodic over 512 px, so the world repeats them every 512 of its pixels ---
def vnoise(seed, cell, amp):
    n = max(1, round(512 / cell))
    g = np.random.default_rng(seed).random((n, n))
    c = 512.0 / n
    ys, xs = np.mgrid[0:512, 0:512]
    fx = xs / c
    fy = ys / c
    x0 = np.floor(fx).astype(int)
    y0 = np.floor(fy).astype(int)
    u = fx - x0
    v = fy - y0
    u = u * u * (3 - 2 * u)
    v = v * v * (3 - 2 * v)
    a = g[y0 % n, x0 % n]; b = g[y0 % n, (x0 + 1) % n]; cc = g[(y0 + 1) % n, x0 % n]; d = g[(y0 + 1) % n, (x0 + 1) % n]
    return ((a * (1 - u) + b * u) * (1 - v) + (cc * (1 - u) + d * u) * v - 0.5) * 2 * amp

NOISE = {
    'a': [('open', [(11, 20, 0.24), (12, 6, 0.08)]), ('hvar', [(51, 23, 6), (52, 7, 2)]), ('path', [(21, 14, 0.2), (22, 5, 0.06)])],
    'b': [('floor', [(31, 8, 0.08)]), ('scree', [(41, 9, 0.2)]), ('ore', [(501, 13, 0.16), (502, 5, 0.06)])],
    'c': [('wob', [(507, 12, 9)]), ('reach', [(509, 16, 8)]), ('under', [(505, 9, 0.10)])],
}
amounts = {}
for f, chans in NOISE.items():
    rgb = np.zeros((512, 512, 3), np.uint8)
    for i, (name, parts) in enumerate(chans):
        v = sum(vnoise(s, c, a) for s, c, a in parts)
        most = sum(a for _, _, a in parts)
        rgb[..., i] = np.clip(np.rint(128 + v / most * 127), 1, 255).astype(np.uint8)
        amounts[name] = [f, i, most]
    Image.fromarray(rgb).save(os.path.join(OUT, 'noise_%s.png' % f))

json.dump({'note': 'version 128: the painted Highlands world look (tools/new_art/cut_world.py from the art thread hand-off '
                   'highlands-world-pl-v1/handoff-v1). A noise byte b is (b - 128) / 127 * its amount.',
           'objects': objects, 'noise': amounts}, open(os.path.join(OUT, 'painted.json'), 'w'), indent=1)
print('wrote', OUT, len(COPY), 'pictures,', len(objects), 'objects, noises', list(amounts))
