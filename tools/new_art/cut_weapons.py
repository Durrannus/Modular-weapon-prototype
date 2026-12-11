#!/usr/bin/env python3
"""The new look's weapon parts for the game (version 115; Darren, 4 December 2026: "Add these into game").

The Art builder's approved parts (sword, hammer, bow and staff in tin, copper and bronze, and the found parts, all
approved 4 December) are in /mnt/project-files/art/{sword,hammer,bow,staff}-parts-40/parts/, each with a json of join
points. They are drawn at the new size, one pixel to a window pixel at 1280 x 720.

Darren, 4 Dec 20:51Z: "Sword and bow too big and the characters don't hold it right". So, as the hand-off says
(art/new-art-handoff/README.md, "In-hand size"):
    FORGE   the approved pictures, twice as big (nearest), for the forge screen and the Character page
    HAND    what a character carries: each part shrunk to about 0.57 the RotSprite way, as the Art builder's
            handsize.hand() does (outline off, Scale2x three times, each 14 x 14 block its most seen colour, a fresh
            1 px outline). Each part is shrunk on its own (the game puts a weapon together from its parts), and its
            join points are carried through the same steps, so the parts still meet.
    ICON    the approved picture as it is (a blade or a head turned to lie across, like the old icons)

Written to art/swing/new/ (pictures, and parts.json with the numbers in the game's own form; SwordArt and BowArt read
them before the old ones). A fitting (grip, pommel, haft, weight, shaft, cap, bow grip) that the Art builder drew in
each metal has a picture per metal, `<id>_<scale>@<metal>.png`; the game picks the one of the head's metal.

What is not drawn yet gets a clearly temporary stand-in here (Claude's, listed in the README): an IRON part is the tin
part in an iron ramp; the wooden sword blade and the iron staff's storm head are the old pictures (art/swing/,
version 114) scaled to the new size.

VERSION 121 (Darren, 11 December 2026: "Go"): the 9 December parts plan's art, from the weapon parts art thread's
frozen folders in /mnt/project-files/art/weapon-parts-new-40/ (its HANDOFF.md says what each holds; nothing is
written there). approved_v1: the flatbow, warbow, fork and knot in each metal. approved_v6_main_rarity: the 12 found
main parts, one look each as a common, a rare and an epic one, and an epic's three effect looks (earth, wind, damage).
approved_v7_fittings_rarity: the 24 found grips and pommel-type parts, common, rare and epic. approved_v9_uniques:
the four Highlands uniques. approved_v11_icons: the 209 icons (40 x 40) and the three slot glows. renames/: the new
names. A found part's pictures are named by its look, "<base>@<look>" (SwingBuild.art_of), since its metal is hidden;
the icons go to art/swing/new/icons/ and are listed in parts.json's "icons". The old found parts' pictures are gone.

    python3 tools/new_art/cut_weapons.py
Needs numpy and Pillow. Nothing here runs in the game.
"""
import json, os, subprocess, sys
from collections import Counter
import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
ART = "/mnt/project-files/art/"
OUT = os.path.join(ROOT, "art", "swing", "new")
OLD_AT = "16721b6"                    # version 114: the old pictures, for the stand-ins
INK = (11, 10, 9)
BLOCK = 14                            # 8x, then blocks of 14: 0.57 (handsize.hand)
METALS = ["tin", "copper", "bronze"]
TIN = ["4a473d", "545344", "80705e", "8e8e84", "a8987c", "b4b8bc", "d8dad6"]
IRON = ["26282c", "3a3e44", "50565c", "60666c", "767c82", "8e969c", "c0c6ca"]    # (Claude's stand-in ramp)
sys.path.insert(0, ART + "sword-parts-40/code")
from rotsprite import scale2x        # the Art builder's own


def rgba(path):
    return np.asarray(Image.open(path).convert("RGBA")).copy()


def old_png(rel):
    """A picture as it was in version 114 (from git), or None."""
    try:
        data = subprocess.run(["git", "-C", ROOT, "show", "%s:%s" % (OLD_AT, rel)], capture_output=True, check=True).stdout
    except subprocess.CalledProcessError:
        return None
    import io
    return np.asarray(Image.open(io.BytesIO(data)).convert("RGBA")).copy()


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def iron(a):
    """The tin ramp swapped for the iron one."""
    a = a.copy()
    for t, i in zip(TIN, IRON):
        m = (a[..., 0] == hexc(t)[0]) & (a[..., 1] == hexc(t)[1]) & (a[..., 2] == hexc(t)[2]) & (a[..., 3] > 0)
        a[m, :3] = hexc(i)
    return a


# --------------------------------------------------------------------------------------------- shrinking
class Shrunk:
    """A picture shrunk as handsize.hand does (angle 0), uncropped, with the map of a point through it."""
    def __init__(s, a, block=BLOCK, outline=True):
        a = a.copy()
        ink = (a[..., 0] == INK[0]) & (a[..., 1] == INK[1]) & (a[..., 2] == INK[2]); a[ink] = 0
        a = np.pad(a, ((4, 4), (4, 4), (0, 0)))
        for _ in range(3):
            a = scale2x(a)
        H, W = a.shape[:2]; h, w = H // block, W // block
        out = np.zeros((h + 2, w + 2, 4), np.uint8)         # (a pixel round the edge for the outline)
        for y in range(h):
            for x in range(w):
                b = a[y * block:(y + 1) * block, x * block:(x + 1) * block].reshape(-1, 4)
                op = b[b[:, 3] > 0]
                if len(op) < 0.4 * len(b): continue
                c = Counter(map(tuple, op[:, :3])).most_common(1)[0][0]
                out[y + 1, x + 1, :3] = c; out[y + 1, x + 1, 3] = 255
        if outline:
            al = out[..., 3] > 0; n = np.zeros_like(al)
            n[1:] |= al[:-1]; n[:-1] |= al[1:]; n[:, 1:] |= al[:, :-1]; n[:, :-1] |= al[:, 1:]
            o = n & ~al; out[o, :3] = INK; out[o, 3] = 255
        s.a = out; s.block = block

    def pt(s, x, y):
        return (int((x + 4.5) * 8 / s.block) + 1, int((y + 4.5) * 8 / s.block) + 1)


