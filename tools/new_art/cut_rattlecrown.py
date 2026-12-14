#!/usr/bin/env python3
"""Version 122: Darren's approved Rattlecrown in the game.

The Rattlecrown art thread's frozen folders (/mnt/project-files/art/rattlecrown-pixellab-v1/, README there; every
picture approved by Darren on 8 and 9 December 2026 and frozen) are read, never written. This cuts each move into a
strip of its own in art/foes/new/rc/ and writes his book, art/foes/rattlecrown.json.

  python3 tools/new_art/cut_rattlecrown.py

Two forms: "g" (green: phases 2 and 3, the scrap crown without the gold rings) and "r" (red: phase 4, crowned and
enraged). A strip is "<form>_<move>_<facing>": standing and walking in eight facings (s, se, e, ne, n, nw, w, sw), the
fight moves in four (s, e, n, w). Every strip is cut to the box round what its frames draw, and says where his feet
are in a frame ("origin"); frame times ("ms") are the art thread's (order.json, the notes, the review GIFs).

  idle, walk                      phase1-3_crown/ (green), approved_dec9_morning/red_idle + approved_red_walk (red)
  spin_windup, dizzy, grab_windup, grab_lunge, grab_throw, roar, war_cry, pound_windup, pound, defeat
                                  approved_fight_moves_v1/frames_phase2-3_scrap_crown (green),
                                  approved_dec9_morning/frames_phase4_red (red); the facing-down pound wind-up is
                                  arena-v1/approved_pound_windup_fix/ (Darren, 10 December)
  spin                            approved_dec9_morning/spin_v2 (frame 0 the crouched entry, 1 to 7 the loop), and its
                                  wind: wind_back and wind_front (7 frames, with loop frame k + 1)
  sit, seat_idle, seat_shout, leap, dust
                                  approved_sit_down (standing up is this backwards), approved_seated_idle (the last
                                  frame, which equals the first, dropped), approved_seated_shout, approved_leap,
                                  approved_land_dust
  crown_on                        phase 4's crowning by the floor skull: him alone, lifted out of the approved scene
                                  frames (approved_dec9_morning/phase4_skull_and_phase2_leave/frames/p4_020 to 054:
                                  he turns away, bends over the skull, turns round crowned, roars and goes red). The
                                  scene frames have the throne behind him; his own pixels are the ones under the
                                  outline of the frame the art thread laid there (its code/phase4_skull.py says which).
  r_crown_off_<facing>            approved_defeat_crown_off (the rings roll off, his body fades, the rings stay);
                                  version 124: "rings" says where they lie at the end, and `rings()` cuts them out
                                  as the Twice thread's pictures (`--rings` does only that, from the baked strips)
  skull_crowned, skull_bare       approved_floor_skull
"""
import json
import os
import sys

import numpy as np
from PIL import Image

sys.dont_write_bytecode = True
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
HAND = "/mnt/project-files/art/rattlecrown-pixellab-v1/"
OUT = os.path.join(ROOT, "art", "foes", "new", "rc")
BOOK = os.path.join(ROOT, "art", "foes", "rattlecrown.json")

EIGHT = (("south", "s"), ("south-east", "se"), ("east", "e"), ("north-east", "ne"), ("north", "n"),
         ("north-west", "nw"), ("west", "w"), ("south-west", "sw"))
FOUR = (("south", "s"), ("east", "e"), ("north", "n"), ("west", "w"))
MOVES = (("spin_windup", 170), ("dizzy", 260), ("grab_windup", 170), ("grab_lunge", 120), ("grab_throw", 140),
         ("roar", 170), ("war_cry", 170), ("pound_windup", 200), ("pound", 110), ("defeat", 180))
FEET_196 = (98, 165)
FEET_240 = (120, 187)
FEET_280 = (140, 187)
PAD = 1

strips = {}


_kept = {}


def frames_of(folder, stem, digits=0):
    key = (folder, stem, digits)
    if key not in _kept:
        _kept[key] = _frames_of(folder, stem, digits)
    return list(_kept[key])


def _frames_of(folder, stem, digits=0):
    out = []
    i = 0
    while True:
        name = "%s_%s.png" % (stem, str(i).zfill(digits) if digits else str(i))
        path = os.path.join(HAND, folder, name)
        if not os.path.exists(path):
            break
        out.append(Image.open(path).convert("RGBA"))
        i += 1
    if not out:
        raise SystemExit("no frames: %s/%s" % (folder, stem))
    return out


