"""Packs every PNG under art/ smaller WITHOUT changing a pixel (version 138: the tester copy's zip was 4 MB under
GitHub's 100 MiB file limit; this took about 29 MB off the pictures).

A PNG holds its pixels squeezed (deflate, after a per-row filter). The pictures here were written by PIL and by the
art tools with their quick settings; oxipng tries the other filters and squeezes harder. Nothing else is touched:
  - the pixels come out the same, byte for byte (checked here for every file, or the file is left as it was);
  - the colour type and bit depth are kept (an RGBA picture stays RGBA, so Godot loads the same Image format);
  - no chunk is stripped (a gamma or colour note in a file stays, so no loader reads it differently).
So approved art is not changed: only how its file is packed. Run it after any baker has written new pictures
(the bakers write with the quick settings again). Running it twice changes nothing more.

usage: python3 tools/shrink_png.py [--check] [folder ...]      (default folder: art)
  --check  only says what it would save
needs:  pip install pyoxipng pillow
"""
import io, os, sys
from concurrent.futures import ProcessPoolExecutor

import oxipng
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')


def same_pixels(a: bytes, b: bytes) -> bool:
    x = Image.open(io.BytesIO(a))
    y = Image.open(io.BytesIO(b))
    if x.mode != y.mode or x.size != y.size or x.info.get('transparency') != y.info.get('transparency'):
        return False
    if x.mode == 'P' and x.getpalette() != y.getpalette():
        return False
    return x.tobytes() == y.tobytes()


def shrink(job):
    path, check = job
    data = open(path, 'rb').read()
    try:
        out = oxipng.optimize_from_memory(
            data, level=4, optimize_alpha=False, strip=oxipng.StripChunks.none(),
            bit_depth_reduction=False, color_type_reduction=False, palette_reduction=False, grayscale_reduction=False)
    except Exception as e:                     # (a file oxipng cannot read is left alone)
        return path, len(data), len(data), 'left: %s' % e
    if len(out) >= len(data):
        return path, len(data), len(data), ''
    if not same_pixels(data, out):
        return path, len(data), len(data), 'left: its pixels would have changed'
    if not check:
        with open(path + '.tmp', 'wb') as f:   # (written beside it and swapped in, so a stopped run leaves no half file)
            f.write(out)
        os.replace(path + '.tmp', path)
    return path, len(data), len(out), ''


def main():
    args = [a for a in sys.argv[1:] if a != '--check']
    check = '--check' in sys.argv[1:]
    jobs = []
    for folder in (args or ['art']):
        base = folder if os.path.isabs(folder) else os.path.join(ROOT, folder)
        for dp, _, fn in os.walk(base):
            for f in sorted(fn):
                if f.lower().endswith('.png'):
                    jobs.append((os.path.join(dp, f), check))
    before = after = 0
    notes = []
    with ProcessPoolExecutor() as pool:
        for path, b, a, note in pool.map(shrink, jobs, chunksize=8):
            before += b
            after += a
            if note:
                notes.append('%s  %s' % (os.path.relpath(path, ROOT), note))
    for n in notes:
        print(n)
    print('%d pictures: %.1f MB -> %.1f MB (%.1f MB %s)' % (len(jobs), before / 1e6, after / 1e6, (before - after) / 1e6,
                                                         'would be saved' if check else 'saved'))


if __name__ == '__main__':
    main()
