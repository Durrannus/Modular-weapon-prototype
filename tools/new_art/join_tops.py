"""The rock tops joined so they tile with no straight line (version 139).

The approved grey rock top (art/highlands/painted/top_grey.png) and the snowy one (top_snow.png) are 512 px paintings the
game lays edge to edge, and neither meets itself: the grey one has a dead straight step along its row 256 and its column
256 (it is four 256 px pieces that do not match), the snowy one along its outer edges. Wherever a rock top's lit rim
crossed one of those lines the game showed a level or upright step in the rock (the Overseer, 22 December: "dead
straight and at exactly the same height in the rock on BOTH sides of the tunnel").

The approved paintings are NOT changed. This writes two new pictures beside them, `top_grey_joined.png` and
`top_snow_joined.png`, and the game paints those. Every pixel of a joined picture is a pixel of its approved painting:
along each bad line a band is covered with the same painting from half a picture away (where it has no line), and the
band's two edges are cut along the path where the two differ least (the "image quilting" cut of Efros and Freeman, with
the cost of Kwatra's graph cut: what the two pictures differ by on both sides of the cut, here to the power POWER so
that a cut crosses a change of tone rather than running along it), so the join wanders along cracks and through stone of
one tone and never runs straight. Nothing further than REACH px from a line is touched, and a pixel only ever comes from
its own place or from half a picture away.

usage: python3 tools/new_art/join_tops.py [--check]
  --check   changes nothing: says how straight each picture's worst row and column are, before and after.
Run it after cut_world.py (which copies the approved paintings), then tools/shrink_png.py and Godot's --import.
"""
import os, sys
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'art', 'highlands', 'painted')
REACH = 64        # how far from the bad line the cover may reach, each side
KEEP = 2          # and how near the line a cut may come (the line itself is always covered)
JUMP = 2          # how many rows a cut may move from one column to the next
POWER = 4         # the cost of a cut grows with this power of what the two pictures differ by there: one far-apart
                  # pixel costs more than many near ones, so a cut crosses a change of tone and never runs along it
STEP = 12         # a pixel "changes" from its neighbour across a line when their colours differ by more than this


def straight(t):
    """The worst row and the worst column of a tiling picture: the share of its pixels that change across it."""
    lum = t[:, :, :3].astype(int)
    rows = (np.abs(lum - np.roll(lum, 1, axis=0)).sum(axis=2) > STEP * 3).mean(axis=1)
    cols = (np.abs(lum - np.roll(lum, 1, axis=1)).sum(axis=2) > STEP * 3).mean(axis=0)
    return int(rows.argmax()), float(rows.max()), int(cols.argmax()), float(cols.max())


def cut(a, b):
    """The row to cut at in each column, between pictures a (kept above the cut) and b (kept below it), both h x n x 3
    and wrapping across: the path, moving at most JUMP rows a column and ending on the row it began on, along which a
    and b differ least. Returns n rows: column x takes a above row[x] and b from row[x] down."""
    d = (np.sqrt(((a.astype(float) - b.astype(float)) ** 2).sum(axis=2)) / 100.0) ** POWER      # h x n
    h, n = d.shape
    # A cut between rows y-1 and y of column x costs what the two differ by on both sides of it.
    across = d.copy()
    across[1:] += d[:-1]
    across[0] = np.inf                  # (a cut needs a row above it)
    # Moving the cut j rows between columns x-1 and x costs what they differ by at the pixels passed, in both columns.
    down_sum = np.zeros((h + 1, n))
    down_sum[1:] = np.cumsum(d, axis=0)
    best = None
    for start in range(1, h):
        cost = np.full(h, np.inf)
        cost[start] = across[start, 0]
        back = np.zeros((n, h), dtype=np.int8)
        for x in range(1, n):
            ways = [cost]
            moved = [0]
            for j in range(1, JUMP + 1):
                passed = (down_sum[j:h, x] - down_sum[0:h - j, x]) + (down_sum[j:h, x - 1] - down_sum[0:h - j, x - 1])
                lower = np.full(h, np.inf)       # the cut comes from j rows above
                lower[j:] = cost[:-j] + passed
                ways.append(lower)
                moved.append(j)
                higher = np.full(h, np.inf)      # the cut comes from j rows below
                higher[:-j] = cost[j:] + passed
                ways.append(higher)
                moved.append(-j)
            ways = np.stack(ways)
            pick = ways.argmin(axis=0)
            cost = ways[pick, np.arange(h)] + across[:, x]
            back[x] = np.array(moved)[pick]
        if best is None or cost[start] < best[0]:      # (round the wrap it is on the row it began on)
            rows = np.zeros(n, dtype=int)
            y = start
            for x in range(n - 1, -1, -1):
                rows[x] = y
                y -= back[x, y]
            best = (cost[start], rows)
    return best[1]


def join_rows(t):
    """A picture with a straight step along its middle row (and none along its outer edge): the same with a band
    over the step from half a picture away, cut in along the least seen paths."""
    n = t.shape[0]
    half = n // 2
    cover = np.roll(t, half, axis=0)               # the painting from half a picture away: no step along `half`
    top = cut(t[half - REACH:half - KEEP], cover[half - REACH:half - KEEP]) + half - REACH
    low = cut(cover[half + KEEP:half + REACH], t[half + KEEP:half + REACH]) + half + KEEP
    out = t.copy()
    for x in range(n):
        out[top[x]:low[x], x] = cover[top[x]:low[x], x]
    return out


def join(t, at_edge):
    """`at_edge`: the picture's bad lines are its outer edges (the snowy top), not its middle (the grey top)."""
    n = t.shape[0]
    if at_edge:
        t = np.roll(np.roll(t, n // 2, axis=0), n // 2, axis=1)
    t = join_rows(t)
    t = join_rows(t.transpose(1, 0, 2)).transpose(1, 0, 2)
    if at_edge:
        t = np.roll(np.roll(t, -(n // 2), axis=0), -(n // 2), axis=1)
    return t


def main():
    check = '--check' in sys.argv
    for name, at_edge in [('top_grey', False), ('top_snow', True)]:
        src = os.path.join(OUT, name + '.png')
        if not os.path.exists(src):
            continue
        im = Image.open(src)
        t = np.asarray(im.convert('RGB'))
        out = join(t, at_edge)
        s0 = straight(t)
        s1 = straight(out)
        moved = int((out != t).any(axis=2).sum())
        print('%s: worst row %d (%.0f%% of it a step), worst column %d (%.0f%%)  ->  row %d (%.0f%%), column %d (%.0f%%); %d of %d pixels moved'
              % (name, s0[0], s0[1] * 100, s0[2], s0[3] * 100, s1[0], s1[1] * 100, s1[2], s1[3] * 100, moved, t.shape[0] * t.shape[1]))
        if not check:
            Image.fromarray(out).convert(im.mode).save(os.path.join(OUT, name + '_joined.png'))


if __name__ == '__main__':
    main()
