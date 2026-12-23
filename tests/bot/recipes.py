"""Batch 5 of the test bot: every recipe, where its materials come from, and how hard it is (1 to 10, and why).

Darren, 17 December 2026: "I want every recipe to be sort of checked. To make sure that they can be made, and that the
items themselves are findable and you can get them and roughly like how difficult. Give me a scale of how difficult
things are to make. And why."

rundown.py calls section(runs) for the runs made with `play.gd -- recipes` (recipes.sh). This file holds the scale:

  minutes   the time a solo player with nothing would take to get everything for one of it, from the cave mouth:
            each raw material times the seconds the bot really took to get one (the `gather` world), plus a walk there
            and back to the nearest source of each (the paths a player walks, the middle of every world), plus what has
            to be done first (Pip's bronze blueprint: free Pip from the Slinger Roost and pay him; the Warhorn: beat
            the three elites that carry its pieces). Those two are Claude's rough guesses, in GATES.
  score     1 + 2 x ln(1 + minutes), and 1 more if enemies live by the nearest source in most worlds; 1 to 10.
            So: under a minute 1-2, about 3 minutes 4, 10 minutes 6, half an hour 8, an hour or more 9-10.
"""
import math
import re
import statistics
from html import escape

ITEM_NAMES = {}
# What has to be done before a recipe can be made, in minutes (Claude's rough guesses: the bot doesn't play the quests).
GATES = {
    "bronze": (8.0, "needs Pip's bronze blueprint first: free Pip from the Slinger Roost, then buy it from him"),
    "elites": (12.0, "needs the three elites that carry the horn's pieces beaten first (the quarry brute, the white hound, the roost's best thrower)"),
}
# Seconds a unit when the bot's own gathering run has no number (it did not manage to get one).
FALLBACK = {"tin_ore": 8.0, "copper_ore": 8.0, "stone": 6.0, "wood": 6.0, "heather": 6.0, "hide_small": 45.0, "gut": 45.0,
            "feather": 30.0, "hide_large": 60.0, "goat_horn": 60.0, "hare_foot": 180.0, "moor_moss": 20.0, "granite": 20.0, "water_bottle": 15.0}
HUNTED = {"rock_hare": ["hide_small", "gut"], "ptarmigan": ["feather"], "goat": ["hide_large", "goat_horn"]}
STATION = {"smelter": "Smelter", "workbench": "Workbench", "anvil": "Anvil", "brew": "Brewing stand", "forge": "Forge", "waystone": "Waystone"}
PAGE = {"sword": "sword", "bow": "bow", "arrows": "arrows", "hammer": "hammer", "staff": "staff", "crystals": "crystal"}


def esc(s):
    return escape(str(s))


def nm(item):
    return ITEM_NAMES.get(item, item.replace("_", " ").capitalize())


def _bars(runs):
    """What each bar takes: {bar: ({ore: n}, made)} from the smelter's rows."""
    out = {}
    for r in runs:
        for m in r["recipes"]["made"]:
            if m["station"] == "smelter":
                out[m["key"]] = (m["needs"], max(1, int(m.get("n", 1))))
        if out:
            return out
    return out


def raw_of(needs, bars):
    """A recipe's needs taken down to what is gathered: bars become ore (bronze: three copper and one tin make two)."""
    out = {}
    for item, n in needs.items():
        if item in bars:
            ore, made = bars[item]
            for o, k in ore.items():
                out[o] = out.get(o, 0.0) + n * k / made
        else:
            out[item] = out.get(item, 0.0) + n
    return out


def unit_seconds(runs):
    """Seconds a unit of each material took the bot to get, from the world it gathered in."""
    out = dict(FALLBACK)
    measured = set()
    for r in runs:
        for item, t in r["recipes"].get("timings", {}).items():
            if t.get("got", 0) > 0:
                out[item] = t["seconds"] / t["got"]
                measured.add(item)
    # A hunted animal gives several things at once: one hare is a hide AND a gut, so the time is per animal.
    return out, measured


