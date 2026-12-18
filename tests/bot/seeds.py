"""Batch 10's part of the rundown page: many random worlds made and checked fair (tests/bot/seeds.gd). Used by
rundown.py."""
import html
import statistics

CSS = ""


def esc(s):
    return html.escape(str(s))


def _spread(xs):
    xs = sorted(x for x in xs if x is not None and x >= 0)
    if not xs:
        return "-", "-", "-"
    return xs[0], statistics.median(xs), xs[-1]


def section(runs):
    ws = []
    for r in runs:
        ws.extend((r.get("seeds") or {}).get("worlds", []))
    if not ws:
        return ""
    n = len(ws)
    bad = [w for w in ws if w.get("unreached")]
    rows = []

    def row(what, xs, unit, note=""):
        lo, mid, hi = _spread(xs)
        fmt = (lambda v: v if isinstance(v, str) else ("%.0f" % v if isinstance(v, (int, float)) else str(v)))
        rows.append("<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>" % (esc(what), fmt(lo), fmt(mid), fmt(hi), unit, esc(note)))

    row("Steps of walking to the nearest tin", [w["tin_walk"] for w in ws], "steps", "%d worlds over 40" % sum(1 for w in ws if w["tin_walk"] < 0 or w["tin_walk"] > 40))
    row("Steps of walking to the nearest copper", [w["copper_walk"] for w in ws], "steps", "%d worlds with none to walk to" % sum(1 for w in ws if w["copper_walk"] < 0))
    row("The nearest hostile group's home", [w["nearest_foes"] for w in ws], "tiles", "the safe hills are 40 tiles")
    row("Trees to fell within 30 tiles of the cave", [w["pines_near"] for w in ws], "trees", "%d worlds with fewer than 3" % sum(1 for w in ws if w["pines_near"] < 3))
    row("Chests that can be walked to", [w["chests"][0] for w in ws], "chests", "%d chests in all that can't" % sum(w["chests"][1] - w["chests"][0] for w in ws))
    row("The farthest chest", [w["chest_far"] for w in ws], "steps")
    row("Groups of enemies and animals", [w["groups"] for w in ws], "groups")
    row("Time to make the world (no painting)", [w["made_s"] for w in ws], "seconds")
    far = {}
    for w in ws:
        for k, v in w.get("places", {}).items():
            if v is not None and v >= 0:
                far.setdefault(k, []).append(v)
    prow = "".join("<tr><td>%s</td><td>%d of %d</td><td>%s</td></tr>" % (esc(k), len(v), n, "%.0f" % statistics.median(v)) for k, v in sorted(far.items()) if not k.startswith("find"))
    probs = "".join("<li class=\"bug\"><b>World %d:</b> %s cannot be walked to</li>" % (w["seed"], esc(", ".join(w["unreached"]))) for w in bad[:30])
    return """<section class="card wide"><h2>Many worlds: %d random worlds checked fair</h2>
<p class="what">Each world made the way the game makes one (land, enemies, chests, Pip, the finds, the Scrapyard, snow and
stations; nothing drawn) and walked from the cave mouth round the rock. %d of %d worlds have everything reachable.</p>
<ul class="probs">%s</ul>
<div class="tbl"><table><tr><th>Over every world</th><th>Least</th><th>Middle</th><th>Most</th><th></th><th></th></tr>%s</table></div>
<h4>Each place, walked to from the cave mouth</h4>
<div class="tbl"><table><tr><th>Place</th><th>Worlds it can be walked to</th><th>Middle steps</th></tr>%s</table></div>
</section>""" % (n, n - len(bad), n, probs or "<li>Every place, chest and find could be walked to in every world.</li>", "".join(rows), prow)
