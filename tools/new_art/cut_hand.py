#!/usr/bin/env python3
"""The weapon a new body really holds (version 121; Darren, 11 December 2026: "make it so that the player holds
whatever they forge").

Version 117 showed a new body from sheets with one of eight example weapons drawn in (tools/new_art/cut_held.py). The
plan Darren agreed on 6 December was the "hand track": the body drawn EMPTY-HANDED, and the weapon put in its fist by
the game from a track of where the fist is, how the weapon is turned, how much it points at us and whether it is in
front of the body, frame by frame. This bakes what the game needs for that, from the sprite thread's own files and
with its own code (nothing is written there, nothing is redrawn):

    art/body/hand/<body>_<kind>_under.png   the empty-handed body, drawn first
    art/body/hand/<body>_<kind>_over.png    what of the body goes back over the weapon (a fist closed on the grip;
                                            the whole body when the weapon is behind it)
    art/body/hand/<body>_sword_fx.png       the sword's slash trail, on its own
    art/body/hand/hand.json                 the track: for every frame where the hold point is, which turn, in front
                                            or behind; and each kind's list of turns
    art/swing/new/<weapon>/<group>/<part>_held[@metal].png
                                            every part picture turned every way its kind's track needs: a grid of
                                            cells (the part's own join point in the middle of each cell), the fills on
                                            top and, under them, each cell's outline halo
    art/swing/new/held_cells.json           each such sheet's cell size

The sheets' rows and columns are cut_held.py's: rows flow south, east, north then walk south, east, north; flow
columns 0-7 standing, 8-9 readying, 10-15 the blow, 16-17 back; west is east mirrored.

HOW A PART IS TURNED. As the sprite thread's handsize.hand() does it, the RotSprite way: the ink outline off, Scale2x
three times, turned with nearest neighbour, each block of the 8x picture its most seen colour (a block less than 40%
full is left clear). The approved examples were turned as ONE assembled weapon. Here each part is turned on its own,
about its own join point, so that any blade, grip and pommel can be put together by the game; the game lays the parts'
halos down first and their fills over them, which gives the weapon one outline, as the approved frames have. A part
lands within half a pixel of where it would as one piece. (Claude's choice: the other way, a sheet for every
combination of parts, would be thousands of sheets.)

    python3 tools/new_art/cut_hand.py            # everything
    python3 tools/new_art/cut_hand.py --check    # also: put the approved examples together again from the track,
                                                 #   turned as one piece, and compare them with the approved frames
    python3 tools/new_art/cut_hand.py sword      # one kind only (bodies and parts)
Needs numpy and Pillow. Nothing here runs in the game.
"""
import importlib.util, json, math, os, sys, types
from multiprocessing import Pool
sys.dont_write_bytecode = True         # (nothing is written into the art threads' folders, not even Python's caches)
import numpy as np
from PIL import Image, ImageDraw, ImageOps

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
A = "/mnt/project-files/art/"
APPROVED = A + "player-weapons-approved-v1/"
NOBOLT = A + "player-weapons-approved-v1-nobolt/"     # the staff's cast frames without the stand-in bolt (the game fires its own)
NEW = os.path.join(ROOT, "art", "swing", "new")
OUT = os.path.join(ROOT, "art", "body", "hand")
INK = (11, 10, 9)
BODIES = {"man": "him", "woman": "her"}
DIRS = ["south", "east", "north"]
COLS = 18
GRID = 12                              # cells across a part's sheet
FRAME = 19                             # the grip frame's width, in the approved pictures' pixels (parts.json: 38 / 2)
sys.path.insert(0, A + "sword-parts-40/code")
from rotsprite import scale2x          # the Art builder's own


def imp(name, path, argv, env=None):
    """One of the sprite thread's scripts as a module (they read their parts from the command line when loaded)."""
    if env:
        os.environ.update(env)
    old = sys.argv
    sys.argv = [path] + list(argv)
    sp = importlib.util.spec_from_file_location(name, path)
    m = importlib.util.module_from_spec(sp)
    sys.modules[name] = m
    sp.loader.exec_module(m)
    sys.argv = old
    return m


# ------------------------------------------------------------------------------------------------ turning a picture
def big(a):
    """Ink off, 4 px of room, Scale2x three times: the 8x picture handsize.hand turns."""
    a = a.copy()
    ink = (a[..., 0] == INK[0]) & (a[..., 1] == INK[1]) & (a[..., 2] == INK[2])
    a[ink] = 0
    a = np.pad(a, ((4, 4), (4, 4), (0, 0)))
    for _ in range(3):
        a = scale2x(a)
    return a


def turned(a8, pt, angle):
    """The 8x picture turned as handsize.hand turns it, and where the point `pt` (a pixel of the 1x picture) went."""
    im = Image.fromarray(a8)
    w0, h0 = im.size
    qx, qy = (pt[0] + 4.5) * 8, (pt[1] + 4.5) * 8
    if angle:
        im = im.rotate(angle, resample=Image.NEAREST, expand=True)
        r = math.radians(angle)
        cx, cy = w0 / 2.0, h0 / 2.0
        dx, dy = qx - cx, qy - cy
        qx = cx + dx * math.cos(r) + dy * math.sin(r) + (im.size[0] - w0) / 2.0
        qy = cy - dx * math.sin(r) + dy * math.cos(r) + (im.size[1] - h0) / 2.0
    return np.asarray(im), qx, qy