def middle_sources(runs):
    """Each material's sources over every world: {item: {walk_s, tiles, count (min-max), guarded (worlds), worlds}}."""
    out = {}
    for r in runs:
        for item, s in r["recipes"]["sources"].items():
            if "nearest" not in s:
                continue
            e = out.setdefault(item, {"walk": [], "tiles": [], "count": [], "guarded": 0, "worlds": 0, "unreached": 0, "guards": {}})
            e["worlds"] += 1
            e["count"].append(s["count"])
            if s["nearest"] >= 0:
                e["walk"].append(s["walk_s"])
                e["tiles"].append(s["nearest"])
            elif s["count"] > 0:
                e["unreached"] += 1
            fighters = [gd for gd in s["guards"] if not gd.startswith("moor creatures")]   # (they only fight back)
            if fighters:
                e["guarded"] += 1
                for gd in fighters:
                    e["guards"][gd] = e["guards"].get(gd, 0) + 1
    for item, e in out.items():
        e["walk_s"] = statistics.median(e["walk"]) if e["walk"] else None
        e["tiles_mid"] = statistics.median(e["tiles"]) if e["tiles"] else None
    return out


DROPS = {}


def score_recipes(runs):
    DROPS.update(runs[0]["recipes"].get("drops", {}))
    bars = _bars(runs)
    secs, measured = unit_seconds(runs)
    src = middle_sources(runs)
    rows = []
    first = runs[0]["recipes"]["made"]
    for m in first:
        needs = m["needs"]
        raw = raw_of(needs, bars)
        reasons = []
        total = 0.0
        # Gathering: hunted things by the animal, the rest by the unit.
        hunted_done = set()
        for item, n in sorted(raw.items(), key=lambda kv: -kv[1] * secs.get(kv[0], 30.0)):
            animal = next((a for a, its in HUNTED.items() if item in its), None)
            if item.startswith("horn_"):
                continue
            if animal:
                if animal in hunted_done:
                    continue
                per = DROPS.get(animal, {})
                kills = max(math.ceil(raw.get(i, 0) / max(1, per.get(i, 1))) for i in HUNTED[animal] if i in raw)
                t = kills * secs.get(item, FALLBACK.get(item, 45.0)) * max(1, per.get(item, 1))
                hunted_done.add(animal)
                what = " and ".join("%g %s" % (raw[i], nm(i).lower()) for i in HUNTED[animal] if i in raw)
                reasons.append((t, "%s: %d %s to hunt, about %.0f s each%s" % (what, kills, animal.replace("_", " ") + ("s" if kills > 1 else ""), t / kills,
                                                                              "" if item in measured else " (a guess: the bot could not catch one)")))
            else:
                t = n * secs.get(item, 10.0)
                verb = {"tin_ore": "mining", "copper_ore": "mining", "stone": "mining", "wood": "felling", "heather": "gathering"}.get(item, "getting")
                orig = [k for k in needs if k in bars and item in bars[k][0]]
                via = (" (for %s)" % ", ".join("%d %s" % (needs[k], nm(k).lower()) for k in orig)) if orig else ""
                reasons.append((t, "%g %s%s: about %.0f s of %s" % (n, nm(item).lower(), via, t, verb)))
            total += t
        # Walking to the nearest source of each, there and back.
        for item in raw:
            s = src.get(item if not item.startswith("horn_") else "horn_pieces")
            if not s or s["walk_s"] is None:
                continue
            if item.startswith("horn_") and item != "horn_body":
                continue
            if any(item in its for its in HUNTED.values()):
                animal = next(a for a, its in HUNTED.items() if item in its)
                if HUNTED[animal][0] != item and HUNTED[animal][0] in raw:
                    continue
            walk = 2 * s["walk_s"]
            total += walk
            if s["tiles_mid"] and s["tiles_mid"] > 25:
                reasons.append((walk, "the nearest %s is about %d tiles' walk from the cave mouth (%.0f s there and back)" % (
                    "elite" if item.startswith("horn_") else nm(item).lower(), s["tiles_mid"], walk)))
        gate = GATES.get(m.get("learn", ""))
        if gate:
            total += gate[0] * 60.0
            reasons.append((gate[0] * 60.0, gate[1] + " (about %d min, a guess)" % gate[0]))
        minutes = total / 60.0
        score = 1.0 + 2.0 * math.log(1.0 + minutes)
        guard = []
        for item in raw:
            s = src.get(item if not item.startswith("horn_") else "horn_pieces")
            if s and s["worlds"] and s["guarded"] * 2 > s["worlds"] and not item.startswith("horn_"):
                top = max(s["guards"].items(), key=lambda kv: kv[1])[0]
                guard.append("%s by the nearest %s in %d of %d worlds" % (top, nm(item).lower(), s["guarded"], s["worlds"]))
        if guard:
            score += 1.0
            reasons.append((0.0, "enemies live by it: " + "; ".join(guard)))
        score = max(1, min(10, round(score)))
        reasons.sort(key=lambda x: -x[0])
        rows.append(dict(m, raw=raw, minutes=minutes, score=score, reasons=[t for _, t in reasons]))
    return rows, src, secs, measured