def save_png(im, path):
    """Saves a picture as it is, with a palette when it has 256 colours or fewer (a third of the size, the same pixels)."""
    a = np.array(im.convert("RGBA"))
    flat = a.reshape(-1, 4)
    flat = np.where(flat[:, 3:4] == 0, 0, flat)            # (one clear colour)
    cols, index = np.unique(flat, axis=0, return_inverse=True)
    if len(cols) > 256:
        Image.fromarray(flat.reshape(a.shape), "RGBA").save(path, optimize=True)
        return
    out = Image.fromarray(index.reshape(a.shape[:2]).astype(np.uint8), "P")
    pal = np.zeros((256, 3), np.uint8)
    pal[:len(cols)] = cols[:, :3]
    out.putpalette(pal.reshape(-1).tolist())
    out.save(path, optimize=True, transparency=bytes(int(c[3]) for c in cols))


def box_of(frames):
    x0 = y0 = 10 ** 6
    x1 = y1 = -1
    for f in frames:
        a = np.array(f)[:, :, 3]
        ys, xs = np.nonzero(a)
        if len(xs):
            x0, y0, x1, y1 = min(x0, xs.min()), min(y0, ys.min()), max(x1, xs.max()), max(y1, ys.max())
    if x1 < 0:
        return (0, 0, 1, 1)
    w, h = frames[0].size
    return (max(int(x0) - PAD, 0), max(int(y0) - PAD, 0), min(int(x1) + 1 + PAD, w), min(int(y1) + 1 + PAD, h))


def write(name, frames, feet, ms, more=None):
    box = box_of(frames)
    w, h = box[2] - box[0], box[3] - box[1]
    sheet = Image.new("RGBA", (w * len(frames), h))
    for i, f in enumerate(frames):
        sheet.paste(f.crop(box), (i * w, 0))
    save_png(sheet, os.path.join(OUT, name + ".png"))
    e = {"file": "foes/new/rc/%s.png" % name, "frames": len(frames),
         "ms": [int(m) for m in (ms if isinstance(ms, (list, tuple)) else [ms] * len(frames))],
         "origin": [feet[0] - box[0], feet[1] - box[1]], "size": [w, h]}
    if more:
        e.update(more)
    strips[name] = e


def stand_walk():
    for long, short in EIGHT:
        write("g_idle_" + short, frames_of("phase1-3_crown", "idle_" + long), FEET_196, 140)
        write("g_walk_" + short, frames_of("phase1-3_crown", "walk_" + long), FEET_196, 110)
        write("r_idle_" + short, frames_of("approved_dec9_morning/red_idle", "idle_" + long), FEET_196, 140)
        write("r_walk_" + short, frames_of("approved_red_walk/frames_red", "walk_" + long), FEET_196, 75)


def moves():
    forms = (("g", "approved_fight_moves_v1/frames_phase2-3_scrap_crown", "green"),
             ("r", "approved_dec9_morning/frames_phase4_red", "red"))
    for form, folder, fix in forms:
        for move, ms in MOVES:
            if form == "r" and move == "defeat":
                continue               # the red form's fall is the rings rolling off (crown_off)
            for long, short in FOUR:
                src = folder
                if move == "pound_windup" and long == "south":
                    src = "arena-v1/approved_pound_windup_fix/" + fix
                write("%s_%s_%s" % (form, move, short), frames_of(src, "%s_%s" % (move, long)), FEET_240, ms)
        for long, short in FOUR:
            fr = frames_of("approved_dec9_morning/spin_v2/frames_" + ("green" if form == "g" else "red"), "spin_" + long)
            write("%s_spin_%s" % (form, short), fr, FEET_280, 80, {"loop_from": 1})
    for layer in ("back", "front"):
        write("wind_" + layer, frames_of("approved_dec9_morning/spin_v2/wind", "wind_" + layer), FEET_280, 80)


