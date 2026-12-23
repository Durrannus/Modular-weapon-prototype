#!/usr/bin/env python3
"""Version 122: Darren's approved Scrapyard dungeon in the game.

The Scrapyard art thread's hand-off (14 Dec 2026, /mnt/project-files/art/rattlecrown-pixellab-v1/arena-v1/
HANDOFF_scrapyard_dungeon.md) and the layers it cut for the game (game-layers-v1/, README there): the Throne Room and
the Scrapyard as two painted pictures, 40 pixels a tile, with every moving piece as a sprite of its own. Darren
approved the art ("Yep get it built for me to test", 14 Dec 14:00Z). All of it is read, never written.

  python3 tools/new_art/cut_scrapyard.py [--look <folder>]

It writes art/scrapyard/new/: the two pictures joined into ONE (the Throne Room above the Scrapyard, its door over the
way up from the top linking room), every gate's bars and frame, what hides the rooms nobody has reached, the crane, the
crate, the levers, the fire jets' flames, the hoard, the elites' seats, the spike traps' frames (version 124), and
dungeon.json: where everything is, where feet may go, and what is solid. `--look` also writes pictures of that plan laid over the rooms, to check it by eye.

THE JOINED PICTURE is 1800 wide and 3800 tall: 30 pixels of dark, the Throne Room's picture (its top 1090 rows) 130
pixels in, then the Scrapyard's picture. Every position in dungeon.json is in its pixels. The game lays it with tile
column 19 on the Scrapyard gate's column and row 94 just outside the block of rock (crown_plan.gd).

The ground picture is the OPEN state (every gate up, every room seen, nothing that moves). Laid over it by the game:
a gate's bars while it is shut, a cover over a part nobody has reached, and each moving piece where it is now.

Where feet may go (`walk`), what is always solid (`solid`), the lights and the chests are read off the pictures by eye
(Claude's): `--look` shows them.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cut_rattlecrown import save_png  # noqa: E402
import lay_moving  # noqa: E402
import shrink_pieces  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
ARENA = "/mnt/project-files/art/rattlecrown-pixellab-v1/arena-v1/"
LAYERS = ARENA + "game-layers-v1/"
OUT = os.path.join(ROOT, "art", "scrapyard", "new")
REL = "scrapyard/new/"

W, H = 1800, 3800
PAD, CUT, DX = 30, 1090, 130            # dark above, the Throne Room's rows kept, how far in it lies
SY = PAD + CUT                          # the Scrapyard picture's top
T = 40
GATE_COL = 19                           # the tile column the gates are in
ROWS = 94                               # the rows inside the block of rock (the picture's last row is outside it)


def th(x, y):
    """A point of the Throne Room's picture in the joined one."""
    return [x + DX, y + PAD]


def sc(x, y):
    return [x, y + SY]


# --- Where feet may go (joined pixels: x0, y0, x1, y1) ---------------------------------------------------------------
ROOMS = {   # the rooms, in tiles: column, row, wide, deep
    "room": [7, 9, 24, 16], "upper": [2, 30, 22, 4], "furnace": [8, 37, 22, 12], "link_b": [14, 51, 10, 2],
    "crane": [5, 56, 28, 15], "link_a": [14, 73, 22, 4], "gatehouse": [7, 80, 24, 12],
}
MAZE_X = [(1257, 1377), (1437, 1557), (1617, 1737)]
MAZE_Y = [(1490, 1610), (1690, 1810), (1890, 2010)]
MAZE_V = [(0, 0), (0, 1), (1, 1), (2, 1), (2, 0)]      # open gaps in the upright walls: (row, wall)
MAZE_H = [(0, 0), (0, 1), (1, 2)]                      # and in the walls across: (wall, column); (0, 0) holds the gate
WALK = [
    [280, 360, 1240, 1000], [720, 1000, 840, 1200],                       # the Throne Room, the way down from its door
    [80, 1200, 960, 1360], [720, 1360, 840, 1480],                        # the top linking room and its side room
    [320, 1480, 1200, 1920], [1200, 1690, 1257, 1810], [720, 1920, 840, 2040],    # the Furnace, the way into the maze
    [560, 2040, 960, 2120], [720, 2120, 840, 2240],
    [200, 2240, 1320, 2840], [720, 2840, 840, 2920],                      # the Crane Yard
    [560, 2920, 1440, 3072], [720, 3072, 840, 3200],
    [280, 3200, 1240, 3680], [720, 3680, 840, 3800],                      # the Gatehouse, the way in
]
for (x0, x1) in MAZE_X:
    for (y0, y1) in MAZE_Y:
        WALK.append([x0, y0, x1, y1])