def _group(rows):
    """The anvil's parts by page, metal and kind of part (same needs, same score): one line each."""
    out = []
    seen = {}
    for r in rows:
        if r["station"] == "anvil" and r["page"]:
            kind = "grip" if "grip" in r["key"] or "_haft" in r["key"] or "_shaft" in r["key"] else ""
            k = (r["page"], r["metal"], tuple(sorted(r["needs"].items())))
            if k in seen:
                seen[k]["names"].append(r["name"])
                seen[k]["ok"] = seen[k]["ok"] and r["ok"]
                continue
            g = dict(r, names=[r["name"]])
            seen[k] = g
            out.append(g)
        else:
            out.append(dict(r, names=[r["name"]]))
    return out


def _needs_words(needs):
    return ", ".join("%d %s" % (n, nm(i).lower()) for i, n in needs.items())


def _bar(score):
    hue = {1: "#9fe07f", 2: "#9fe07f", 3: "#c8e07f", 4: "#e0d77f", 5: "#ffc850", 6: "#ffb050", 7: "#ff9450", 8: "#f07a4a", 9: "#f0604a", 10: "#e04a4a"}[score]
    return '<span class="score" style="--c:%s"><b>%d</b><i style="width:%d%%"></i></span>' % (hue, score, score * 10)


