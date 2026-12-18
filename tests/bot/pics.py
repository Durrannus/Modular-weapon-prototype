#!/usr/bin/env python3
"""BATCH 7: the same pictures in two versions, compared (Darren: "screenshot comparison between versions").

tests/bot/pics.gd takes the same set of pictures in any version (same world, daylight held, no events, no falling
snow, enemies and animals hidden). This puts two sets side by side and marks what changed. Whatever differs between
two runs of the SAME version (a flame, the player's breathing, the cage swaying, a word that fades) is found from a
second run (--noise) and not counted. Claude looks at every changed picture and writes review.json:
{"<pair label>": {"<picture>": {"kind": "expected" | "look" | "bug" | "ok", "text": "..."}}, "summary": "..."}.

    python3 tests/bot/pics.py --pair "Version 132" /tmp/p132 "Version 133" /tmp/p133 [--pair ...] \
        --noise /tmp/p133 /tmp/p133b --out /tmp/pics.html [--review review.json] [--title ...]
"""
import argparse
import base64
import html
import io
import json
import os

import numpy as np
from PIL import Image, ImageDraw

DIFF = 24          # a pixel counts as changed when a colour channel moved more than this (of 255)
CELL = 16          # changed pixels are gathered in cells this size to find the changed areas
CELL_SHARE = 0.08  # a cell with this share of its pixels changed is part of a changed area
SAME = 0.0005      # under this share of the picture changed (after what moves by itself is taken out): the same
SMALL = 0.03       # under this: a small change
LABEL_BOX = (0, 686, 330, 720)   # the version number in the corner, "+ changes" too (always differs), at 1280 x 720
SECTIONS = [("Places", "The land at each named place and the nearest ore faces, in daylight, enemies and animals hidden."),
            ("The land", "The cave mouth as you arrive, and at night."),
            ("Screens", "Each screen opened on the controller at the cave mouth.")]
VERDICT = {"same": "Same", "small": "Small change", "changed": "Changed", "missing": "Missing"}
KIND = {"fixed": ("Caught, now fixed", "stuck"), "expected": ("Expected", "good"), "ok": ("Fine", "good"), "look": ("Worth a look", "stuck"), "bug": ("Problem", "bug")}


def esc(s):
    return html.escape(str(s), quote=True)


def load(path):
    return np.asarray(Image.open(path).convert("RGB"), dtype=np.uint8)


def changed(a, b):
    if a.shape != b.shape:
        return np.ones(a.shape[:2], dtype=bool)
    d = np.abs(a.astype(np.int16) - b.astype(np.int16)).max(axis=2) > DIFF
    x0, y0, x1, y1 = LABEL_BOX
    d[y0:y1, x0:x1] = False
    return d


