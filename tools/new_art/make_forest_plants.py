"""Hollowoak Forest's six plants that can be gathered, and the pictures of what its hills and trees give (30 December 2026).
ALL STAND-INS, drawn by code with the art thread's own brushes and colours for the forest (read only:
/mnt/project-files/art/hollowoak-land-v2/code/), and the ores and the wood recoloured from the game's own tin ore and wood.

Writes the plants as PNGs with plants.json into a folder (tools/new_art/cut_forest.py packs them onto the forest's sheet behind
everything it had), and the inventory's pictures into art/items/: <name>_icon.png, forest_small.png and .json.
    python tools/new_art/make_forest_plants.py [out folder] [code folder] [--preview file]"""
import json, math, os, sys
sys.dont_write_bytecode = True
ARGS = [a for a in sys.argv[1:] if not a.startswith('--')]
OUT = ARGS[0] if ARGS else '/mnt/project-files/art/hollowoak-plants-v1/pieces'
sys.path.insert(0, ARGS[1] if len(ARGS) > 1 else '/mnt/project-files/art/hollowoak-land-v2/code')
import numpy as np
from PIL import Image
import trees
from kit import Pic, tube, mass, noise, hexs, LEAF, LEAF2, LEAF3, BARK
from make_wild import made_small

GAME = os.path.join(os.path.dirname(__file__), '..', '..', 'art')
STEM = hexs("16201a 24331f 35502b 4a6b36 648744 84a65a a6c47a")
FOX = hexs("35142f 5a2050 8a3c74 b8609c d890b8 f0c4da")
WHITE = hexs("6c7470 a4aca2 d2d6c8 eeeee2 fbfbf4")
SORREL = hexs("14251a 21402a 316038 47834a 69a65e 94c67c")
CURL = hexs("1a2414 24341a 2f4320 4a662c 6b8c3a 8fae50 b6cc78 cfe09a")
MYRT = hexs("1c241a 2f3b25 475636 62734a 829264 a4b184")
CONE = hexs("4a2c18 7a4a24 b07434 d8a050")
SLOE = hexs("10101f 1c1d38 2e3058 4a4f86 8288b8")
GOLD = hexs("6a4210 a86f18 d8a024 f0c848 f8e48c")


def dot(q, x, y, c):
    x, y = int(round(x)), int(round(y))
    if 0 <= x < q.w and 0 <= y < q.h:
        q.rgb[y, x] = c
        q.a[y, x] = True


