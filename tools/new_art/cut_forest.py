"""Hollowoak Forest's stand-in land art into the game (28 December 2026). ALL STAND-INS, drawn by code; none of it approved.

Reads the art thread's hand-off (read only): /mnt/project-files/art/hollowoak-land-v2/ (its HANDOFF.md says what is what).
And make_forest_more.py's pieces (the ancient roots, the four small sites). Writes art/forest/:
  ground/*.png    the grounds and the rock's tops, 512 x 512, and its faces, 512 x 64, wrapping, as they are, and noise.png (R slow, G middle, B fine, A an even grain)
  trees.png/json  every piece on one sheet: its box, its foot, for the big trees the wood and the leaves apart
  feet.png        what grows over each piece's foot, for each ground (its boxes in trees.json)
Then: tools/shrink_png.py art/forest, and Godot's --import.    python tools/new_art/cut_forest.py [hand-off folder]"""
import json, os, sys
import numpy as np
from PIL import Image

PLANTS = '/mnt/project-files/art/hollowoak-plants-v1/pieces'   # what can be gathered (make_forest_plants.py)
MORE = '/mnt/project-files/art/hollowoak-sites-v1/pieces'      # the roots and the four small sites (make_forest_more.py)
FROM = sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/art/hollowoak-land-v2'
OUT = 'art/forest'
hexs = lambda s: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in s.split()]
BLADES = {      # the hand-off's own colours (code/scene.py BL), dark to light
    'moss': hexs("29361f 34432a 4a5b38 586a43 6b7e50 7c9060"), 'fern': hexs("29361f 34432a 465a34 54693e 68804a 7a9258"),
    'bog': hexs("23291c 2d3524 4a5834 5c6b40 70804d 87955e"), 'litter': hexs("2a2219 3a3023 463a2a 584529 6b5534 775f3a"),
    'thorn': hexs("2a241d 342d24 474f33 545c3b 636b46 737b52"), 'scorched': hexs("282523 35312f 524c48 625b56 756d67 8b837c"),
}
HEAPS = ('litter', 'scorched')
BIG = ('oak_a', 'oak_b', 'oak_c', 'ancient')


def layered(n, info):
    return n in BIG or 'layers' in info


def symbols():
    """The places' badges for the map, the Scrapyard's last, and the carved stones."""
    book = json.load(open(f'{FROM}/5-symbols/icons_forest.json'))
    ours = Image.open(f'{FROM}/5-symbols/icons_forest.png').convert('RGBA')
    k = json.load(open('art/ui/map/icons.json'))['order'].index('scrapyard') * 16
    sheet = Image.new('RGBA', (ours.width + 16, 16))
    sheet.paste(ours, (0, 0))
    sheet.paste(Image.open('art/ui/map/icons.png').convert('RGBA').crop((k, 0, k + 16, 16)), (ours.width, 0))
    sheet.save(f'{OUT}/icons.png')
    Image.open(f'{FROM}/5-symbols/signstones_forest.png').convert('RGBA').save(f'{OUT}/stones.png')
    json.dump({'note': 'tools/new_art/cut_forest.py: stand-ins', 'order': book['order'] + ['scrapyard'], 'foot': json.load(open('art/highlands/painted/painted.json'))['objects']['stone_a']['foot'],
               'stones': json.load(open(f'{FROM}/5-symbols/signstones_forest.json'))}, open(f'{OUT}/signs.json', 'w'), indent=1)


def noise():
    def field(sx, sy, seed):
        n = np.random.default_rng(seed).standard_normal((512, 512))
        fy, fx = np.meshgrid(np.fft.fftfreq(512), np.fft.fftfreq(512), indexing='ij')
        n = np.fft.ifft2(np.fft.fft2(n) * np.exp(-2 * np.pi ** 2 * ((fx * sx) ** 2 + (fy * sy) ** 2))).real
        return np.clip(128 + (n - n.mean()) / n.std() * 40, 0, 255)
    grain = np.array([0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]).reshape(4, 4) * 16 + 8
    a = np.stack([field(26, 17, 1), field(9, 5.5, 2), field(2, 1.3, 3), np.tile(grain, (128, 128))], -1)
    Image.fromarray(a.astype(np.uint8), 'RGBA').save(f'{OUT}/ground/noise.png')


