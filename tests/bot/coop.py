"""Batch 9's part of the rundown page: two bots playing together (tests/bot/coop.gd). Used by rundown.py."""
import html

CSS = ""


def esc(s):
    return html.escape(str(s))


def section(runs):
    facts = [r.get("coop") for r in runs if r.get("coop")]
    if not facts:
        return ""
    rows = []
    for f in facts:
        fi = f.get("fight", {})
        m = f.get("mined", {})
        rows.append("<tr><td>%.1f tiles</td><td>two +%s, one +%s</td><td>%s in %.0f s, %s of %s beaten</td><td>%.0f</td><td>%.0f%s</td><td>%s</td></tr>" % (
            f.get("apart_most", 0), m.get("two", "?"), m.get("one", "?"), esc(fi.get("end", "?")), fi.get("seconds", 0),
            fi.get("kills", "?"), fi.get("foes", "?"), fi.get("taken_one", 0), fi.get("taken_two", 0), " (went down)" if fi.get("two_down") else "",
            "same" if f.get("bags_before") == f.get("bags_after") else "CHANGED"))
    return """<section class="card wide"><h2>Co-op: two bots on one screen</h2>
<p class="what">Two pretend controllers join on the title, each picks a new character, one new world. Both walk, player two
mines with the pickaxe on its own cross, both fight a goblin group (player one as every run fights, player two walks in and
taps X), back to the title, both join again, pick their own characters and the same world, and both bags are compared.
Problems are in the Co-op section below.</p>
<div class="tbl"><table><tr><th>Most apart walking opposite ways for 6 s</th><th>Stone from player two's rock</th><th>The fight</th>
<th>Health player one lost</th><th>Health player two lost</th><th>Bags after loading</th></tr>%s</table></div></section>""" % "".join(rows)
