"""Batch 6's part of the rundown page: the overnight long run (tests/bot/long.gd). How memory, the game's objects and
the frame's own work changed from the first hour to the last (a leak or a slowdown shows as steady growth), and how
each thing the bot kept doing went, round after round. Used by rundown.py."""
import html

CSS = """
.long .graph{background:#1d1830;border:2px solid #3a3058;padding:8px;margin:8px 0}
.long .graph svg{width:100%;height:auto;display:block}
.long .ok{color:#9fe07f}.long .warn{color:var(--amber)}.long .bad{color:var(--red)}
"""


def esc(s):
    return html.escape(str(s))


def _mean(xs):
    xs = [x for x in xs if x is not None]
    return sum(xs) / len(xs) if xs else 0.0


def _growth(samples, key, skip_min=10.0):
    """The first hour's average against the last hour's (the first minutes left out: the land is still being met)."""
    s = [x for x in samples if x["real_min"] >= skip_min] or samples
    if len(s) < 2:
        return None
    end = s[-1]["real_min"]
    span = min(60.0, (end - s[0]["real_min"]) / 3.0)
    first = _mean([x[key] for x in s if x["real_min"] <= s[0]["real_min"] + span])
    last = _mean([x[key] for x in s if x["real_min"] >= end - span])
    if first <= 0:
        return None
    return first, last, (last - first) / first


def _verdict(g, what, unit, fmt="%.0f"):
    if g is None:
        return ("warn", "%s: too few samples to tell." % what)
    first, last, share = g
    words = "%s: %s%s at the start, %s%s at the end (%+.0f%%)." % (what, fmt % first, unit, fmt % last, unit, share * 100)
    if share > 0.25:
        return ("bad", words + " It kept growing: worth a look (a leak or a slowdown).")
    if share > 0.10:
        return ("warn", words + " A little growth: watch it on the next long run.")
    return ("ok", words + " Steady.")


def _line(samples, key, colour, w=640, h=150):
    pts = [(x["real_min"], x[key]) for x in samples if x.get(key) is not None]
    if len(pts) < 2:
        return ""
    x0, x1 = pts[0][0], max(pts[-1][0], pts[0][0] + 1)
    lo = min(p[1] for p in pts)
    hi = max(p[1] for p in pts)
    if hi - lo < 1e-6:
        hi = lo + 1
    lo -= (hi - lo) * 0.1
    xs = lambda m: 40 + (m - x0) / (x1 - x0) * (w - 50)
    ys = lambda v: h - 20 - (v - lo) / (hi - lo) * (h - 34)
    path = " ".join("%s%.1f,%.1f" % ("M" if i == 0 else "L", xs(m), ys(v)) for i, (m, v) in enumerate(pts))
    return ('<svg viewBox="0 0 %d %d" role="img"><path d="%s" fill="none" stroke="%s" stroke-width="2"/>'
            '<text x="4" y="14" fill="#a99fc4" font-size="11">%.0f</text><text x="4" y="%d" fill="#a99fc4" font-size="11">%.0f</text>'
            '<text x="40" y="%d" fill="#a99fc4" font-size="11">0 h</text><text x="%d" y="%d" fill="#a99fc4" font-size="11" text-anchor="end">%.1f h</text></svg>') % (
        w, h, path, colour, hi, h - 22, lo, h - 4, w - 10, h - 4, x1 / 60.0)


def section(runs):
    runs = [r for r in runs if r.get("long")]
    if not runs:
        return ""
    out = ['<h2>The overnight long run</h2><div class="long">']
    for r in runs:
        L = r["long"]
        s = L.get("samples", [])
        out.append('<p>World %s: <b>%.1f hours</b> of real time, <b>%.1f hours of play</b> (headless, faster than real), '
                   '<b>%d rounds</b> of: a jump somewhere new on the land, a walk, mining rock and tin, a tree every other '
                   'round, a fight with the next weapon in turn, and every 5th round back to the title and load again. '
                   'The player fell %d time(s).</p>' % (
                       esc(r.get("seed")), L.get("real_min", 0) / 60.0, L.get("game_min", 0) / 60.0, L.get("rounds", 0), r.get("falls", 0)))
        checks = [
            _verdict(_growth(s, "mem_mb"), "Memory", " MB"),
            _verdict(_growth(s, "nodes"), "Things in the game (nodes)", ""),
            _verdict(_growth(s, "objects"), "Objects", ""),
            _verdict(_growth(s, "frame_ms"), "A frame's own work", " ms", "%.2f"),
        ]
        orphans = max((x.get("orphans", 0) for x in s), default=0)
        checks.append(("ok" if orphans == 0 else "bad", "Nodes left outside the game (lost, never freed): at most %d." % orphans))
        out.append("<ul>" + "".join('<li class="%s">%s</li>' % (c, esc(t)) for c, t in checks) + "</ul>")
        out.append('<div class="two"><div><h4>Memory (MB)</h4><div class="graph">%s</div></div>'
                   '<div><h4>Frame time (ms, the game\'s own work)</h4><div class="graph">%s</div></div>'
                   '<div><h4>Things in the game (nodes)</h4><div class="graph">%s</div></div></div>' % (
                       _line(s, "mem_mb", "#8ab4ff"), _line(s, "frame_ms", "#ffc850"), _line(s, "nodes", "#9fe07f")))
        rows = []
        for name, a in sorted(L.get("acts", {}).items(), key=lambda kv: -kv[1]["n"]):
            f = a["frames"]
            mean = f["total_ms"] / f["n"] if f["n"] else 0.0
            cls = "won" if a["ok"] == a["n"] else "lost"
            probs = "".join("<li>%s</li>" % esc(p) for p in a["problems"])
            rows.append('<tr><td>%s</td><td class="%s">%d of %d</td><td>%.1f ms</td><td>%.0f ms</td><td>%d</td><td>%s</td></tr>' % (
                esc(name), cls, a["ok"], a["n"], mean, f["worst_ms"], f["slow"], ("<ul>%s</ul>" % probs) if probs else ""))
        out.append('<h4>Each thing it kept doing</h4><div class="tbl"><table><tr><th>What</th><th>Went fine</th><th>Frame (mean)</th>'
                   '<th>Worst frame</th><th>Slow frames</th><th>Trouble (the first few)</th></tr>%s</table></div>' % "".join(rows))
    out.append("</div>")
    return "".join(out)
