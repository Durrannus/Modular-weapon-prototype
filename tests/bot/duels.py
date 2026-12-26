"""Batch 8's part of the rundown page: the balance numbers (tests/bot/duels.gd). One enemy against one weapon at a time:
how long the kill took, how many blows landed, how much health the player lost. A grid of every pairing, each enemy's
own numbers, each weapon's, and what stands out. Used by rundown.py."""
import html
import statistics

CSS = """
.duels .grid8{overflow-x:auto}
.duels table.g td,.duels table.g th{text-align:center;white-space:nowrap}
.duels table.g td:first-child,.duels table.g th:first-child{text-align:left}
.duels .fast{background:#24402a}.duels .slow{background:#4a2a2a}.duels .vslow{background:#6a2626}
.duels .fell{color:var(--red);font-weight:700}.duels .dim{color:var(--dim)}
.duels .key span{display:inline-block;padding:2px 8px;margin-right:6px}
"""

ORDER = ["sword", "bow", "hammer", "staff"]
METALS = ["tin", "copper", "bronze"]


def esc(s):
    return html.escape(str(s))


def _duels(runs):
    out = []
    lives = {}
    for r in runs:
        d = r.get("duels") or {}
        out.extend(d.get("duels", []))
        lives.update(d.get("lives", {}))
    return out, lives


def _mean(xs):
    xs = [x for x in xs if x is not None]
    return sum(xs) / len(xs) if xs else None


def _cell(ds):
    """One pairing's runs: mean kill time (only kills), blows, fell?"""
    kills = [d for d in ds if d.get("killed")]
    fell = sum(1 for d in ds if d.get("end") == "fell")
    t = _mean([d["kill_s"] for d in kills])
    hits = _mean([d["hits"] for d in kills])
    taken = _mean([d["taken"] for d in ds])
    return {"t": t, "hits": hits, "taken": taken, "fell": fell, "n": len(ds), "kills": len(kills),
            "never": sum(1 for d in ds if not d.get("killed") and int(d.get("hits", 0)) == 0)}