def bbox(a):
    ys, xs = np.nonzero(a[..., 3] > 0)
    if not len(xs):
        return 0, 0, 1, 1
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def place(a, box, w, h, dx, dy):
    """The part of `a` in box (x0, y0, x1, y1), put at (dx, dy) on a w x h picture."""
    out = np.zeros((h, w, 4), np.uint8)
    x0, y0, x1, y1 = box
    out[dy:dy + (y1 - y0), dx:dx + (x1 - x0)] = a[y0:y1, x0:x1]
    return out


WROTE = set()


def save(a, rel):
    p = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    Image.fromarray(np.ascontiguousarray(a), "RGBA").save(p)
    WROTE.add(p)


def x2(a):
    return np.kron(a, np.ones((2, 2, 1), np.uint8)) if a.ndim == 3 else a


# --------------------------------------------------------------------------------------------- heads (blade, head)
def head_pictures(srcs, foot, extra=None):
    """srcs: {metal or "": array}; foot: the join (x = the centre column, y = the foot row). Returns pictures per scale
    and metal and the numbers: a head's box puts the centre column in its middle and ends at the foot row (the grip's
    join row lies on it)."""
    extra = extra or {}
    first = next(iter(srcs.values()))
    out = {"hand": {}, "forge": {}, "icon": {}}
    nums = {}
    # HAND: shrunk
    sh = {m: Shrunk(a) for m, a in srcs.items()}
    s0 = next(iter(sh.values()))
    box = bbox(s0.a)
    fx, fy = s0.pt(*foot)
    half = max(fx - box[0], box[2] - 1 - fx)
    w = half * 2 + 1
    h = fy - box[1] + 1
    top = box[1]
    for m, s in sh.items():
        out["hand"][m] = place(s.a, (box[0], top, box[2], min(box[3], fy + 1)), w, h, half - (fx - box[0]), 0)
    nums["hand"] = {"size": [w, h - 1], "at": [0, 0]}
    for k, v in extra.items():
        px, py = s0.pt(*v)
        nums["hand"][k] = [px - fx + half + 0.5, py - top + 0.5]
    # FORGE: the approved picture twice as big
    box = bbox(first)
    fx, fy = foot
    half = max(fx - box[0], box[2] - 1 - fx)
    w = (half * 2 + 1)
    h = fy - box[1] + 1
    for m, a in srcs.items():
        out["forge"][m] = x2(place(a, (box[0], box[1], box[2], min(box[3], fy + 1)), w, h, half - (fx - box[0]), 0))
    nums["forge"] = {"size": [w * 2, (h - 1) * 2], "at": [0, 0]}
    for k, v in extra.items():
        nums["forge"][k] = [(v[0] - fx + half + 0.5) * 2, (v[1] - box[1] + 0.5) * 2]
    # ICON: the approved picture lying across, tip to the right
    for m, a in srcs.items():
        b = bbox(a)
        out["icon"][m] = np.rot90(a[b[1]:b[3], b[0]:b[2]], -1)
    ic = out["icon"][next(iter(out["icon"]))]
    nums["icon"] = {"size": [int(ic.shape[1]), int(ic.shape[0])]}
    return out, nums


