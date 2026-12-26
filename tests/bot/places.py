"""Batch 16's part of the rundown page: each named place walked in and finished (tests/bot/places.gd).
Used by rundown.py."""
import html

CSS = ".placeok{color:#2d7a3a}.placebad{color:#b3261e;font-weight:600}"


def esc(s):
    return html.escape(str(s))


def section(runs):
    facts = [r.get("places") for r in runs if r.get("places")]
    if not facts:
        return ""
    rows = []
    bag_rows = []
    for f in facts:
        for p in f.get("places", []):
            steps = "".join("<li class='%s'>%s</li>" % ("placeok" if ok else "placebad", esc(w)) for ok, w in p.get("steps", []))
            helped = esc("; ".join(dict.fromkeys(p.get("helped", []))) or "none")
            rows.append("<tr><td><b>%s</b><br>%s</td><td><ul>%s</ul></td><td>%s</td><td>%s</td></tr>" % (
                esc(p.get("name")), "<span class='placeok'>finished</span>" if p.get("done") else "<span class='placebad'>NOT finished</span>",
                steps, esc(p.get("saved") or "-"), helped))
        for b in f.get("full_bag", []):
            bag_rows.append("<tr><td>%s</td><td>%s</td><td class='%s'>%s</td></tr>" % (
                esc(b.get("place")), esc(b.get("what")), "placebad" if b.get("bug") else "placeok", esc(b.get("outcome"))))
    return """<section class="card wide"><h2>The named places, walked in and finished</h2>
<p class="what">Each place built since version 140, done the way a player does it on the controller: the left stick
walks, Y uses, X strikes and digs, RB is the rune, A dodges. Halfway through each the bot goes Back to title, opens the
character and world again and compares the place's own save and the bag. The help it had is listed: it is put a few
tiles from each place (the walk across the moor is the goals bot's), its health is kept up in a fight, and anything a
place needs from elsewhere that it has not got is given.</p>
<div class="tbl"><table><tr><th>Place</th><th>What happened</th><th>Saved halfway</th><th>Help</th></tr>%s</table></div>
<h3>Every pickup with a full bag</h3>
<p class="what">Before each pickup the bag was filled to the last slot (and put back after). Where did the thing go?</p>
<div class="tbl"><table><tr><th>Place</th><th>Pickup</th><th>Where it went</th></tr>%s</table></div></section>""" % ("".join(rows), "".join(bag_rows))
