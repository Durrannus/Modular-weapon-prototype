"""The PixelLab objects for the 40 px Highlands (version 115), set INTO the ground for the game.

Darren 4 Dec 20:41Z: "Add these into game". The objects are the PixelLab ones shown to him on 3 Dec
(/mnt/project-files/art/pixellab-objects-40/raw/); he picked chest 1 ("the others look too fancy"); the other picks
are Claude's (that folder's README). Darren 3 Dec 23:26Z: "Do the same for all objects we are adding make them feel like
part of the world": each one is seated by the Art builder's own code (highlands-ground-32/code/hl32_seat.py embed():
sunk along a soil line in the ground's own ramp, a damp bed round its foot, blades up its sides, broken stones, its
shadow), stood on a small patch of plain grass (tools/highlands_kit/look.py Patch), and cut out as the land kit's
things are: its picture with its foot, the MARK it leaves in the ground (laid by land_grow.gd relative to whatever
ground is there), and its shadow mask.

Writes art/highlands/objects.png (pictures and shadows), objects_marks.png and objects.json: for each kit thing it
replaces (cairn_0, stone_0, boulder_0 ...) its numbers in 40 px art pixels, and "solid" (in the map's own pixels: as
wide as the new picture's base, so you no longer walk into its sides).

The chest is the loot's, not the land's: art/loot/chest_new.png and chest_new.json. It stands
on dug floors as well as grass, so it carries no grass of its own (Darren 3 Dec 21:38Z: "even the grass around the
chest is different to the floor"): it is only sunk two pixels, with its own soft shadow. Its lid opening is Claude's,
made here from the one picture (the lid cut at its band and lifted), as a stand-in until PixelLab draws one.

Needs numpy and Pillow. Run from the repo root: python3 tools/new_art/cut_objects.py
"""
import json, os, sys
import numpy as np
from PIL import Image

sys.dont_write_bytecode = True
ART40 = "/mnt/project-files/art/highlands-ground-32/code"
RAW = "/mnt/project-files/art/pixellab-objects-40/raw/"
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "highlands_kit"))
sys.path.insert(0, ART40)
import hl3                      # noqa: E402  (the 40 px code reads its tile size when it draws)
hl3.T = 40
import look                     # noqa: E402
L = look.load(ART40, ART40)
import hl32_seat as S32         # noqa: E402
from core import Im             # noqa: E402

# kit thing -> (PixelLab picture, how it sits, seed). Two cairns and two stones in the kit, six boulders: the three
# picked boulders twice, each seated with its own soil line.
OBJECTS = {
    "cairn_0": ("cairn_1", "cairn", 1), "cairn_1": ("cairn_13", "cairn", 2),
    "stone_0": ("standing_1", "standing", 3), "stone_1": ("standing_3", "standing", 4),
    "boulder_0": ("boulder_4", "boulder", 5), "boulder_1": ("boulder_10", "boulder", 6), "boulder_2": ("boulder_12", "boulder", 7),
    "boulder_3": ("boulder_10", "boulder", 8), "boulder_4": ("boulder_12", "boulder", 9), "boulder_5": ("boulder_4", "boulder", 10),
}
CHEST = "chest_1"
KIT_MATS = json.load(open("art/highlands/kit.json"))["mats"]


