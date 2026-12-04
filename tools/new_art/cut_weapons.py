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
part in an iron ramp; the wooden sword blade, the five found sword blades, and the iron staff's storm head are the old
pictures (art/swing/, version 114) scaled to the new size.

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


def save(a, rel):
    p = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    Image.fromarray(a, "RGBA").save(p)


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
def by_metal(folder, prefix, name_for, metals=METALS):
    """{metal: array} for the files that exist; name_for(metal) gives the part's file name without prefix."""
    out = {}
    for m in metals:
        p = os.path.join(folder, "%s_%s.png" % (prefix, name_for(m)))
        if os.path.exists(p):
            out[m] = rgba(p)
    return out


def write(pics, sub, gid, metal_variants):
    for scale, per in pics.items():
        for m, a in per.items():
            suffix = "" if (m == "" or m == "tin" or not metal_variants) else "@" + m
            save(a, "%s/%s_%s%s.png" % (sub, gid, scale, suffix))


def old_head(rel_dir, gid, what="hand"):
    return old_png("art/swing/%s/%s_%s.png" % (rel_dir, gid, what))


def old_standin(a, k=2.5 * 0.57):
    """An old picture (16 px world) at the new size: up 2.5 and shrunk like the new parts (a stand-in)."""
    bl = max(2, int(round(8 / k)))
    return Shrunk(np.pad(a, ((1, 1), (1, 1), (0, 0))), block=bl).a