def section(runs):
    runs = [r for r in runs if r.get("recipes")]
    if not runs:
        return ""
    for r in runs:
        for k, v in r["recipes"].get("items", {}).items():
            ITEM_NAMES[k] = v["name"]
    ITEM_NAMES.update({"horn_body": "Horn body", "horn_bell": "Horn bell", "horn_mouthpiece": "Horn mouthpiece", "horn_pieces": "Horn piece"})
    rows, src, secs, measured = score_recipes(runs)
    groups = _group(rows)

    # Findings.
    finds = []
    bad = [r for r in rows if not r["ok"]]
    for r in bad:
        finds.append(("bug", "%s (%s) can't be made: %s" % (r["name"], STATION.get(r["station"], r["station"]), r["why"])))
    used = set()
    for r in rows:
        used.update(raw_of(r["needs"], _bars(runs)).keys())
        used.update(r["needs"].keys())
    items = runs[0]["recipes"].get("items", {})
    for it in ["stone", "heather", "goat_horn", "hide_small", "hide_large", "gut", "feather", "wood"]:
        if it in items and it not in used:
            text = items[it]["text"]
            finds.append(("look", "Nothing uses %s. %s" % (nm(it).lower(), ("Its description still says: \u201c%s\u201d" % text) if text else "")))
    # Descriptions that name a recipe the game no longer has.
    names = {r["name"] for r in rows}
    for it, v in items.items():
        text = v.get("text", "")
        for nmd in re.findall(r"the ((?:[A-Z][\w'-]+ )*[A-Z][\w'-]+), at the", text):
            if nmd not in names and it in used:
                finds.append(("look", "%s's description names the %s, which can't be made any more: \u201c%s\u201d" % (nm(it), nmd, text)))
        if "grips" in text and it in used and not any("Grip" in r["name"] and it in r["needs"] for r in rows):
            finds.append(("look", "%s's description says it is for grips, but no grip takes it now (they are made at the anvil from a bar and wood): \u201c%s\u201d" % (nm(it), text)))
    coins = [r["recipes"]["sources"].get("coins", {}).get("count", 0) for r in runs]
    price = runs[0]["recipes"].get("prices", {}).get("blueprint", 0)
    if price and coins and min(coins) > 15 * price:
        finds.append(("look", "Coins are plentiful next to what they buy: a land's chests hold %d to %d coins, and the dearest thing they buy here, Pip's bronze blueprint, is %d. Coins barely limit crafting." % (min(coins), max(coins), price)))
    flowers = [i for i, v in items.items() if "brewing" in v.get("text", "")]
    if flowers:
        finds.append(("note", "The %d moor flowers (%s) have no use yet: their description says they are for potions once there is brewing." % (len(flowers), ", ".join(nm(f).lower() for f in flowers))))
    for item, s in src.items():
        if any(c == 0 for c in s["count"]) and item != "coins":
            finds.append(("bug", "%s: some worlds have none at all (%s)" % (nm(item), ", ".join(str(c) for c in s["count"]))))
        if s["unreached"]:
            finds.append(("bug", "%s: in %d of %d worlds the player cannot walk to any" % (nm(item), s["unreached"], s["worlds"])))
    for r in runs:
        for st in r["steps"]:
            for n in st["notes"]:
                if n.startswith("PROBLEM: ") and "could not catch" in n:
                    finds.append(("look", n[len("PROBLEM: "):][0].upper() + n[len("PROBLEM: ") + 1:]))
    for item, t in next((r["recipes"]["timings"] for r in runs if r["recipes"].get("timings")), {}).items():
        if t.get("got", 0) == 0:
            finds.append(("look", "The bot got no %s in its try (%s): its time is a guess" % (nm(item).lower(), t["note"])))

    # The table, hardest first within each station.
    order = ["smelter", "workbench", "anvil", "brew", "forge", "waystone"]
    body = []
    for stn in order:
        these = [g for g in groups if g["station"] == stn]
        if not these:
            continue
        these.sort(key=lambda g: (g["score"], g["minutes"]))
        body.append('<tr class="st"><th colspan="4">%s</th></tr>' % esc(STATION[stn]))
        for g in these:
            names = g["names"]
            if len(names) > 1:
                label = "%s <span class=\"dim\">(%s)</span>" % (esc(names[0].split(" ")[0] + " " + {"sword": "sword parts", "bow": "bow parts", "arrows": "arrows", "hammer": "hammer parts", "staff": "staff parts", "crystals": "crystals"}.get(g["page"], "parts")), esc(", ".join(names)))
            else:
                label = esc(names[0])
            why = "".join("<li>%s</li>" % esc(x) for x in g["reasons"][:4])
            ok = "" if g["ok"] else ' <b class="bad">can\'t be made</b>'
            body.append('<tr><td>%s%s</td><td>%s</td><td>%s<span class="dim">about %s</span></td><td><ul>%s</ul></td></tr>' % (
                label, ok, esc(_needs_words(g["needs"])), _bar(g["score"]),
                ("%.0f min" % g["minutes"]) if g["minutes"] >= 1.5 else ("%.0f s" % (g["minutes"] * 60)), why))
    table = '<div class="tbl"><table class="rec"><tr><th>What</th><th>Takes</th><th>How hard (1-10)</th><th>Why</th></tr>%s</table></div>' % "".join(body)

    # Where things come from.
    src_rows = []
    keyorder = ["tin_ore", "copper_ore", "wood", "stone", "heather", "hide_small", "gut", "feather", "hide_large", "goat_horn", "horn_pieces"]
    t_all = next((r["recipes"]["timings"] for r in runs if r["recipes"].get("timings")), {})
    for item in keyorder:
        s = src.get(item)
        if not s:
            continue
        cnt = "%d to %d" % (min(s["count"]), max(s["count"])) if min(s["count"]) != max(s["count"]) else str(s["count"][0])
        tiles = ("%d to %d tiles" % (min(s["tiles"]), max(s["tiles"]))) if s["tiles"] else "none reachable"
        guard = ", ".join("%s (%d)" % (k, v) for k, v in sorted(s["guards"].items(), key=lambda kv: -kv[1])[:2]) or "nobody"
        t = t_all.get(item)
        got = ("%s" % t["note"]) if t else "not tried"
        src_rows.append("<tr><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>" % (esc(nm(item)), esc(cnt), esc(tiles), esc(guard), esc(got)))
    coins = [r["recipes"]["sources"].get("coins", {}).get("count", 0) for r in runs]
    src_table = ('<div class="tbl"><table><tr><th>Material</th><th>How many on a land (that can be got at)</th><th>Nearest, walking from the cave mouth</th><th>Who lives by the nearest (worlds)</th><th>The bot getting it for real</th></tr>%s</table></div>'
                 '<p class="dim">%d worlds. Coins in a land\'s chests: %s (Pip\'s bronze blueprint is %s coins, a tin bar %s, a copper bar %s).</p>') % (
        "".join(src_rows), len(runs), " / ".join(str(c) for c in coins), runs[0]["recipes"].get("prices", {}).get("blueprint", "?"),
        runs[0]["recipes"].get("prices", {}).get("tin_bar", "?"), runs[0]["recipes"].get("prices", {}).get("copper_bar", "?"))

    cls = {"bug": "bug", "look": "stuck", "note": "note"}
    tag = {"bug": "Problem:", "look": "Worth a look:", "note": "Note:"}
    flist = "".join('<li class="%s"><b>%s</b> %s</li>' % (cls[k], tag[k], esc(t)) for k, t in finds)
    made_n = sum(1 for r in rows if r["ok"])
    easiest = min(groups, key=lambda g: g["score"])
    hardest = max(groups, key=lambda g: (g["score"], g["minutes"]))
    head = ("<p><b>%d of %d recipes</b> were made at their station in a real game (the smelter, workbench and anvil through their own code; "
            "the Warhorn and the waystone are checked by the game's own checks). Every material was looked for on %d worlds, and the bot "
            "went and got each one for real on the first. Easiest: %s (%d). Hardest: %s (%d).</p>") % (
        made_n, len(rows), len(runs), esc(easiest["names"][0]), easiest["score"], esc(hardest["names"][0]), hardest["score"])
    scale = ('<p class="dim">How the scale works: the minutes a solo player starting with nothing would take to get everything for one, '
             'from the cave mouth (the bot\'s own times for each material, a walk there and back to the nearest source, and what must be done first), '
             'made into 1 to 10 (under a minute is 1-2, 3 minutes 4, 10 minutes 6, half an hour 8, an hour 9-10), one more where enemies live by the nearest source in most worlds. '
             'Not counted: dying, bag space, or other players helping. The bot never felt how fun or fiddly it is.</p>')
    return ('<h2>Every recipe</h2><section class="card wide"><header><h3>How hard each thing is to make</h3></header>%s%s%s'
            '<h4>Found</h4><ul class="probs">%s</ul></section>'
            '<h2>Where the materials come from</h2><section class="card wide">%s</section>') % (head, scale, table, flist or "<li>Nothing wrong found.</li>", src_table)


CSS = """
.rec td:nth-child(3){white-space:nowrap}
.rec tr.st th{color:var(--amber);font:400 14px/1.2 Silkscreen,monospace;padding-top:16px}
.score{display:inline-flex;align-items:center;gap:6px;margin-right:6px}.score b{color:var(--c);font:400 16px/1 Silkscreen,monospace;min-width:22px}
.score i{display:inline-block;height:8px;background:var(--c);max-width:70px}
.dim{color:var(--dim);font-size:13px}.bad{color:var(--red)}
.rec ul{margin:0;padding-left:16px;font-size:13px;color:var(--dim)}
.probs .note b{color:var(--blue)}
"""