def section(runs):
    ds, lives = _duels(runs)
    if not ds:
        return ""
    weapons = []
    for kind in ORDER:
        for m in METALS:
            names = sorted({d["weapon"] for d in ds if d["kind"] == kind and d["metal"] == m})
            weapons.extend([(kind, m, n) for n in names])
    foes = []
    for d in ds:
        if d["foe"] not in foes:
            foes.append(d["foe"])
    name_of = {d["foe"]: d["foe_name"] for d in ds}
    hp_of = {d["foe"]: d["foe_hp"] for d in ds}
    cells = {}
    for f in foes:
        for w in weapons:
            cells[(f, w)] = _cell([d for d in ds if d["foe"] == f and d["weapon"] == w[2]])

    # The grid: seconds to kill, coloured against that enemy's middle time over every weapon.
    head = "".join("<th>%s</th>" % esc(w[2].replace(" ", "<br>", 1)).replace("&lt;br&gt;", "<br>") for w in weapons)
    rows = []
    finds = []
    for f in foes:
        times = [cells[(f, w)]["t"] for w in weapons if cells[(f, w)]["t"] is not None]
        mid = statistics.median(times) if times else None
        tds = []
        for w in weapons:
            c = cells[(f, w)]
            if c["t"] is None:
                txt = "never hit it" if c["never"] else "lived"
                tds.append('<td class="vslow">%s%s</td>' % (txt, ' <span class="fell">fell</span>' if c["fell"] else ""))
                continue
            cls = ""
            if mid:
                if c["t"] >= mid * 2.0:
                    cls = "vslow"
                elif c["t"] >= mid * 1.4:
                    cls = "slow"
                elif c["t"] <= mid / 1.6:
                    cls = "fast"
            tds.append('<td class="%s">%.1f s<br><span class="dim">%.0f blows</span>%s</td>' % (
                cls, c["t"], c["hits"] or 0, ' <span class="fell">fell %d</span>' % c["fell"] if c["fell"] else ""))
        lv = lives.get(f)
        where = "%.0f-%.0f tiles out" % (lv["near"], lv["far"]) if lv else ("called in" if f == "bat" else "")
        rows.append("<tr><td><b>%s</b><br><span class=\"dim\">%.0f health; %s</span></td>%s</tr>" % (esc(name_of[f]), hp_of[f], esc(where), "".join(tds)))
    grid = '<div class="grid8 tbl"><table class="g"><tr><th>Enemy</th>%s</tr>%s</table></div>' % (head, "".join(rows))

    # Each enemy: what it does to you.
    erows = []
    for f in foes:
        fd = [d for d in ds if d["foe"] == f]
        taken = _mean([d["taken"] for d in fd])
        big = max([d.get("biggest", 0) for d in fd] or [0])
        fell = sum(1 for d in fd if d.get("end") == "fell")
        hurt = sum(1 for d in fd if d.get("taken", 0) > 0)
        called = max([d.get("called", 0) for d in fd] or [0])
        hp = fd[0]["player_hp"] if fd else 100
        erows.append("<tr><td>%s</td><td>%.0f</td><td>%d of %d</td><td>%.1f</td><td>%s</td><td>%s</td><td>%s</td></tr>" % (
            esc(name_of[f]), hp_of[f], hurt, len(fd), taken or 0, "%.0f" % big if big else "-",
            "%d" % -(-hp // big) if big else "-", ("%d" % fell) if fell else "-") + "")
        if big == 0:
            finds.append(("look", "The %s never hurt the player in %d duels." % (name_of[f], len(fd))))
        if fell:
            finds.append(("bug", "The player fell to a lone %s %d time(s) of %d." % (name_of[f], fell, len(fd))))
    etable = ('<div class="tbl"><table><tr><th>Enemy</th><th>Its health</th><th>Duels it hurt you in</th><th>Health you lost (mean)</th>'
              '<th>Its biggest hit</th><th>Such hits to fell you</th><th>You fell</th></tr>%s</table></div>' % "".join(erows))

    # Each weapon: over every enemy.
    wrows = []
    for w in weapons:
        wd = [d for d in ds if d["weapon"] == w[2]]
        kills = [d for d in wd if d.get("killed")]
        rel = []
        for f in foes:
            times = [cells[(f, x)]["t"] for x in weapons if cells[(f, x)]["t"] is not None]
            mid = statistics.median(times) if times else None
            t = cells[(f, w)]["t"]
            if mid and t:
                rel.append(t / mid)
        wrows.append("<tr><td>%s</td><td>%.0f</td><td>%d of %d</td><td>%.1f s</td><td>%s</td><td>%.1f</td></tr>" % (
            esc(w[2]), wd[0].get("damage", 0) if wd else 0, len(kills), len(wd), _mean([d["kill_s"] for d in kills]) or 0,
            "%.2f" % statistics.median(rel) if rel else "-", _mean([d["taken"] for d in wd]) or 0))
    wtable = ('<div class="tbl"><table><tr><th>Weapon</th><th>Its damage number</th><th>Kills</th><th>Mean time to kill</th>'
              '<th>Against the middle weapon (1.00 = middle; 2 = twice as slow)</th><th>Health you lost a duel</th></tr>%s</table></div>' % "".join(wrows))

    # What stands out: a weapon far slower or faster than the rest against an enemy, metals that change little.
    for f in foes:
        times = {w: cells[(f, w)]["t"] for w in weapons if cells[(f, w)]["t"] is not None}
        if not times:
            continue
        mid = statistics.median(times.values())
        for w, t in times.items():
            if t >= mid * 2.0 and t - mid > 2.0:
                finds.append(("look", "%s takes %.1f s on the %s, %.1f times the middle weapon's %.1f s." % (w[2], t, name_of[f], t / mid, mid)))
        for w in weapons:
            c = cells[(f, w)]
            if c["t"] is None and c["n"]:
                finds.append(("bug" if c["never"] else "look", "%s did not kill the %s in %d duel(s)%s." % (
                    w[2], name_of[f], c["n"], " (no blow ever landed)" if c["never"] else "")))
    for kind in ORDER:
        tin = [w for w in weapons if w[0] == kind and w[1] == "tin"]
        bro = [w for w in weapons if w[0] == kind and w[1] == "bronze"]
        if not tin or not bro:
            continue
        r = []
        for f in foes:
            a, b = cells[(f, tin[0])]["t"], cells[(f, bro[0])]["t"]
            if a and b:
                r.append(b / a)
        if r:
            share = statistics.median(r)
            finds.append(("ok" if share < 0.85 else "look", "%s: the bronze one kills in %.0f%% of the tin one's time (the middle over every enemy)." % (kind.capitalize(), share * 100)))
    flist = "".join('<li class="%s"><b>%s</b> %s</li>' % (k, {"bug": "Problem:", "look": "Worth a look:", "ok": "Fine:"}[k], esc(t)) for k, t in finds)
    hp = ds[0]["player_hp"] if ds else 100
    return """<section class="duels"><h2>Balance numbers: one enemy, one weapon</h2>
<p class="what">Each enemy alone against each weapon a player starts with, made in tin, copper and bronze, %d duels in all.
The player is a new character (level 1, %.0f health, no armour, no perks) using the weapon's starting rune. The bot fights on the
pretend controller as in every other run (keeps its weapon's distance, taps the attack, fires the rune, dodges a wind-up), so
these are a fair player's numbers, not the best possible. Daylight; a shaman's bats and the hounds a howl calls in count as part
of the duel.</p>
<h4>What stands out</h4><ul class="probs">%s</ul>
<h4>Seconds to kill (and blows that landed)</h4>
<p class="key"><span class="fast">much faster than the middle weapon</span><span class="slow">1.4x slower</span><span class="vslow">2x slower, or no kill</span></p>
%s
<h4>Each enemy</h4>%s
<h4>Each weapon</h4>%s
</section>""" % (len(ds), hp, flist or "<li>Nothing stood out.</li>", grid, etable, wtable)