def seated():
    # The seated frames are 196 canvases laid at (59, 105) on the 320 throne canvas; "origin" is the canvas's top
    # left corner, so the game lays a frame at the throne canvas's corner + (59, 105).
    def corner(name, frames, ms, more=None):
        box = box_of(frames)
        write(name, frames, (0, 0), ms, more)
        strips[name]["origin"] = [-box[0], -box[1]]
    corner("sit", frames_of("approved_sit_down/frames", "sit_arm_t1", 2) if os.path.exists(os.path.join(HAND, "approved_sit_down/frames/sit_arm_t1_01.png")) else _sit(), 130)
    corner("seat_idle", frames_of("approved_seated_idle/frames", "arm_idle_t2", 2)[:-1], 170)
    corner("seat_shout", frames_of("approved_seated_shout/frames", "arm_shout_t1", 2), 120)
    corner("leap", frames_of("approved_leap/frames", "leap_t1", 2), 110, {"moves": [4, 7], "drop": 84, "lands": 7})
    dust = frames_of("approved_land_dust", "land_dust")
    write("dust", dust, (80, 42), 110)
    for name in ("skull_crowned", "skull_bare"):
        im = Image.open(os.path.join(HAND, "approved_floor_skull", name + ".png")).convert("RGBA")
        write(name, [im], (im.width // 2, im.height - 1), 1000)


def _sit():
    # (the sit-down's frames are numbered 00, 02, 03 ... 08: number 01 was never kept)
    out = []
    for i in range(0, 12):
        path = os.path.join(HAND, "approved_sit_down/frames", "sit_arm_t1_%02d.png" % i)
        if os.path.exists(path):
            out.append(Image.open(path).convert("RGBA"))
    return out


def _match(scene, src, guess, reach=4):
    """Where `src` (an RGBA frame) lies on `scene`: the offset near `guess` at which most of its pixels are the scene's."""
    s = np.array(src)
    ys, xs = np.nonzero(s[:, :, 3] > 200)
    rgb = s[ys, xs, :3].astype(np.int16)
    sc = np.array(scene)[:, :, :3].astype(np.int16)
    best, at = -1, guess
    for dy in range(guess[1] - reach, guess[1] + reach + 1):
        for dx in range(guess[0] - reach, guess[0] + reach + 1):
            yy, xx = ys + dy, xs + dx
            ok = (yy >= 0) & (yy < sc.shape[0]) & (xx >= 0) & (xx < sc.shape[1])
            n = int(np.sum(np.all(sc[yy[ok], xx[ok]] == rgb[ok], axis=1)))
            if n > best:
                best, at = n, (dx, dy)
    return at, best, len(xs)


def crown_on():
    folder = "approved_dec9_morning/phase4_skull_and_phase2_leave/frames"
    scene = frames_of(folder, "p4", 3)
    ground = np.array(scene[0])            # he stands in front of the throne here: the ground by the skull is bare
    stand = (224, 343)                     # the art thread's STAND (code/phase4_skull.py): his feet by the skull
    # What was laid on each scene frame, in order (code/phase4_skull.py): [folder, stem, digits, which frame, feet].
    laid = []
    idle = "approved_idle_walk"
    laid += [(idle, "idle_north-east", 0, 0, FEET_196, 140), (idle, "idle_north", 0, 0, FEET_196, 140)]
    bend_ms = [140, 140, 150, 160, 200, 260, 200, 160, 200, 280, 320, 260, 200]
    for i in range(13):
        laid.append(("throne-moves-v1/frames/bend_crown_t1", "bend_crown_t1", 2, i, None, bend_ms[i]))
    for d in ("north-east", "east", "south-east", "south"):
        for j in range(2):
            laid.append((idle, "idle_" + d, 0, j, FEET_196, 120))
    for i in range(12):
        laid.append(("approved_fight_moves_v1/frames_phase4_crowned", "roar_south", 0, i, FEET_240, 170 if i in (6, 7) else 130))
    out = []
    ms = []
    bend_at = None
    roar_at = None
    report = []
    for k, (src_folder, stem, digits, which, feet, m) in enumerate(laid):
        sc = scene[20 + k]
        src = frames_of(src_folder, stem, digits)[which]
        if feet is not None:
            guess = (stand[0] - feet[0], stand[1] - feet[1])
        else:
            guess = bend_at if bend_at is not None else (stand[0] - 98, stand[1] - 166)
        if stem == "roar_south" and which >= 3:
            at = roar_at                   # (the red spreads over him from here on: laid where the first frames were)
        else:
            at, n, of = _match(sc, src, guess)
            report.append("%s %d: at %s, %d of %d" % (stem, which, at, n, of))
            if feet is None and bend_at is None:
                bend_at = at
            if stem == "roar_south":
                roar_at = at
        s = np.array(src)
        scn = np.array(sc)
        frame = np.zeros((420, 320, 4), np.uint8)
        ys, xs = np.nonzero(s[:, :, 3] > 0)
        yy, xx = ys + at[1], xs + at[0]
        ok = (yy >= 0) & (yy < 420) & (xx >= 0) & (xx < 320)
        ys, xs, yy, xx = ys[ok], xs[ok], yy[ok], xx[ok]
        px = scn[yy, xx]
        # A pixel the art thread rubbed out of the laid frame (PixelLab's own tiny rings) shows the ground again.
        gone = np.any(px[:, :3] != s[ys, xs, :3], axis=1) & np.all(px[:, :3] == ground[yy, xx, :3], axis=1)
        if stem == "roar_south" and which >= 3:
            gone[:] = False
        frame[yy[~gone], xx[~gone], :3] = px[~gone, :3]
        frame[yy[~gone], xx[~gone], 3] = s[ys[~gone], xs[~gone], 3]
        out.append(Image.fromarray(frame, "RGBA"))
        ms.append(m)
    write("crown_on", out, stand, ms, {"skull_bare_from": 2 + 5, "crowned_from": 15, "red_from": 23 + 3, "skull": [226 - stand[0], 327 - stand[1]]})
    return report


def crown_off():
    for long, short in FOUR:
        fr = frames_of("approved_defeat_crown_off/frames", "defeat_crown_off_" + long)
        # The canvas is the fight moves' 240 one made wider: find how far his first frame sits from the red fall's.
        ref = frames_of("approved_dec9_morning/frames_phase4_red", "defeat_" + long)[0]
        at, n, of = _match(fr[0], ref, (60, 0), 3)
        feet = (FEET_240[0] + at[0], FEET_240[1] + at[1])
        ms = [180] * 12 + [110] * (len(fr) - 12)
        write("r_crown_off_" + short, fr, feet, ms, {"fall": 12})
        yield "crown_off %s: the 240 canvas at %s (%d of %d)" % (short, at, n, of)


def rings():
    """Version 124 (Darren, 14 December: the Twice thread "can drop off him ... as the animation lands it on ground").
    Read from the BAKED strips and the book, so it can be run by itself (`--rings`): where the gold rings lie in the
    last frame of each red fall, from his feet ("rings": the middle of their bottom edge, in the strip's pixels), and
    the rings themselves as the thread's picture on the ground (art/items/twice.png, one of its pixels to one of the
    new look's) and in the inventory (art/items/twice_thread_icon.png: 24 by 24, the rings without their last column
    of two shadow pixels, which would not fit the slot). The four falls end on the same rings."""
    with open(BOOK) as f:
        book = json.load(f)
    cut = None
    for _long, short in FOUR:
        e = book["strips"]["r_crown_off_" + short]
        sheet = Image.open(os.path.join(ROOT, "art", e["file"])).convert("RGBA")
        w = sheet.width // e["frames"]
        last = sheet.crop(((e["frames"] - 1) * w, 0, e["frames"] * w, sheet.height))
        ys, xs = np.nonzero(np.array(last)[:, :, 3])
        e["rings"] = [round((int(xs.min()) + int(xs.max()) + 1) / 2.0 - e["origin"][0], 1), int(ys.max()) + 1 - e["origin"][1]]
        one = last.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
        if cut is None:
            cut = one
        elif not np.array_equal(np.array(cut), np.array(one)):
            raise SystemExit("the falls do not end on the same rings: %s" % short)
    with open(BOOK, "w") as f:
        json.dump(book, f, indent=1, sort_keys=True)
        f.write("\n")
    items = os.path.join(ROOT, "art", "items")
    save_png(cut, os.path.join(items, "twice.png"))
    with open(os.path.join(items, "twice.json"), "w") as f:
        json.dump({"note": "Version 124: the Twice thread lying on the ground is Rattlecrown's gold rings as they come to rest in his approved fall (the last frame of r_crown_off, cut by tools/new_art/cut_rattlecrown.py). \"px\": one of its pixels is one of the new look's.",
                   "sprites": {"drop_twice_thread": {"box": [0, 0, cut.width, cut.height], "px": 1, "foot": [cut.width // 2, cut.height]}}}, f, indent=1)
        f.write("\n")
    icon = Image.new("RGBA", (24, 24))
    fits = cut.crop((0, 0, min(cut.width, 24), cut.height))
    icon.paste(fits, ((24 - fits.width) // 2, (24 - fits.height) // 2))
    save_png(icon, os.path.join(items, "twice_thread_icon.png"))
    return "rings: %s, %d x %d" % (", ".join("%s %s" % (s, book["strips"]["r_crown_off_" + s]["rings"]) for _l, s in FOUR), cut.width, cut.height)


def main():
    if "--rings" in sys.argv:
        print(rings())
        return
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        if f.endswith(".png"):
            os.remove(os.path.join(OUT, f))
    stand_walk()
    moves()
    seated()
    for line in crown_on():
        print(line)
    for line in crown_off():
        print(line)
    book = {"note": "Version 122: Darren's approved Rattlecrown (the Rattlecrown art thread's frozen folders), cut by tools/new_art/cut_rattlecrown.py. Strips are <form>_<move>_<facing>: g green (phases 2 and 3), r red (phase 4). Each says where his feet are in a frame (origin) and how long each frame lasts (ms).",
            "px": 0.8, "throne_seat": [59, 105], "strips": strips}
    with open(BOOK, "w") as f:
        json.dump(book, f, indent=1, sort_keys=True)
        f.write("\n")
    print(rings())
    total = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT))
    print("%d strips, %.1f MB" % (len(strips), total / 1e6))


if __name__ == "__main__":
    main()