for row, wall in MAZE_V:
    WALK.append([MAZE_X[wall][1], MAZE_Y[row][0], MAZE_X[wall + 1][0], MAZE_Y[row][1]])
for wall, col in MAZE_H:
    WALK.append([MAZE_X[col][0], MAZE_Y[wall][1], MAZE_X[col][1], MAZE_Y[wall + 1][0]])

# --- What is always solid (objects painted into the rooms; nobody stands behind one) --------------------------------
SOLID = [
    # the Throne Room: the throne, its steps and the floor skull; the brute's chair, the hound's spike, the slinger's
    # crate and boulders; four braziers; three piles; the hoard's alcove is in the wall
    [690, 360, 848, 472], [545, 380, 600, 442], [612, 455, 632, 480], [920, 392, 1018, 432],
    [512, 505, 555, 535], [972, 505, 1015, 535], [402, 820, 445, 852], [1042, 820, 1085, 852],
    [1115, 430, 1240, 530], [280, 640, 392, 728], [280, 880, 402, 968],
    # the top linking room
    [100, 1200, 205, 1280], [282, 1295, 325, 1322], [565, 1240, 650, 1290], [470, 1200, 560, 1240],
    [875, 1200, 955, 1262], [887, 1288, 930, 1315],
    # the Furnace: its mouth in the back wall, the channel and the casting pit, two totems, three braziers
    [400, 1480, 605, 1572], [500, 1572, 525, 1660], [468, 1655, 562, 1708],
    [652, 1560, 692, 1632], [652, 1775, 692, 1848],
    [1107, 1535, 1150, 1560], [377, 1870, 420, 1895], [1112, 1870, 1155, 1895],
    # the Crane Yard: the crane house's walls, its brazier and lever; a pile; three braziers; the turntable; the capstan
    [925, 2240, 945, 2482], [945, 2365, 1032, 2482], [1149, 2365, 1320, 2482],
    [1237, 2325, 1280, 2350], [1171, 2240, 1209, 2290],
    [935, 2590, 1080, 2705], [247, 2325, 290, 2350], [247, 2805, 290, 2830], [1237, 2805, 1280, 2830],
    [664, 2522, 798, 2590], [335, 2530, 445, 2600],
    # the low linking room: a table, a brazier, a pile, two bits of fence
    [1340, 2920, 1425, 2975], [1222, 3000, 1265, 3025], [1320, 3005, 1420, 3072], [970, 2920, 1030, 2960],
    [940, 3050, 1060, 3072],
    # the Gatehouse: piles, braziers, the trough; the kennel pen's wall, fence, hut and lever. (Version 124: the
    # handler's platform with the gong is gone from the masters, Darren's "Just remove the gong" of 14 December, and
    # its box, [305, 3470, 425, 3590], with it.)
    [305, 3240, 440, 3355], [590, 3285, 632, 3310], [890, 3285, 932, 3310], [590, 3645, 632, 3670],
    [890, 3645, 932, 3670], [1085, 3482, 1205, 3520], [1080, 3560, 1205, 3660],
    [995, 3200, 1012, 3425], [1012, 3325, 1060, 3422], [1177, 3325, 1240, 3422], [1028, 3200, 1122, 3305],
    [1177, 3200, 1215, 3232],
]
# Tiles the enemies' way-finding never uses (the maze, the pen, the crane house: nobody of theirs has business there).
NO_NAV = [[30, 37, 14, 14], [25, 80, 6, 6], [23, 56, 10, 7]]

