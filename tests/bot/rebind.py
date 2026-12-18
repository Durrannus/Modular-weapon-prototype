"""Batch 13's part of the rundown page: every controller button, and after rebinding (tests/bot/rebind.gd).
Used by rundown.py."""
import html

CSS = ".yes{color:#2e7d32;font-weight:600}.no{color:#c62828;font-weight:600}"


def esc(s):
    return html.escape(str(s))


def _yn(ok, yes="yes", no="no"):
    return '<span class="%s">%s</span>' % ("yes" if ok else "no", yes if ok else no)


def section(runs):
    facts = [r.get("rebind") for r in runs if r.get("rebind")]
    if not facts:
        return ""
    f = facts[0]
    rows = []
    for b in f.get("buttons", []):
        rows.append("<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>" % (
            esc(b["button"]), esc(b["means"]), esc(", ".join(b.get("read_as", [])) or "nothing"),
            esc(", ".join(b.get("happened", [])) or "nothing"), _yn(b.get("ok"), "works", "PROBLEM") + (" <small>%s</small>" % esc(b["note"]) if b.get("note") else "")))
    good = sum(1 for b in f.get("buttons", []) if b.get("ok"))
    rrows = []
    for r in f.get("rebinds", []):
        rrows.append("<tr><td>%s</td><td>%s</td><td>%s to %s</td><td>%s</td><td>%s</td></tr>" % (
            esc(r["who"]), esc(r["means"]), esc(r["old_name"]), esc(r["new_name"]),
            _yn(r["new_works"], "works", "does nothing"), _yn(not r["old_works"], "stopped", "still does it")))
    screen = "There is a screen for changing buttons." if f.get("screen") else (
        "<b>The game has no screen for changing buttons yet.</b> So the bot changed them the way such a screen would, in "
        "Godot's own list of bindings, then pressed the new button and the old one.")
    return """<section class="card wide"><h2>Every controller button, and after rebinding</h2>
<p class="what">Each button and stick pressed on its own in the Highlands: what the game read it as, and what happened.
<b>%d of %d did what their binding says.</b> (The whole map still has no controller button: a known bug.)</p>
<div class="tbl"><table><tr><th>Button</th><th>Meant to</th><th>The game read it as</th><th>What happened</th><th></th></tr>%s</table></div>
<p class="what">%s What this means: the controls code (<code>scripts/player_input.gd</code>) has every controller button
written into it, and Start, L3 and R3 are written into the pause menu, inventory and map. So for one player alone a new
button works but the old one keeps working too, and for a player on their own controller (two players) only the old
buttons ever work. A rebinding screen needs that code to read the binding list first. Not a fault today, a job for
whenever rebinding is built.</p>
<div class="tbl"><table><tr><th>Who</th><th>What</th><th>Moved</th><th>New button</th><th>Old button</th></tr>%s</table></div></section>""" % (
        good, len(f.get("buttons", [])), "".join(rows), screen, "".join(rrows))