def main():
    book = {"note": "The new look's weapon parts (version 115): numbers in the game's own form for the pictures in this "
                    "folder, made by tools/new_art/cut_weapons.py from the Art builder's approved parts. HAND is what a "
                    "character carries (the parts shrunk to 0.57, Darren 4 Dec 20:51Z: 'Sword and bow too big'), drawn "
                    "Art.NEW_PX world units to its pixel; FORGE the approved parts at 2x; ICON at 1x. A box's 'at' is "
                    "where its picture's top left is, from the box's own top left (a guard above its join row: < 0).",
            "sword": {"blades": {}, "grips": {}, "pommels": {}}, "hammer": {"blades": {}, "grips": {}, "pommels": {}},
            "staff": {"blades": {}, "grips": {}, "pommels": {}}, "crystals": {}, "bow": {"limbs": {}, "grips": {}, "arrows": {}},
            "metal_fittings": {}, "standins": []}
    FIT = Fittings()

    # ---- SWORD
    SW = ART + "sword-parts-40/parts/"
    sj = json.load(open(SW + "sword_parts.json"))
    shape_of = {"blade": "broadsword", "dagger": "dagger", "falchion": "falchion", "greatsword": "greatsword", "rapier": "rapier", "sabre": "sabre", "broadsword": "broadsword"}
    game_blades = ["tin_blade", "tin_dagger", "tin_falchion", "tin_greatsword", "tin_rapier", "tin_sabre"] + \
        ["%s_%s" % (m, s) for m in ("copper", "bronze", "iron") for s in ("broadsword", "dagger", "falchion", "greatsword", "rapier", "sabre")]
    for gid in game_blades:
        metal, shape = gid.split("_", 1)
        shape = shape_of[shape]
        src_metal = "tin" if metal == "iron" else metal
        name = "%s_%s" % (src_metal, shape)
        a = rgba(SW + "blade_%s.png" % name)
        if metal == "iron":
            a = iron(a); book["standins"].append("sword blade " + gid + ": the tin one in an iron ramp")
        pics, nums = head_pictures({"": a}, sj["blades"][name]["foot"])
        write(pics, "sword/blades", gid, False)
        book["sword"]["blades"][gid] = nums
    for gid in ("wooden_blade", "brutes_slab", "goblin_chopper", "copper_dirk", "ochre_sabre", "slingers_needle"):
        a = old_head("blades", gid, "forge")
        if a is None:
            continue
        # The old forge picture (3x the old hand one) brought to the new forge size, and shrunk for the hand.
        b = bbox(a); a = a[b[1]:b[3], b[0]:b[2]]
        small = np.asarray(Image.fromarray(a).resize((max(1, round(a.shape[1] * 0.42)), max(1, round(a.shape[0] * 0.42))), Image.NEAREST))
        foot = ((small.shape[1] - 1) // 2, small.shape[0] - 1)
        pics, nums = head_pictures({"": small}, foot)
        write(pics, "sword/blades", gid, False)
        book["sword"]["blades"][gid] = nums
        book["standins"].append("sword blade " + gid + ": the old picture at the new size")
    for gid, info in sj["grips"].items():
        nm = {"tin": "grip_" + gid, "copper": "grip_copper_" + gid, "bronze": "grip_bronze_" + gid}
        if gid == "tin_grip":
            nm = {"tin": "grip_tin_grip", "copper": "grip_copper_grip", "bronze": "grip_bronze_grip"}
        srcs = {m: rgba(SW + n + ".png") for m, n in nm.items() if os.path.exists(SW + n + ".png")}
        FIT.add("sword/grips", gid, srcs, info, "grip")
    for gid, info in sj["pommels"].items():
        nm = {"tin": "pommel_" + gid, "copper": "pommel_copper_" + gid, "bronze": "pommel_bronze_" + gid}
        srcs = {m: rgba(SW + n + ".png") for m, n in nm.items() if os.path.exists(SW + n + ".png")}
        FIT.add("sword/pommels", gid, srcs, info, "pommel")

    # ---- HAMMER
    HM = ART + "hammer-parts-40/parts/"
    hj = json.load(open(HM + "hammer_parts.json"))
    heads = {"wooden_maul": "wooden_maul", "quarry_sledge": "quarry_sledge", "scrap_spiked": "tin_scrap_spiked"}
    for m in ("tin", "copper", "bronze", "iron"):
        for sh in ("maul", "warhammer", "spiked", "sledge"):
            heads["%s_%s" % (m, sh)] = "%s_%s" % ("tin" if m == "iron" else m, sh)
    for gid, name in heads.items():
        a = rgba(HM + "head_%s.png" % name)
        if gid.startswith("iron_"):
            a = iron(a); book["standins"].append("hammer head " + gid + ": the tin one in an iron ramp")
        pics, nums = head_pictures({"": a}, hj["heads"][name]["foot"])
        write(pics, "hammer/blades", gid, False)
        book["hammer"]["blades"][gid] = nums
    hafts = {"wooden_haft": "tin_wooden_haft", "tin_haft": "tin_haft", "bound_haft": "tin_bound_haft", "studded_haft": "tin_studded_haft",
             "goathorn_haft": "goathorn_haft", "houndleather_haft": "houndleather_haft"}
    for gid, name in hafts.items():
        base = name[4:] if name.startswith("tin_") else name
        nm = {"tin": "haft_" + name}
        if name.startswith("tin_"):
            nm.update({"copper": "haft_copper_" + base, "bronze": "haft_bronze_" + base})
        srcs = {m: rgba(HM + n + ".png") for m, n in nm.items() if os.path.exists(HM + n + ".png")}
        FIT.add("hammer/grips", gid, srcs, hj["hafts"][name], "grip")
    weights = {"plain_weight": "tin_plain_weight", "keen_weight": "tin_keen_weight", "heavy_weight": "tin_heavy_weight",
               "light_weight": "tin_light_weight", "boulder_weight": "boulder_weight"}
    for gid, name in weights.items():
        base = name[4:] if name.startswith("tin_") else name
        nm = {"tin": "weight_" + name}
        if name.startswith("tin_"):
            nm.update({"copper": "weight_copper_" + base, "bronze": "weight_bronze_" + base})
        srcs = {m: rgba(HM + n + ".png") for m, n in nm.items() if os.path.exists(HM + n + ".png")}
        FIT.add("hammer/pommels", gid, srcs, hj["weights"][name], "pommel")

    # ---- STAFF
    ST = ART + "staff-parts-40/parts/"
    tj = json.load(open(ST + "staff_parts.json"))
    sheads = {"wooden_apprentice": "wooden_apprentice", "geode_head": "geode"}
    for m in ("tin", "copper", "bronze", "iron"):
        for sh in ("apprentice", "wand", "rod", "orb"):
            sheads["%s_%s" % (m, sh)] = "%s_%s" % ("tin" if m == "iron" else m, sh)
    for gid, name in sheads.items():
        a = rgba(ST + "head_%s.png" % name)
        if gid.startswith("iron_"):
            a = iron(a); book["standins"].append("staff head " + gid + ": the tin one in an iron ramp")
        e = tj["heads"][name]
        pics, nums = head_pictures({"": a}, e["foot"], {"crystal_at": e["crystal_at"]})
        write(pics, "staff/blades", gid, False)
        book["staff"]["blades"][gid] = nums
    a = old_head("staff/heads", "iron_storm", "forge")
    if a is not None:
        b = bbox(a); a = a[b[1]:b[3], b[0]:b[2]]
        small = np.asarray(Image.fromarray(a).resize((max(1, round(a.shape[1] * 0.42)), max(1, round(a.shape[0] * 0.42))), Image.NEAREST))
        pics, nums = head_pictures({"": small}, ((small.shape[1] - 1) // 2, small.shape[0] - 1), {"crystal_at": ((small.shape[1] - 1) // 2, small.shape[0] // 4)})
        write(pics, "staff/blades", "iron_storm", False)
        book["staff"]["blades"]["iron_storm"] = nums
        book["standins"].append("staff head iron_storm: the old picture at the new size")
    shafts = {"tin_shaft": "tin_shaft", "wooden_shaft": "wooden_shaft", "carved_shaft": "carved_shaft", "twisted_shaft": "twisted_shaft",
              "heather_shaft": "heather_shaft", "goathorn_shaft": "goathorn_shaft", "old_keepers_shaft": "old_keepers_shaft"}
    for gid, name in shafts.items():
        nm = {"tin": "shaft_" + name}
        if gid == "tin_shaft":
            nm.update({"copper": "shaft_copper_shaft", "bronze": "shaft_bronze_shaft"})
        srcs = {m: rgba(ST + n + ".png") for m, n in nm.items() if os.path.exists(ST + n + ".png")}
        FIT.add("staff/grips", gid, srcs, tj["shafts"][name], "grip")
    caps = {"plain_cap": "tin_plain_cap", "keen_cap": "tin_keen_cap", "heavy_cap": "tin_heavy_cap", "light_cap": "tin_light_cap", "ptarmigan_cap": "ptarmigan_cap"}
    for gid, name in caps.items():
        base = name[4:] if name.startswith("tin_") else name
        nm = {"tin": "cap_" + name}
        if name.startswith("tin_"):
            nm.update({"copper": "cap_copper_" + base, "bronze": "cap_bronze_" + base})
        srcs = {m: rgba(ST + n + ".png") for m, n in nm.items() if os.path.exists(ST + n + ".png")}
        FIT.add("staff/pommels", gid, srcs, tj["caps"][name], "pommel")
    crystals = {"sea_glass": "sea_glass"}
    for m in ("tin", "copper", "bronze", "iron"):
        for sh in ("crystal", "cluster", "shard", "spike", "ring"):
            crystals["%s_%s" % (m, sh)] = "%s_%s" % ("tin" if m == "iron" else m, sh)
    for gid, name in crystals.items():
        a = rgba(ST + "crystal_%s.png" % name)
        if gid.startswith("iron_"):
            a = iron(a)
        b = bbox(a); a = a[b[1]:b[3], b[0]:b[2]]
        s = Shrunk(a); sb = bbox(s.a); hand = s.a[sb[1]:sb[3], sb[0]:sb[2]]
        save(hand, "staff/crystals/%s_hand.png" % gid)
        save(x2(a), "staff/crystals/%s_forge.png" % gid)
        save(a, "staff/crystals/%s_icon.png" % gid)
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
    pommel_h = [n["hand"]["size"][1] for (sub, gid), n in nums.items() if sub.endswith("pommels")]
    book["hand_pommel_h"] = int(round(sum(pommel_h) / max(1, len(pommel_h))))
    book["forge_pommel_h"] = book["hand_pommel_h"] * 2   # (near enough: only the frame's height reads it)

    # ---- BOW
    BW = ART + "bow-parts-40/parts/"
    bj = json.load(open(BW + "bow_parts.json"))
    # The Shale Limbs (unique, version 110) have no picture of their own yet: the Tin Recurve's, as before.
    limbs = {"wooden_shortbow": "wooden_shortbow", "goatsinew_limbs": "goatsinew_limbs", "shale_limbs": "tin_recurve"}
    book["standins"].append("bow shale_limbs: the tin recurve's pictures")
    for m in ("tin", "copper", "bronze", "iron"):
        for sh in ("shortbow", "longbow", "recurve", "hunters"):
            limbs["%s_%s" % (m, sh)] = "%s_%s" % ("tin" if m == "iron" else m, sh)
    for gid, name in limbs.items():
        e = bj["limbs"][name]
        a = rgba(BW + "limbs_%s.png" % name)
        if gid.startswith("iron_"):
            a = iron(a); book["standins"].append("bow " + gid + ": the tin one in an iron ramp")
        fw, fh = e["frame"]
        n = int(e.get("frames", 3))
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
            t0 = sh[i].pt(*e["tips"][i][0]); t1 = sh[i].pt(*e["tips"][i][1])
            tips.append([[t0[0] - g[0], t0[1] - g[1]], [t1[0] - g[0], t1[1] - g[1]]])
        hand = {"frame": [W, H], "frames": n, "grip_at": [g[0] - box[0], g[1] - box[1]], "pull": max(2, round(6 * W / 11)), "tips": tips, "slots": []}
        # the forge and the icon: the rest frame as approved (the forge 2x)
        rest = frames[0]
        save(x2(rest), "bow/limbs/%s_forge.png" % gid)
        rb = bbox(rest)
        ic = np.rot90(rest[rb[1]:rb[3], rb[0]:rb[2]], -1)
        save(ic, "bow/limbs/%s_icon.png" % gid)
        rt = e["tips"][0]
        book["bow"]["limbs"][gid] = {"hand": hand, "forge": {"size": [fw * 2, fh * 2], "grip_at": [e["grip_at"][0] * 2, e["grip_at"][1] * 2],
                                                         "tips": [[rt[0][0] * 2, rt[0][1] * 2], [rt[1][0] * 2, rt[1][1] * 2]]},
                                     "icon": {"size": [int(ic.shape[1]), int(ic.shape[0])]}}
    bgrips = {"wooden_bow_grip": ["wooden_bow_grip"], "wrapped_bow_grip": ["wrapped_bow_grip"], "harehide_grip": ["harehide_grip"],
              "ptarmigan_grip": ["ptarmigan_grip"], "tin_bow_grip": ["tin_bow_grip", "copper_bow_grip", "bronze_bow_grip"],
              "horn_bow_grip": ["horn_bow_grip", "copper_horn_bow_grip", "bronze_horn_bow_grip"]}
    for gid, names in bgrips.items():
        srcs = {}
        for m, nm in zip(METALS, names):
            p = BW + "grip_%s.png" % nm
            if os.path.exists(p): srcs[m] = rgba(p)
        e = bj["grips"][names[0]]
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
        h0, w0 = srcs["tin"].shape[:2]
        book["bow"]["grips"][gid] = {"hand": {"size": [hx * 2 + 1, hy * 2 + 1], "slots": [[0, 0]]},
                                     "forge": {"size": [w0 * 2, h0 * 2], "centre": [e["centre"][0] * 2, e["centre"][1] * 2]}}
    arrows = {"wooden_arrows": "wooden_arrows"}
    for m in ("tin", "copper", "bronze", "iron"):
        for sh in ("arrows", "broadhead", "bodkin", "fletched", "barbed"):
            arrows["%s_%s" % (m, sh)] = "%s_%s" % ("tin" if m == "iron" else m, sh)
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
        book["bow"]["arrows"][gid] = {"fly": {"size": [int(fly.shape[1]), int(fly.shape[0])], "nock": [nk[0] - b[0], nk[1] - b[1]], "tip": [tp[0] - b[0], tp[1] - b[1]]},
                                      "stuck": {"size": [int(cut.shape[1]), int(cut.shape[0])], "frames": 2},
                                      "forge": {"size": [int(a.shape[1]) * 2, int(a.shape[0]) * 2], "nock": [e["nock"][0] * 2, e["nock"][1] * 2]},
                                      "icon": {"size": [int(a.shape[1]), int(a.shape[0])]}}
    book["standins"].append("iron crystals and arrows: the tin ones in an iron ramp; arrows stuck in the ground: the front of the flying one")
    json.dump(book, open(os.path.join(OUT, "parts.json"), "w"), indent=1, sort_keys=True)
    print("hand frame", FIT.hand_w, "forge frame", FIT.forge_w, "pommel", book["hand_pommel_h"])


if __name__ == "__main__":
    main()
