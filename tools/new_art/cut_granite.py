"""Granite's two pictures for the game, cut from the art thread's approved paintings (batch 2, Darren 16 December 2026:
"Push them in"; they waited until the game had granite).

  face_granite.png   512 x 64: the wall. As the hand-off's composer cuts every wall: the painting from its crest down to
                     its foot, whole middle rows dropped (never resized) until it is 64 high, the ochre grass at its foot toned green as the ground's is. Its hand-off says "the face
                     is not seam-fixed, so a thin upright line shows every 512 px": its two ends are joined here with
                     join_tops.py's cut, so every pixel is still one of the painting's own.
  top_granite.png    512 x 512: the rock's top, 1.1 times as light (the hand-off's RTK), joined at its outer edges or its
                     middle, wherever it has a straight step.

usage: python3 tools/new_art/cut_granite.py [the hand-off's folder]      then tools/shrink_png.py and Godot's --import
"""
import colorsys, os, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import join_tops

HAND = sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/art/highlands-world-pl-v1/batch2-v1/ground'
OUT = join_tops.OUT
FACE_H = 64
TOP_K = 1.1


def wall():
    t = np.asarray(Image.open(os.path.join(HAND, 'faceGs_0.png')).convert('RGB'))
    mean = t.astype(float).mean(1)
    lip = int(np.argmax(mean.mean(1) > 30))
    foot = [y for y in range(lip + 40, t.shape[0]) if mean[y, 2] < 0.55 * mean[y, 0] and mean[y, 0] > 110]
    rows = list(range(lip, foot[0] if foot else lip + 80))
    drop = max(len(rows) - FACE_H, 0)
    rows = rows[:2] + rows[2 + drop:]
    t = t[rows]
    half = t.shape[1] // 2
    t = np.roll(t, half, axis=1)                    # its two ends meet in the middle ...
    a = t.transpose(1, 0, 2)
    cover = np.roll(a, half, axis=0)                # (the wall from half a picture away: no step there)
    near, far = half - join_tops.REACH, half + join_tops.KEEP
    left = join_tops.cut(a[near:half - join_tops.KEEP], cover[near:half - join_tops.KEEP]) + near
    right = join_tops.cut(cover[far:half + join_tops.REACH], a[far:half + join_tops.REACH]) + far
    out = a.copy()
    for y in range(a.shape[1]):
        out[left[y]:right[y], y] = cover[left[y]:right[y], y]      # ... and are joined there
    return green(np.roll(out.transpose(1, 0, 2), -half, axis=1)), lip, foot[:1], drop


def green(t):
    """The dry ochre grass at the wall's foot, toned as the art thread toned the ground's grass for version 131 (Darren:
    "I like green ground B"): hue + 30 degrees, saturation x 0.60, lightness x 0.74."""
    out = t.copy()
    for y, x in np.argwhere(t[:, :, 0].astype(int) - t[:, :, 2] > 30):
        h, s, v = colorsys.rgb_to_hsv(*(t[y, x] / 255.0))
        out[y, x] = [int(c * 255 + 0.5) for c in colorsys.hsv_to_rgb(h + 30 / 360, s * 0.60, v * 0.74)]
    return out


def top():
    t = np.asarray(Image.open(os.path.join(HAND, 'topG_0.png')).convert('RGB'))
    r, rs, c, cs = join_tops.straight(t)
    n = t.shape[0]
    if rs > 0.35 or cs > 0.35:
        t = join_tops.join(t, min(r, n - r) < 8 or min(c, n - c) < 8)
    return np.clip(t.astype(float) * TOP_K, 0, 255).astype(np.uint8), (r, rs, c, cs), join_tops.straight(t)


if __name__ == '__main__':
    w, lip, foot, drop = wall()
    print('wall: crest row', lip, 'foot', foot, 'rows dropped', drop, 'mean', w.reshape(-1, 3).mean(0).round(1))
    Image.fromarray(w).save(os.path.join(OUT, 'face_granite.png'))
    g, was, now = top()
    print('top: worst row and column', was, '->', now, 'mean', g.reshape(-1, 3).mean(0).round(1))
    Image.fromarray(g).save(os.path.join(OUT, 'top_granite.png'))