def grow(mask, r):
    """The mask grown by r pixels (a square), without scipy."""
    out = mask.copy()
    h, w = mask.shape
    for dy in range(-r, r + 1, max(1, r // 3)):
        for dx in range(-r, r + 1, max(1, r // 3)):
            src = mask[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)]
            out[max(0, dy):h - max(0, -dy), max(0, dx):w - max(0, -dx)] |= src
    return out


def areas(mask):
    """The changed areas: boxes (x0, y0, x1, y1) in pixels, biggest first."""
    h, w = mask.shape
    ch, cw = h // CELL, w // CELL
    cells = mask[:ch * CELL, :cw * CELL].reshape(ch, CELL, cw, CELL).mean(axis=(1, 3)) > CELL_SHARE
    seen = np.zeros_like(cells)
    boxes = []
    for y in range(ch):
        for x in range(cw):
            if not cells[y, x] or seen[y, x]:
                continue
            todo = [(y, x)]
            seen[y, x] = True
            ys, xs = [], []
            while todo:
                cy, cx = todo.pop()
                ys.append(cy)
                xs.append(cx)
                for ny in range(cy - 1, cy + 2):
                    for nx in range(cx - 1, cx + 2):
                        if 0 <= ny < ch and 0 <= nx < cw and cells[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            todo.append((ny, nx))
            boxes.append((min(xs) * CELL, min(ys) * CELL, (max(xs) + 1) * CELL, (max(ys) + 1) * CELL, len(ys)))
    boxes.sort(key=lambda b: -b[4])
    return [b[:4] for b in boxes]


def where(box, w, h):
    x = (box[0] + box[2]) / 2 / w
    y = (box[1] + box[3]) / 2 / h
    col = "left" if x < 0.33 else ("right" if x > 0.67 else "middle")
    row = "top" if y < 0.33 else ("bottom" if y > 0.67 else "")
    return (row + " " + col).strip() if not (row == "" and col == "middle") else "middle"


def jpeg(arr, width=560, q=72):
    im = Image.fromarray(arr) if isinstance(arr, np.ndarray) else arr
    im = im.copy()
    im.thumbnail((width, width))
    buf = io.BytesIO()
    im.save(buf, "JPEG", quality=q)
    return "data:image/jpeg;base64," + base64.b64encode(buf.getvalue()).decode()


def marked(after, mask, boxes):
    """The after picture greyed, the changed pixels red, the changed areas boxed."""
    grey = (after.mean(axis=2, keepdims=True) * 0.55).astype(np.uint8).repeat(3, axis=2)
    grey[mask] = (240, 70, 60)
    im = Image.fromarray(grey)
    d = ImageDraw.Draw(im)
    for b in boxes[:8]:
        d.rectangle(b, outline=(255, 200, 80), width=3)
    return im


def compare(before_dir, after_dir, noise):
    names = []
    info = {}
    for d in (after_dir, before_dir):
        p = os.path.join(d, "pics.json")
        if os.path.exists(p):
            for e in json.load(open(p))["pictures"]:
                if e["name"] not in info:
                    info[e["name"]] = e
                    names.append(e["name"])
    rows = []
    for n in names:
        a, b = os.path.join(before_dir, n + ".png"), os.path.join(after_dir, n + ".png")
        e = dict(info[n])
        if not (os.path.exists(a) and os.path.exists(b)):
            e.update(verdict="missing", share=0.0, raw=0.0, boxes=[], before=os.path.exists(a), after=os.path.exists(b))
            if os.path.exists(b):
                e["after_img"] = jpeg(load(b))
            if os.path.exists(a):
                e["before_img"] = jpeg(load(a))
            rows.append(e)
            continue
        A, B = load(a), load(b)
        m = changed(A, B)
        raw = float(m.mean())
        if n in noise:
            m &= ~noise[n]
        share = float(m.mean())
        boxes = areas(m)
        verdict = "same" if share < SAME else ("small" if share < SMALL else "changed")
        e.update(verdict=verdict, share=share, raw=raw, boxes=boxes, size=B.shape[1::-1])
        e["after_img"] = jpeg(B)
        if verdict != "same":
            e["before_img"] = jpeg(A)
            e["diff_img"] = jpeg(marked(B, m, boxes))
        rows.append(e)
    return rows


def noise_masks(after_dir, noise_dir):
    out = {}
    if not noise_dir:
        return out
    for f in os.listdir(noise_dir):
        if f.endswith(".png") and os.path.exists(os.path.join(after_dir, f)):
            out[f[:-4]] = grow(changed(load(os.path.join(after_dir, f)), load(os.path.join(noise_dir, f))), 6)
    return out


def card(e, note):
    v = e["verdict"]
    chip = {"same": "good", "small": "later", "changed": "stuck", "missing": "bug"}[v]
    h = [f'<article class="card"><header><h3>{esc(e.get("title", e["name"]))}</h3>'
         f'<span class="chip {chip}">{VERDICT[v]}</span></header>']
    if v == "missing":
        h.append(f'<p class="what">Only in {"the newer" if e.get("after") else "the older"} version (the screen did not open in the other).</p>')
    else:
        what = f'{e["share"] * 100:.1f}% of the picture changed'
        if e["raw"] - e["share"] > 0.001:
            what += f' (and {(e["raw"] - e["share"]) * 100:.1f}% that also moves between two runs of the same version, not counted)'
        if e["boxes"] and v != "same":
            w, hh = e["size"]
            spots = []
            for b in e["boxes"][:3]:
                s = where(b, w, hh)
                if s not in spots:
                    spots.append(s)
            what += ", mostly " + ", ".join(spots)
        h.append(f'<p class="what">{esc(what)}.</p>')
    if note:
        label, cls = KIND.get(note.get("kind", "ok"), ("Note", "later"))
        h.append(f'<p class="note {cls}"><b>{label}:</b> {esc(note.get("text", ""))}</p>')
    if v in ("same",):
        h.append(f'<img src="{e["after_img"]}" alt="">')
    else:
        h.append('<div class="pair">')
        if e.get("before_img"):
            h.append(f'<figure><img src="{e["before_img"]}" alt=""><figcaption>Before</figcaption></figure>')
        if e.get("after_img"):
            h.append(f'<figure><img src="{e["after_img"]}" alt=""><figcaption>After</figcaption></figure>')
        if e.get("diff_img"):
            h.append(f'<figure><img src="{e["diff_img"]}" alt=""><figcaption>What changed (red)</figcaption></figure>')
        h.append('</div>')
    h.append('</article>')
    return "".join(h)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pair", nargs=4, action="append", metavar=("BEFORE", "BEFORE_DIR", "AFTER", "AFTER_DIR"), required=True)
    ap.add_argument("--noise", nargs=2, default=None, metavar=("RUN1", "RUN2"), help="two runs of one version")
    ap.add_argument("--review", default="")
    ap.add_argument("--out", required=True)
    ap.add_argument("--title", default="Test bot, batch 7: pictures compared between versions")
    a = ap.parse_args()
    review = json.load(open(a.review)) if a.review and os.path.exists(a.review) else {}
    first_after = a.pair[0][3]
    noise = noise_masks(a.noise[0], a.noise[1]) if a.noise else {}
    seed = ""
    p = os.path.join(first_after, "pics.json")
    if os.path.exists(p):
        seed = json.load(open(p)).get("seed", "")

    body = []
    tops = []
    for bl, bd, al, ad in a.pair:
        label = f"{bl} to {al}"
        rows = compare(bd, ad, noise)
        notes = review.get(label, {})
        count = {k: sum(1 for r in rows if r["verdict"] == k) for k in VERDICT}
        flagged = sum(1 for n in notes.values() if isinstance(n, dict) and n.get("kind") in ("look", "bug"))
        tops.append((label, count, flagged, len(rows)))
        body.append(f'<h2 id="{esc(label)}">{esc(label)}</h2>')
        if notes.get("_summary"):
            body.append(f'<p class="lead">{esc(notes["_summary"])}</p>')
        for sec, blurb in SECTIONS:
            mine = [r for r in rows if r.get("section") == sec]
            if not mine:
                continue
            order = {"missing": 0, "changed": 1, "small": 2, "same": 3}
            mine.sort(key=lambda r: order[r["verdict"]])
            body.append(f'<h3 class="sec">{esc(sec)}</h3><p class="what">{esc(blurb)}</p><div class="grid">')
            body.extend(card(r, notes.get(r["name"])) for r in mine)
            body.append('</div>')

    big = []
    for label, count, flagged, n in tops:
        big.append(f'<div><b>{count["same"]}/{n}</b><span>{esc(label)}: the same</span></div>')
        big.append(f'<div><b>{count["changed"] + count["small"]}</b><span>changed</span></div>')
        big.append(f'<div class="{"bad" if flagged else ""}"><b>{flagged}</b><span>worth a look or a problem</span></div>')
    summary = review.get("summary", "")
    page = f"""<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{esc(a.title)}</title>
<link rel="preconnect" href="https://fonts.googleapis.com"><link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;600&family=Silkscreen&display=swap" rel="stylesheet">
<style>
:root{{color-scheme:dark;--bg:#19142a;--plate:#241d3a;--ink:#e8e4bc;--dim:#a9b59c;--amber:#ffc850;--red:#f0604a;--blue:#7fb2d8}}
*{{box-sizing:border-box;min-width:0}}
body{{margin:0;background:var(--bg);color:var(--ink);font:16px/1.55 Inter,system-ui,sans-serif;overflow-x:clip}}
.wrap{{max-width:1400px;margin:0 auto;padding:0 18px 40px}}
h1{{font:400 clamp(26px,4.5vw,42px)/1.1 Silkscreen,monospace;margin:28px 0 12px;color:var(--amber)}}
.sub,.what{{color:var(--dim)}} .what{{font-size:14px;margin:6px 0}}
.lead{{max-width:900px}}
.big{{display:flex;gap:16px;flex-wrap:wrap;margin:14px 0}}
.big div{{background:var(--plate);border:2px solid #3a3058;padding:10px 14px}}
.big b{{display:block;font:400 26px/1.1 Silkscreen,monospace}}.big .bad b{{color:var(--red)}}
.big span{{font-size:13px;color:var(--dim)}}
h2{{font:400 24px/1.2 Silkscreen,monospace;color:var(--amber);margin:36px 0 8px}}
h3.sec{{font:600 19px/1.2 Inter,sans-serif;margin:24px 0 4px}}
.grid{{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,420px),1fr));gap:16px}}
.card{{background:var(--plate);border:2px solid #3a3058;padding:14px 16px}}
.card header{{display:flex;justify-content:space-between;gap:10px;align-items:center;flex-wrap:wrap}}
.card h3{{margin:0;font:600 17px/1.2 Inter,sans-serif}}
.chip{{font:400 12px/1 Silkscreen,monospace;padding:6px 8px;background:#2f2748}}
.chip.good{{color:#9fe07f}}.chip.bug{{color:var(--red)}}.chip.stuck{{color:var(--amber)}}.chip.later{{color:var(--blue)}}
.note{{font-size:14px;padding:8px 10px;background:#2f2748;margin:8px 0}}
.note.good b{{color:#9fe07f}}.note.stuck b{{color:var(--amber)}}.note.bug b{{color:var(--red)}}
.card img{{width:100%;display:block;image-rendering:pixelated;border:1px solid #3a3058}}
.pair{{display:grid;gap:8px}}
figure{{margin:0}}figcaption{{font-size:12px;color:var(--dim)}}
</style></head><body><div class="wrap">
<h1>{esc(a.title)}</h1>
<p class="sub">The bot took the same pictures in each version: world {esc(seed)}, daylight held, no land events, no falling snow, enemies and animals hidden while the land is pictured. What also moves between two runs of the same version is not counted.</p>
<div class="big">{"".join(big)}</div>
{f'<p class="lead">{esc(summary)}</p>' if summary else ''}
{"".join(body)}
</div></body></html>"""
    open(a.out, "w").write(page)
    print(f"wrote {a.out} ({os.path.getsize(a.out) // 1024} KB)")
    for label, count, flagged, n in tops:
        print(f"{label}: {count['same']} same, {count['small']} small, {count['changed']} changed, {count['missing']} missing of {n}")


if __name__ == "__main__":
    main()
