#!/usr/bin/env python3
"""PIP'S SEED BAG, A STAND-IN drawn here (version 182): a sower's bag of green canvas with pale stitches and a sprout sewn
on it, so that it reads as none of the leather packs and satchels, nor as a seed's own pale pouch.

  art/ui/satchel/seed_bag_open.png   open, its pockets where the four-row bag has them (so the kit's places hold)
  art/ui/satchel/seed_bag_shut.png   tied shut, hung beside the inventory; seed_bag_slack.png the same with its mouth open
  art/items/seed_bag_icon.png        40 x 40, for the shop

The pockets are cut from art/ui/satchel/bag_rows4.png (only read). Its own dice, so it always makes the same pictures.
"""
import sys
import numpy as np
from PIL import Image

INK = (30, 30, 22)
RAMP = [(50, 57, 38), (66, 75, 49), (84, 94, 61), (103, 113, 74), (125, 133, 90), (149, 154, 109), (174, 175, 132)]
STITCH = (222, 204, 150)
CORD = [(112, 84, 48), (160, 124, 72), (200, 164, 102)]
HOLE = (36, 31, 28)
LEAF = [(72, 104, 50), (118, 152, 70), (170, 196, 104)]
rng = np.random.RandomState(182)


def canvas(mask, light, patchy=0.5):
    """Canvas where mask: light (0..1) put on the ramp, with a weave and a few worn places."""
    h, w = mask.shape
    yy, xx = np.mgrid[0:h, 0:w]
    worn = np.kron(rng.rand(h // 6 + 2, w // 6 + 2), np.ones((6, 6)))[:h, :w]
    for _ in range(3):
        worn = (worn + np.roll(worn, 1, 0) + np.roll(worn, 1, 1) + np.roll(worn, -1, 0) + np.roll(worn, -1, 1)) / 5
    v = light + (worn - 0.5) * patchy * 0.5 + (((xx + yy) % 2) - 0.5) * 0.10 + (rng.rand(h, w) - 0.5) * 0.08
    k = np.clip((v * len(RAMP)).astype(int), 0, len(RAMP) - 1)
    out = np.zeros((h, w, 4), np.uint8)
    out[..., :3] = np.array(RAMP, np.uint8)[k]
    out[..., 3] = mask * 255
    return out


def edge(out, mask, col=INK):
    """A dark line just inside the shape."""
    m = np.pad(mask, 1)
    inner = m[1:-1, 1:-1] & m[:-2, 1:-1] & m[2:, 1:-1] & m[1:-1, :-2] & m[1:-1, 2:]
    line = mask & ~inner
    out[line, :3] = col
    out[line, 3] = 255


def rounded(h, w, box, r):
    yy, xx = np.mgrid[0:h, 0:w]
    x0, y0, x1, y1 = box
    dx = np.maximum(np.maximum(x0 + r - xx, xx - (x1 - r)), 0)
    dy = np.maximum(np.maximum(y0 + r - yy, yy - (y1 - r)), 0)
    return (xx >= x0) & (xx <= x1) & (yy >= y0) & (yy <= y1) & (dx * dx + dy * dy <= r * r + 1)


def dot(out, x, y, col):
    if 0 <= y < out.shape[0] and 0 <= x < out.shape[1]:
        out[y, x] = (*col, 255)


def stitches(out, pts, step=5, long=3):
    for n, (x, y) in enumerate(pts):
        if n % step < long:
            dot(out, int(round(x)), int(round(y)), STITCH)


def ring_points(box, r):
    """Once round a rounded box, a dot at a time."""
    x0, y0, x1, y1 = box
    pts = [(x, y0) for x in range(x0 + r, x1 - r)]
    pts += [(x1 - r + r * np.sin(a), y0 + r - r * np.cos(a)) for a in np.linspace(0, np.pi / 2, int(r * 1.57))]
    pts += [(x1, y) for y in range(y0 + r, y1 - r)]
    pts += [(x1 - r + r * np.cos(a), y1 - r + r * np.sin(a)) for a in np.linspace(0, np.pi / 2, int(r * 1.57))]
    pts += [(x, y1) for x in range(x1 - r, x0 + r, -1)]
    pts += [(x0 + r - r * np.sin(a), y1 - r + r * np.cos(a)) for a in np.linspace(0, np.pi / 2, int(r * 1.57))]
    pts += [(x0, y) for y in range(y1 - r, y0 + r, -1)]
    pts += [(x0 + r - r * np.cos(a), y0 + r - r * np.sin(a)) for a in np.linspace(0, np.pi / 2, int(r * 1.57))]
    return pts


def sprout(out, cx, foot, size):
    """Two leaves on a stalk, sewn on."""
    for y in range(int(size * 1.1)):
        dot(out, cx, foot - y, LEAF[1])
    for side in (-1, 1):
        for k in range(int(size * 1.2)):
            t = k / max(size * 1.2 - 1, 1)
            mid_y = foot - size * (0.75 + 0.55 * t) + (2 if side < 0 else 0) * size / 12
            half = np.sin(np.pi * min(t * 0.92 + 0.08, 1.0)) * size * 0.36
            for y in range(int(round(mid_y - half)), int(round(mid_y + half)) + 1):
                up = y < mid_y
                on_edge = y in (int(round(mid_y - half)), int(round(mid_y + half)))
                dot(out, cx + side * (k + 1), y, LEAF[0] if on_edge and not up else LEAF[2] if up else LEAF[1])


def opened():
    """The big one: a wide soft sack, its rim rolled down round the pockets."""
    w, h = 240, 296
    yy, xx = np.mgrid[0:h, 0:w]
    u = (yy - 34) / 250.0
    bulge = 103 + 9 * np.sin(np.clip(u, 0, 1) * np.pi * 0.9) + 1.4 * np.sin(yy / 17.0)
    body = (np.abs(xx - 118 - 1.2 * np.sin(yy / 23.0)) <= bulge) & (yy >= 30) & (yy <= 284 - 0.0011 * (xx - 118) ** 2 * 1.2)
    corner = rounded(h, w, (4, 24, 234, 285), 40)
    body &= corner
    shade = 0.62 - 0.26 * np.clip((yy - 60) / 230.0, 0, 1) - 0.20 * (np.abs(xx - 112) / 115.0) ** 3
    shade += 0.05 * np.sin(xx / 9.0 + np.sin(yy / 31.0) * 2.0) * np.clip((yy - 225) / 40.0, 0, 1)       # folds under the pockets
    soft = np.zeros((h, w, 4), np.uint8)
    drop = np.roll(np.roll(body, 5, 0), 4, 1)
    soft[drop] = (12, 10, 14, 90)
    out = canvas(body, shade)
    edge(out, body)
    # The rolled rim, a fat roll round the mouth, lit along its top.
    rim = rounded(h, w, (11, 34, 225, 230), 24)
    hole = rounded(h, w, (22, 66, 212, 222), 12)
    roll = canvas(rim & ~hole, 0.66 - 0.0016 * (yy - 34) - 0.10 * (np.abs(xx - 110) / 110.0) ** 2, 0.35)
    near = np.zeros((h, w))
    for k, lift in ((1, -0.30), (2, -0.14), (3, 0.05), (4, 0.10)):
        pass
    sel = rim & ~hole
    out[sel] = roll[sel]
    edge(out, rim, (40, 44, 30))
    grown = rounded(h, w, (21, 65, 213, 223), 13)
    out[grown & ~hole, :3] = (40, 44, 30)
    stitches(out, ring_points((15, 38, 221, 226), 20))
    stitches(out, ring_points((18, 62, 216, 226), 15), 6, 3)
    out[hole] = (*HOLE, 255)
    speck = hole & (rng.rand(h, w) < 0.18)
    out[speck] = (44, 38, 34, 255)
    for k in range(5):      # (the rim's shadow inside)
        ring = hole & ~rounded(h, w, (22 + k, 66 + k * 2, 212 - k, 222 - k), 12)
        out[ring & (yy < 90 - k), :3] = (26, 22, 20)
    # The pockets, the kit's own, their leather lips turned to canvas.
    kit = np.array(Image.open("art/ui/satchel/bag_rows4.png").convert("RGBA")).astype(int)
    x0, y0, x1, y1 = 25, 75, 207, 220
    cut = kit[y0:y1, x0:x1]
    r, g, b = cut[..., 0], cut[..., 1], cut[..., 2]
    lip = (r - b > 34)
    lum = (r * 0.5 + g * 0.35 + b * 0.15) / 255.0
    turned = np.array(RAMP)[np.clip((lum * 1.75 * len(RAMP)).astype(int), 0, len(RAMP) - 1)]
    bright = lip & (lum > 0.62)
    cut = np.where(lip[..., None] & ~bright[..., None], np.dstack([turned, np.full(lip.shape, 255)]), cut)
    part = hole[y0:y1, x0:x1]
    out[y0:y1, x0:x1][part] = cut[part].astype(np.uint8)
    # A cloth label where the kit has its brass plate; the sprout below; the cord through the rim.
    label = rounded(h, w, (76, 40, 160, 58), 3)
    out[label] = (196, 184, 138, 255)
    out[label & (rng.rand(h, w) < 0.25)] = (184, 171, 126, 255)
    edge(out, label, (70, 62, 40))
    for x in range(79, 158, 4):
        dot(out, x, 42, (120, 104, 66)); dot(out, x, 56, (120, 104, 66))
    sprout(out, 118, 270, 17)
    for side, x in ((-1, 26), (1, 210)):
        for k in range(46):
            cx = x + side * int(round(3.0 * np.sin(k / 9.0)))
            for d, c in ((-1, CORD[0]), (0, CORD[2] if (k // 2) % 2 else CORD[1]), (1, CORD[0])):
                dot(out, cx + d, 226 + k, c)
        for d in range(-3, 4):
            for e in range(5):
                if abs(d) + abs(e - 2) < 5:
                    dot(out, cx + d, 270 + e, CORD[2] if d < 0 and e < 3 else CORD[1])
    full = soft.copy()
    a = out[..., 3] > 0
    full[a] = out[a]
    return Image.fromarray(full)


def small(open_mouth, w=36, h=37):
    """Hung at the inventory's side: a plump sack, tied or slack."""
    yy, xx = np.mgrid[0:h, 0:w]
    cx, neck = 17.5, 12
    half = np.where(yy < neck, 9.5 + (neck - yy) * 0.35, 9.5 + 7.0 * np.sin(np.clip((yy - neck) / 11.0, 0, 1) * np.pi / 2))
    if open_mouth:
        half = np.where(yy < neck, 15.0, 15.0 + 1.5 * np.sin(np.clip((yy - neck) / 10.0, 0, 1) * np.pi / 2))
    body = (np.abs(xx - cx) <= half) & (yy >= 5) & (yy <= 35) & rounded(h, w, (0, -20, 35, 35), 12)
    shade = 0.66 - 0.012 * (yy - 8) - 0.30 * np.clip((xx - 14) / 20.0, 0, 1) ** 1.5
    if not open_mouth:
        shade = shade + 0.10 * np.sin(xx * 1.5) * (yy < neck + 5)       # gathered at the neck
    out = canvas(body, shade, 0.3)
    edge(out, body)
    if open_mouth:
        mouth = ((xx - cx) / 13.0) ** 2 + ((yy - 9) / 4.2) ** 2 <= 1
        lip = ((xx - cx) / 16.2) ** 2 + ((yy - 9) / 6.4) ** 2 <= 1
        ring = canvas(lip, 0.80 - 0.02 * yy, 0.2)
        out[lip] = ring[lip]
        edge(out, lip)
        out[mouth] = (*HOLE, 255)
        for x, y, c in ((10, 10, 0), (13, 11, 1), (17, 10, 2), (21, 11, 1), (24, 10, 0), (15, 12, 2), (19, 12, 0)):
            dot(out, x, y, [(150, 104, 58), (204, 170, 104), (112, 74, 44)][c])
    else:
        for x in range(8, 28):
            if body[neck, x]:
                dot(out, x, neck, CORD[2] if x % 3 else CORD[1]); dot(out, x, neck + 1, CORD[0])
        for k in range(7):
            dot(out, 26 + k // 3, neck + 1 + k, CORD[1]); dot(out, 23 + k // 4, neck + 2 + k, CORD[2])
        for k, x in enumerate((11, 14, 18, 21, 24)):      # the mouth's ruffle
            dot(out, x, 6, RAMP[6]); dot(out, x, 7, RAMP[5]); dot(out, x + 1, 7, RAMP[1]); dot(out, x + 1, 8, RAMP[1])
    sprout(out, 17, 31 if not open_mouth else 32, 8)
    return Image.fromarray(out)


def icon():
    """For the shop, in the painted icons' finer grain: the tied one, a little bigger, its strap over it."""
    im = Image.new("RGBA", (40, 40))
    im.alpha_composite(small(False, 36, 37), (2, 2))
    return im


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    for name, im in (("art/ui/satchel/seed_bag_open.png", opened()), ("art/ui/satchel/seed_bag_shut.png", small(False)),
                     ("art/ui/satchel/seed_bag_slack.png", small(True)), ("art/items/seed_bag_icon.png", icon())):
        im.save("%s/%s" % (out, name if out == "." else name.split("/")[-1]), optimize=True)
