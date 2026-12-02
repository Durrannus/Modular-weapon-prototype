"""The forge ring's pictures (version 90), baked from the Art builder's mock-up code
(/mnt/project-files/art/forge-ring-mockup-v1/code/forge_mock.py, Art builder 2, 30 November; Darren, 1 December:
"Very good I like it").

    python3 tools/forge_ring/bake.py

What it writes, all under art/:
  swing/runes/<id>_icon.png     every rune's own icon, same pixels, its ramp swapped: a passive rune teal (it is a
                                round stone), an active rune purple (a square one). The amber pictures they were until
                                version 89 are in the repository's history. Run again it changes nothing, and with other
                                colours below it re-colours what is there.
  spirit/threads/<id>_icon.png  each thread as a hollow bronze ring, 26 by 26, its line the stitch that thread has
                                always had: two rings (Twice), a ring pulled wide (Wider), six dashes (Every Hit),
                                knots that grow (Saved Up), a zigzag (On Dodge); since version 110 a ring
                                broken in three with a knot flying out of each break (Split, Claude's stand-in).
  swing/ui/tray_active.png      the tray's ACTIVE heading in the actives' purple (it was amber).
  swing/ui/mark_active.png, mark_passive.png
                                the little purple square and teal round in front of each rune on the summary line.
  swing/ui/mark_ruby.png        the Gilded Grip's own ruby in its gold mount, 7 by 8, cut from the grip's forge picture
                                (version 96): on the ruby seat at the forge, and in front of the ruby seat's line.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art")

H = lambda s: tuple(int(s[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
# A rune icon's five colours. AMBER is what the Art builder drew them in; TEAL and PURPLE are Art builder 2's picks
# (the verdigris the game already uses, and a dusk violet).
AMBER = {"face": H("ffc850"), "shade": H("f06a2a"), "rim": H("6b3434"), "glint": H("fff0b4"), "glyph": H("2c1a2c")}
TEAL = {"face": H("6ab0a4"), "shade": H("2f8584"), "rim": H("173f4c"), "glint": H("c4ecd8"), "glyph": H("13222f")}
PURPLE = {"face": H("a886c8"), "shade": H("74508f"), "rim": H("3a2450"), "glint": H("e0d0f0"), "glyph": H("201030")}
RAMPS = [AMBER, TEAL, PURPLE]
DARK = H("0f0b18")
BRONZE = [H("3e1c28"), H("6a3430"), H("cf8a48"), H("f0c070"), H("ffc850"), H("fff0b4")]      # the thread icons' own ramp

# The runes that are used with a button (FITTINGS: "trigger": "active"). Every other rune is passive.
# tests/smoke_forge.gd checks each icon against the game's own list.
ACTIVE = ["hook", "whirlwind", "leap", "ghostwield", "volley", "snipe", "arrow_rain", "quake", "bulwark", "nova", "lance", "spectre"]
THREADS = ["twice", "wider", "split", "every_hit", "saved_up", "on_dodge"]


def recolour(im, to):
    """the same picture with its ramp (whichever of the three it is in) swapped for `to`"""
    a = np.array(im.convert("RGBA"))
    out = a.copy()
    for ramp in RAMPS:
        if ramp is to or not (a == np.array(ramp["face"])).all(-1).any():
            continue
        for k, c in ramp.items():
            out[(a == np.array(c)).all(-1)] = to[k]
        break
    return Image.fromarray(out)


def thread(id):
    """a thread: a hollow bronze ring, 26 by 26; the ring's own line is its stitch (Art builder 2's code, unchanged)"""
    N = 26
    c = 12.5
    a = np.zeros((N, N), bool)
    R = lambda x, y: math.hypot(x - c, y - c)

    def ring(r0, r1):
        for y in range(N):
            for x in range(N):
                if r0 <= R(x, y) <= r1:
                    a[y, x] = True

    def knot(ang, r, size):
        kx, ky = c + r * math.cos(ang), c + r * math.sin(ang)
        for y in range(N):
            for x in range(N):
                if math.hypot(x - kx, y - ky) <= size:
                    a[y, x] = True

    if id == "twice":
        ring(8.9, 11.2)
        ring(3.6, 5.9)
    elif id == "wider":
        for y in range(N):
            for x in range(N):
                dx, dy = x - c, y - c
                if (dx / 12.4) ** 2 + (dy / 9.2) ** 2 <= 1 and (dx / 5.4) ** 2 + (dy / 6.6) ** 2 > 1:
                    a[y, x] = True
    elif id == "every_hit":
        for y in range(N):                                  # a running stitch: six dashes round the ring
            for x in range(N):
                ang = (math.degrees(math.atan2(y - c, x - c)) + 90 + 19) % 60
                if 7.6 <= R(x, y) <= 10.8 and ang < 38:
                    a[y, x] = True
    elif id == "saved_up":
        ring(8.6, 9.9)
        for ang, sz in ((-2.2, 1.6), (-1.2, 2.2), (-0.1, 2.9), (1.15, 3.8)):
            knot(ang, 9.0, sz)
    elif id == "split":
        # Split (version 110, Claude's stand-in until the Art builder draws one): the ring broken in three, and out past
        # each break a small knot flying off, the three copies fanning out.
        for y in range(N):
            for x in range(N):
                ang = (math.degrees(math.atan2(y - c, x - c)) + 90 + 60) % 120 - 60     # 0 at a break: up, lower right, lower left
                if 6.2 <= R(x, y) <= 8.6 and abs(ang) >= 20:
                    a[y, x] = True
        for k in range(3):
            knot(math.radians(-90 + 120 * k), 10.6, 1.5)
    elif id == "on_dodge":
        m = Image.new("L", (N, N), 0)
        d = ImageDraw.Draw(m)
        pts = [(c + (11.2 if k % 2 == 0 else 7.2) * math.cos(k * math.pi / 8 - math.pi / 2),
                c + (11.2 if k % 2 == 0 else 7.2) * math.sin(k * math.pi / 8 - math.pi / 2)) for k in range(16)]
        d.line(pts + pts[:2], fill=255, width=2)
        a = np.array(m) > 0
    out = np.zeros((N, N, 4), np.uint8)
    for y in range(N):
        for x in range(N):
            if not a[y, x]:
                continue
            up = not a[y - 1, x] if y else True
            left = not a[y, x - 1] if x else True
            down = not a[y + 1, x] if y < N - 1 else True
            right = not a[y, x + 1] if x < N - 1 else True
            low = (x - c) + (y - c) > 1                           # lit from the upper left, like the old thread icons
            out[y, x] = BRONZE[5] if (up and left) else BRONZE[4] if (up or left) else BRONZE[2] if (down or right or low) else BRONZE[3]
    e = np.zeros_like(a)
    e[1:] |= a[:-1]
    e[:-1] |= a[1:]
    e[:, 1:] |= a[:, :-1]
    e[:, :-1] |= a[:, 1:]
    out[e & ~a] = DARK                                             # the dark line round every piece, as on the rune icons
    return Image.fromarray(out)


def mark(active):
    """the summary line's mark, 6 by 6: a purple square for an active rune, a teal round for a passive one"""
    im = Image.new("RGBA", (6, 6), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if active:
        d.rectangle((0, 0, 5, 5), fill=PURPLE["face"], outline=DARK)
    else:
        d.ellipse((0, 0, 5, 5), fill=TEAL["face"], outline=DARK)
    return im


def ruby():
    """the ruby seat's mark: the Gilded Grip's ruby and its gold mount, cut as they are from the grip's forge picture
    (the Art builder's pixels, nothing drawn here)"""
    grip = Image.open(os.path.join(ART, "swing/grips/gilded_grip_forge.png")).convert("RGBA")
    return grip.crop((19, 1, 26, 9))


def heading():
    """the tray's ACTIVE heading: its two ambers swapped for the purple face and shade"""
    a = np.array(Image.open(os.path.join(ART, "swing/ui/tray_active.png")).convert("RGBA"))
    out = a.copy()
    for was, now in ((H("ffc850"), PURPLE["face"]), (H("ff9c32"), PURPLE["shade"])):
        out[(a == np.array(was)).all(-1)] = now
    return Image.fromarray(out)


def main():
    runes = os.path.join(ART, "swing/runes")
    done = 0
    for name in sorted(os.listdir(runes)):
        if not name.endswith("_icon.png") or name == "blank_stone_icon.png":
            continue
        id = name[:-len("_icon.png")]
        path = os.path.join(runes, name)
        now = recolour(Image.open(path), PURPLE if id in ACTIVE else TEAL)
        now.save(path)
        done += 1
    for id in THREADS:
        thread(id).save(os.path.join(ART, "spirit/threads/%s_icon.png" % id))
    heading().save(os.path.join(ART, "swing/ui/tray_active.png"))
    mark(True).save(os.path.join(ART, "swing/ui/mark_active.png"))
    mark(False).save(os.path.join(ART, "swing/ui/mark_passive.png"))
    ruby().save(os.path.join(ART, "swing/ui/mark_ruby.png"))
    print("%d rune icons, %d thread rings, the ACTIVE heading, the two marks and the ruby" % (done, len(THREADS)))


if __name__ == "__main__":
    sys.exit(main())