# --- The lights (for the tint of whoever stands in them: the picture's own light is painted) -------------------------
LAMPS = [
    [533, 515, 150], [993, 515, 150], [423, 832, 150], [1063, 832, 150], [615, 300, 110], [907, 300, 110], [770, 420, 150],
    [1100, 200, 80],
    [303, 1300, 140], [908, 1295, 140],
    [500, 1540, 190], [515, 1680, 120], [645, 1420, 100], [900, 1420, 100], [998, 1420, 100], [1128, 1545, 140],
    [398, 1880, 140], [1133, 1880, 140],
    [480, 2185, 100], [1040, 2185, 100], [268, 2335, 140], [1258, 2335, 140], [268, 2815, 140], [1258, 2815, 140],
    [1243, 3010, 140], [480, 3130, 100], [1085, 3130, 100],
    [611, 3295, 140], [911, 3295, 140], [611, 3655, 140], [911, 3655, 140],
]
BRAZIER_UP = 34                         # a brazier's bowl over its legs, and how much wider than them it is
BRAZIER_OUT = 5
CHESTS = [[32, 73], [6, 30]]            # the side rooms' chests, against the back wall at the far end of each (22 December, Darren: "a chest stood in the doorway"): tiles
TRAPS = [[10, 15, 4, 3], [24, 15, 4, 3], [13, 19, 3, 2], [22, 19, 3, 2], [16, 22, 7, 1]]   # the spike patches: tiles

GATES = {   # the game's name: (the art thread's, the room whose door it is)
    "main": "entrance_horn", "gatehouse": "gatehouse_exit", "crane": "crane_yard_exit", "furnace": "furnace_top",
    "maze": "maze", "pen": "kennel_pen", "house": "crane_house",
}


def rgb(path):
    return np.asarray(Image.open(path).convert("RGB")).copy()


def rgba(path):
    return np.asarray(Image.open(path).convert("RGBA")).copy()


def joined(throne, scrap):
    g = np.zeros((H, W, 3), np.uint8)
    g[PAD:PAD + CUT, DX:DX + throne.shape[1]] = throne[:CUT]
    g[SY:SY + scrap.shape[0]] = scrap[:H - SY]
    return g


HALO_PAD = 80          # the halo reaches this far past the picture's left, top and right edges (two tiles: the land keeps that much rock round the block)
HALO_NEAR = 44         # within this of the rooms it is solid
HALO_FAR = 124         # and by here it is gone
BACKDROP = (7, 6, 9)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) / 16.0 + 1.0 / 32.0


def outside(g):
    """The canvas round the rooms: the backdrop's flat colours, joined to the picture's edge."""
    from scipy import ndimage
    back = np.all(g == 0, axis=2) | np.all(g == np.array(BACKDROP, np.uint8), axis=2)
    lab, _n = ndimage.label(back)
    edge = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
    return np.isin(lab, edge[edge != 0])