def shape(q, x, y, rows, ramp):
    """Rows of figures, each a step of the ramp; '.' nothing. (x, y) its middle column and last row."""
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch != '.':
                dot(q, x - len(row) // 2 + i, y - len(rows) + 1 + j, ramp[int(ch)])


def stem(q, x0, y0, x1, y1, bend=0., ramp=STEM, thick=1):
    n = int(abs(y1 - y0) + abs(x1 - x0)) + 1
    for i in range(n + 1):
        t = i / n
        x = x0 + (x1 - x0) * t + bend * math.sin(math.pi * t)
        for k in range(thick):
            dot(q, x + k, y0 + (y1 - y0) * t, ramp[3 - k if k < 3 else 1])


def leaf(q, x, y, ang, ln, wide, ramp, rise=0.):
    """A broad leaf from (x, y) outwards, its rib darker, lit from the upper left."""
    dx, dy = math.cos(ang), math.sin(ang) * .62
    for i in range(int(ln * 2) + 1):
        t = i / (ln * 2)
        w = wide * math.sin(math.pi * min(.1 + t * .9, 1)) ** .8
        cx, cy = x + dx * ln * t, y + dy * ln * t - rise * math.sin(math.pi * t * .8)
        for k in np.arange(-w, w + .5, .5):
            px, py = cx - dy * k, cy + dx * k * .7
            lit = 3 + (-(-dy) * .0) + (1 if (k * (dx if abs(dx) > .3 else 1)) < 0 else -1) + (.6 if t > .35 else -.6)
            dot(q, px, py, ramp[int(np.clip(round(2 if abs(k) < .4 else lit), 1, len(ramp) - 1))])


def foxglove(seed, spires):
    W, H, f = 40, 52, 46
    q, rs = Pic(W, H), np.random.RandomState(seed)
    for a in (-2.7, -.45, 2.75, .4, 1.9, 1.2):
        leaf(q, 20, f - 1, a, rs.uniform(9, 12), 2.6, STEM, 3)
    for x, tall, bend in spires:
        stem(q, 20 + x * .3, f - 2, 20 + x, f - tall, bend, STEM, 2)
        n = int(tall * .62 / 3.1)
        for i in range(n):                                   # bells down one side and the other, small at the top
            t = i / n
            y, s = f - tall + 3 + i * 3.1, (-1 if i % 2 else 1)
            bx = 20 + x * (1 - (i * 3.1) / tall * .6) + bend * math.sin(math.pi * (1 - i * 3.1 / tall))
            if t < .25:
                shape(q, bx + s * 1, y, ['34', '23'], FOX)
            else:
                shape(q, bx + s * 2.6, y + 1, (['.443', '4432', '3321', '.50.'] if s < 0 else ['443.', '3432', '2331', '.05.']), FOX)
        dot(q, 20 + x, f - tall, STEM[5]); dot(q, 20 + x, f - tall + 1, FOX[2])
    return q.outline(), (20, f)


def sorrel(seed, n):
    W, H, f = 36, 26, 20
    q, rs = Pic(W, H), np.random.RandomState(seed)
    spots = sorted([(18 + rs.uniform(-12, 12), f - 3 + rs.uniform(-6, 4)) for _ in range(n)], key=lambda p: p[1])
    for x, y in spots:                                        # clover's leaves, each a heart
        shape(q, x, y, ['.54.44.', '5444433', '.443332', '..5433.', '..4432.', '...32..'], SORREL)
    for x, y in spots[1::3] + [(18 + rs.uniform(-8, 8), f - 4) for _ in range(3)]:
        stem(q, x, y - 1, x + 1, y - 6)
        shape(q, x + 1, y - 5, ['.4.4.', '43343', '.323.', '..2..'], WHITE)
        dot(q, x + 1, y - 7, GOLD[3])
    return q.outline(), (18, f)


def fiddlehead(seed, heads):
    W, H, f = 40, 36, 30
    q, rs = Pic(W, H), np.random.RandomState(seed)
    for x, tall, side in heads:
        r = 3.6 + tall * .06
        P = [(20 + x * .35, f, 1.8), (20 + x * .8, f - tall * .5, 1.7), (20 + x, f - tall + r, 1.5)]
        for i in range(9):                                    # the tip rolled up like a snail
            a, rr = math.pi * (1 if side > 0 else 0) + side * i * .72, r * (1 - i * .095)
            P.append((20 + x + side * r + rr * math.cos(a), f - tall + r - 1 + rr * math.sin(a), 1.45 - i * .06))
        tube(q, P, CURL, seed + int(x) + 50, None, zb=x * .1 + 8 - tall * .2, groove=.35, light=.7)
        for i in range(4):                                    # brown scales on the stalk
            dot(q, 20 + x * (.4 + i * .15) + (i % 2), f - 3 - i * 4, CONE[1 + i % 2])
    for a in (-2.9, -.2, 2.4, .8):
        leaf(q, 20, f, a, 7, 1.6, CURL, 1)
    return q.outline(), (20, f)


def myrtle(seed, twigs):
    W, H, f = 46, 42, 37
    q, rs = Pic(W, H), np.random.RandomState(seed)
    for x, tall in twigs:                                     # upright red-brown twigs, narrow grey-green leaves, amber catkins
        stem(q, 23 + x * .25, f, 23 + x, f - tall, 0, BARK + 14, 2)
        for i in range(3, int(tall) - 1, 3):
            t = i / tall
            px, py, s = 23 + x * (.25 + .75 * t), f - i, (-1 if i % 2 else 1)
            leaf(q, px, py, -math.pi / 2 + s * 1.05, 5.5, 1.1, MYRT)
            leaf(q, px, py, -math.pi / 2 - s * 1.2, 4.5, 1.1, MYRT)
            if t > .45:
                shape(q, px + s * 2, py - 1, ['32', '21', '32'], CONE)
        shape(q, 23 + x, f - tall, ['.3.', '232', '121'], CONE)
    return q.outline(), (23, f)


def sloe(seed, fruit):
    W, H, f = 56, 46, 39
    q, rs = Pic(W, H), np.random.RandomState(seed)
    for a in (-20, -11, 0, 10, 19):
        tube(q, [(28 + a * .3, f, 1.4), (28 + a * .75, f - 13, 1.1), (28 + a, f - 25, .8)], BARK, seed + a + 40, None, zb=0, groove=.3, light=-.5)
    if fruit:
        mass(q, 28, f - 20, 20, 13, LEAF2, rs, -.3, sub=7.5, wob=.25, loose=4)
        for k in range(13):
            a, d = rs.rand() * 6.28, math.sqrt(rs.rand()) * .85
            shape(q, 28 + 18 * d * math.cos(a), f - 18 + 11 * d * math.sin(a), ['.33.', '3432', '2321', '.11.'], SLOE)
    else:
        mass(q, 28, f - 18, 18, 10, LEAF2, rs, -.6, sub=6.5, wob=.35, loose=3)
    return q.outline(), (28, f)


def coltsfoot(seed, n):
    W, H, f = 38, 30, 25
    q, rs = Pic(W, H), np.random.RandomState(seed)
    for a in (-2.8, -.35, 2.5, .7, 1.6):
        leaf(q, 19, f - 1, a, 8, 3.2, STEM, 1.5)
    for k in range(n):
        x = 19 + (k - (n - 1) / 2) * 6 + rs.uniform(-1, 1)
        y = f - rs.uniform(9, 17)
        stem(q, 19 + (x - 19) * .4, f - 1, x, y, 0, hexs("3a2c20 5a4632 7a6248 98805e a8926c b8a47c c8b890"), 2)
        shape(q, x, y + 1, ['.34343.', '3444443', '4433344', '3432343', '.32323.'], GOLD)
    return q.outline(), (19, f)


def stubs(seed, ramp, at, wide=10):
    """What is left: a few cut stems and a low leaf or two."""
    q, rs = Pic(30, 16), np.random.RandomState(seed)
    for a in (-2.8, -.3, 2.3, .8):
        leaf(q, 15, 11, a, wide * .55, 1.6, ramp, 1)
    for k in range(at):
        x = 15 + (k - (at - 1) / 2) * 3.4 + rs.uniform(-.6, .6)
        t = rs.randint(3, 6)
        stem(q, x, 11, x, 11 - t, 0, ramp if len(ramp) > 3 else STEM)
        dot(q, x, 11 - t, WHITE[2])
    return q.outline(), (15, 11)


def pieces():
    return {
        'foxglove_a': foxglove(3, [(-6, 33, -1), (5, 41, 1), (11, 26, 2)]), 'foxglove_b': foxglove(8, [(-3, 40, 1), (8, 30, 1)]), 'foxglove_cut': stubs(2, STEM, 3),
        'wood_sorrel_a': sorrel(5, 11), 'wood_sorrel_b': sorrel(9, 8), 'wood_sorrel_cut': stubs(4, SORREL, 2, 8),
        'fiddlehead_a': fiddlehead(4, [(-10, 20, 1), (9, 23, -1), (-2, 28, 1), (3, 15, 1)]), 'fiddlehead_b': fiddlehead(6, [(-8, 25, 1), (8, 19, -1), (1, 14, 1)]), 'fiddlehead_cut': stubs(6, CURL, 3),
        'bog_myrtle_a': myrtle(7, [(-14, 24), (12, 26), (-6, 31), (5, 33), (-1, 22)]), 'bog_myrtle_b': myrtle(8, [(-11, 28), (10, 22), (1, 31)]), 'bog_myrtle_cut': stubs(8, MYRT, 4),
        'sloe_a': sloe(4, True), 'sloe_b': sloe(15, True), 'sloe_cut': sloe(4, False),
        'coltsfoot_a': coltsfoot(3, 4), 'coltsfoot_b': coltsfoot(5, 3), 'coltsfoot_cut': stubs(11, STEM, 3),
    }


# --- The inventory's pictures ----------------------------------------------------------------------------------------------

SIDE = 24
PLANTS = ('wood_sorrel', 'fiddlehead', 'bog_myrtle', 'sloe', 'foxglove', 'coltsfoot')


def look(made, n):
    return sloes() if n == 'sloe' else made[n + '_a'][0].image()


def cut(sheet, book, name):
    x, y, w, h = json.load(open(f'{GAME}/{book}'))['sprites'][name]['box']
    return Image.open(f'{GAME}/{sheet}').convert('RGBA').crop((x, y, x + w, y + h))


SILVER = hexs("16181e 3a3e48 5a606c 868c9a aeb4c2 dfe3ec")


def lump(stone, ramp, seed):
    """The game's stone, silvery as the iron in the hills' rock is, with a little rust on it."""
    a, red = np.array(toned(stone, SILVER)), np.array(toned(stone, ramp))
    n = noise(a.shape[1], a.shape[0], 2.6, 1.1, seed)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    band = n + .9 * np.sin((xx * .5 + yy) * .95) > .95
    a[band] = red[band]
    return Image.fromarray(a)


def toned(im, ramp):
    a = np.array(im).astype(int)
    on = a[..., 3] > 0
    li = a[..., :3] @ np.array([.3, .59, .11])
    lo, hi = li[on].min(), li[on].max()
    k = np.clip(np.round((li - lo) / (hi - lo) * (len(ramp) - 1)), 0, len(ramp) - 1).astype(int)
    a[..., :3][on] = ramp[k][on]
    return Image.fromarray(a.astype(np.uint8))


def items(made):
    wood, wood_low = (cut('tools/tools.png', 'tools/tools.json', n) for n in ('item_wood', 'drop_wood'))
    stone, stone_low = (cut('tools/lumps.png', 'tools/lumps.json', n) for n in ('item_stone', 'drop_stone'))
    rust, black = hexs("3a2620 5a3a2c 744a34 8a5a3c a8704a"), hexs("0c0b0e 17161b 26252c 3c3b46 62616e 9a99a6")
    oak = hexs("1c1712 372a1e 55432f 776043 9a8058 bba274 d8c496")
    return {'iron_ore': (lump(stone, rust, 0), lump(stone_low, rust, 3)), 'coal': (toned(stone, black), toned(stone_low, black)), 'oak_wood': (toned(wood, oak), toned(wood_low, oak)),
            **{n: (fit(look(made, n), 16), fit(look(made, n), 12)) for n in PLANTS}}


def sloes():
    """Three of them on a twig."""
    q = Pic(26, 26)
    tube(q, [(4, 5, 1.3), (12, 7, 1.1), (21, 4, .8)], BARK, 3, None, zb=0, groove=.2)
    leaf(q, 13, 7, .5, 9, 2.6, LEAF2, 0)
    for x, y in ((7, 15), (18, 17), (12, 21)):
        stem(q, 12, 7, x, y - 4)
        shape(q, x, y + 3, ['..222..', '.24432.', '2443322', '2433221', '2332211', '.22211.', '..111..'], SLOE)
    return q.outline().image()


def fit(im, side):
    im = im.crop(im.getbbox())
    return made_small(im, side) if max(im.size) > side else im


def main():
    os.makedirs(OUT, exist_ok=True)
    made, book = pieces(), {}
    for n, (q, foot) in made.items():
        im = q.image()
        x0, y0, x1, y1 = im.getbbox()
        im.crop((x0, y0, x1, y1)).save(f'{OUT}/{n}.png')
        book[n] = {'foot': [foot[0] - x0, foot[1] - y0]}
    json.dump(book, open(f'{OUT}/plants.json', 'w'), indent=1)
    small = items(made)
    sheet, told = Image.new('RGBA', (30, 1 + 17 * len(small))), {}
    for k, (n, (bag, low)) in enumerate(small.items()):
        y = 1 + 17 * k
        sheet.paste(bag, (1 + (16 - bag.width) // 2, y + (16 - bag.height) // 2))
        sheet.paste(low, (18, y))
        told['item_' + n] = {'box': [1, y, 16, 16], 'size': [16, 16]}
        told['drop_' + n] = {'box': [18, y, *low.size], 'size': list(low.size), 'foot': [low.width // 2, low.height]}
        if n + '_a' in made:
            icon, own = Image.new('RGBA', (SIDE, SIDE)), fit(look(made, n), SIDE)
            icon.paste(own, ((SIDE - own.width) // 2, (SIDE - own.height) // 2))
            icon.save(f'{GAME}/items/{n}_icon.png')
    sheet.save(f'{GAME}/items/forest_small.png')
    json.dump({'note': 'What Hollowoak Forest gives, small: STAND-INS by tools/new_art/make_forest_plants.py.', 'sprites': told}, open(f'{GAME}/items/forest_small.json', 'w'), indent=1)
    if '--preview' in sys.argv:
        big = Image.new('RGBA', (360, 150), (74, 92, 56, 255))
        for k, n in enumerate(made):
            im = Image.open(f'{OUT}/{n}.png')
            big.alpha_composite(im, (4 + (k // 3) * 58, 50 * (k % 3) + 48 - im.height))
        big.alpha_composite(sheet.crop((0, 0, 30, 150)), (328, 0))
        big.resize((1440, 600), 0).save('/tmp/f/plants.png')


main()