def blocks(a, block, fill=0.4):
    """Each block of the turned 8x picture as its most seen colour (handsize.hand's own rule, ties and all)."""
    h, w = a.shape[0] // block, a.shape[1] // block
    out = np.zeros((h, w, 4), np.uint8)
    if h == 0 or w == 0:
        return out
    a = a[:h * block, :w * block]
    op = (a[..., 3] > 0)
    key = (a[..., 0].astype(np.int64) << 16) | (a[..., 1].astype(np.int64) << 8) | a[..., 2].astype(np.int64)
    pal, inv = np.unique(key[op], return_inverse=True)
    if not len(pal):
        return out
    n_pal = len(pal)
    bid = (np.arange(h * block) // block)[:, None] * w + (np.arange(w * block) // block)[None, :]
    counts = np.bincount(bid[op] * n_pal + inv, minlength=h * w * n_pal).reshape(h, w, n_pal)
    total = counts.sum(-1)
    keep = total >= fill * block * block
    best = counts.argmax(-1)
    top = counts.max(-1)
    tie = keep & ((counts == top[..., None]).sum(-1) > 1)
    rgb = np.stack([(pal >> 16) & 255, (pal >> 8) & 255, pal & 255], -1).astype(np.uint8)
    out[keep, :3] = rgb[best[keep]]
    out[keep, 3] = 255
    for y, x in zip(*np.nonzero(tie)):              # (rare) the first of the equal colours met, row by row
        b = a[y * block:(y + 1) * block, x * block:(x + 1) * block].reshape(-1, 4)
        seen = {}
        for p in b[b[:, 3] > 0][:, :3]:
            t = (int(p[0]), int(p[1]), int(p[2]))
            seen[t] = seen.get(t, 0) + 1
        m = max(seen.values())
        out[y, x, :3] = next(c for c, n in seen.items() if n == m)
    return out


def halo(fill):
    """The ink outline a fill gets: every clear pixel beside it (the fill's own pixels too, to go under it)."""
    al = fill[..., 3] > 0
    n = al.copy()
    n[1:] |= al[:-1]; n[:-1] |= al[1:]; n[:, 1:] |= al[:, :-1]; n[:, :-1] |= al[:, 1:]
    out = np.zeros_like(fill)
    out[n, :3] = INK
    out[n, 3] = 255
    return out


def outlined(fill):
    out = halo(fill)
    m = fill[..., 3] > 0
    out[m] = fill[m]
    return out


def hand_pic(a, pt, angle, block, centred=True):
    """A 1x picture turned and shrunk for the hand, with NO outline: (picture, the pixel `pt` went to). `centred`:
    the point is put in the middle of its pixel first (a part turned on its own); off, it falls as handsize.hand lets
    it (the whole weapon in one piece, for --check)."""
    r, qx, qy = turned(big(a), pt, angle)
    px = py = 0
    if centred:
        px = int(round(block / 2.0 - qx)) % block
        py = int(round(block / 2.0 - qy)) % block
        r = np.pad(r, ((py, 0), (px, 0), (0, 0)))
    r = np.pad(r, ((0, block), (0, block), (0, 0)))
    out = blocks(r, block)
    return np.pad(out, ((1, 1), (1, 1), (0, 0))), (int((qx + px) / block) + 1, int((qy + py) / block) + 1)


def squash_rows(a, y0, y1, short):
    """Rows y0..y1-1 of a picture made `short` as tall (nearest), the rows under them moved up."""
    if short >= 0.999 or y1 <= y0:
        return a, y1 - y0
    top = Image.fromarray(a[y0:y1])
    nh = max(1, int(round((y1 - y0) * short)))
    top = np.asarray(top.resize((a.shape[1], nh), Image.NEAREST))
    return np.concatenate([a[:y0], top, a[y1:]], 0), nh


# ---------------------------------------------------------------------------------------- the game's part pictures
BOOK = json.load(open(os.path.join(NEW, "parts.json")))


def forge(rel):
    """A part's approved picture (the forge picture is it twice as big)."""
    a = np.asarray(Image.open(os.path.join(NEW, rel)).convert("RGBA"))
    return a[::2, ::2].copy()


def part_pictures(weapon, group):
    """Every picture of a group: (sheet name without '_forge', the book's entry) for each art and metal variant."""
    d = os.path.join(NEW, weapon, group)
    out = []
    for f in sorted(os.listdir(d)):
        if "_forge" not in f or not f.endswith(".png"):
            continue
        art, _, tail = f[:-4].partition("_forge")
        e = BOOK["crystals"].get(art) if group == "crystals" else BOOK[weapon][group].get(art)
        if e is not None:
            out.append((art, tail, e))
    return out


def half(v):
    return int(math.floor(float(v) / 2.0))


# ------------------------------------------------------------------------------------------------------- the sword
def circle(c, r, n=96):
    yy, xx = np.mgrid[:n, :n]
    return (xx - c[0]) ** 2 + (yy - c[1]) ** 2 <= r * r


def fist_over(body, FM):
    """What of the body goes back over a weapon held in front: the fist and the dark line round it."""
    if FM is None:
        return np.zeros(body.shape[:2], bool)
    ring = FM.copy()
    ring[1:] |= FM[:-1]; ring[:-1] |= FM[1:]; ring[:, 1:] |= FM[:, :-1]; ring[:, :-1] |= FM[:, 1:]
    dark = (body[..., 3] > 0) & (body[..., :3].astype(int).sum(-1) < 200)
    return FM | (ring & dark)


class Sword:
    """The sprite thread's sword (sword-redo/code/sword.py, walk-forge/code/walk.py), read for its track."""
    kind = "sword"
    canvas = (96, 96)
    box = (0, 0)
    items = {"copper_sabre": ["sabre", "copper", "wrapped_grip", "plain_pommel"],
             "bronze_broadsword": ["broadsword", "bronze", "ringed_grip", "heavy_pommel"]}
    # One size for every sword: the approved copper sabre's, by direction (sword.py BLOCK0, rounded as it rounds).
    # The sprite thread made every blade as long as the sabre in the hand; here a longer blade is longer. Claude's.
    block = {"south": 15, "east": 16, "north": 16}

    def __init__(s, who, item="copper_sabre"):
        s.who = who
        s.SR = imp("sword_%s_%s" % (who, item), A + "sword-redo/code/sword.py", s.items[item], {"WHO": who})
        s.WK = imp("walk_sword_%s_%s" % (who, item), A + "walk-forge/code/walk.py", ["sword"] + s.items[item], {"WHO": who})
        s._walk = None

    def turns(s):
        """Every (direction, angle, shortening) the track uses."""
        SR = s.SR
        out = []
        for d in DIRS:
            out.append((d, SR.IDLE_ANG[d], SR.IDLE_SHORT[d]))
            for k in range(10):
                out.append((d, SR.ANG[d][k], SR.SHORT[d][k]))
        return out

    def flow(s, d):
        """Per column 0-17: (body, over mask, fx, fx behind, at, angle, short, front)."""
        SR = s.SR
        st = {}
        out = []
        for i, (g, k, name) in enumerate(SR.frames(d)[:COLS]):
            body = SR.load(name)
            if g == "idle":
                ang, short, front = SR.IDLE_ANG[d], SR.IDLE_SHORT[d], SR.IDLE_FRONT[d]
                if "fist0" not in st:
                    n0 = "idle_%s_0" % d
                    st["fist0"] = SR.fist_at(SR.load(n0), SR.pose_pt(n0), name=n0)[1]
                    st["off"] = SR.hand_ride(d, st["fist0"])
                fist = st["fist0"] + st["off"][k]
                FM = SR.skin(body) & circle(fist, 3.4)
                at = fist + SR.IDLE_NUDGE[d]
            else:
                ang, short, front = SR.ANG[d][k], SR.SHORT[d][k], SR.FRONT[d][k]
                FM, fist = SR.fist_at(body, SR.pose_pt(name), name=name)
                at = fist
            over = fist_over(body, FM) if front else (body[..., 3] > 0)
            fx = np.zeros_like(body)
            if g == "slash" and 2 <= k <= 7:
                c, r, arcs = SR.ARCS[d]
                for (f, a0, a1, w, strong) in arcs:
                    if f == k - 2:
                        fx = np.array(SR.crescent(a0, a1, r, w, c, strong))
            out.append({"body": body, "over": over, "fx": fx, "fx_behind": d in SR.FX_BEHIND,
                        "at": (int(round(at[0])), int(round(at[1]))), "turn": (d, ang, short), "front": bool(front)})
        return out

    def walk(s, d):
        SR, WK = s.SR, s.WK
        if s._walk is None:
            s._walk = WK.prep("sword")
        fr, st, _, _ = s._walk[d]
        n0 = "idle_%s_0" % d
        fist0 = SR.fist_at(SR.load(n0), SR.pose_pt(n0), name=n0)[1]
        out = []
        for k in range(8):
            f = fist0 + st[k]
            at = f + SR.IDLE_NUDGE[d]
            body = fr[k]
            front = bool(SR.IDLE_FRONT[d])
            FM = WK.skin(body) & circle(f, 3.4)
            over = fist_over(body, FM) if front else (body[..., 3] > 0)
            out.append({"body": body, "over": over, "fx": np.zeros_like(body), "fx_behind": False,
                        "at": (int(round(at[0])), int(round(at[1]))), "turn": (d, SR.IDLE_ANG[d], SR.IDLE_SHORT[d]), "front": front})
        return out

    # --check: the example weapon as the sprite thread turned it, in one piece.
    def whole(s, turn):
        SR = s.SR
        d, ang, short = turn
        pic, pt = SR.sword_pic(d, ang, short)
        return np.array(pic), pt


# What the game calls a group's parts and where each one's own join point is. For a sword (a hammer and a staff are put
# together the same way): the blade's is the middle of its foot row, the grip's its pivot (the hold), the pommel's the
# middle of its top row.
def sword_cells(group, art, tail, entry, turns, blocks_by_dir, cut=3):
    """A sword part turned every way: {(flip, turn index): (fill, anchor)}. `cut`: the rows from this many above the
    hold upward shorten when the sword points at or away from us (sword.py sword_pic); a blade is all above it."""
    a = forge("sword/%s/%s_forge%s.png" % (group, art, tail))
    f = entry["forge"]
    at = (half(f.get("at", [0, 0])[0]), half(f.get("at", [0, 0])[1]))
    out = {}
    for flip in (0, 1):
        src = a[:, ::-1] if flip else a
        for i, (d, ang, short) in enumerate(turns):
            pic = src
            if group == "blades":
                pic, nh = squash_rows(pic, 0, pic.shape[0], short)
                pt = ((pic.shape[1] - 1) // 2, nh - 1)
            elif group == "grips":
                pv = (half(f["pivot"][0]), half(f["pivot"][1]))
                top = pv[1] - cut - at[1]                       # rows of the picture above the cut
                pic, nh = squash_rows(pic, 0, max(top, 0), short)
                px = pv[0] - at[0]
                pt = ((pic.shape[1] - 1 - px) if flip else px, nh + cut)
            else:
                px = FRAME // 2 - at[0]
                pt = ((pic.shape[1] - 1 - px) if flip else px, -at[1])
            out[(flip, i)] = hand_pic(pic, pt, ang, blocks_by_dir[d])
    return out


# ------------------------------------------------------------------------------------------------------- the staff
def pad_to(a, canvas, box):
    """A 96 x 96 picture (or mask) on a kind's canvas, at its body box."""
    w, h = canvas
    o = np.zeros((h, w) + a.shape[2:], a.dtype)
    o[box[1]:box[1] + a.shape[0], box[0]:box[0] + a.shape[1]] = a
    return o


class Staff:
    """The sprite thread's staff (staff-3d-motion/code/staff.py, her bodies staff-woman/, walk-forge/code/walk.py): the
    staff is held at a point between the fists (standing, walking) or in the upper fist (casting), tilted, and its
    shaft shortened when it tips at or away from us; in front of the body facing down or right, the fists over it;
    behind the body facing up."""
    kind = "staff"
    canvas = (144, 136)
    box = (24, 20)
    items = {"tin_crook": ["tin_crook", "apprentice", "tin", "wooden_shaft", "plain_cap", "tin", "crystal", "tin"],
             "copper_orb": ["copper_orb", "orb", "copper", "twisted_shaft", "heavy_cap", "copper", "shard", "copper"]}
    block = {"south": 10, "east": 10, "north": 10}
    _whole = {}

    def __init__(s, who, item="tin_crook"):
        s.who, s.item = who, item
        s.ST = imp("staff_%s_%s" % (who, item), A + "staff-3d-motion/code/staff.py", s.items[item])
        s.home = A + ("staff-woman/" if who == "her" else "staff-3d-motion/")
        if who == "her":
            s.ST.H = s.home
            s.ST.POSE = json.load(open(s.home + "body_raw/poses.json"))
        s.WK = imp("walk_staff_%s_%s" % (who, item), A + "walk-forge/code/walk.py", ["staff"] + s.items[item], {"WHO": who})
        s._walk = None

    def _turn(s, d, g, k):
        tilt, short, w = s.ST.params(d, g, k)
        return (d, -tilt, short), w

    def turns(s):
        out = []
        for d in DIRS:
            for g, k, _ in s.ST.frames(d)[:COLS]:
                out.append(s._turn(d, g, k)[0])
        return out

    def _frame(s, body, FU, fu, FL, fl, turn, w, front):
        ST = s.ST
        piv = fl + (fu - fl) * w
        _, q = s.whole(turn)
        # (staff.py pastes the turned staff so that its hold point's pixel lands on round(piv - q) + q.)
        at = (int(round(piv[0] - q[0])) + int(q[0]) + s.box[0], int(round(piv[1] - q[1])) + int(q[1]) + s.box[1])
        if front:
            over = fist_over(body, FU) | fist_over(body, FL)
        else:
            over = body[..., 3] > 0
        B = pad_to(body, s.canvas, s.box)
        return {"body": B, "over": pad_to(over, s.canvas, s.box), "fx": np.zeros_like(B), "fx_behind": False,
                "at": at, "turn": turn, "front": bool(front)}

    def flow(s, d):
        ST = s.ST
        out = []
        for g, k, name in ST.frames(d)[:COLS]:
            body = np.array(Image.open(ST.H + "body_raw/%s.png" % name).convert("RGBA"))
            body[body[..., 3] < 128] = 0
            body[body[..., 3] > 0, 3] = 255
            p = ST.POSE[name]
            FU, fu = ST.fist_at(body, p[ST.UP[d]])
            FL, fl = ST.fist_at(body, p[ST.LO[d]])
            turn, w = s._turn(d, g, k)
            out.append(s._frame(body, FU, fu, FL, fl, turn, w, ST.FRONT[d]))
        return out

    def walk(s, d):
        ST, WK = s.ST, s.WK
        if s._walk is None:
            s._walk = WK.prep("staff")
        fr, st, _, _ = s._walk[d]
        P0 = json.load(open(s.home + "body_raw/poses.json"))
        n0 = "idle_%s_0" % d
        b0 = WK.load(s.home + "body_raw/%s.png" % n0)
        fu0 = ST.fist_at(b0, P0[n0][ST.UP[d]])[1]
        fl0 = ST.fist_at(b0, P0[n0][ST.LO[d]])[1]
        turn, w = s._turn(d, "idle", 0)
        out = []
        for k in range(8):
            body = fr[k]
            fu, fl = fu0 + st[k], fl0 + st[k]            # (the fists' masks from the walk frame, the hold from the steady points)
            FU = ST.fist_at(body, fu)[0]
            FL = ST.fist_at(body, fl)[0]
            out.append(s._frame(body, FU, fu, FL, fl, turn, w, ST.FRONT[d]))
        return out

    def whole(s, turn):
        key = (s.item, turn)
        if key not in Staff._whole:
            d, ang, short = turn
            im, sp, _ = s.ST.staff_img(short)
            pic, q = s.ST.HS.hand(im, ang, s.ST.BLOCK, pt=sp)
            Staff._whole[key] = (np.array(pic), (int(q[0]), int(q[1])))
        return Staff._whole[key]


def staff_cells(group, art, tail, entry, turns, blocks_by_dir):
    """A staff part turned every way: {(0, turn index): (fill, anchor)}. Joining points: the head's is the middle of
    the last row of its box (its picture's last row lies on the shaft's top row), the shaft's its hold on the centre
    column, the cap's the middle of its top row, the crystal's its middle. When the staff tips at or away from us only
    what is under the head shortens (staff.py staff_img): the shaft from the second row of its box down, and the cap."""
    a = forge("staff/%s/%s_forge%s.png" % (group, art, tail))
    out = {}
    for i, (d, ang, short) in enumerate(turns):
        pic = a
        if group == "blades":
            pt = ((pic.shape[1] - 1) // 2, half(entry["forge"]["size"][1]) - 1)
        elif group == "grips":
            f = entry["forge"]
            top = 1 - half(f["at"][1])                       # the picture's row that is the box's second
            pic, _ = squash_rows(pic, top, pic.shape[0], short)
            pt = (FRAME // 2 - half(f["at"][0]), top + (half(f["pivot"][1]) - 1) * short)
        elif group == "pommels":
            f = entry["forge"]
            pic, _ = squash_rows(pic, 0, pic.shape[0], short)
            pt = (FRAME // 2 - half(f["at"][0]), -half(f["at"][1]))
        else:
            pt = ((pic.shape[1] - 1) // 2, (pic.shape[0] - 1) // 2)
        out[(0, i)] = hand_pic(pic, pt, ang, blocks_by_dir[d])
    return out


# ------------------------------------------------------------------------------------------------------ the hammer
HAMMER_ARGS = {"tin_maul": ["maul", "wooden_haft", "plain_weight", "tin"],
               "copper_warhammer": ["warhammer", "bound_haft", "heavy_weight", "copper"]}
HIT_HAFT = list(range(-135, -75, 5))       # the haft's turns for the hit seen side-on (the head stands on the ground)
STUB_TURNS = list(range(150, 215, 10))     # the bit of haft seen between the head and the fists, the hit facing down
STUB_ROWS = 26
LONG_NECK = 6                              # a head with more rows than this under its block has a long neck of its own


def hammer_swap(name, argv):
    """hammer-swap/code/swap.py as a module, WITHOUT running its tracker: track.py works its track out again and
    writes it (and a check picture) into the art thread's folder whenever it is loaded, so only its functions are
    given to swap.py here; and swap.py's own os.makedirs for its out folder is skipped."""
    if "track" not in sys.modules or not getattr(sys.modules["track"], "_stub", False):
        src = open(A + "hammer-swap/code/track.py").read()
        m = types.ModuleType("track")
        m.__file__ = A + "hammer-swap/code/track.py"
        exec(compile(src[:src.index("\nT = {d:")], m.__file__, "exec"), m.__dict__)
        m._stub = True
        sys.modules["track"] = m
    real = os.makedirs
    os.makedirs = lambda *a, **k: None
    try:
        return imp(name, A + "hammer-swap/code/swap.py", argv)
    finally:
        os.makedirs = real


class Hammer:
    """The sprite thread's hammer (hammer-swap/code/swap.py as lift_fix.py and hit_north.py ran it for the approved
    frames; her bodies and track hammer-woman/; walk-forge/code/walk.py). The hammer is held at its WRAP (6 px above
    the haft's foot) at the middle of the fists, slid down through them until the far fist clears the weight; side-on,
    when the hands are nearer the head than the wrap is, the head goes where the track says and the hands slide up.
    Tipped at or away from us only the haft shortens and the head turns its face to us. At the hit the head stands on
    the ground on its flat face (impact; facing up only its face shows between the legs: hit_north.py)."""
    kind = "hammer"
    canvas = (128, 110)
    box = (16, 14)
    items = HAMMER_ARGS
    block = {"south": 8, "east": 8, "north": 8, "south_hit": 8, "south_stub": 8, "north_hit": 8}
    lays = True
    LIFT = {"south": {9: (42, 0.74, False), 10: (22, 0.56, False), 11: (7, 0.47, False), 12: (7, 0.47, False)},
            "north": {8: (-48, 0.8, False), 9: (-20, 0.6, False), 10: (4, 0.43, True), 11: (20, 0.33, True), 12: (28, 0.29, True)}}
    HIT = {("south", 13), ("south", 14), ("south", 15), ("east", 14), ("east", 15)}

    def __init__(s, who, item="tin_maul"):
        s.who, s.item = who, item
        SW = s.SW = hammer_swap("hswap_%s_%s" % (who, item), s.items[item])
        s.TR = SW.TR
        if who == "her":
            SW.R = A + "hammer-woman/her_full_v4/"
            T = json.load(open(A + "hammer-woman/her_track_full.json"))
        else:
            T = json.load(open(SW.H + "track.json"))
        for d, fr in s.LIFT.items():                       # (lift_fix.py: the lift eased into one arc)
            for k, (a, sh, front) in fr.items():
                T[d][k] = dict(T[d][k], angle=a, short=sh, front=front)
        SW.PADT = 14
        SW.HEAD_TURN = True
        SW.KEEP_HEAD = True
        SW.T = T
        s.T, s.R0 = T, SW.R
        s.WK = imp("walk_hammer_%s_%s" % (who, item), A + "walk-forge/code/walk.py", ["hammer"] + s.items[item], {"WHO": who})
        s._walk = None
        s._flow = {}
        assert SW.WTOP == 6, SW.WTOP

    # -- the track's own numbers, as swap.py's main() makes them for the standing frames
    def _F(s, d):
        SW, TR = s.SW, s.TR
        F = [dict(f) for f in s.T[d]]
        idle = [k for k in range(8) if not F[k]["hidden"]]
        am = math.degrees(math.atan2(np.mean([math.sin(math.radians(F[k]["angle"])) for k in idle]),
                                     np.mean([math.cos(math.radians(F[k]["angle"])) for k in idle])))
        fm = np.mean([F[k]["fist_mid"] for k in idle], 0)
        tops = {k: SW.top(TR.A(s.R0 + "%s_%02d.png" % (d, k))) for k in idle}
        tm = np.mean(list(tops.values()))
        FM = {key: np.mean([F[k][key] for k in idle], 0) for key in ("fist_low", "fist_high")}
        for k in idle:
            F[k]["angle"] = am
            F[k]["short"] = 1.0
            F[k]["fist_mid"] = (fm + [0, tops[k] - tm]).tolist()
            for key in ("fist_low", "fist_high"):
                F[k][key] = (FM[key] + [0, tops[k] - tm]).tolist()
        return F, am, tm, tops

    def turns(s):
        out = []
        for d in DIRS:
            for f in s.flow(d) + s.walk(d):
                if f["turn"] is not None and f["turn"] not in out:
                    out.append(f["turn"])
        out += [("east", -90, 1.0)] if ("east", -90, 1.0) not in out else []
        out += [("east", a, 1.0) for a in HIT_HAFT if ("east", a, 1.0) not in out]
        out += [("south_hit", 0, 1.0), ("north_hit", 0, 1.0)] + [("south_stub", a, 1.0) for a in STUB_TURNS]
        return out

    def _one_piece(s, d, angle, short, headed):
        """The example hammer as swap.py's draw() turns it: (picture, the pixel its hold point is at)."""
        SW = s.SW
        img, pt = SW.IMG, SW.WRAP
        if d == "north":
            img, pt = SW.IMGN, (SW.PVN[0], SW.WRAP[1])
        if headed:
            pt = SW.HEADC
        if short < 0.95:
            Hh = SW.hd[0].height
            hb = max(2, int(round((img.height - Hh) * short)))
            top_ = SW.turn_head(img.crop((0, 0, img.width, Hh)), pt[0], short)
            bot = img.crop((0, Hh, img.width, img.height)).resize((img.width, hb), Image.NEAREST)
            im2 = Image.new("RGBA", (img.width, Hh + hb))
            im2.paste(bot, (0, Hh))
            im2.alpha_composite(top_)
            pt = (pt[0], int(round(Hh + (pt[1] - Hh) * short)))
            img = im2
        pic, q = SW.HS.hand(img, angle, block=SW.BLOCK, pt=pt)
        return np.array(pic), (int(q[0]), int(q[1]))

    def _frame(s, d, k, f, body96, src96, hit):
        SW, TR = s.SW, s.TR
        body = SW.padA(body96).astype(np.uint8)
        src = SW.padA(src96)
        f = SW.shiftf(f)
        Hc, Wc = body.shape[:2]
        bb = body[..., 3] > 0
        none = np.zeros((Hc, Wc), bool)
        out = {"body": body, "fx": np.zeros_like(body), "fx_behind": False, "lay": np.zeros_like(body), "extra": []}
        if f["hidden"]:
            out.update(under=bb, over=none, at=(0, 0), turn=None, front=True, extra=[1])
            return out
        M = TR.hammer_mask(src, body.astype(int))
        near = TR.nb(M, 2)
        sk = TR.skin(body.astype(int))
        yy, xx = np.mgrid[0:Hc, 0:Wc]
        fist = none.copy()
        for p in (f["fist_low"], f["fist_high"]):
            fist |= ((xx - p[0]) ** 2 + (yy - p[1]) ** 2 <= 3.2 ** 2) & sk
        front = bool(f["front"])
        # (Behind the body the hammer still shows over it where PixelLab's own hammer lay over it: `near`.)
        out.update(front=front, under=bb if front else (bb & near), over=fist if front else ((bb & ~near) | fist))
        short = f.get("short", 1.0)
        if d == "east":
            short = 1.0
        short = short if short < 0.95 else 1.0
        anchor = np.array(f["fist_mid"], float)
        a = math.radians(f["angle"])
        u = np.array([-math.sin(a), -math.cos(a)])                                   # towards the head
        lowest = min(float(np.dot(np.array(p_, float) - anchor, u)) for p_ in (f["fist_low"], f["fist_high"]))
        gap = SW.WTOP * 8.0 / SW.BLOCK * short + lowest - SW.FIST_R
        slid = anchor + gap * u if gap < 0 else anchor
        out["turn"] = (d, f["angle"], short)
        out["at"] = (int(round(slid[0])), int(round(slid[1])))
        lay = out["lay"]
        if hit:
            out["turn"] = None                      # (the game works the hit out from the head it is given)
            lay[:] = SW.impact(d, f, M, k)
            gy = (77 if d != "north" else 74) + SW.PADT
            if d == "east":
                lo = max((f["fist_low"], f["fist_high"]), key=lambda p: p[1])
                fm = np.array(lo, float) + [0, 1]
                out["extra"] = [3, round(float(fm[0]), 2), round(float(fm[1]), 2), gy, round(float(SW.LAND[(d, k)][0]), 2)]
            else:
                ys, xs = np.nonzero(M)
                gx = xs[ys >= ys.max() - 6].mean()
                out["extra"] = [4, round(float(anchor[0]), 2), round(float(anchor[1]), 2), round(float(gx), 2), gy]
            return out
        headed = d == "east" and f["reach"] < SW.RF
        pic, q = s._one_piece(d, f["angle"], short, headed)
        at = (int(round(f["head"][0])), int(round(f["head"][1]))) if headed else out["at"]
        P = Image.fromarray(pic)
        L = Image.fromarray(lay)
        L.paste(P, (at[0] - q[0], at[1] - q[1]), P)
        lay[:] = np.array(L)
        if d == "east":                 # (which hold a hammer takes depends on its own length: the game picks)
            out["extra"] = [2, round(float(f["reach"]), 2), int(round(f["head"][0])), int(round(f["head"][1]))]
        return out

    def _north_hit(s, k, puff):
        """hit_north.py: facing up at the hit the head's face stands on the ground just in front of the feet, behind
        the body (it shows between the legs); his body first loses PixelLab's old wooden head round his hips."""
        SW = s.SW
        PADT, PAD = SW.PADT, SW.PAD
        body = np.array(Image.open(s.R0 + "north_%02d.png" % k).convert("RGBA"))
        base = Image.new("RGBA", (SW.W, SW.HT()))
        if puff is not None:
            base.alpha_composite(puff)                       # (the dust lies behind the body facing up)
        base.alpha_composite(Image.fromarray(SW.padA(body).astype(np.uint8)))
        out = np.array(base)
        if s.who == "him":
            WOOD = {(85, 60, 49), (101, 70, 53), (120, 84, 65)}
            PANTS = {(94, 82, 66), (66, 53, 50)}
            for y in range(50, 64):
                for x in range(36, 64):
                    c = tuple(int(v) for v in body[y, x, :3])
                    if not body[y, x, 3]:
                        continue
                    if c in WOOD or (56 <= y <= 62 and 46 <= x <= 54 and c not in PANTS):
                        out[y + PADT, x + PAD] = 0
            for _ in range(3):
                a_ = out[..., 3] > 0
                kill = []
                for y in range(50 + PADT, 65 + PADT):
                    for x in range(34 + PAD, 66 + PAD):
                        if not a_[y, x] or out[y, x, :3].astype(int).sum() > 90:
                            continue
                        if (not a_[y, x - 1] and not a_[y, x + 1]) or (not a_[y - 1, x] and not a_[y + 1, x]) or \
                           sum(a_[y + dy, x + dx] for dy in (-1, 0, 1) for dx in (-1, 0, 1)) <= 3:
                            kill.append((y, x))
                for y, x in kill:
                    out[y, x] = 0
        al = body[..., 3] > 0
        ys, xs = np.nonzero(al)
        feet = ys.max()
        lo = xs[ys >= feet - 3]
        cx = (lo.min() + lo.max()) / 2.0
        # (the example's head as it sits on its haft: the haft's top row lies over the head's neck)
        plate, pmid = north_plate(np.array(SW.IMGN.crop((0, 0, SW.IMGN.width, SW.hd[0].height))), SW.PVN[0], SW.turn_head)
        gy = feet - 5
        oy = gy - plate.shape[0] + 1
        ox = int(round(cx - pmid))
        lay = np.zeros_like(out)
        ph, pw = plate.shape[:2]
        for y in range(ph):
            for x in range(pw):
                if plate[y, x, 3]:
                    Y, X = oy + y + PADT, ox + x + PAD
                    if 0 <= Y < lay.shape[0] and 0 <= X < lay.shape[1]:
                        lay[Y, X] = plate[y, x]
        bb = out[..., 3] > 0
        return {"body": out, "fx": np.zeros_like(out), "fx_behind": False, "lay": lay, "under": np.zeros_like(bb), "over": bb,
                "front": False, "turn": ("north_hit", 0, 1.0), "at": (int(round(cx)) + PAD, int(gy) + PADT), "extra": [5]}

    def flow(s, d):
        if d in s._flow:
            return s._flow[d]
        SW, TR = s.SW, s.TR
        SW.R = s.R0
        F, _, _, _ = s._F(d)
        order = list(range(len(F)))
        if d == "east":
            order = order[:15] + [14] + order[15:]            # (east smash 5 = 4 held)
        out = []
        for c, k in enumerate(order[:COLS]):
            puff = None
            if c in (14, 15):                                 # the dust, where the head lands
                fxp = A + "hammer-3d-motion/fx/%s_%d.png" % (d, c - 10)
                src_k = 14 if (d == "east" and c == 15) else c
                if (d, src_k) in s.HIT:
                    if (d, src_k) not in SW.LAND:             # (impact() notes where the head landed)
                        s._frame(d, src_k, F[src_k], TR.A(s.R0 + "%s_%02d.png" % (d, src_k)), TR.A(s.R0 + "src_%s_%02d.png" % (d, src_k)), True)
                    fx = np.zeros((SW.HT(), SW.W, 4), np.uint8)
                    SW.puff(fx, SW.LAND[(d, src_k)][0], SW.LAND[(d, src_k)][1] - 1, c - 14)
                    puff = Image.fromarray(fx)
                elif os.path.exists(fxp):
                    puff = Image.new("RGBA", (SW.W, SW.HT()))
                    puff.paste(Image.open(fxp).convert("RGBA"), (SW.PAD, SW.PADT))
            if d == "north" and k in (14, 15):
                out.append(s._north_hit(k, puff))
                continue
            f = s._frame(d, k, F[k], TR.A(s.R0 + "%s_%02d.png" % (d, k)), TR.A(s.R0 + "src_%s_%02d.png" % (d, k)), (d, k) in s.HIT)
            if puff is not None:
                f["fx"] = np.array(puff)
                f["fx_behind"] = d == "north"
            out.append(f)
        s._flow[d] = out
        return out

    def walk(s, d):
        """walk.py hammer(): the standing hold (one angle, the fists' middle) riding the step."""
        SW, TR, WK = s.SW, s.TR, s.WK
        key = "walk_" + d
        if key in s._flow:
            return s._flow[key]
        if s._walk is None:
            s._walk = WK.prep("hammer")
        F = [dict(f) for f in s.T[d]]
        idle = [k for k in range(8) if not F[k]["hidden"]]
        am = math.degrees(math.atan2(np.mean([math.sin(math.radians(F[k]["angle"])) for k in idle]),
                                     np.mean([math.cos(math.radians(F[k]["angle"])) for k in idle])))
        tops = {k: SW.top(TR.A(s.R0 + "%s_%02d.png" % (d, k))) for k in idle}
        tm = np.mean(list(tops.values()))
        b0 = np.array([0, tops[0] - tm])
        base = dict(F[0], angle=am, short=1.0, fist_mid=(np.mean([F[k]["fist_mid"] for k in idle], 0) + b0).tolist())
        for key2 in ("fist_low", "fist_high"):
            base[key2] = (np.mean([F[k][key2] for k in idle], 0) + b0).tolist()
        src0 = TR.A(s.R0 + "src_%s_00.png" % d)
        rem0 = TR.A(s.R0 + "%s_00.png" % d)
        M0 = TR.hammer_mask(src0, rem0)
        fr, st, _, _ = s._walk[d]
        out = []
        for k in range(8):
            body = fr[k].astype(int)
            src = fr[k].astype(int).copy()
            for y, x in zip(*np.nonzero(M0)):
                Y, X = y + st[k][1], x + st[k][0]
                if 0 <= Y < 96 and 0 <= X < 96:
                    src[Y, X] = src0[y, x]
            f = dict(base)
            for key2 in ("fist_mid", "fist_low", "fist_high", "head"):
                f[key2] = (np.array(f[key2], float) + st[k]).tolist()
            out.append(s._frame(d, k, f, body, src, False))
        s._flow[key] = out
        return out


def head_block(a):
    """The rows of a head's block: the first run of rows more than 8 px across."""
    cnt = (a[..., 3] > 0).sum(1)
    wide = np.nonzero(cnt > 8)[0]
    if not len(wide):
        return 0, a.shape[0] - 1
    ya = yb = int(wide[0])
    while yb + 1 < a.shape[0] and cnt[yb + 1] > 8:
        yb += 1
    return ya, yb


def turn_head_any(T_, cx, s):
    """swap.py's turn_head for ANY head: as the haft tips away the head narrows, and near the top of the turn we see
    its striking face end-on, a plate as tall as the face. The same picture as theirs for the heads theirs was made
    for (the maul, the warhammer: checked by --check's own frames and `same_heads`); but theirs reads the face down
    one column two pixels in from the head's end, and on a head with spikes or curls there that column is full of
    gaps, so here the column steps inward to the first whole one."""
    e = min(1.0, max(0.0, (1.0 - s) / (1.0 - 0.47)))
    al = T_[..., 3] > 0
    rows = np.nonzero(al.sum(1) > 8)[0]
    if e < 0.2 or not len(rows):
        return T_
    ya, yb = int(rows.min()), int(rows.max())
    cols = np.nonzero(al[ya:yb + 1].any(0))[0]
    x0, x1 = int(cols.min()), int(cols.max())
    out = T_.copy()
    out[:yb + 1] = 0
    if e < 0.85:
        wd = x1 - x0 + 1
        w2 = max(5, int(round(wd * (1 - 0.6 * e / 0.85))))
        part = Image.fromarray(T_).crop((x0, ya, x1 + 1, yb + 1)).resize((w2, yb - ya + 1), Image.NEAREST)
        o = Image.fromarray(out)
        o.alpha_composite(part, (int(round(cx - (cx - x0) * w2 / wd)), ya))
        return np.array(o)

    def face(xc):
        return [y for y in range(ya, yb + 1) if al[y, xc]]

    def run(ys):
        return bool(ys) and len(ys) == max(ys) - min(ys) + 1 and len(ys) >= 0.5 * (yb - ya + 1)

    def clean(xc, ys):                               # no ink lines across it (spike roots, a curl's edge)
        return run(ys) and not any(int(T_[y, xc, :3].astype(int).sum()) < 90 for y in ys[1:-1])

    def whole(xc, step):
        if clean(xc, face(xc)):                      # (their column, as it is)
            return xc, face(xc), 0
        first = None
        for _ in range(max(1, (x1 - x0) // 2 - 1)):
            xc += step
            ys = face(xc)
            if clean(xc, ys):
                return xc, ys, yb - max(ys)
            if first is None and run(ys):
                first = (xc, ys, yb - max(ys))
        return first if first is not None else (xc, face(xc) or list(range(ya, yb + 1)), 0)
    left = len(face(x0 + 2)) >= len(face(x1 - 2))
    xc, ys, drop = whole(x0 + 2, 1) if left else whole(x1 - 2, -1)      # (drop: the plate set down on the neck)
    side = -1 if left else 1
    xe, lit = xc + 2 * side, xc + side
    fa, fb = min(ys), max(ys)
    wf = max(5, int(round((fb - fa + 1) * 0.8)))
    ox = int(round(cx - wf / 2.0)) + 1

    if not clean(xc, ys):                            # no clean column at all: its ink painted over from the rows beside
        T_ = T_.copy()
        for x in (xc, lit, xe):
            if not 0 <= x < T_.shape[1]:
                continue
            good = [y for y in range(fa + 1, fb) if al[y, x] and int(T_[y, x, :3].astype(int).sum()) >= 90]
            for y in range(fa + 1, fb):
                if good and al[y, x] and int(T_[y, x, :3].astype(int).sum()) < 90:
                    T_[y, x] = T_[min(good, key=lambda g: abs(g - y)), x]

    def at(y, x):
        return T_[y, x] if (0 <= x < T_.shape[1] and al[y, x]) else T_[y, xc]
    for y in range(fa, fb + 1):
        for c in range(wf):
            if c == 0 or c == wf - 1 or y in (fa, fb):
                px = T_[fa, xc] if y == fa else (T_[fb, xc] if y == fb else at(y, xe))
            elif c <= wf // 3:
                px = at(y, lit)
            else:
                px = T_[y, xc]
            if 0 <= ox + c < out.shape[1]:
                out[y + drop, ox + c] = px
    return out


def north_plate(head, cx, turn_head):
    """The head seen end-on, as hit_north.py takes it from swap.py's turn_head: (the plate's rows, its middle column)."""
    fa = np.array(turn_head(Image.fromarray(head), cx, 0.3)) if turn_head is not None else turn_head_any(head, cx, 0.3)
    rows = np.nonzero((fa[..., 3] > 0).sum(1) > 4)[0]
    if not len(rows):
        return fa, cx
    plate = fa[rows.min():rows.max() + 1]
    pxs = np.nonzero((plate[..., 3] > 0).any(0))[0]
    return plate, (pxs.min() + pxs.max()) / 2.0


def empty_cell():
    return np.zeros((3, 3, 4), np.uint8), (1, 1)


def hammer_cells(group, art, tail, entry, turns, blocks_by_dir):
    """A hammer part turned every way: {(flip, turn index): (fill, anchor)}, and for a head its own numbers for the
    hit. Joining points: the head's neck (the middle of its last row, which lies on the haft's top row), the haft's
    WRAP (6 px above its foot, on the centre column), the weight's top. A head is also kept mirrored (a warhammer is
    held with its flat face leading). Tipped at or away from us (short < 0.95, never side-on) the head keeps its size
    and turns its face to us (swap.py turn_head) and what is under it shortens."""
    a = forge("hammer/%s/%s_forge%s.png" % (group, art, tail))
    f = entry["forge"]
    at = (half(f.get("at", [0, 0])[0]), half(f.get("at", [0, 0])[1]))
    out, nums = {}, {}
    neck = yb = 0
    if group == "blades":                           # a head on a long neck of its own (the greathaft)
        yb = head_block(a)[1]
        neck = a.shape[0] - 1 - yb
        if neck > LONG_NECK:
            nums["long"] = neck
    for flip in ((0, 1) if group == "blades" else (0,)):
        src = np.ascontiguousarray(a[:, ::-1]) if flip else a
        for i, (d, ang, short) in enumerate(turns):
            block = blocks_by_dir[d]
            if group == "blades":
                jx = (a.shape[1] - 1) // 2
                fx_ = a.shape[1] - 1 - jx if flip else jx
                foot = (fx_, a.shape[0] - 1)
                if d == "south_hit":
                    # impact(): the head stood on a flat face, squat (0.65 of its height); its joining point here is
                    # the middle of its bottom edge (outline and all), where the ground is.
                    a2 = a[:yb + 4] if neck > LONG_NECK else a           # (a long neck is haft: only its head stands)
                    fill, q = hand_pic(a2, (jx, (a2.shape[0] - 1) // 2), 90 if flip else -90, block, centred=False)
                    ys, xs = np.nonzero(fill[..., 3] > 0)
                    fill = fill[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
                    q = (q[0] - xs.min(), q[1] - ys.min())
                    h0 = fill.shape[0] + 2                                         # (with its outline)
                    h1 = max(4, int(round(h0 * 0.65)))
                    sq = np.asarray(Image.fromarray(fill).resize((fill.shape[1], max(2, h1 - 2)), Image.NEAREST))
                    ys, xs = np.nonzero(sq[..., 3] > 0)
                    mean_x = int(round(xs.mean()))
                    out[(flip, i)] = (np.pad(sq, ((1, 2), (1, 1), (0, 0))), (mean_x + 1, sq.shape[0] + 1))
                    # where the haft's bit starts: the turning point's column, the top of the outlined head
                    nums["stub"] = nums.get("stub", {})
                    nums["stub"][str(flip)] = [int(q[0] - mean_x), -(h1 - 1)]
                elif d == "north_hit":
                    if flip:
                        out[(flip, i)] = empty_cell()
                    else:
                        plate, pmid = north_plate(a[:yb + 1] if neck > LONG_NECK else a, jx, None)
                        out[(flip, i)] = hand_pic(plate, (int(round(pmid)), plate.shape[0] - 1), 0, block)
                elif d == "south_stub":
                    out[(flip, i)] = empty_cell()
                else:
                    pic = src
                    if short < 0.95 and d != "east":
                        if neck > LONG_NECK:        # (its long neck shortens as a haft does; only its block turns)
                            pic = np.concatenate([turn_head_any(np.ascontiguousarray(src[:yb + 1]), fx_, short), src[yb + 1:]], 0)
                            pic, nh = squash_rows(pic, yb + 1, a.shape[0], short)
                            foot = (fx_, yb + nh)
                        else:
                            pic = turn_head_any(src, fx_, short)
                    out[(flip, i)] = hand_pic(pic, foot, ang, block)
                    fill, q = out[(flip, i)]
                    ys, xs = np.nonzero(fill[..., 3] > 0)
                    if d == "east" and ang == -90 and short == 1.0:
                        nums.setdefault("below", {})[str(flip)] = int(ys.max() - q[1]) + 1          # neck to the ground
                        nums.setdefault("mid", {})[str(flip)] = round(float(xs.mean() - q[0]), 2)    # neck to its middle
                    if neck > LONG_NECK and d == "east" and ang in HIT_HAFT and short == 1.0:
                        # (a long head is swung down whole: how far under its neck it reaches, and where, at each turn)
                        low = xs[ys >= ys.max() - 2]
                        nums.setdefault("low", {}).setdefault(str(flip), {})[str(ang)] = [round(float(low.mean() - q[0]), 2), int(ys.max() - q[1]) + 1]
            elif group == "grips":
                pa = half(f["pommel_at"][1])
                px = FRAME // 2 - at[0]
                if d == "south_stub":
                    out[(flip, i)] = hand_pic(a[-at[1]:-at[1] + STUB_ROWS], (px, 0), ang, block)
                elif d in ("south_hit", "north_hit"):
                    out[(flip, i)] = empty_cell()
                else:
                    top = 1 - at[1]                                    # the picture's row that is the box's second
                    pic, _ = squash_rows(a, top, a.shape[0], short)
                    out[(flip, i)] = hand_pic(pic, (px, top + (pa - 7) * short), ang, block)
            else:
                if d in ("south_hit", "north_hit", "south_stub"):
                    out[(flip, i)] = empty_cell()
                else:
                    pic, _ = squash_rows(a, 0, a.shape[0], short)
                    out[(flip, i)] = hand_pic(pic, (FRAME // 2 - at[0], -at[1]), ang, block)
    return out, nums

# --------------------------------------------------------------------------------------------------------- the bow
BOW_ARGS = {"tin_shortbow": ["shortbow", "tin", "tin_bow_grip", "plain_string", "arrows"],
            "copper_recurve": ["recurve", "copper", "tin_bow_grip", "heavy_string", "broadhead"]}


def edge_on(a, x=None):
    """bow-swap/code/swap.py bow_img: a bow seen edge-on, each row's middle three pixels stood upright (5 wide)."""
    e = np.zeros((a.shape[0], 5, 4), np.uint8)
    for y in range(a.shape[0]):
        xs = np.nonzero(a[y, :, 3])[0]
        if len(xs):
            m = xs[len(xs) // 2]
            e[y, 1:4] = a[y, max(0, m - 1):m + 2][:3] if m + 2 <= a.shape[1] else a[y, m - 2:m + 1]
    return e


class Bow:
    """The sprite thread's bow (bow-swap/code/swap.py params() and render(); her bodies and her_params() in
    bow-woman/code/her_bow.py; walk-forge/code/walk.py bow()). The bow is held by its grip in the bow fist, flat with
    the string on top standing and walking, upright to shoot (seen edge-on facing down or up: a thin stave); its limbs
    are one of three drawn frames (at rest, half drawn, drawn); the string runs tip to tip, or through the string hand
    while drawing; side-on an arrow lies on the string, its nock in the string hand. Bow and string are in front of
    the body or behind it; the bow fist goes back over the grip, the string hand over the nock; seen from behind while
    shooting a small fist is drawn round the grip.

    A frame here: the body, what of it is under the bow and what over it (`over`: the whole body when the bow is
    behind; in front, the skin of the string hand), `top` (what is drawn last of all, over the arrow: the fists), the
    hold, the turn (always ("any", angle, 1.0, the limbs' frame, edge-on)), and for the string and the arrow
    `extra` = [string (0 none, 1 tip to tip, 2 through the string hand), the string hand's x, y, arrow (1 or 0)]."""
    kind = "bow"
    canvas = (96, 96)
    box = (0, 0)
    items = BOW_ARGS
    block = {"any": 10}
    lays = True

    def __init__(s, who, item="tin_shortbow"):
        s.who, s.item = who, item
        SW = s.SW = imp("bswap_%s_%s" % (who, item), A + "bow-swap/code/swap.py", s.items[item])
        assert SW.BLOCK == 10, SW.BLOCK
        s.HB = None
        if who == "her":
            sys.modules["swap"] = SW                    # (her_bow.py asks for it by that name)
            s.HB = imp("herbow_%s_%s" % (who, item), A + "bow-woman/code/her_bow.py", s.items[item])
        s.WK = imp("walk_bow_%s_%s" % (who, item), A + "walk-forge/code/walk.py", ["bow"] + s.items[item], {"WHO": who})
        s._walk = None
        s._made = {}

    def turns(s):
        out = []
        for d in DIRS:
            for f in s.flow(d) + s.walk(d):
                if f["turn"] not in out:
                    out.append(f["turn"])
        return out

    def _params(s, d, g, k):
        """swap.py's own numbers for a frame: (body, limbs' frame, edge-on, lean, front, grip, string hand, fist, .., drawn fist)."""
        SW = s.SW
        if s.HB is not None:
            return s.HB.her_params(d, g, k, "%s_%s_%s" % (g, d, k))
        if g != "join":
            return SW.params("%s_%s_%d" % (g, d, k), d, g, k)
        side, i = k.rsplit("_", 1)                       # (render_join)
        i = int(i)
        a, b = (("idle", 0), ("shot", 0)) if side == "in" else (("shot", 5), ("idle", 0))
        pa = SW.params("%s_%s_%d" % (a[0], d, a[1]), d, a[0], a[1])
        pb = SW.params("%s_%s_%d" % (b[0], d, b[1]), d, b[0], b[1])
        body = np.array(Image.open(SW.H + "joins/%s_%s_%d.png" % (d, side, i)).convert("RGBA"))
        ga, gb = pa[5] - np.array([0.0, SW.DOWN]), pb[5] - np.array([0.0, SW.DOWN])
        FM, fc, g0 = SW.join_grip(body, d, side, i, ga, gb)
        grip = (fc if FM is not None else g0) + np.array([0.0, SW.DOWN])
        return (body, 0, False, pa[3] + (pb[3] - pa[3]) * (i + 1) / 3.0, pa[4] if i == 0 else pb[4], grip, None, FM, fc, None)

    def _frame(s, d, P):
        """render(), layer by layer."""
        SW = s.SW
        body, f, edge, lean, front, grip, dh, FM, fc, NF = P
        body = np.asarray(body).astype(np.uint8)
        img, gp, tips = SW.bow_img(f, edge)
        ang = -lean
        bow, q = SW.place(img, gp, ang)
        tq = [SW.place(img, tp, ang)[1] for tp in tips]
        ox, oy = int(round(grip[0] - q[0])), int(round(grip[1] - q[1]))
        layer = Image.new("RGBA", (96, 96))
        if 0 <= ox and 0 <= oy and ox + bow.width <= 96 and oy + bow.height <= 96:
            layer.alpha_composite(bow, (ox, oy))
        else:
            layer.paste(bow, (ox, oy), bow)
        dr = ImageDraw.Draw(layer)
        T0 = [(tx + ox, ty + oy) for tx, ty in tq]
        string = 0
        if dh is not None:
            h = (float(dh[0]), float(dh[1]))
            dr.line([T0[0], h], fill=SW.SCOL)
            dr.line([h, T0[1]], fill=SW.SCOL)
            string = 2
        elif not edge:
            dr.line([T0[0], T0[1]], fill=SW.SCOL)
            string = 1
        AL = np.zeros((96, 96, 4), np.uint8)
        arrow = dh is not None and f > 0 and d == "east"
        if arrow:
            ai = Image.open(A + "bow-parts-40/parts/arrow_%s_%s.png" % (SW.METAL, SW.ARROW)).convert("RGBA")
            am = SW.BOOK["arrows"]["%s_%s" % (SW.METAL, SW.ARROW)]
            ar, aq = SW.place(ai, tuple(am["nock"]), 0.0)
            al = Image.new("RGBA", (96, 96))
            al.paste(ar, (int(round(dh[0] - aq[0])), int(round(dh[1] - aq[1]))), ar)
            AL = np.array(al)
        bb = body[..., 3] > 0
        none = np.zeros((96, 96), bool)
        yy, xx = np.mgrid[:96, :96]
        if front:
            under, over = bb, none
            if dh is not None:
                over = SW.skin(body) & ((xx - dh[0]) ** 2 + (yy - dh[1]) ** 2 <= 2.5 ** 2)
        else:
            under, over = none, bb
        top = np.zeros_like(body)
        if FM is not None:                               # his fist wraps the grip: the fist and its own outline
            ring = FM.copy()
            ring[1:] |= FM[:-1]; ring[:-1] |= FM[1:]; ring[:, 1:] |= FM[:, :-1]; ring[:, :-1] |= FM[:, 1:]
            dark = bb & (body[..., :3].astype(int).sum(-1) < 200)
            m3 = FM | (ring & dark)
            top[m3] = body[m3]
        if arrow:                                        # his string hand closed over the nock
            DM, _ = SW.fist_at(body, dh, 4)
            if DM is not None:
                top[DM] = body[DM]
        if NF is not None:                               # a fist (5x5, outlined) closed round the grip
            lt, dk = NF
            cx, cy = int(round(grip[0])), int(round(grip[1]))
            pat = [".###.", "#lll#", "#lld#", "#ldd#", ".###."]
            for j, row in enumerate(pat):
                for i, ch in enumerate(row):
                    X, Y = cx - 2 + i, cy - 2 + j
                    if ch == "." or not (0 <= X < 96 and 0 <= Y < 96):
                        continue
                    top[Y, X] = (11, 10, 9, 255) if ch == "#" else (tuple(int(v) for v in lt) + (255,) if ch == "l" else tuple(int(v) for v in dk) + (255,))
        hx, hy = (float(dh[0]), float(dh[1])) if dh is not None else (0.0, 0.0)
        return {"body": body, "under": under, "over": over, "top": top, "lay": np.array(layer), "after": AL,
                "fx": np.zeros_like(body), "fx_behind": False, "front": bool(front),
                "at": (ox + int(q[0]), oy + int(q[1])), "turn": ("any", round(float(ang), 3), 1.0, int(f), 1 if edge else 0),
                "extra": [string, round(hx, 3), round(hy, 3), 1 if arrow else 0]}

    def flow(s, d):
        if d in s._made:
            return s._made[d]
        seq = [("idle", k) for k in range(8)] + [("join", "in_0"), ("join", "in_1")] + [("shot", k) for k in range(6)] + \
              [("join", "out_0"), ("join", "out_1")]
        if d == "south":                                 # (the hand-off: facing down the ending is the lift played backwards)
            sw = {("shot", 5): ("shot", 0), ("join", "out_0"): ("join", "in_1"), ("join", "out_1"): ("join", "in_0")}
            seq = [sw.get(x, x) for x in seq]
        s._made[d] = [s._frame(d, s._params(d, g, k)) for g, k in seq]
        return s._made[d]

    def walk(s, d):
        key = "walk_" + d
        if key in s._made:
            return s._made[key]
        SW, WK = s.SW, s.WK
        if s._walk is None:
            s._walk = WK.prep("bow")
        _, f0, edge, lean, front, grip0, _, _, _, _ = s._params(d, "idle", 0)
        fr, st, _, _ = s._walk[d]
        out = []
        for k in range(8):
            grip = np.array(grip0, float) + st[k]
            FM, _ = SW.fist_at(fr[k], grip - np.array([0.0, SW.DOWN]), 7)
            out.append(s._frame(d, (fr[k], 0, False, lean, front, grip, None, FM, None, None)))
        s._made[key] = out
        return out


## Limbs drawn thinner in the hand than the examples, by found base: Darren, 11 December, of the greatbow in the hand
## ("just looks too chunky", then "It's the thickness of the great bow not really the size"). Each row of the stave is
## made that share as wide about its own middle (its outline kept), so its length and its bend are unchanged. The forge
## and the ground keep it as drawn.
HAND_THIN = {"greatbow": 0.6}


def thinned(a, share):
    """Each row's drawn run made `share` as wide (at least 3 px) about its middle, nearest: the outline stays."""
    if share >= 0.999:
        return a
    out = np.zeros_like(a)
    for y in range(a.shape[0]):
        xs = np.nonzero(a[y, :, 3] > 0)[0]
        if len(xs) == 0:
            continue
        x0, x1 = int(xs[0]), int(xs[-1]) + 1
        w = x1 - x0
        nw = max(min(w, 3), int(round(w * share)))
        run = Image.fromarray(np.ascontiguousarray(a[y:y + 1, x0:x1])).resize((nw, 1), Image.NEAREST)
        nx = x0 + (w - nw) // 2
        out[y, nx:nx + nw] = np.asarray(run)[0]
    return out


def bow_cells(group, art, tail, entry, turns, blocks_by_dir):
    """A bow part turned every way its track needs: {(0, turn index): (fill, anchor)}; a turn is ("any", angle, 1.0,
    the limbs' frame, edge-on). Joining points: the limbs' "grip_at", the grip's centre, the arrow's nock (an arrow
    has one cell: level, pointing ahead). Edge-on a part is its rows' middle three pixels, stood on its own line."""
    out = {}
    if group == "arrows":
        a = forge("bow/arrows/%s_forge%s.png" % (art, tail))
        nock = entry["forge"]["nock"]
        out[(0, 0)] = hand_pic(a, (half(nock[0]), half(nock[1])), 0, blocks_by_dir["any"])
        return out
    if group == "limbs":
        dr = entry["draw"]
        strip = np.asarray(Image.open(os.path.join(NEW, "bow", "limbs", "%s_draw.png" % art)).convert("RGBA"))
        fw = dr["frame"][0]
        thin = HAND_THIN.get(art.split("@")[0], 1.0)
        frames = [thinned(np.ascontiguousarray(strip[:, i * fw:(i + 1) * fw]), thin) for i in range(int(dr["frames"]))]
        pt = (int(dr["grip_at"][0]), int(dr["grip_at"][1]))
    else:
        frames = [forge("bow/grips/%s_forge%s.png" % (art, tail))]
        c = entry["forge"]["centre"]
        pt = (half(c[0]), half(c[1]))
    for i, (d, ang, short, f, edge) in enumerate(turns):
        pic = frames[min(int(f), len(frames) - 1)]
        if edge:
            out[(0, i)] = hand_pic(edge_on(pic), (2, pt[1]), ang, blocks_by_dir[d])
        else:
            out[(0, i)] = hand_pic(pic, pt, ang, blocks_by_dir[d])
    return out


RIGS = {"sword": Sword, "staff": Staff, "hammer": Hammer, "bow": Bow}
PART_CELLS = {"sword": sword_cells, "staff": staff_cells, "hammer": hammer_cells, "bow": bow_cells}
GROUPS = {"sword": ["blades", "grips", "pommels"], "staff": ["blades", "grips", "pommels", "crystals"],
          "hammer": ["blades", "grips", "pommels"], "bow": ["limbs", "grips", "arrows"]}


# ---------------------------------------------------------------------------------------------------- the sheets
def sheet_of(cells, n_var, n_turn):
    """Cells -> one picture: fills in a grid, the halos in the same grid under them. Each cell's own point is its middle."""
    r = 1
    for fill, (qx, qy) in cells.values():
        ys, xs = np.nonzero(fill[..., 3] > 0)
        if len(xs):
            r = max(r, int(np.abs(xs - qx).max()) + 1, int(np.abs(ys - qy).max()) + 1)
    c = 2 * r + 1
    n = 1 + max(v * n_turn + i for v, i in cells)
    rows = (n + GRID - 1) // GRID
    sheet = np.zeros((rows * 2 * c, GRID * c, 4), np.uint8)
    for (v, i), (fill, (qx, qy)) in cells.items():
        k = v * n_turn + i
        cell = np.zeros((c, c, 4), np.uint8)
        ys, xs = np.nonzero(fill[..., 3] > 0)
        cell[ys - qy + r, xs - qx + r] = fill[ys, xs]
        x0, y0 = (k % GRID) * c, (k // GRID) * c
        sheet[y0:y0 + c, x0:x0 + c] = cell
        sheet[y0 + rows * c:y0 + rows * c + c, x0:x0 + c] = halo(cell)
    return sheet, c


def bake_part(job):
    weapon, group, art, tail, entry, turns, blocks_by_dir = job
    cells = PART_CELLS[weapon](group, art, tail, entry, turns, blocks_by_dir)
    nums = {}
    if isinstance(cells, tuple):
        cells, nums = cells
    sheet, c = sheet_of(cells, 1 + max(v for v, _ in cells), len(turns))
    name = "%s/%s/%s_held%s.png" % (weapon, group, art, tail)
    Image.fromarray(sheet).save(os.path.join(NEW, name), optimize=True)
    return name[:-4], c, nums


def uniq(seq):
    out = []
    for t in seq:
        if t not in out:
            out.append(t)
    return out


def bake_bodies(kind, check):
    """The under, over and fx sheets and the track of one kind, both bodies. -> (the book's entry, the turns)."""
    turns = None
    bodies = {}
    for body, who in BODIES.items():
        rig = RIGS[kind](who)
        t = uniq(rig.turns())
        if turns is None:
            turns = t
        for x in t:
            if x not in turns:
                turns.append(x)
        w, h = rig.canvas
        under = np.zeros((h * 6, w * COLS, 4), np.uint8)
        over = np.zeros_like(under)
        fx = np.zeros_like(under)
        top = np.zeros_like(under)
        track = [None] * 6
        any_fx = any_top = False
        for r, d in enumerate(DIRS):
            for row, frames in ((r, rig.flow(d)), (3 + r, rig.walk(d))):
                line = []
                for c, f in enumerate(frames):
                    b = f["body"]
                    o = np.zeros_like(b)
                    o[f["over"]] = b[f["over"]]
                    u = b.copy()
                    if "under" in f:                 # (the hammer: behind the body it still shows over part of it)
                        u[~f["under"]] = 0
                    elif not f["front"]:
                        u[:] = 0                     # (behind the body: the whole body is in the over sheet)
                    y0, x0 = row * h, c * w
                    under[y0:y0 + h, x0:x0 + w] = u
                    over[y0:y0 + h, x0:x0 + w] = o
                    if f["fx"][..., 3].any():
                        fx[y0:y0 + h, x0:x0 + w] = f["fx"]
                        any_fx = True
                    if "top" in f and f["top"][..., 3].any():
                        top[y0:y0 + h, x0:x0 + w] = f["top"]
                        any_top = True
                    ti = turns.index(f["turn"]) if f["turn"] is not None else 0
                    line.append([int(f["at"][0]), int(f["at"][1]), ti, 1 if f["front"] else 0, 1 if f["fx_behind"] else 0] + list(f.get("extra", [])))
                track[row] = line
        Image.fromarray(under).save(os.path.join(OUT, "%s_%s_under.png" % (body, kind)), optimize=True)
        Image.fromarray(over).save(os.path.join(OUT, "%s_%s_over.png" % (body, kind)), optimize=True)
        if any_fx:
            Image.fromarray(fx).save(os.path.join(OUT, "%s_%s_fx.png" % (body, kind)), optimize=True)
        if any_top:
            Image.fromarray(top).save(os.path.join(OUT, "%s_%s_top.png" % (body, kind)), optimize=True)
        bodies[body] = {"cell": [w, h], "track": track, "fx": any_fx, "top": any_top}
        print(body, kind, "sheets written;", len(t), "turns")
        if check:
            check_examples(kind, who, under, over, fx, track, turns, top)
    rig = RIGS[kind]
    entry = {"blocks": rig.block, "turns": [list(t) for t in turns], "grid": GRID}
    return entry, bodies, turns


def check_examples(kind, who, under, over, fx, track, turns, top):
    """The approved examples put together again from the sheets and the track, the weapon turned in one piece as the
    sprite thread turned it: every frame must come out as the approved frame, pixel for pixel. (A hold point that falls
    exactly between two pixels was rounded by the sprite thread's code to one or the other by how wide that example's
    picture was, so one example can sit a pixel over from the track made with the other: those are counted apart.)"""
    cls = RIGS[kind]
    w, h = cls.canvas
    for item in cls.items:
        rig = cls(who, item)
        bad = near = n = 0
        for r in range(6):
            name = ("flow_%s_%%02d" if r < 3 else "walk_%s_%%d") % DIRS[r % 3]
            own = (rig.flow(DIRS[r % 3]) if r < 3 else rig.walk(DIRS[r % 3])) if getattr(rig, "lays", False) else None
            for c, t in enumerate(track[r]):
                x, y, ti, front, fxb = t[:5]
                y0, x0 = r * h, c * w
                if own is not None:              # (the hammer: the example as its own code laid it for this frame)
                    rp = APPROVED + "%s/%s/%s.png" % (who, item, name % c)
                    ref = np.array(Image.open(rp).convert("RGBA"))
                    out = Image.new("RGBA", (w, h))
                    if fxb:
                        out.alpha_composite(Image.fromarray(own[c]["fx"]))
                    out.alpha_composite(Image.fromarray(under[y0:y0 + h, x0:x0 + w]))
                    out.alpha_composite(Image.fromarray(own[c]["lay"]))
                    out.alpha_composite(Image.fromarray(over[y0:y0 + h, x0:x0 + w]))
                    if "after" in own[c]:
                        out.alpha_composite(Image.fromarray(own[c]["after"]))
                    out.alpha_composite(Image.fromarray(top[y0:y0 + h, x0:x0 + w]))
                    if not fxb:
                        out.alpha_composite(Image.fromarray(own[c]["fx"]))
                    a = np.array(out)
                    diff = int(((a != ref).any(-1) & ((a[..., 3] > 0) | (ref[..., 3] > 0))).sum())
                    n += 1
                    if diff:
                        bad += 1
                        print("   CHECK", who, item, name % c, "differs in", diff, "pixels")
                    continue
                pic, pt = rig.whole(turns[ti])
                rp = NOBOLT + "%s/%s/%s.png" % (who, item, name % c)
                if not os.path.exists(rp):
                    rp = APPROVED + "%s/%s/%s.png" % (who, item, name % c)
                ref = np.array(Image.open(rp).convert("RGBA"))
                p = Image.fromarray(pic)
                found = None
                for dx, dy in [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)]:
                    out = Image.new("RGBA", (w, h))
                    if fxb:
                        out.alpha_composite(Image.fromarray(fx[y0:y0 + h, x0:x0 + w]))
                    out.alpha_composite(Image.fromarray(under[y0:y0 + h, x0:x0 + w]))
                    lay = Image.new("RGBA", (w, h))
                    lay.paste(p, (x - pt[0] + dx, y - pt[1] + dy), p)
                    out.alpha_composite(lay)
                    out.alpha_composite(Image.fromarray(over[y0:y0 + h, x0:x0 + w]))
                    if not fxb:
                        out.alpha_composite(Image.fromarray(fx[y0:y0 + h, x0:x0 + w]))
                    a = np.array(out)
                    diff = ((a != ref).any(-1) & ((a[..., 3] > 0) | (ref[..., 3] > 0))).sum()
                    if (dx, dy) == (0, 0):
                        first = int(diff)
                    if not diff:
                        found = (dx, dy)
                        break
                n += 1
                if found is None:
                    bad += 1
                    print("   CHECK", who, item, name % c, "differs in", first, "pixels")
                elif found != (0, 0):
                    near += 1
        print("   check", who, item, ":", n - bad - near, "of", n, "frames as approved" +
              ("" if not near else ", %d more with the weapon a pixel over (a hold point between two pixels)" % near))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    check = "--check" in sys.argv
    kinds = [k for k in RIGS if not args or k in args]
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "hand.json")
    book = json.load(open(path)) if os.path.exists(path) else {"kinds": {}, "bodies": {}}
    book["note"] = ("The hand track (version 121), baked by tools/new_art/cut_hand.py from the sprite thread's files: a new "
                    "body empty-handed (<body>_<kind>_under.png), what of it goes back over the weapon (_over.png), and for "
                    "every frame [x, y, turn, in front, trail behind]: where the weapon's hold point is in the cell, which of "
                    "the kind's 'turns' ([direction, degrees from upright (+ = tip to the picture's left), shortening]) it is "
                    "turned by, whether it is in front of the body, and whether the slash trail goes behind everything. Rows "
                    "and columns as held.json's. Each part's picture turned every way is its _held sheet in art/swing/new/.")
    cells_path = os.path.join(NEW, "held_cells.json")
    cells = json.load(open(cells_path)) if os.path.exists(cells_path) else {}
    nums_path = os.path.join(NEW, "held_nums.json")
    nums = json.load(open(nums_path)) if os.path.exists(nums_path) else {}
    for kind in kinds:
        entry, bodies, turns = bake_bodies(kind, check)
        book["kinds"][kind] = entry
        for body, b in bodies.items():
            book["bodies"].setdefault(body, {})[kind] = b
        jobs = []
        for group in GROUPS[kind]:
            for art, tail, e in part_pictures(kind, group):
                jobs.append((kind, group, art, tail, e, turns, RIGS[kind].block))
        with Pool(4) as pool:
            for name, c, n in pool.imap_unordered(bake_part, jobs):
                cells[name] = c
                nums.pop(name, None)          # (a part re-baked keeps only what it gives now)
                if n:
                    nums[name] = n
        print(kind, len(jobs), "part sheets")
    text = json.dumps(book, separators=(",", ":"))          # (made whole before the file is opened)
    open(path, "w").write(text)
    text = json.dumps(dict(sorted(cells.items())), indent=0)
    open(cells_path, "w").write(text)
    text = json.dumps(dict(sorted(nums.items())), indent=0)
    open(nums_path, "w").write(text)


if __name__ == "__main__":
    main()
