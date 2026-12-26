"""Batch 11's part of the rundown page: the goals played in order and timed (tests/bot/goals.gd). Used by rundown.py."""
import html

CSS = ".split{display:inline-block;height:10px;vertical-align:middle}.w{background:#5b7fa6}.f{background:#c0603a}.o{background:#9aa5b1}"


def esc(s):
    return html.escape(str(s))


def section(runs):
    facts = [r.get("goals") for r in runs if r.get("goals")]
    if not facts:
        return ""
    rows = []
    total = 0.0
    for f in facts:
        for g in f.get("goals", []):
            s = max(1.0, g.get("seconds", 0))
            w, fi = g.get("walking", 0), g.get("fighting", 0)
            o = max(0.0, s - w - fi)
            total += s if g.get("done") else 0
            bar = "".join("<span class='split %s' style='width:%dpx'></span>" % (c, int(160 * v / s)) for c, v in [("w", w), ("f", fi), ("o", o)])
            parts = "; ".join("%s %.0f s" % (esc(p[0]), p[1]) for p in g.get("parts", []))
            rows.append("<tr><td>%s</td><td>%s</td><td>%.1f min</td><td>%s %.0f s walking, %.0f s fighting (%d fights), %.0f s the rest</td><td>%d</td><td>%d</td><td><small>%s</small></td></tr>" % (
                esc(g.get("name", "?")), "done" if g.get("done") else "<b>NOT DONE</b>", s / 60, bar, w, fi, g.get("fights", 0), o,
                g.get("falls", 0), g.get("helped", 0), parts))
    weapon = facts[0].get("weapon", "?")
    return """<section class="card wide"><h2>Goal timings</h2>
<p class="what">A new character plays the game's goals in order with the %s, walking the land's own paths, fighting
whatever gets in the way, mining and smelting what the goal needs. Each goal is timed in game time and split into
walking, fighting and the rest. "Put past a stuck spot" is the bot's own help when its walking got stuck on rock for
8 s (the bot's fault, not the game's). The bot is a slow player: people will be quicker. All done goals together:
%.0f minutes.</p>
<div class="tbl"><table><tr><th>Goal</th><th></th><th>Time</th><th>Where the time went</th><th>Falls</th><th>Bot put past a stuck spot</th><th>Parts</th></tr>%s</table></div></section>""" % (
        esc(weapon), total / 60, "".join(rows))