def slot_rects(nums, scale, n, host):
    """Where each seat is (only the forge's old look drew them; kept so the code that asks still has an answer)."""
    w, h = nums[scale]["size"]
    k = 2 if scale == "forge" else 1
    out = []
    for i in range(n):
        y = h - (i + 1) * max(2, h // (n + 1)) if host == "head" else h - 2 - i * 3 * k
        out.append([w // 2, max(0, y), 1 * k, 1 * k])
    return out


# --------------------------------------------------------------------------------------------- fittings (grip, pommel)
class Fittings:
    """Grips, pommels and the like, all padded to one frame width per scale with the centre column in the middle."""
    def __init__(s):
        s.items = []        # (sub, id, srcs, info) ; info: top, pommel_at, pivot (approved coordinates)

    def add(s, sub, gid, srcs, info, kind):
        s.items.append((sub, gid, srcs, info, kind))

    def make(s):
        shr = {}
        hw = 1
        fw = 1
        for sub, gid, srcs, info, kind in s.items:
            sh = {m: Shrunk(a) for m, a in srcs.items()}
            s0 = next(iter(sh.values()))
            box = bbox(s0.a)
            cx = s0.pt(info["top"][0], 0)[0]
            hw = max(hw, max(cx - box[0], box[2] - 1 - cx) * 2 + 1)
            first = next(iter(srcs.values()))
            b2 = bbox(first)
            fw = max(fw, max(info["top"][0] - b2[0], b2[2] - 1 - info["top"][0]) * 2 + 1)
            shr[(sub, gid)] = sh
        s.hand_w, s.forge_w = hw, fw * 2
        pics, nums = {}, {}
        for sub, gid, srcs, info, kind in s.items:
            sh = shr[(sub, gid)]
            s0 = next(iter(sh.values()))
            box = bbox(s0.a)
            jx, jy = s0.pt(*info["top"])
            dx = (hw - 1) // 2 - jx
            h = box[3] - box[1]
            P = {"hand": {}, "forge": {}}
            for m, sa in sh.items():
                P["hand"][m] = place(sa.a, (box[0], box[1], box[2], box[3]), hw, h, box[0] + dx, 0)
            n = {"hand": {}, "forge": {}}
            at_y = box[1] - jy                                  # the picture's top, from the join row (above it: < 0)
            if kind == "grip":
                pa = s0.pt(*info["pommel_at"])[1] - jy
                pv = s0.pt(*info["pivot"])
                n["hand"] = {"size": [hw, pa], "at": [0, at_y], "pivot": [pv[0] + dx + 0.5, pv[1] - jy + 0.5], "pommel_at": [0, pa]}
            else:
                n["hand"] = {"size": [hw, h + at_y], "at": [0, at_y]}
            first = next(iter(srcs.values()))
            b2 = bbox(first)
            cx, cy = info["top"]
            fdx = (fw - 1) // 2 - cx
            fh = b2[3] - b2[1]
            for m, a in srcs.items():
                P["forge"][m] = x2(place(a, (b2[0], b2[1], b2[2], b2[3]), fw, fh, b2[0] + fdx, 0))
            fat = b2[1] - cy
            if kind == "grip":
                fpa = info["pommel_at"][1] - cy
                fpv = info["pivot"]
                n["forge"] = {"size": [fw * 2, fpa * 2], "at": [0, fat * 2], "pivot": [(fpv[0] + fdx + 0.5) * 2, (fpv[1] - cy + 0.5) * 2], "pommel_at": [0, fpa * 2]}
            else:
                n["forge"] = {"size": [fw * 2, (fh + fat) * 2], "at": [0, fat * 2]}
            P["icon"] = {m: a[b2[1]:b2[3], b2[0]:b2[2]] for m, a in srcs.items()}
            ic = next(iter(P["icon"].values()))
            n["icon"] = {"size": [int(ic.shape[1]), int(ic.shape[0])]}
            pics[(sub, gid)] = P
            nums[(sub, gid)] = n
        return pics, nums


# --------------------------------------------------------------------------------------------- the four weapons
def write(pics, sub, gid, metal_variants):
    for scale, per in pics.items():
        for m, a in per.items():
            suffix = "" if (m == "" or m == "tin" or not metal_variants) else "@" + m
            save(a, "%s/%s_%s%s.png" % (sub, gid, scale, suffix))


def old_head(rel_dir, gid, what="hand"):
    return old_png("art/swing/%s/%s_%s.png" % (rel_dir, gid, what))


# ---- the 9 December plan's parts (version 121; Darren, 11 December 2026: "Go")
NEW = ART + "weapon-parts-new-40/"
V1 = NEW + "approved_v1/parts/"                 # flatbow, warbow, fork, knot in each metal
V6 = NEW + "approved_v6_main_rarity/parts/"     # the 12 found main parts: common, rare, epic and the three quirk epics
V7 = NEW + "approved_v7_fittings_rarity/parts/" # the 24 found fittings: common, rare, epic
V9 = NEW + "approved_v9_uniques/"               # the four Highlands uniques
V11 = NEW + "approved_v11_icons/icons/"         # the 209 inventory icons and the three slot glows
LOOKS = {"common": "", "rare": "_rare", "epic": "_epic", "epic_earth": "_epic_earth", "epic_wind": "_epic_wind", "epic_damage": "_epic_damage"}
FIT_LOOKS = {"common": "", "rare": "_rare", "epic": "_epic"}
RIMS = [(44, 84, 168), (110, 56, 160), (176, 92, 28)]      # rare, epic, legendary (the art thread's FR.RIM)


def unrim(a):
    """A rare or an epic fitting was approved with its outer outline in its rarity's colour. The game puts that colour
    on when a weapon is put together (and never in the hand), so here the outline goes back to ink."""
    a = a.copy()
    vis = a[..., 3] > 0
    p = np.pad(~vis, 1, constant_values=True)
    edge = p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    for c in RIMS:
        m = vis & edge & (a[..., 0] == c[0]) & (a[..., 1] == c[1]) & (a[..., 2] == c[2])
        a[m, :3] = INK
    return a


def auto_icon(a):
    """A 40 x 40 icon for a part the art thread made none for (the arena's test parts, the training parts, arrows): its
    approved picture in the middle, shrunk the hand's way when it is too long (Claude's stand-in)."""
    b = bbox(a); a = a[b[1]:b[3], b[0]:b[2]]
    big = max(a.shape[0], a.shape[1])
    if big > 38:
        s = Shrunk(a, block=int(np.ceil(8.0 * big / 38.0)))
        b = bbox(s.a); a = s.a[b[1]:b[3], b[0]:b[2]]
        b = (0, 0, min(a.shape[1], 40), min(a.shape[0], 40)); a = a[:b[3], :b[2]]
    out = np.zeros((40, 40, 4), np.uint8)
    y = (40 - a.shape[0]) // 2; x = (40 - a.shape[1]) // 2
    out[y:y + a.shape[0], x:x + a.shape[1]] = a
    return out


class Icons:
    """Every part's 40 x 40 icon in art/swing/new/icons/: the approved one, else one made here."""
    def __init__(s, book):
        s.book = book; s.done = {}; book["icons"] = {}

    def approved(s, gid, name):
        p = V11 + "icon_%s.png" % name
        if not os.path.exists(p):
            raise SystemExit("no approved icon " + p)
        save(rgba(p), "icons/%s.png" % gid); s.book["icons"][gid] = "approved"

    def made(s, gid, a):
        if gid in s.book["icons"]:
            return
        save(auto_icon(a), "icons/%s.png" % gid); s.book["icons"][gid] = "made"


def limbs_out(book, icons, gid, a, e, standin_tips=False):
    """A bow's limbs: the strip of three frames shrunk for the hand, the rest frame for the forge."""
    fw, fh = e["frame"]
    n = int(e.get("frames", max(1, a.shape[1] // fw)))
    tips_in = e["tips"]
    if not isinstance(tips_in[0][0], list):
        # (One pair of tips for a strip of three: the Cliffstone Limbs. The drawn frames' tips move back as a
        # recurve's do: a stand-in, read only when an old-look character holds the bow.)
        tips_in = [[[t[0] - d, t[1]] for t in tips_in] for d in ((0, 2, 5)[:n])]
    frames = [a[:, i * fw:(i + 1) * fw] for i in range(n)]
    sh = [Shrunk(f) for f in frames]
    boxes = [bbox(s.a) for s in sh]
    box = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
    W, H = box[2] - box[0], box[3] - box[1]
    strip = np.concatenate([s.a[box[1]:box[3], box[0]:box[2]] for s in sh], axis=1)
    save(strip, "bow/limbs/%s_hand.png" % gid)
    g = sh[0].pt(*e["grip_at"])
    tips = []
    for i in range(n):
        t0 = sh[i].pt(*tips_in[i][0]); t1 = sh[i].pt(*tips_in[i][1])
        tips.append([[t0[0] - g[0], t0[1] - g[1]], [t1[0] - g[0], t1[1] - g[1]]])
    hand = {"frame": [W, H], "frames": n, "grip_at": [g[0] - box[0], g[1] - box[1]], "pull": max(2, round(6 * W / 11)), "tips": tips, "slots": []}
    rest = frames[0]
    save(x2(rest), "bow/limbs/%s_forge.png" % gid)
    # The three frames at the approved size, as drawn (version 121): what tools/new_art/cut_hand.py turns for a new
    # body's hand, which holds the bow at the examples' size and not shrunk.
    save(a[:, :n * fw], "bow/limbs/%s_draw.png" % gid)
    rb = bbox(rest)
    ic = np.rot90(rest[rb[1]:rb[3], rb[0]:rb[2]], -1)
    save(ic, "bow/limbs/%s_icon.png" % gid)
    icons.made(gid, ic)
    rt = tips_in[0]
    book["bow"]["limbs"][gid] = {"hand": hand, "forge": {"size": [fw * 2, fh * 2], "grip_at": [e["grip_at"][0] * 2, e["grip_at"][1] * 2],
                                                     "tips": [[rt[0][0] * 2, rt[0][1] * 2], [rt[1][0] * 2, rt[1][1] * 2]]},
                                 "draw": {"frame": [fw, fh], "frames": n, "grip_at": [e["grip_at"][0], e["grip_at"][1]], "tips": tips_in},
                                 "icon": {"size": [int(ic.shape[1]), int(ic.shape[0])]}}


def main():
    book = {"note": "The new look's weapon parts (versions 115 and 121): numbers in the game's own form for the pictures in "
                    "this folder, made by tools/new_art/cut_weapons.py from the art threads' approved parts. HAND is what a "
                    "character carries (the parts shrunk to 0.57, Darren 4 Dec 20:51Z: 'Sword and bow too big'), drawn "
                    "Art.NEW_PX world units to its pixel; FORGE the approved parts at 2x; ICON at 1x. A box's 'at' is "
                    "where its picture's top left is, from the box's own top left (a guard above its join row: < 0). A found "
                    "part's pictures are named <base>@<look> (common, rare, epic, epic_earth, epic_wind, epic_damage), a "
                    "unique's <id>@legendary (SwingBuild.art_of). 'icons' lists every part's 40 x 40 icon in icons/ "
                    "('approved': the art thread's; 'made': put together here, a stand-in).",
            "sword": {"blades": {}, "grips": {}, "pommels": {}}, "hammer": {"blades": {}, "grips": {}, "pommels": {}},
            "staff": {"blades": {}, "grips": {}, "pommels": {}}, "crystals": {}, "bow": {"limbs": {}, "grips": {}, "arrows": {}},
            "metal_fittings": {}, "standins": []}
    FIT = Fittings()
    IC = Icons(book)
    fm = json.load(open(V6 + "found_main_by_rarity.json"))
    fm.update(json.load(open(V6 + "epic_quirks.json")))
    ff = json.load(open(V7 + "found_fittings_by_rarity.json"))
    uq = json.load(open(V9 + "uniques.json"))

    def head(weapon, gid, a, foot, extra=None):
        pics, nums = head_pictures({"": a}, foot, extra)
        write(pics, weapon + "/blades", gid, False)
        book[weapon]["blades"][gid] = nums
        IC.made(gid, pics["icon"][""])

    def found_heads(weapon, prefix, bases, icon_prefix):
        """A found main part's six looks."""
        for base in bases:
            for look, suf in LOOKS.items():
                name = "%s_%s_found%s" % (prefix, base, suf)
                e = fm[name]
                gid = "%s@%s" % (base, look)
                IC.approved(gid, "%s_%s_found_%s" % (icon_prefix, base, look))
                head(weapon, gid, rgba(V6 + name + ".png"), e["foot"], {"crystal_at": e["crystal_at"]} if "crystal_at" in e else None)

    def found_fits(sub, prefix, bases, kind, icon_prefix, icon_names=None):
        """A found fitting's three looks (its rare and epic outline back to ink)."""
        for base in bases:
            for look, suf in FIT_LOOKS.items():
                name = "%s_%s_found%s" % (prefix, base, suf)
                gid = "%s@%s" % (base, look)
                IC.approved(gid, "%s_%s_found_%s" % (icon_prefix, (icon_names or {}).get(base, base), look))
                FIT.add(sub, gid, {"": unrim(rgba(V7 + name + ".png"))}, ff[name], kind)

    def test_fits(sub, folder, prefix, names, infos, kind):
        """The arena's test fittings, drawn in each metal (a weapon shows the one of its head's metal)."""
        for gid, nm in names.items():
            srcs = {m: rgba(folder + "%s_%s.png" % (prefix, n)) for m, n in zip(METALS, nm) if os.path.exists(folder + "%s_%s.png" % (prefix, n))}
            FIT.add(sub, gid, srcs, infos[nm[0]], kind)

    def made_fits(sub, folder, prefix, part, names, infos, kind, icon):
        """The one crafted fitting of a weapon, a part of its own in each metal (it shows its own metal)."""
        for m, n in zip(METALS, names):
            gid = "%s_%s" % (m, part)
            IC.approved(gid, icon % m)
            FIT.add(sub, gid, {"": rgba(folder + "%s_%s.png" % (prefix, n))}, infos[n], kind)

    # ---- SWORD
    SW = ART + "sword-parts-40/parts/"
    sj = json.load(open(SW + "sword_parts.json"))
    blades = {"tin_blade": "tin_broadsword", "tin_sabre": "tin_sabre", "tin_falchion": "tin_falchion"}
    for m in ("copper", "bronze"):
        for s in ("broadsword", "sabre", "falchion"):
            blades["%s_%s" % (m, s)] = "%s_%s" % (m, s)
    for gid, name in blades.items():
        IC.approved(gid, "sword_blade_" + name)
    for s in ("broadsword", "dagger", "falchion", "greatsword", "rapier", "sabre"):
        blades["iron_" + s] = "tin_" + s
    for gid, name in blades.items():
        a = rgba(SW + "blade_%s.png" % name)
        if gid.startswith("iron_"):
            a = iron(a); book["standins"].append("sword blade " + gid + ": the tin one in an iron ramp")
        head("sword", gid, a, sj["blades"][name]["foot"])
    a = old_head("blades", "wooden_blade", "forge")
    if a is not None:
        # The old forge picture (3x the old hand one) brought to the new forge size, and shrunk for the hand.
        b = bbox(a); a = a[b[1]:b[3], b[0]:b[2]]
        small = np.asarray(Image.fromarray(a).resize((max(1, round(a.shape[1] * 0.42)), max(1, round(a.shape[0] * 0.42))), Image.NEAREST))
        head("sword", "wooden_blade", small, ((small.shape[1] - 1) // 2, small.shape[0] - 1))
        book["standins"].append("sword blade wooden_blade: the old picture at the new size")
    found_heads("sword", "blade", ("dagger", "rapier", "greatsword"), "blade")
    IC.approved("faultline_blade@legendary", "unique_faultline_blade_legendary")
    head("sword", "faultline_blade@legendary", rgba(V9 + "blade_faultline_blade_legendary.png"), uq["blade_faultline_blade_legendary.png"]["foot"])
    test_fits("sword/grips", SW, "grip", {g: [g, "copper_" + g, "bronze_" + g] for g in ("wooden_grip", "wrapped_grip", "long_grip", "ringed_grip", "gilded_grip")}, sj["grips"], "grip")
    # (The crafted sword grip is the Rope-wrapped grip: renames.json, Darren's "Ok" of 11 December 00:27Z.)
    made_fits("sword/grips", SW, "grip", "grip", ["rope_grip", "copper_rope_grip", "bronze_rope_grip"], sj["grips"], "grip", "sword_grip_%s_rope_wrapped_grip")
    found_fits("sword/grips", "grip", ("cliffbone_grip", "ochre_grip", "quarrymans_grip"), "grip", "sword_grip")
    test_fits("sword/pommels", SW, "pommel", {g: [g, "copper_" + g, "bronze_" + g] for g in ("plain_pommel", "keen_pommel", "heavy_pommel", "light_pommel")}, sj["pommels"], "pommel")
    made_fits("sword/pommels", SW, "pommel", "knob", ["tin_knob", "copper_tin_knob", "bronze_tin_knob"], sj["pommels"], "pommel", "sword_pommel_%s_knob")
    found_fits("sword/pommels", "pommel", ("slingstone_pommel", "houndtooth_pommel", "scrapweight_pommel"), "pommel", "sword_pommel")

    # ---- HAMMER
    HM = ART + "hammer-parts-40/parts/"
    hj = json.load(open(HM + "hammer_parts.json"))
    heads = {"wooden_maul": "wooden_maul"}
    for m in METALS:
        for sh in ("maul", "warhammer", "spiked"):
            heads["%s_%s" % (m, sh)] = "%s_%s" % (m, sh)
            IC.approved("%s_%s" % (m, sh), "hammer_head_%s_%s" % (m, sh))
    for sh in ("maul", "warhammer", "spiked", "sledge"):
        heads["iron_" + sh] = "tin_" + sh
    for gid, name in heads.items():
        a = rgba(HM + "head_%s.png" % name)
        if gid.startswith("iron_"):
            a = iron(a); book["standins"].append("hammer head " + gid + ": the tin one in an iron ramp")
        head("hammer", gid, a, hj["heads"][name]["foot"])
    found_heads("hammer", "hammerhead", ("sledge", "mallet", "greathaft"), "hammerhead")
    IC.approved("cairn_head@legendary", "unique_cairn_head_legendary")
    head("hammer", "cairn_head@legendary", rgba(V9 + "hammerhead_cairn_head_legendary.png"), uq["hammerhead_cairn_head_legendary.png"]["foot"])
    test_fits("hammer/grips", HM, "haft", {g: ["tin_" + g, "copper_" + g, "bronze_" + g] for g in ("wooden_haft", "bound_haft", "studded_haft")}, hj["hafts"], "grip")
    made_fits("hammer/grips", HM, "haft", "haft", ["tin_haft", "copper_haft", "bronze_haft"], hj["hafts"], "grip", "hammer_haft_%s_plain_haft")
    found_fits("hammer/grips", "haft", ("goathorn_haft", "houndleather_haft", "moor_oak_haft"), "grip", "hammer_haft")
    test_fits("hammer/pommels", HM, "weight", {g: ["tin_" + g, "copper_" + g, "bronze_" + g] for g in ("plain_weight", "keen_weight", "heavy_weight", "light_weight")}, hj["weights"], "pommel")
    made_fits("hammer/pommels", HM, "weight", "weight", ["tin_plain_weight", "copper_plain_weight", "bronze_plain_weight"], hj["weights"], "pommel", "hammer_weight_%s_plain_weight")
    found_fits("hammer/pommels", "weight", ("boulder_weight", "ochre_weight", "slag_weight"), "pommel", "hammer_weight")

    # ---- STAFF
    ST = ART + "staff-parts-40/parts/"
    tj = json.load(open(ST + "staff_parts.json"))
    vh = json.load(open(V1 + "heads.json"))
    sheads = {"wooden_apprentice": (ST, "wooden_apprentice", tj["heads"])}
    for m in METALS:
        sheads[m + "_apprentice"] = (ST, m + "_apprentice", tj["heads"])
        IC.approved(m + "_apprentice", "staff_head_%s_crook" % m)
        for sh in ("fork", "knot"):
            sheads["%s_%s" % (m, sh)] = (V1, "%s_%s" % (m, sh), vh)
            IC.approved("%s_%s" % (m, sh), "staff_head_%s_%s" % (m, sh))
    for sh in ("apprentice", "wand", "rod", "orb"):
        sheads["iron_" + sh] = (ST, "tin_" + sh, tj["heads"])
    for gid, (folder, name, infos) in sheads.items():
        a = rgba(folder + "head_%s.png" % name)
        if gid.startswith("iron_"):
            a = iron(a); book["standins"].append("staff head " + gid + ": the tin one in an iron ramp")
        e = infos[name]
        head("staff", gid, a, e["foot"], {"crystal_at": e["crystal_at"]})
    a = old_head("staff/heads", "iron_storm", "forge")
    if a is not None:
        b = bbox(a); a = a[b[1]:b[3], b[0]:b[2]]
        small = np.asarray(Image.fromarray(a).resize((max(1, round(a.shape[1] * 0.42)), max(1, round(a.shape[0] * 0.42))), Image.NEAREST))
        head("staff", "iron_storm", small, ((small.shape[1] - 1) // 2, small.shape[0] - 1), {"crystal_at": ((small.shape[1] - 1) // 2, small.shape[0] // 4)})
        book["standins"].append("staff head iron_storm: the old picture at the new size")
    found_heads("staff", "head", ("shard", "spire", "orb"), "head")
    test_fits("staff/grips", ST, "shaft", {g: [g] for g in ("wooden_shaft", "carved_shaft", "twisted_shaft")}, tj["shafts"], "grip")
    made_fits("staff/grips", ST, "shaft", "shaft", ["tin_shaft", "copper_shaft", "bronze_shaft"], tj["shafts"], "grip", "staff_shaft_%s_plain_shaft")
    found_fits("staff/grips", "shaft", ("goathorn_shaft", "heather_shaft", "shalebone_shaft"), "grip", "staff_shaft",
               {"goathorn_shaft": "goathornhaft", "heather_shaft": "heatherhaft", "shalebone_shaft": "shalebonehaft"})
    test_fits("staff/pommels", ST, "cap", {g: ["tin_" + g, "copper_" + g, "bronze_" + g] for g in ("plain_cap", "keen_cap", "heavy_cap", "light_cap")}, tj["caps"], "pommel")
    made_fits("staff/pommels", ST, "cap", "cap", ["tin_plain_cap", "copper_plain_cap", "bronze_plain_cap"], tj["caps"], "pommel", "staff_cap_%s_end_cap")
    found_fits("staff/pommels", "cap", ("ptarmigan_cap", "old_keepers_cap", "cairnstone_cap"), "pommel", "staff_cap")
    crystals = {"sea_glass": ST + "crystal_sea_glass.png", "geode_crystal@legendary": V9 + "crystal_geode_crystal_legendary.png"}
    IC.approved("geode_crystal@legendary", "unique_geode_crystal_legendary")
    for m in ("tin", "copper", "bronze", "iron"):
        crystals[m + "_crystal"] = ST + "crystal_%s_crystal.png" % ("tin" if m == "iron" else m)
        if m != "iron":
            IC.approved(m + "_crystal", "staff_crystal_%s_crystal" % m)
    for sh in ("cluster", "shard", "spike", "ring"):
        crystals["iron_" + sh] = ST + "crystal_tin_%s.png" % sh
    for gid, path in crystals.items():
        a = rgba(path)
        if gid.startswith("iron_"):
            a = iron(a)
        b = bbox(a); a = a[b[1]:b[3], b[0]:b[2]]
        s = Shrunk(a); sb = bbox(s.a); hand = s.a[sb[1]:sb[3], sb[0]:sb[2]]
        save(hand, "staff/crystals/%s_hand.png" % gid)
        save(x2(a), "staff/crystals/%s_forge.png" % gid)
        save(a, "staff/crystals/%s_icon.png" % gid)
        IC.made(gid, a)
        book["crystals"][gid] = {"hand_size": [int(hand.shape[1]), int(hand.shape[0])], "forge_size": [int(a.shape[1]) * 2, int(a.shape[0]) * 2],
                                 "icon_size": [int(a.shape[1]), int(a.shape[0])]}

    # ---- the fittings, all to one frame width
    pics, nums = FIT.make()
    book["hand_frame"] = FIT.hand_w
    book["forge_frame"] = FIT.forge_w
    for (sub, gid), P in pics.items():
        weapon, kind = sub.split("/")
        multi = len(P["hand"]) > 1
        write(P, sub, gid, True)
        if multi:
            book["metal_fittings"]["%s/%s" % (sub, gid)] = sorted(P["hand"].keys())
        book[weapon][kind][gid] = nums[(sub, gid)]
        IC.made(gid, next(iter(P["icon"].values())))
    pommel_h = [n["hand"]["size"][1] for (sub, gid), n in nums.items() if sub.endswith("pommels")]
    book["hand_pommel_h"] = int(round(sum(pommel_h) / max(1, len(pommel_h))))
    book["forge_pommel_h"] = book["hand_pommel_h"] * 2   # (near enough: only the frame's height reads it)

    # ---- BOW
    BW = ART + "bow-parts-40/parts/"
    bj = json.load(open(BW + "bow_parts.json"))
    vl = json.load(open(V1 + "limbs.json"))["limbs"]
    limbs = {"wooden_shortbow": (BW, "wooden_shortbow", bj["limbs"])}
    for m in METALS:
        limbs[m + "_shortbow"] = (BW, m + "_shortbow", bj["limbs"])
        IC.approved(m + "_shortbow", "bow_limbs_%s_shortbow" % m)
        for sh in ("flatbow", "warbow"):
            limbs["%s_%s" % (m, sh)] = (V1, "%s_%s" % (m, sh), vl)
            IC.approved("%s_%s" % (m, sh), "bow_limbs_%s_%s" % (m, sh))
    for sh in ("shortbow", "longbow", "recurve"):
        limbs["iron_" + sh] = (BW, "tin_" + sh, bj["limbs"])
    for gid, (folder, name, infos) in limbs.items():
        a = rgba(folder + "limbs_%s.png" % name)
        if gid.startswith("iron_"):
            a = iron(a); book["standins"].append("bow " + gid + ": the tin one in an iron ramp")
        limbs_out(book, IC, gid, a, infos[name])
    for base in ("longbow", "recurve", "greatbow"):
        for look, suf in LOOKS.items():
            name = "limbs_%s_found%s" % (base, suf)
            gid = "%s@%s" % (base, look)
            IC.approved(gid, "limbs_%s_found_%s" % (base, look))
            limbs_out(book, IC, gid, rgba(V6 + name + ".png"), fm[name])
    IC.approved("cliffstone_limbs@legendary", "unique_cliffstone_limbs_legendary")
    limbs_out(book, IC, "cliffstone_limbs@legendary", rgba(V9 + "limbs_cliffstone_limbs_legendary.png"), uq["limbs_cliffstone_limbs_legendary.png"])
    book["standins"].append("bow cliffstone_limbs: its half and fully drawn frames' string ends, a recurve's")
    bgrips = {"wooden_bow_grip": (BW, ["wooden_bow_grip"], bj["grips"]["wooden_bow_grip"]), "wrapped_bow_grip": (BW, ["wrapped_bow_grip"], bj["grips"]["wrapped_bow_grip"]),
              "horn_bow_grip": (BW, ["horn_bow_grip", "copper_horn_bow_grip", "bronze_horn_bow_grip"], bj["grips"]["horn_bow_grip"])}
    for m in METALS:        # (the crafted bow grip is the metal-ringed one: renames.json)
        bgrips[m + "_bow_grip"] = (BW, [m + "_bow_grip"], bj["grips"][m + "_bow_grip"])
        IC.approved(m + "_bow_grip", "bow_grip_%s_wrapped_grip" % m)
    for base in ("ptarmigan_grip", "harehide_grip", "cliffhorn_grip"):
        for look, suf in FIT_LOOKS.items():
            name = "%s_found%s" % (base, suf)
            bgrips["%s@%s" % (base, look)] = (V7, [name], ff["grip_" + name])
            IC.approved("%s@%s" % (base, look), "bow_grip_%s_found_%s" % (base, look))
    for gid, (folder, names, e) in bgrips.items():
        srcs = {}
        for m, nm in zip(METALS, names):
            p = folder + "grip_%s.png" % nm
            if os.path.exists(p): srcs[m] = unrim(rgba(p)) if folder == V7 else rgba(p)
        sh = {m: Shrunk(a) for m, a in srcs.items()}
        s0 = sh["tin"]
        box = bbox(s0.a)
        cx, cy = s0.pt(*e["centre"])
        hx = max(cx - box[0], box[2] - 1 - cx); hy = max(cy - box[1], box[3] - 1 - cy)
        for m, s in sh.items():
            pic = place(s.a, box, hx * 2 + 1, hy * 2 + 1, hx - (cx - box[0]), hy - (cy - box[1]))
            save(pic, "bow/grips/%s_hand%s.png" % (gid, "" if m == "tin" else "@" + m))
            save(x2(srcs[m]), "bow/grips/%s_forge%s.png" % (gid, "" if m == "tin" else "@" + m))
            b = bbox(srcs[m]); save(srcs[m][b[1]:b[3], b[0]:b[2]], "bow/grips/%s_icon%s.png" % (gid, "" if m == "tin" else "@" + m))
        if len(srcs) > 1:
            book["metal_fittings"]["bow/grips/" + gid] = sorted(srcs.keys())
        IC.made(gid, srcs["tin"])
        h0, w0 = srcs["tin"].shape[:2]
        book["bow"]["grips"][gid] = {"hand": {"size": [hx * 2 + 1, hy * 2 + 1], "slots": [[0, 0]]},
                                     "forge": {"size": [w0 * 2, h0 * 2], "centre": [e["centre"][0] * 2, e["centre"][1] * 2]}}
    # The strings have no picture on a bow (the game draws a line between the tips in the string's colour): only icons.
    IC.approved("gut_string", "bow_string_gut_string")
    for base, nm in (("twisted_sinew", "twistedinew"), ("goathair_string", "goathairtring"), ("ochre_cord", "ochre_cord")):
        for look in FIT_LOOKS:
            IC.approved("%s@%s" % (base, look), "bow_string_%s_found_%s" % (nm, look))
    book["strings"] = {base: ff["string_%s_found" % base]["colours"] for base in ("twisted_sinew", "goathair_string", "ochre_cord")}
    arrows = {"wooden_arrows": "wooden_arrows"}
    for m in ("tin", "copper", "bronze", "iron"):
        arrows[m + "_arrows"] = ("tin" if m == "iron" else m) + "_arrows"
    for sh in ("broadhead", "bodkin", "fletched", "barbed"):
        arrows["iron_" + sh] = "tin_" + sh
    for gid, name in arrows.items():
        e = bj["arrows"][name]
        a = rgba(BW + "arrow_%s.png" % name)
        if gid.startswith("iron_"):
            a = iron(a)
        s = Shrunk(a); b = bbox(s.a)
        fly = s.a[b[1]:b[3], b[0]:b[2]]
        nk = s.pt(*e["nock"]); tp = s.pt(*e["tip"])
        save(fly, "bow/arrows/%s_fly.png" % gid)
        # Stuck in the ground or a wall (a stand-in): the back of the arrow, its tip buried out of sight, two frames alike.
        cut = fly[:, :max(4, fly.shape[1] * 5 // 8)]
        save(np.concatenate([cut, cut], axis=1), "bow/arrows/%s_stuck.png" % gid)
        save(x2(a), "bow/arrows/%s_forge.png" % gid)
        save(a, "bow/arrows/%s_icon.png" % gid)
        IC.made(gid, a)
        book["bow"]["arrows"][gid] = {"fly": {"size": [int(fly.shape[1]), int(fly.shape[0])], "nock": [nk[0] - b[0], nk[1] - b[1]], "tip": [tp[0] - b[0], tp[1] - b[1]]},
                                      "stuck": {"size": [int(cut.shape[1]), int(cut.shape[0])], "frames": 2},
                                      "forge": {"size": [int(a.shape[1]) * 2, int(a.shape[0]) * 2], "nock": [e["nock"][0] * 2, e["nock"][1] * 2]},
                                      "icon": {"size": [int(a.shape[1]), int(a.shape[0])]}}
    book["standins"].append("iron crystals and arrows: the tin ones in an iron ramp; arrows stuck in the ground: the front of the flying one")
    for r in ("rare", "epic", "legendary"):
        save(rgba(V11 + "slot_glow_%s.png" % r), "icons/slot_glow_%s.png" % r)
    json.dump(book, open(os.path.join(OUT, "parts.json"), "w"), indent=1, sort_keys=True)
    # What this run did not write (the retired parts' pictures): listed, never deleted here.
    stale = []
    for root, _dirs, files in os.walk(OUT):
        for f in files:
            p = os.path.join(root, f)
            if f.endswith(".png") and p not in WROTE:
                stale.append(os.path.relpath(p, ROOT))
    stale.sort()
    open(os.path.join(os.environ.get("STALE_OUT", "/tmp"), "cut_weapons_stale.txt"), "w").write("\n".join(stale) + ("\n" if stale else ""))
    print("hand frame", FIT.hand_w, "forge frame", FIT.forge_w, "pommel", book["hand_pommel_h"], "icons", len(book["icons"]),
          "approved", sum(1 for v in book["icons"].values() if v == "approved"), "stale", len(stale))


if __name__ == "__main__":
    main()
