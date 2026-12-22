"""The new menus (version 135): the menus thread's build kit into art/ui/.

Reads (never writes) /mnt/project-files/art/menus-v2/build-kit/ ("Redesign the game's menus", Darren 19 December
07:27Z: "Build it"; its HANDOFF.md the rules). What it copies, as it is (approved art is never changed):
- icons/<rune>_<size>.png and icons/thread_<name>_<size>.png, the new rune and thread icons (approved 18 December,
  frozen), at 32, 52, 60 and 72 px (the 96 px ones are used by no screen) into art/ui/icons/. They are drawn at full
  window size, one of their pixels to a window pixel (Art.half), so a 52 px icon fills 26 of the screen's dots.
- forge/carved_ring_1280.png, the forge's carved stone ring, a whole-screen layer (1280 x 720), into art/ui/forge/.
- forge/coal_bed_640.png, the heap of live coals along the forge's foot, drawn one of its pixels to a dot.
It also makes the button pictures in the new look: every art/cave/ui/prompt_*.png with its teal face turned to pale
stone, (18,56,62) to (92,88,82), (74,168,136) to (204,198,188) and (200,240,196) to (240,236,228), as
art/ui/prompts/prompt_*.png (the hand-off's rule; the letters and shapes are kept).
usage: python3 tools/new_art/cut_menus.py [build-kit dir]
"""
import os, sys, shutil
from PIL import Image

KIT = sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/art/menus-v2/build-kit'
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
ART = os.path.join(ROOT, 'art')
SIZES = (32, 52, 60, 72)

icons = os.path.join(ART, 'ui', 'icons')
os.makedirs(icons, exist_ok=True)
names = set()
for f in sorted(os.listdir(os.path.join(KIT, 'icons'))):
    stem, size = f[:-4].rsplit('_', 1)
    if not f.endswith('.png') or int(size) not in SIZES:
        continue
    im = Image.open(os.path.join(KIT, 'icons', f))
    assert im.size == (int(size), int(size)), '%s is %s' % (f, im.size)
    shutil.copyfile(os.path.join(KIT, 'icons', f), os.path.join(icons, f))
    names.add(stem)
print('icons: %d marks at %s px' % (len(names), ', '.join(str(s) for s in SIZES)))

forge = os.path.join(ART, 'ui', 'forge')
os.makedirs(forge, exist_ok=True)
for src, dst, size in [('carved_ring_1280.png', 'carved_ring.png', (1280, 720)), ('coal_bed_640.png', 'coal_bed.png', (640, 360))]:
    assert Image.open(os.path.join(KIT, 'forge', src)).size == size, src
    shutil.copyfile(os.path.join(KIT, 'forge', src), os.path.join(forge, dst))
print('forge: the carved ring and the coal bed')

STONE = {(18, 56, 62): (92, 88, 82), (74, 168, 136): (204, 198, 188), (200, 240, 196): (240, 236, 228)}
prompts = os.path.join(ART, 'ui', 'prompts')
os.makedirs(prompts, exist_ok=True)
n = 0
for f in sorted(os.listdir(os.path.join(ART, 'cave', 'ui'))):
    if not (f.startswith('prompt_') and f.endswith('.png')) or f == 'prompt_plate.png':
        continue
    im = Image.open(os.path.join(ART, 'cave', 'ui', f)).convert('RGBA')
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3] and c[:3] in STONE:
                px[x, y] = STONE[c[:3]] + (c[3],)
    im.save(os.path.join(prompts, f))
    n += 1
print('prompts: %d in pale stone' % n)

# --- The forge's still layers (the menus thread's forge3.py, the same numbers; nothing in them moves) -----------------
# glow.png: the hearth's light from below and the heat behind the blade (dithered, pixel-art light), under the ring.
# sparks.png: static sparks (2 x 2 and short 3-pixel rising streaks, mostly low) and the spirit's warm halo, over the
# coal bed. border.png: a thin bronze line round the screen, inset 10 px, a faint second line, small corner pieces.
# title.png: THE FORGE in the ember gradient, its dark drop and warm glow (Galmuri11-Bold 48), cut to what it fills;
# title.json says where its top left goes on the 1280 x 720 screen.
import math, json
import numpy as np
from PIL import ImageDraw, ImageFilter, ImageFont

CX, CY = 640, 382
BRZ = (207, 150, 92)
BAYER4 = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + 0.5) / 16.0


def dithered_glow(cx, cy, rx, ry, col, amax, steps=6):
    ys, xs = np.mgrid[0:720, 0:1280]
    d = np.sqrt(((xs - cx) / rx) ** 2 + ((ys - cy) / ry) ** 2)
    v = np.clip(1 - d, 0, 1) ** 1.6
    q = np.floor(v * steps + BAYER4[ys % 4, xs % 4] - 0.5).clip(0, steps) / steps
    a = np.zeros((720, 1280, 4), np.uint8)
    a[..., :3] = col
    a[..., 3] = (q * amax).astype(np.uint8)
    return Image.fromarray(a)


