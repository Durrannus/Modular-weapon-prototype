"""Batch 12's part of the rundown page: button mashing and saving at awkward moments (tests/bot/mash.gd).
Used by rundown.py."""
import html

CSS = ""


def esc(s):
    return html.escape(str(s))


def section(runs):
    facts = [r.get("mash") for r in runs if r.get("mash")]
    if not facts:
        return ""
    f = facts[0]
    mrows = "".join("<tr><td>%s</td><td>%d</td><td>%s</td><td>%s</td></tr>" % (
        esc(m.get("where")), m.get("presses", 0), esc(", ".join(m.get("opened", {}).keys()) or "none"),
        "all closed, player walks" if m.get("ok") else "<b>PROBLEM</b>") for m in f.get("mashes", []))
    srows = "".join("<tr><td>%s</td><td>%s</td></tr>" % (
        esc(s.get("moment")), "loaded fine" if s.get("ok") and not s.get("problems") else "<b>%s</b>" % esc("; ".join(s.get("problems", [])) or "did not get to save"))
        for s in f.get("saves", []))
    return """<section class="card wide"><h2>Button mashing and saving at awkward moments</h2>
<p class="what">Every button and stick pressed at random, fast, for 40 s in each place (Quit game is the one press held
back). Afterwards the bot backs out of whatever opened and checks the player can still walk. Then Start, Back to title
in the middle of things, and the same character and world loaded again: is the player standing, health sane and the
bag the same?</p>
<div class="tbl"><table><tr><th>Mashing at</th><th>Presses</th><th>Screens that came up</th><th>After</th></tr>%s</table></div>
<div class="tbl"><table><tr><th>Saved and loaded</th><th>After loading</th></tr>%s</table></div></section>""" % (mrows, srows)
