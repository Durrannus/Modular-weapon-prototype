"""Two boss simulator runs side by side: what a version's changes did to every weapon's fight with Rattlecrown.

    python3 tests/bot/compare_sim.py --before /tmp/sim/part-* --after /tmp/sim130/part-* --out page.html \
        --names "Version 128" "Version 130"

Darren, 17 December 2026: "Based on the weapons results for beating rattlecrown what needs adjusted", then "Go".
"""
import argparse
import json
import os
import statistics
from html import escape

WEAPON = {"sword": "Sword", "bow": "Bow", "hammer": "Hammer", "staff": "Staff"}


def esc(s):
    return escape(str(s))


def load(dirs):
    runs = []
    for d in dirs:
        p = os.path.join(d, "report.json")
        if os.path.exists(p):
            runs.append(json.load(open(p)))
    builds = {}
    for r in runs:
        for b in r.get("boss", []):
            if "build" in b:
                e = builds.setdefault(b["build"], {"kind": b["weapon"], "source": b.get("source", ""), "damage": b.get("damage", 0)})
                e["topped" if b.get("topped") else "fair"] = b
    return runs, builds


def his_time(t):
    ph = (t or {}).get("phases", {})
    return t["seconds"] - ph["2"] if t and t["end"] == "won" and "2" in ph else None


def champs(t):
    ph = (t or {}).get("phases", {})
    return ph["2"] if t and t["end"] == "won" and "2" in ph else None


def med(xs):
    xs = [x for x in xs if x is not None]
    return statistics.median(xs) if xs else None


def summary(builds, kind):
    rows = [e for e in builds.values() if e["kind"] == kind]
    him = [his_time(e.get("topped")) for e in rows]
    ch = [champs(e.get("topped")) for e in rows]
    lives = [e["topped"]["taken"] / 100.0 for e in rows if e.get("topped") and e["topped"]["end"] == "won"]
    fair = [e.get("fair") for e in rows if e.get("fair")]
    past1 = sum(1 for f in fair if f["end"] == "won" or f.get("phase_end", 0) >= 2)
    wins = sum(1 for f in fair if f["end"] == "won")
    best = min(((his_time(e.get("topped")), n) for n, e in builds.items() if e["kind"] == kind and his_time(e.get("topped")) is not None), default=(None, ""))
    return dict(him=med(him), ch=med(ch), lives=med(lives), past1=past1, wins=wins, fair=len(fair), best=best)


def hurt(runs):
    tot = {}
    n = 0
    phase = {}
    for r in runs:
        for b in r.get("boss", []):
            if b.get("topped") and b.get("end") == "won":
                n += 1
                for k, v in b.get("hurt", {}).items():
                    tot[k] = tot.get(k, 0.0) + v
                for k, v in b.get("by_phase", {}).items():
                    phase[k] = phase.get(k, 0.0) + v
    s = sum(tot.values()) or 1.0
    return {k: v / s for k, v in tot.items()}, {k: v / max(n, 1) / 100.0 for k, v in phase.items()}, n


def fmt(x, unit=" s", d=0):
    return "&ndash;" if x is None else ("%." + str(d) + "f%s") % (x, unit)