def halo_of(away):
    """The rooms' dark fading into the land's rock: the backdrop's colour, solid near the rooms, dithered out in
    two-pixel steps. It is gone by its own edges, and at the picture's bottom edge, where the land begins; and
    there is none in front of the gate."""
    from scipy import ndimage
    P = HALO_PAD
    out = np.ones((H + P, W + 2 * P), bool)
    out[P:, P:P + W] = away
    d = ndimage.distance_transform_edt(out)
    a = np.clip((HALO_FAR - d) / float(HALO_FAR - HALO_NEAR), 0.0, 1.0)
    yy, xx = np.mgrid[0:out.shape[0], 0:out.shape[1]]
    rim = np.minimum(np.minimum(xx, out.shape[1] - 1 - xx), np.minimum(yy, out.shape[0] - 1 - yy))
    a *= np.clip(rim / 36.0, 0.0, 1.0)
    on = out & (a > BAYER[(yy // 2) % 4, (xx // 2) % 4])
    gx = GATE_COL * T + T // 2 + P
    on[(ROWS * T + P):, gx - 2 * T:gx + 2 * T] = False
    pic = np.zeros(out.shape + (4,), np.uint8)
    pic[on] = BACKDROP + (255,)
    return pic


def cut(name, a):
    save_png(Image.fromarray(a, "RGBA" if a.shape[2] == 4 else "RGB"), os.path.join(OUT, name + ".png"))
    return REL + name + ".png"


def piece(name, src, at):
    """A sprite of the art thread's, copied as it is: {file, x, y, w, h} in joined pixels."""
    a = rgba(src)
    return {"file": cut(name, a), "x": int(at[0]), "y": int(at[1]), "w": int(a.shape[1]), "h": int(a.shape[0])}


def changed(a, b, box):
    """The pixels of `a` inside `box` that differ from `b`, as a picture with the rest clear."""
    x0, y0, x1, y1 = box
    out = np.zeros((y1 - y0, x1 - x0, 4), np.uint8)
    part = a[y0:y1, x0:x1]
    diff = np.any(part != b[y0:y1, x0:x1], axis=2)
    out[diff, :3] = part[diff]
    out[diff, 3] = 255
    return out, diff


def rects_of(mask):
    """A mask as few rectangles: runs along each row, joined downwards while they stay the same."""
    out = []
    open_runs = {}
    for y in range(mask.shape[0] + 1):
        runs = set()
        if y < mask.shape[0]:
            row = np.concatenate(([0], mask[y].astype(np.int8), [0]))
            d = np.diff(row)
            runs = set(zip(np.nonzero(d == 1)[0].tolist(), np.nonzero(d == -1)[0].tolist()))
        for r in list(open_runs):
            if r not in runs:
                out.append([r[0], open_runs.pop(r), r[1], y])
        for r in runs:
            if r not in open_runs:
                open_runs[r] = y
    return out


def hoard_mouth(tp):
    """The hoard's gate with its bars gone: what the game lays over the floor picture once he is beaten, UNDER the
    lifting bars (version 126; Darren, 15 December: "hoard chest gate doesnt open when hes been beat"). The art
    thread's base has the shut bars painted into it and its rise frames are clear between the bars, so laid over the
    base alone the bars never looked open. Behind the bars is the stone front of the chest's stand: it is taken from
    the picture Darren approved the hoard on (approved_hoard/A_hoard_open.png, where the bars are up), and made as
    dark as this room's stone, row by row, from what shows between the base's bars (Claude's toning: the two
    paintings are lit differently). The floor at the gate's foot is the base's own, filled in under the bars' tips
    from the pixel beside. Returns {file, x, y, w, h} in joined pixels."""
    TP = tp["pieces"]
    q = TP["hoard_bars_rise_0"]
    base = rgba(LAYERS + "throne_room/throne_room_base_gate_open.png")
    bars = rgba(LAYERS + "throne_room/" + q["file"])[..., 3] > 0
    frame = rgba(LAYERS + "throne_room/" + TP["hoard_bars_open"]["file"])[..., 3] > 0     # posts and lintel
    ref = rgba(ARENA + "approved_hoard/A_hoard_open.png")
    X, Y = int(q["x"]), int(q["y"])
    RX, RY = 627, 197                       # where the same gate stands in the approved picture (its posts matched)
    FLOOR = 103                             # from this row of the piece down, the room's floor shows, not the stand
    H, W = bars.shape
    reg = base[Y:Y + H, X:X + W, :3].astype(float)
    face = ref[RY:RY + H, RX:RX + W, :3].astype(float)
    gap = ~bars
    inside = np.zeros((H, W), bool)         # between the posts, under the lintel
    top = int(np.where(frame[:, W // 2])[0].max()) + 1
    for r in range(top, H):
        o = np.where(frame[r])[0]
        left = int(o[o < W // 2].max()) if (o < W // 2).any() else -1
        right = int(o[o > W // 2].min()) if (o > W // 2).any() else W
        inside[r, left + 1:right] = True
    rows = [r for r in range(top, FLOOR) if (gap[r] & inside[r]).sum() >= 20]
    gain = np.zeros((H, 3))
    for c in range(3):
        ratio = [reg[r][gap[r] & inside[r]][:, c].mean() / max(face[r][gap[r] & inside[r]][:, c].mean(), 1.0) for r in rows]
        k, b = np.polyfit(rows, ratio, 1)
        gain[:, c] = np.clip(k * np.arange(H) + b, 0.3, 1.5)
    toned = np.clip(face * gain[:, None, :], 0, 255)
    out = np.zeros((H, W, 4), np.uint8)
    for r in range(top, H):
        seen = np.where(gap[r] & inside[r])[0]
        for x in np.where(inside[r])[0]:
            if r < FLOOR or seen.size == 0:
                v = toned[r, x]
            else:
                v = reg[r, seen[np.abs(seen - x).argmin()]]
            out[r, x, :3] = v
            out[r, x, 3] = 255
    at = th(X, Y)
    return {"file": cut("throne_bars_mouth", out), "x": int(at[0]), "y": int(at[1]), "w": W, "h": H}


def main():
    look = sys.argv[sys.argv.index("--look") + 1] if "--look" in sys.argv else ""
    os.makedirs(OUT, exist_ok=True)
    if "--mouth" in sys.argv:
        # Only the hoard's gate without its bars (version 126), into the book as it stands.
        path = os.path.join(OUT, "dungeon.json")
        book = json.load(open(path))
        book["throne"]["bars_mouth"] = hoard_mouth(json.load(open(LAYERS + "throne_room/pieces.json")))
        with open(path, "w") as f:
            json.dump(book, f, indent=1, sort_keys=True)
            f.write("\n")
        print("the hoard's gate without its bars:", book["throne"]["bars_mouth"])
        return
    for f in os.listdir(OUT):
        # (Not the falling scrap's lumps, chunk_<n>.png: those are cut_grabbed.py's, in the same folder.)
        if (f.endswith(".png") or f.endswith(".json")) and not f.startswith("chunk_"):
            os.remove(os.path.join(OUT, f))
    sp = json.load(open(LAYERS + "scrapyard/pieces.json"))
    tp = json.load(open(LAYERS + "throne_room/pieces.json"))
    P = sp["pieces"]
    TP = tp["pieces"]
    opened = joined(rgb(LAYERS + "throne_room/throne_room_base_gate_open.png"), rgb(LAYERS + "scrapyard/scrapyard_base_all_gates_open.png"))
    start = joined(rgb(LAYERS + "throne_room/throne_room_base_gate_shut.png"), rgb(LAYERS + "scrapyard/scrapyard_base.png"))
    book = {"note": "Version 122: the approved Scrapyard dungeon, cut by tools/new_art/cut_scrapyard.py from the art thread's hand-off. Positions are pixels of the joined picture (40 a tile).",
            "size": [W, H], "tile": T, "gate_col": GATE_COL, "rows": ROWS, "rooms": ROOMS, "lamps": LAMPS, "chests": CHESTS,
            "traps": TRAPS, "no_nav": NO_NAV}

    # The ground, in two pieces (no picture taller than 2048). The canvas round the rooms is not part of it: the
    # land's own rock shows there, with the rooms' dark fading out into it (the halo, laid under the ground).
    away = outside(opened)
    ground = np.dstack([opened, np.where(away, 0, 255).astype(np.uint8)])
    ground[away, :3] = 0
    book["ground"] = []
    for i, (y0, y1) in enumerate(((0, 1900), (1900, H))):
        book["ground"].append({"file": cut("ground_%d" % i, ground[y0:y1]), "y": y0, "h": y1 - y0})
    halo = halo_of(away)
    book["halo"] = []
    for i, (y0, y1) in enumerate(((0, 1980), (1980, halo.shape[0]))):
        book["halo"].append({"file": cut("halo_%d" % i, halo[y0:y1]), "x": -HALO_PAD, "y": y0 - HALO_PAD, "h": y1 - y0})

    # The gates. A frame is the gate's own posts and lintel (the art thread's gate, made taller as it made it: its
    # code/s9.py), cut from the open picture; the bars are what differs between shut and open inside the gate's box.
    fa = rgba(ARENA + "states/gate_open_wall.png")
    tall = np.concatenate([fa[:90], fa[90 - 24:90], fa[90:]], 0)
    gates = {}
    gate_boxes = []
    shut = start.copy()
    e = sp["gates"]["entrance_horn"]["shut_sprite"]             # both pictures show the way in open: its bars are a sprite
    bars = rgba(LAYERS + "scrapyard/" + e["file"])
    ex, ey = sc(e["x"], e["y"])
    part = shut[ey:ey + bars.shape[0], ex:ex + bars.shape[1]]
    on = bars[: part.shape[0], :, 3] > 0
    part[on] = bars[: part.shape[0]][on][:, :3]
    table = {name: sp["gates"][theirs] for name, theirs in GATES.items()}
    tr = tp["gates"]["throne_entrance"]["rect_changes_shut_open"]
    table["throne"] = {"gate_foot": [tr[0] - 38 + 96, tr[1] - 1 - 63 + tall.shape[0] - 1], "frame_xy": [tr[0] - 38, tr[1] - 1 - 63],
                       "rect_changes_shut_open": tr, "throne": True}
    for name, g in table.items():
        to = th if g.get("throne") else sc
        foot = to(*g["gate_foot"])
        fx, fy = to(*g["frame_xy"])
        r = g["rect_changes_shut_open"]
        bx, by = to(r[0], r[1])
        box = [bx, by, bx + r[2], min(by + r[3], H)]
        frame = np.zeros((tall.shape[0], tall.shape[1], 4), np.uint8)
        hh = min(tall.shape[0], H - fy)
        frame[:hh, :, :3] = opened[fy:fy + hh, fx:fx + tall.shape[1]]
        frame[:hh, :, 3] = tall[:hh, :, 3]
        frame[:, :, :3][frame[:, :, 3] == 0] = 0
        b, _ = changed(shut, opened, box)
        gates[name] = {"foot": foot, "frame": {"file": cut("gate_%s_frame" % name, frame), "x": fx, "y": fy},
                       "bars": {"file": cut("gate_%s_bars" % name, b), "x": box[0], "y": box[1], "w": box[2] - box[0], "h": box[3] - box[1]},
                       "block": [box[0] - 2, foot[1] - 26, box[2] + 2, foot[1] - 2]}
        gate_boxes.append(box)
    book["gates"] = gates

    # What hides a part nobody has reached: the start picture's pixels where they differ from the open one (not the
    # gates' own bars).
    covers = {}
    for name, box in (("upper", [40, 1030, 1220, 1420]), ("maze", [1240, 1470, 1780, 2060])):
        c, diff = changed(start, opened, box)
        for gb in gate_boxes:
            x0, y0 = max(gb[0], box[0]) - box[0], max(gb[1], box[1]) - box[1]
            x1, y1 = min(gb[2], box[2]) - box[0], min(gb[3], box[3]) - box[1]
            if x1 > x0 and y1 > y0:
                c[y0:y1, x0:x1] = 0
        ys, xs = np.nonzero(c[:, :, 3])
        c = c[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        covers[name] = {"file": cut("cover_" + name, c), "x": box[0] + int(xs.min()), "y": box[1] + int(ys.min())}
    book["covers"] = covers

    # Feet and walls. A tile is floor if feet may go anywhere on it; what is solid on such tiles is given as boxes.
    walk = np.zeros((H, W), bool)
    for x0, y0, x1, y1 in WALK:
        walk[y0:y1, x0:x1] = True
    floor = np.zeros((H // T, W // T), bool)
    for ty in range(H // T):
        for tx in range(W // T):
            floor[ty, tx] = walk[ty * T:(ty + 1) * T, tx * T:(tx + 1) * T].any()
    solid = np.kron(floor, np.ones((T, T), bool)) & ~walk
    for x0, y0, x1, y1 in SOLID:
        if 38 <= x1 - x0 <= 44 and 24 <= y1 - y0 <= 33:
            # A brazier (the table has its legs): its bowl of coals too, which is wider and stands BRAZIER_UP over them.
            # It is painted into the floor, so whoever stood behind its legs would be drawn over the bowl.
            x0, y0, x1 = x0 - BRAZIER_OUT, y0 - BRAZIER_UP, x1 + BRAZIER_OUT
        solid[y0:y1, x0:x1] = True
    book["floor"] = [[int(x), int(y)] for y, x in zip(*np.nonzero(floor))]
    book["blocks"] = [[int(v) for v in r] for r in rects_of(solid)]
    # A tile the enemies' way-finding may not use: one whose middle part is mostly solid.
    stop = []
    for ty, tx in zip(*np.nonzero(floor)):
        if solid[ty * T + 8:(ty + 1) * T - 8, tx * T + 8:(tx + 1) * T - 8].mean() > 0.45:
            stop.append([int(tx), int(ty)])
    book["nav_stop"] = stop

    # The Crane Yard's pieces.
    poses = ["E", "ENE", "NE", "NNE", "NNW", "NW", "WNW", "W"]
    crane = {"poses": [], "centre": sc(720, 1440), "foot": sc(720, 1470)}
    for p in poses:
        e = {"name": p, "order": P["crane_" + p]["draw_order"]}
        for part_name in ("crane", "load", "load_shadow"):
            q = P["%s_%s" % (part_name, p)]
            e[part_name] = piece("%s_%s" % (part_name, p), LAYERS + "scrapyard/" + q["file"], sc(q["x"], q["y"]))
        if "crane_%s_mast_front" % p in P:
            q = P["crane_%s_mast_front" % p]
            e["mast_front"] = piece("crane_%s_front" % p, LAYERS + "scrapyard/" + q["file"], sc(q["x"], q["y"]))
        crane["poses"].append(e)
    crane["capstan"] = [piece("capstan_%d" % i, LAYERS + "scrapyard/" + P["capstan_%d" % i]["file"], sc(P["capstan_%d" % i]["x"], P["capstan_%d" % i]["y"])) for i in range(7)]
    crane["capstan_at"] = sc(390, 1480)
    for key, theirs in (("crate", "crate_with_key_start"), ("crate_placed", "crate_with_key_under_load"), ("smashed", "crate_smashed_with_load"),
                        ("key", "key_on_floor"), ("padlock", "padlock_crane_house"), ("fall_top", "load_falling_top"), ("fall_bottom", "load_falling_bottom")):
        q = P[theirs]
        crane[key] = piece(theirs, LAYERS + "scrapyard/" + q["file"], sc(q["x"], q["y"]))
        if "ground" in q:
            crane[key]["ground"] = sc(*q["ground"])
    crane["crate_box"] = [100, 58]          # how wide and deep the crate stands on the floor (its ground point is the middle of its front)
    book["crane"] = crane

    # The three levers.
    levers = {}
    for name, theirs, foot in (("gatehouse", "kennel_pen", [1196, 3236]), ("crane", "crane_house", [1190, 2294]), ("furnace", "maze_end", [1317, 1962])):
        levers[name] = {"foot": foot, "frames": []}
        for i in range(5):
            q = P["lever_%s_f%d" % (theirs, i)]
            levers[name]["frames"].append(piece("lever_%s_%d" % (name, i), LAYERS + "scrapyard/" + q["file"], sc(q["x"], q["y"])))
    book["levers"] = levers

    # The fire jets.
    fj = sp["fire_jets"]
    jets = {"pairs": [], "flames": [], "burn": 1.5, "rest": 1.5, "fps": 10, "grow": [0.35, 0.7, 1.0]}
    for p in sorted(fj["pairs"], key=lambda q: q["order_from_gate"]):
        jets["pairs"].append({"grates": [sc(*g) for g in p["grates"]], "beat": int(p["burns_in_beat"]), "order": int(p["order_from_gate"])})
    for i, f in enumerate(fj["flame_frames"]):
        a = rgba(LAYERS + "scrapyard/" + f["file"])
        jets["flames"].append({"file": cut("flame_%d" % i, a), "w": int(a.shape[1]), "h": int(a.shape[0])})
    book["jets"] = jets

    # The Throne Room's pieces.
    throne = {"seat": th(*TP["rattlecrown_seated"]["canvas_top_left"]), "seat_light": TP["rattlecrown_seated"]["light_multiply_rgb"],
              "skull": th(TP["floor_skull_bare"]["x"] + 15, TP["floor_skull_bare"]["y"] + 32)}
    for key, theirs in (("skull_bare", "floor_skull_bare"), ("chest_open", "chest_open"), ("bars_open", "hoard_bars_open"),
                        ("door_left", "side_door_left_open"), ("door_right", "side_door_right_open")):
        q = TP[theirs]
        throne[key] = piece("throne_" + key, LAYERS + "throne_room/" + q["file"], th(q["x"], q["y"]))
    throne["bars_rise"] = [piece("throne_bars_%d" % i, LAYERS + "throne_room/" + TP["hoard_bars_rise_%d" % i]["file"],
                                 th(TP["hoard_bars_rise_%d" % i]["x"], TP["hoard_bars_rise_%d" % i]["y"])) for i in range(7)]
    throne["bars_mouth"] = hoard_mouth(tp)  # (version 126: what is behind the bars, laid under them as they lift)
    throne["hoard"] = th(970, 335)          # the foot of the hoard's bars, in the middle
    throne["doors"] = [th(256 + 54, 207 + 127), th(1006 + 54, 207 + 127)]   # the side doors' feet
    throne["land"] = [throne["seat"][0] - 59 + 157, throne["seat"][1] - 105 + 351]   # where his leap lands (the art thread's LAND)
    book["throne"] = throne

    # The elites' seats (approved_elite_seats/): each get-up as a strip, where its canvas lies, and where its feet
    # are in a frame when it stands (so the game's own elite steps out of the last frame).
    seats = {}
    for name, stem, anchor, fwd in (("brute", "brute_elite", (448, 408), 0), ("slinger", "slinger_elite", (813, 402), 30)):
        fr = [rgba(ARENA + "approved_elite_seats/frames/%s_getup_4701_%d.png" % (stem, i)) for i in range(9)]
        bb = Image.fromarray(fr[0]).getbbox()
        at = (anchor[0] - (bb[0] + bb[2]) // 2, anchor[1] - bb[3])
        last = Image.fromarray(fr[-1]).getbbox()
        strip = np.concatenate(fr, 1)
        seats[name] = {"file": cut("seat_" + name, strip), "frames": 9, "ms": 100, "at": th(*at), "w": int(fr[0].shape[1]), "h": int(fr[0].shape[0]),
                       "feet": [(last[0] + last[2]) // 2, last[3]], "forward": fwd, "breathe": 400}
    seats["hound"] = {"at": th(484, 390), "canvas": 116, "feet": [58, 100], "ring": th(491, 425), "foot": th(494, 450),
                      "collar": {"sleep": [64, 88], "wake": [[64, 88], [64, 88], [64, 88], [70, 75], [70, 62], [72, 58], [72, 58], [72, 58]], "idle": [72, 58]},
                      "ms": 90, "sleep_ms": 180}
    seats["shadow"] = {"at": th(448, 409), "rx": 30, "ry": 10.5}
    book["seats"] = seats

    # The spike traps' own picture (version 124; approved 14 December, approved_spike_traps/): ONE trap tile's four
    # spikes on a canvas of 40 x 64 that lies 24 pixels over the tile's top; frames down, tips, half, up, kept as one
    # strip. `split` is the canvas row that parts the back pair of holes from the front pair in every frame (the game
    # sorts each pair with whoever stands by it); `rows` the two pairs' hole rows, from the tile's top.
    info = json.load(open(ARENA + "approved_spike_traps/frames/info.json"))
    fr = [rgba(ARENA + "approved_spike_traps/frames/spikes_%d.png" % i) for i in range(4)]
    assert all(f.shape[:2] == (64, 40) for f in fr) and info["tile_canvas"] == [40, 64] and info["tile_top_left_offset"] == [0, -24]
    hole_rows = sorted(set(int(h[1]) for h in info["holes_in_canvas"]))
    assert len(hole_rows) == 2, hole_rows
    split = 38
    for f in fr:        # (nothing of a frame may straddle the split: a row over it belongs to the back pair)
        drawn = np.nonzero((f[..., 3] > 0).any(axis=1))[0]
        assert all(y <= hole_rows[0] + 2 or y >= split for y in drawn), drawn
    book["spikes"] = {"file": cut("spikes", np.concatenate(fr, 1)), "frames": 4, "w": 40, "h": 64, "off": info["tile_top_left_offset"],
                      "split": split, "rows": [hole_rows[0] + info["tile_top_left_offset"][1], hole_rows[1] + info["tile_top_left_offset"][1]]}

    with open(os.path.join(OUT, "dungeon.json"), "w") as f:
        json.dump(book, f, indent=1, sort_keys=True)
        f.write("\n")
    lay_moving.lay(OUT)        # the sharp crane and the moving fires over what was just cut
    shrink_pieces.crate()      # and the caged crate at the size the game has it
    total = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT))
    print("%d files, %.1f MB; %d floor tiles, %d solid boxes, %d gates" % (len(os.listdir(OUT)), total / 1e6, len(book["floor"]), len(book["blocks"]), len(gates)))

    if look:
        os.makedirs(look, exist_ok=True)
        im = Image.fromarray(opened).convert("RGBA")
        tint = np.zeros((H, W, 4), np.uint8)
        tint[walk & ~solid] = (40, 255, 80, 70)
        tint[solid] = (255, 40, 40, 110)
        im.alpha_composite(Image.fromarray(tint, "RGBA"))
        d = ImageDraw.Draw(im)
        for g in gates.values():
            d.rectangle(g["block"], outline=(80, 160, 255, 255), width=2)
            d.rectangle([g["frame"]["x"], g["frame"]["y"], g["frame"]["x"] + 191, g["frame"]["y"] + tall.shape[0] - 1], outline=(80, 160, 255, 120))
        for x, y, r in LAMPS:
            d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=(255, 240, 60, 255))
        for c, r in CHESTS:
            d.rectangle([c * T + 4, r * T + 4, c * T + 36, r * T + 36], outline=(255, 255, 255, 255), width=2)
        for c, r, w, h in TRAPS:
            d.rectangle([c * T, r * T, (c + w) * T, (r + h) * T], outline=(255, 160, 0, 255), width=2)
        for k, (y0, y1) in enumerate(((0, 1040), (1000, 2080), (2060, 2960), (2880, 3800))):
            im.crop((0, y0, 1480, y1)).convert("RGB").save(os.path.join(look, "plan_%d.png" % k))
        im.crop((1150, 1400, 1800, 2100)).convert("RGB").save(os.path.join(look, "plan_maze.png"))
        Image.fromarray(start).save(os.path.join(look, "start.png"))


if __name__ == "__main__":
    main()