def lowest(a, foot):
    """Each column's lowest drawn row, where it stands on the ground: the root tips end at different heights."""
    h, w = a.shape[:2]
    solid = a[..., 3] > 0
    bot = np.where(solid.any(0), h - 1 - np.argmax(solid[::-1], 0), -1)
    deep = min(h * .28, 46) if h > 90 else h * .45
    return bot, [c for c in range(w) if bot[c] >= 0 and bot[c] > foot[1] - deep and bot[c] >= h - 1 - deep]


def fray(layers, bot, cols, seed):
    """The ground comes back over the lowest one to three rows of every column."""
    rs = np.random.RandomState(seed)
    dep = 1
    for c in cols:
        if c % 3 == 0:
            dep = 1 + rs.randint(3)
        for a in layers:
            a[max(bot[c] - dep + 1, 0):bot[c] + 1, c] = 0


def sink(a, bot, cols, seed):
    """A piece that stands in open water (the hand-off's rule): the water comes over its lowest rows, a dark wet band
    above that, a broken pale line where they meet, and darker water before it."""
    rs = np.random.RandomState(seed)
    for c in cols:
        y = bot[c] - 5 + (rs.randint(2) if c % 3 == 0 else 0)
        a[y:, c] = 0
        a[y - 3:y, c, :3] = a[y - 3:y, c, :3] * .62
        dark = a[y:y + 9, c]
        dark[(np.arange(len(dark)) * 3 + c) % 4 > np.arange(len(dark)) // 3] = (14, 24, 26, 90)
        if (c // 5) % 4 and y < len(a):
            a[y, c] = (92, 122, 116, 255)


def grown(w, h, bot, cols, ground, seed):
    """Blades, or a low heap of leaves or ash, along a piece's foot: a picture as wide as the piece and 14 rows taller."""
    out = np.zeros((h + 6, w, 4), np.uint8)
    rs, ramp, big = np.random.RandomState(seed), BLADES[ground], w > 90

    def put(x, y, c):
        if 0 <= x < w and 0 <= y < h + 6:
            out[y, x] = (*ramp[c], 255)
    inside = set(cols)
    for c in range(cols[0] - 3, cols[-1] + 4, 9 if big else 7):
        c2 = int(np.clip(c + rs.randint(-3, 4), 0, w - 1))
        if c2 not in inside or rs.rand() < .25:
            continue
        gy = bot[c2] + 1
        if ground in HEAPS:
            hw = rs.randint(4, 9)
            for i in range(-hw, hw + 1):
                for j in range(-1, int(round((1 - (i / hw) ** 2) * rs.uniform(1.5, 3.5)))):
                    put(c2 + i, gy - j, min(5, 1 + j + rs.randint(0, 3)))
            continue
        sp = 5 if big else 3
        for _ in range(rs.randint(3, 6) if big else 3):
            bx, tall = rs.randint(-sp, sp + 1), rs.randint(3, 9 if big else 6)
            lean, dark, lit = np.sign(bx) * rs.randint(1, 3), rs.randint(2), rs.rand() < .5
            for i in range(tall):
                t = i / max(tall - 1, 1)
                put(c2 + bx + int(round(lean * t * t)), gy + 1 - i, dark + (0 if t < .34 else (2 if t < .7 or not lit else 4)))
    return out


def shelf(pics, wide):
    """[(name, array)] onto one sheet: the sheet and each one's [x, y, w, h]."""
    at, x, y, tall = {}, 1, 1, 0
    for n, a in sorted(pics, key=lambda p: -p[1].shape[0]):
        h, w = a.shape[:2]
        if x + w + 1 > wide:
            x, y, tall = 1, y + tall + 1, 0
        at[n] = [x, y, w, h]
        x, tall = x + w + 1, max(tall, h)
    sheet = np.zeros((y + tall + 1, wide, 4), np.uint8)
    for n, a in pics:
        x, y, w, h = at[n]
        sheet[y:y + h, x:x + w] = a
    return sheet, at


def main():
    os.makedirs(f'{OUT}/ground', exist_ok=True)
    for f in sorted(os.listdir(f'{FROM}/1-ground')):
        Image.open(f'{FROM}/1-ground/{f}').convert('RGB').save(f'{OUT}/ground/{f}')
    for f in sorted(os.listdir(f'{FROM}/3-rock-thorns')):
        if f.startswith(('top_', 'face_')):
            Image.open(f'{FROM}/3-rock-thorns/{f}').convert('RGB').save(f'{OUT}/ground/{f}')
    noise()
    symbols()
    book = json.load(open(f'{FROM}/2-trees/pieces.json'))
    where = {n: '2-trees' for n in book}
    for n, info in json.load(open(f'{FROM}/3-rock-thorns/thorns.json')).items():
        book[n], where[n] = {'foot': info['foot']}, '3-rock-thorns'
    for n, info in json.load(open(f'{FROM}/4-places/places.json')).items():
        book[n], where[n] = info, '4-places'
    more = json.load(open(f'{MORE}/more.json'))
    plants = json.load(open(f'{PLANTS}/plants.json'))
    where.update({n: MORE for n in more})
    where.update({n: PLANTS for n in plants})
    every = [*sorted(book.items()), *sorted(more.items()), *sorted(plants.items())]
    pics, feet, told = [], [], {}
    # (What came later goes behind what was there, whose feet are drawn from their places in the order.)
    for k, (n, info) in enumerate(every):
        parts = [f'{n}_wood', f'{n}_leaves'] if layered(n, info) else [n]
        layers = [np.array(Image.open(os.path.join(FROM, where[n], f'{p}.png')).convert('RGBA')) for p in parts]
        whole = np.maximum(*[l[..., 3] for l in layers]) if len(layers) > 1 else layers[0][..., 3]
        bot, cols = lowest(np.dstack([layers[0][..., :3], whole]), info['foot'])
        h, w = whole.shape
        if 'door' in info:                                 # (nothing grows across a doorway)
            cols = [c for c in cols if not info['door'][0] - 6 <= c - info['foot'][0] <= info['door'][1] + 6]
        wet = n == 'shrine'
        if wet:
            sink(layers[0], bot, cols, k)
        still = info.get('flat') or info.get('bare') or wet          # (nothing grows over its foot)
        for g in BLADES if not still else ():
            strip = grown(w, h, bot, cols, g, k * 31 + 7)
            rows = np.nonzero(strip[..., 3].any(1))[0]
            if len(rows):
                feet.append((f'{n}:{g}', strip[rows[0]:rows[-1] + 1]))
                told.setdefault(n, {})[g] = int(rows[0])
        if not still:
            fray(layers, bot, cols, k * 17 + 3)
        pics += list(zip(parts, layers))
    sheet, at = shelf(pics, 2048)
    low, feet_at = shelf(feet, 1024)
    Image.fromarray(sheet).save(f'{OUT}/trees.png')
    Image.fromarray(low).save(f'{OUT}/feet.png')
    out = {}
    for n, info in every:
        its = {'foot': info['foot'], 'feet': {g: [*feet_at[f'{n}:{g}'], top] for g, top in told.get(n, {}).items()}}
        if layered(n, info):
            its.update(rect=at[f'{n}_wood'], leaves=at[f'{n}_leaves'])
        else:
            its['rect'] = at[n]
        its.update({k: info[k] for k in ('solid', 'door', 'flat', 'bare') if k in info})
        if n == 'shrine':
            its['wet'] = True
        if n == 'hut_herb':                                # (its chimney is what stands highest)
            tall = np.nonzero(dict(pics)[n][..., 3])
            its['smoke'] = [int(np.median(tall[1][tall[0] <= tall[0].min() + 1])) - info['foot'][0], int(tall[0].min()) - info['foot'][1]]
        out[n] = its
    json.dump({'note': 'tools/new_art/cut_forest.py: stand-ins', 'pieces': out}, open(f'{OUT}/trees.json', 'w'), indent=1)
    print(len(out), 'pieces', sheet.shape, low.shape)


main()