def arrow(a, b, lower_better=True):
    if a is None or b is None or a == 0:
        return ""
    ch = (b - a) / a
    if abs(ch) < 0.005:
        return ""
    good = ch < 0 if lower_better else ch > 0
    return ' <span class="%s">%+.0f%%</span>' % ("up" if good else "down", ch * 100)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--before", nargs="+", required=True)
    ap.add_argument("--after", nargs="+", required=True)
    ap.add_argument("--names", nargs=2, default=["Before", "After"])
    ap.add_argument("--out", required=True)
    ap.add_argument("--changes", default="")
    a = ap.parse_args()
    ra, ba = load(a.before)
    rb, bb = load(a.after)
    A, B = a.names

    kinds = []
    for k in ["hammer", "sword", "bow", "staff"]:
        x, y = summary(ba, k), summary(bb, k)
        kinds.append("<tr><td>%s</td><td>%s &rarr; %s%s</td><td>%s &rarr; %s%s</td><td>%s &rarr; %s%s</td><td>%d &rarr; %d of %d</td><td>%s</td></tr>" % (
            WEAPON[k], fmt(x["him"]), fmt(y["him"]), arrow(x["him"], y["him"]), fmt(x["ch"]), fmt(y["ch"]), arrow(x["ch"], y["ch"]),
            fmt(x["lives"], "", 1), fmt(y["lives"], "", 1), arrow(x["lives"], y["lives"]), x["past1"], y["past1"], y["fair"],
            esc("%s, %.0f s" % (y["best"][1], y["best"][0])) if y["best"][0] is not None else "&ndash;"))
    ha, pa, na = hurt(ra)
    hb, pb, nb = hurt(rb)
    keys = sorted(set(ha) | set(hb), key=lambda k: -hb.get(k, 0))
    hurt_rows = "".join("<tr><td>%s</td><td>%.0f%% &rarr; %.0f%%</td></tr>" % (esc(k), ha.get(k, 0) * 100, hb.get(k, 0) * 100) for k in keys[:8])
    phase_rows = "".join("<tr><td>Phase %s</td><td>%.1f &rarr; %.1f%s</td></tr>" % (k, pa.get(k, 0), pb.get(k, 0), arrow(pa.get(k), pb.get(k))) for k in sorted(set(pa) | set(pb)))

    per = []
    for k in ["hammer", "sword", "bow", "staff"]:
        names = [n for n, e in bb.items() if e["kind"] == k]
        names.sort(key=lambda n: his_time(bb[n].get("topped")) or 1e9)
        trs = []
        for n in names:
            x, y = ba.get(n, {}), bb[n]
            hx, hy = his_time(x.get("topped")), his_time(y.get("topped"))
            fx, fy = x.get("fair"), y.get("fair")
            fw = lambda f: "&ndash;" if not f else ("Won!" if f["end"] == "won" else "phase %d" % f.get("phase_end", 0))
            trs.append("<tr><td>%s</td><td>%.1f &rarr; %.1f</td><td>%s &rarr; %s%s</td><td>%s &rarr; %s</td></tr>" % (
                esc(n), x.get("damage", 0), y.get("damage", 0), fmt(hx), fmt(hy), arrow(hx, hy), fw(fx), fw(fy)))
        per.append("<h3>%s</h3><div class=\"tbl\"><table><tr><th>Weapon</th><th>Damage</th><th>Time on him (phases 2-4)</th><th>Fair run reached</th></tr>%s</table></div>" % (WEAPON[k], "".join(trs)))

    changes = "".join("<li>%s</li>" % esc(c) for c in a.changes.split("|") if c.strip())
    page = """<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Boss simulator: %(A)s against %(B)s</title>
<meta name="claude:search" content="Before and after numbers from an automated boss-fight simulator for a pixel-art game: every weapon's time to beat the boss, health lost, and which attacks hurt most, compared between two versions after balance changes.">
<link href="https://fonts.googleapis.com/css2?family=Silkscreen&family=Inter:wght@400;600&display=swap" rel="stylesheet">
<style>
:root{color-scheme:dark;--bg:#19142a;--plate:#241d3a;--ink:#e8e4bc;--dim:#a9b59c;--amber:#ffc850;--red:#f0604a;--green:#9fe07f}
*{box-sizing:border-box;min-width:0}body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.55 Inter,system-ui,sans-serif}
.wrap{max-width:1100px;margin:0 auto;padding:24px 18px 40px}h1{font:400 clamp(26px,4.5vw,40px)/1.1 Silkscreen,monospace;color:var(--amber);margin:0 0 10px}
h2{font:400 20px/1.2 Silkscreen,monospace;color:var(--amber);margin:30px 0 10px}h3{margin:18px 0 6px;font-size:17px}
.card{background:var(--plate);border:2px solid #3a3058;padding:14px 16px;margin-bottom:16px}.dim{color:var(--dim);font-size:14px}
.tbl{overflow-x:auto}table{border-collapse:collapse;width:100%%;font-size:14px}th,td{text-align:left;padding:6px;border-bottom:1px solid #3a3058;vertical-align:top}th{color:var(--dim);font-weight:600}
.up{color:var(--green)}.down{color:var(--red)}.two{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%%,320px),1fr));gap:16px}
</style></head><body><div class="wrap">
<h1>Rattlecrown: %(A)s &rarr; %(B)s</h1>
<p class="dim">The boss simulator ran every weapon a player can make or find (%(n)d) against him again: once with health topped up to the win, once fair to the first fall. Same world, same bot. Green is better for the player.</p>
%(changes)s
<h2>Each kind of weapon</h2><div class="card"><div class="tbl"><table><tr><th>Weapon</th><th>Time on him, middle weapon</th><th>Champions (phase 1)</th><th>Health bars a win costs</th><th>Fair runs past phase 1</th><th>Quickest now</th></tr>%(kinds)s</table></div>
<p class="dim">"Time on him" is from his getting up to his fall, for the middle weapon of that kind. One run each, so a few seconds either way is luck.</p></div>
<div class="two"><div class="card"><h3>What hurt most (share of health lost)</h3><table>%(hurt)s</table><p class="dim">A best guess: the bot goes by who was near.</p></div>
<div class="card"><h3>Health bars each phase costs</h3><table>%(phase)s</table></div></div>
<h2>Every weapon</h2><div class="card">%(per)s</div>
</div></body></html>""" % dict(A=esc(A), B=esc(B), n=len(bb), kinds="".join(kinds), hurt=hurt_rows, phase=phase_rows, per="".join(per),
                              changes=('<div class="card"><h3>What changed in %s</h3><ul>%s</ul></div>' % (esc(B), changes)) if changes else "")
    with open(a.out, "w") as f:
        f.write(page)
    print("written", a.out)


if __name__ == "__main__":
    main()
