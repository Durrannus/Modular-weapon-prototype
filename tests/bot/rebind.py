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
    moved = f.get("rebinds", [])
    if moved and all(r["new_works"] and not r["old_works"] for r in moved):
        meaning = ("Every moved button works, and the old button stops, for one player alone and for a player on their own "
                   "controller: the controls read Godot's list of bindings, so a rebinding screen can be built on it.")
    elif moved:
        bad = [r for r in moved if not r["new_works"] or r["old_works"]]
        meaning = ("<b>%d of %d moved buttons did not move cleanly</b> (the table says which): either the new button does "
                   "nothing or the old one still does it. A rebinding screen needs every button read from the list of bindings." % (len(bad), len(moved)))
    else:
        meaning = ""
    return """<section class="card wide"><h2>Every controller button, and after rebinding</h2>
<p class="what">Each button and stick pressed on its own in the Highlands: what the game read it as, and what happened.
<b>%d of %d did what their binding says.</b></p>
<div class="tbl"><table><tr><th>Button</th><th>Meant to</th><th>The game read it as</th><th>What happened</th><th></th></tr>%s</table></div>
<p class="what">%s %s</p>
<div class="tbl"><table><tr><th>Who</th><th>What</th><th>Moved</th><th>New button</th><th>Old button</th></tr>%s</table></div></section>""" % (
        good, len(f.get("buttons", [])), "".join(rows), screen, meaning, "".join(rrows))