def raw(name):
    a = np.asarray(Image.open(RAW + name + ".png").convert("RGBA")).copy()
    a[a[..., 3] < 128] = 0
    a[..., 3] = np.where(a[..., 3] > 0, 255, 0)
    ys, xs = np.nonzero(a[..., 3] > 0)
    a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1].copy()
    im = Im(a.shape[1], a.shape[0]); im.a = a
    return im, (a.shape[1] // 2, a.shape[0])


def seat(name, kind, seed):
    P = look.Patch(L, size=7, ground="grass", seed=seed)
    R = np.random.RandomState(seed)
    S32.embed(P.W, raw(name), P.x, P.y, R, kind)
    pic, foot = P.picture()
    mk = P.mark()
    if mk is not None:      # (the game's material numbers are the kit's "mats": by name)
        m, at = mk
        names = hl3.MATS
        for y, x in zip(*np.nonzero(m[..., 3] > 0)):
            m[y, x, 0] = KIT_MATS.index(names[int(m[y, x, 0])])
        mk = (m, at)
    sh = look.sprite_shadow(pic, foot, slen=16.0)
    a = pic[..., 3] > 0
    base = np.nonzero(a[foot[1] - 4:foot[1]].any(0))[0]
    return pic, foot, mk, sh, int(base.max() - base.min() + 1)


class Sheet:
    """Pictures packed in rows."""
    def __init__(s, w):
        s.w, s.x, s.y, s.row, s.parts = w, 1, 1, 0, []

    def put(s, a):
        h, w = a.shape[:2]
        if s.x + w + 1 > s.w:
            s.x, s.y, s.row = 1, s.y + s.row + 1, 0
        r = [s.x, s.y, w, h]
        s.parts.append((a, s.x, s.y))
        s.x += w + 1; s.row = max(s.row, h)
        return r

    def image(s):
        h = s.y + s.row + 1
        out = np.zeros((h, s.w, 4), np.uint8)
        for a, x, y in s.parts:
            sub = out[y:y + a.shape[0], x:x + a.shape[1]]
            m = a[..., 3] > 0; sub[m] = a[m]
        return Image.fromarray(out, "RGBA")


def chest_frames():
    """The chest shut, its lid lifting (three steps), open with its loot, open and empty: one frame each, all the same
    size, the foot at the middle of the bottom. Sunk two pixels: the floor it stands on carries on over its foot."""
    im, _ = raw(CHEST)
    a = im.a[:-2]                          # (sunk)
    h, w = a.shape[:2]
    # the lid's lower edge: the first dark outline row below its top quarter (the lock hangs from the band under it)
    lum = [a[y, :, :3].astype(int).sum(1)[a[y, :, 3] > 0].mean() if (a[y, :, 3] > 0).any() else 999 for y in range(h)]
    band = next(y for y in range(h // 4, h * 3 // 4) if lum[y] < 90)
    lid, body = a[:band + 1], a[band + 1:]
    top = 12
    fh = h + top
    frames = []
    dark = np.array([22, 16, 24, 255], np.uint8)
    back = np.array([40, 28, 30, 255], np.uint8)
    gold = [np.array(c, np.uint8) for c in ([228, 184, 84, 255], [180, 132, 52, 255], [252, 226, 140, 255])]
    m = body[0, :, 3] > 0
    xs = np.nonzero(m)[0]
    for k in range(6):
        f = np.zeros((fh, w, 4), np.uint8)
        y_body = fh - body.shape[0]
        f[y_body:] = body
        if k == 0:
            sub = f[y_body - lid.shape[0]:y_body]; mm = lid[..., 3] > 0; sub[mm] = lid[mm]
        elif k in (1, 2):                  # the lid lifting: a dark gap under it
            up = 2 if k == 1 else 5
            f[y_body - up:y_body, m] = dark
            sub = f[y_body - up - lid.shape[0]:y_body - up]; mm = lid[..., 3] > 0; sub[mm] = lid[mm]
        else:                              # thrown back: the inside seen from above, the lid's underside standing behind it
            deep = 7
            f[y_body - deep:y_body, m] = dark
            f[y_body - deep:y_body - deep + 2, m] = back
            keep = lid[::2].copy()
            keep[..., :3] = (keep[..., :3].astype(int) * 0.72).astype(np.uint8)
            ly = y_body - deep - keep.shape[0]
            sub = f[ly:ly + keep.shape[0]]; mm = keep[..., 3] > 0; sub[mm] = keep[mm]
            if k == 4:                     # open with its loot: coins heaped in the dark
                R = np.random.RandomState(11)
                for _ in range(int(w * 0.8)):
                    x = int(R.randint(xs.min() + 4, xs.max() - 4)); y = y_body - 1 - int(R.randint(0, deep - 2))
                    f[y, x] = gold[R.randint(0, 3)]
        frames.append(f)
    # its shadow on the ground, as the land's things throw theirs (down and to the right, hugging the base)
    sh, sat = look.sprite_shadow(frames[0], [w // 2, fh], slen=10.0)
    return frames, [w // 2, fh], sh, sat


def main():
    os.makedirs("art/highlands", exist_ok=True)
    pics, marks = Sheet(1024), Sheet(512)
    info = {}
    for thing, (name, kind, seed) in OBJECTS.items():
        pic, foot, mk, sh, base_w = seat(name, kind, seed)
        e = {"from": name, "rect": pics.put(pic), "foot": foot, "foot_at": foot}
        if sh is not None:
            e["shadow"] = pics.put(sh[0]); e["shadow_at"] = sh[1]
        if mk is not None:
            e["mark"] = marks.put(mk[0]); e["mark_at"] = mk[1]
        e["solid_w"] = max(6, int(round(base_w * 0.62 / 2.5)))      # (map pixels: about the base's width, less its rounded ends)
        info[thing] = e
    pics.image().save("art/highlands/objects.png")
    marks.image().save("art/highlands/objects_marks.png")
    frames, foot, sh, sat = chest_frames()
    w, fh = frames[0].shape[1], frames[0].shape[0]
    strip = np.zeros((max(fh, sh.shape[0]), w * len(frames) + sh.shape[1] + 1, 4), np.uint8)
    for i, f in enumerate(frames):
        strip[:fh, i * w:(i + 1) * w] = f
    shade = sh.copy(); shade[..., :3] = (18, 14, 26); shade[..., 3] = np.where(sh[..., 3] > 0, 96, 0)
    strip[:sh.shape[0], w * len(frames) + 1:w * len(frames) + 1 + sh.shape[1]] = shade
    os.makedirs("art/loot", exist_ok=True)
    Image.fromarray(strip, "RGBA").save("art/loot/chest_new.png")
    chest = {"from": CHEST, "frame": [w, fh], "frames": 5, "foot": foot, "solid": [20, 5],
             "empty": 5, "shadow": [w * len(frames) + 1, 0, int(sh.shape[1]), int(sh.shape[0])], "shadow_at": sat,
             "note": "Frames 0 to 4 as the old chest (shut, lifting, open with its loot); frame 5 open and emptied. The lid's "
                     "opening is Claude's stand-in. solid: in the old art's pixels, as loot.gd's other numbers (world units / 2)."}
    json.dump({"chest": chest}, open("art/loot/chest_new.json", "w"), indent=1)
    json.dump(info, open("art/highlands/objects.json", "w"), indent=1)
    print("objects:", ", ".join("%s<-%s" % (k, v["from"]) for k, v in info.items()))


if __name__ == "__main__":
    main()