glow = Image.new('RGBA', (1280, 720), (0, 0, 0, 0))
for g in [dithered_glow(CX, 900, 900, 560, (196, 72, 24), 120, 7), dithered_glow(CX, 700, 420, 260, (246, 150, 56), 80, 6),
          dithered_glow(CX, 330, 120, 300, (236, 120, 44), 70, 6)]:
    glow.alpha_composite(g)
glow.save(os.path.join(forge, 'glow.png'), optimize=True)

sp = Image.new('RGBA', (1280, 720), (0, 0, 0, 0))
halo = Image.new('RGBA', (1280, 720), (0, 0, 0, 0))
ImageDraw.Draw(halo).ellipse((CX - 60, 690 - 50, CX + 60, 690 + 50), fill=(255, 190, 100, 70))
sp.alpha_composite(halo.filter(ImageFilter.GaussianBlur(14)))
d = ImageDraw.Draw(sp)
rng = np.random.default_rng(11)
cols = [(255, 228, 160), (250, 176, 80), (226, 112, 40), (160, 60, 26)]
for i in range(70):
    y = 640 - int(rng.random() ** 1.5 * 560)
    x = int(CX + rng.normal(0, 150 + (640 - y) * 0.35))
    x -= x % 2
    y -= y % 2
    k = min(3, int((640 - y) / 160 + rng.random()))
    c = cols[k]
    if rng.random() < 0.3 and k < 2:
        for j in range(3):
            d.rectangle((x, y + j * 2, x + 1, y + j * 2 + 1), fill=c + (255 - j * 70,))
    else:
        d.rectangle((x, y, x + 1, y + 1), fill=c + (255,))
sp.save(os.path.join(forge, 'sparks.png'), optimize=True)

fr = Image.new('RGBA', (1280, 720), (0, 0, 0, 0))
d = ImageDraw.Draw(fr)
m = 10
d.rectangle((m, m, 1279 - m, 719 - m), outline=BRZ + (120,), width=1)
d.rectangle((m + 4, m + 4, 1279 - m - 4, 719 - m - 4), outline=BRZ + (50,), width=1)
for (x, y, sx, sy) in ((m, m, 1, 1), (1279 - m, m, -1, 1), (m, 719 - m, 1, -1), (1279 - m, 719 - m, -1, -1)):
    d.line((x, y, x + sx * 46, y), fill=BRZ + (230,), width=3)
    d.line((x, y, x, y + sy * 46), fill=BRZ + (230,), width=3)
    d.polygon([(x + sx * 12, y + sy * 6), (x + sx * 18, y + sy * 12), (x + sx * 12, y + sy * 18), (x + sx * 6, y + sy * 12)], fill=BRZ + (255,))
    d.line((x + sx * 46, y, x + sx * 54, y + sy * 8), fill=BRZ + (200,), width=2)
    d.line((x, y + sy * 46, x + sx * 8, y + sy * 54), fill=BRZ + (200,), width=2)
fr.save(os.path.join(forge, 'border.png'), optimize=True)

font = ImageFont.truetype(os.path.join(ART, 'fonts', 'Galmuri11-Bold.ttf'), 48)
xy, words = (60, 22), 'THE FORGE'
mk = Image.new('RGBA', (1280, 720), (0, 0, 0, 0))
md = ImageDraw.Draw(mk)
md.fontmode = '1'
md.text(xy, words, font=font, fill=(255, 255, 255, 255))
a = np.array(mk)
rows = np.nonzero(a[..., 3])[0]
y0, y1 = rows.min(), rows.max()
ramp = [(255, 236, 196), (250, 206, 140), (240, 160, 80), (214, 104, 44)]
for y in range(y0, y1 + 1):
    a[y, :, :3] = ramp[min(3, int((y - y0) / max(1, y1 - y0) * 4))]
title = Image.new('RGBA', (1280, 720), (0, 0, 0, 0))
sh = Image.new('RGBA', (1280, 720), (0, 0, 0, 0))
sd = ImageDraw.Draw(sh)
sd.fontmode = '1'
sd.text((xy[0], xy[1] + 3), words, font=font, fill=(20, 8, 4, 255))
title.alpha_composite(sh)
ga = np.array(Image.fromarray(a).filter(ImageFilter.GaussianBlur(6)))
ga[..., :3] = (230, 110, 40)
ga[..., 3] = (ga[..., 3] * 0.45).astype(np.uint8)
title.alpha_composite(Image.fromarray(ga))
title.alpha_composite(Image.fromarray(a))
box = title.getbbox()
box = (box[0] - box[0] % 2, box[1] - box[1] % 2, box[2] + box[2] % 2, box[3] + box[3] % 2)
title.crop(box).save(os.path.join(forge, 'title.png'), optimize=True)
with open(os.path.join(forge, 'title.json'), 'w') as f:
    json.dump({'at': [box[0], box[1]], 'note': 'where title.png goes on the 1280 x 720 screen (window pixels)'}, f)
print('forge: glow, sparks, border, title at', box[:2])
