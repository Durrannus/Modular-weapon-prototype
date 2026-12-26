#!/usr/bin/env python3
"""The bot's rundown page (Darren, 17 December 2026: "a rundown and an easily readable sort of overview of different
sections of the game. How well it played and any problems"). Reads the report.json of one or more bot runs (and any
pictures beside them) and writes one HTML page, split by the game's sections.

    python3 tests/bot/rundown.py /tmp/bot/run1 /tmp/bot/run2 ... --out /tmp/bot/rundown.html [--title "..."]
"""
import argparse
import base64
import html
import io
import json
import os
import statistics

# The game's sections, in the order the page shows them, with what tests each (later batches fill the rest in).
SECTIONS = [
    ("Menus and controller", "Title screen, picking a character and world, the pause menu, all on the controller."),
    ("Moving about", "Walking the land round the cave mouth with the left stick."),
    ("Gathering", "Mining rock and ore, felling trees, what goes in the bag."),
    ("Saving and loading", "Back to the title, then the same character and world again: is everything still there?"),
    ("Crafting", "Smelter, workbench, anvil and every recipe."),
    ("Fighting", "Goblins and hounds with each weapon and its runes."),
    ("Rattlecrown", "The four-phase boss fight, started the way the lab starts it (everybody taken into his Throne Room)."),
    ("Co-op", "Two pretend controllers on one screen: joining, two characters, one world, mining, a fight, saving and loading."),
    ("Goals", "The game's goals played in order from a new character, each one timed: walking, fighting and the rest."),
    ("Mashing and awkward saves", "Every button pressed at random, fast, in a few places, and the game saved and loaded at awkward moments."),
    ("Controller buttons", "Each controller button and stick pressed on its own, then buttons changed and pressed again."),
    ("Many sessions", "Thousands of pretend play sessions built on the bots' measured numbers: where runs stall, which weapon carries people."),
    ("Many worlds", "Random worlds made the way the game makes one and walked from the cave mouth: is every place, chest and ore reachable?"),
    ("Older saved worlds", "A character and a world made and saved by each older version's own bot, opened in this version, played on, saved and opened again."),
    ("The places", "Each named place built since version 140, walked in and finished on the controller, with a save halfway and every pickup tried with a full bag; falling inside the shut Scrapyard and the Wyrm's round."),
    ("Speed round the land", "The bot taken to each named place of the land, walking about it while every frame is timed."),
]
LATER = {"Crafting": "batch 5 (every recipe)"}

try:
    import recipes as RECIPES          # batch 5 (tests/bot/recipes.py)
except ImportError:
    import importlib.util as _u, sys as _s
    _spec = _u.spec_from_file_location("recipes", os.path.join(os.path.dirname(os.path.abspath(__file__)), "recipes.py"))
    RECIPES = _u.module_from_spec(_spec); _spec.loader.exec_module(RECIPES)
try:
    import long as LONG                # batch 6 (tests/bot/long.py)
except ImportError:
    _spec = _u.spec_from_file_location("long", os.path.join(os.path.dirname(os.path.abspath(__file__)), "long.py"))
    LONG = _u.module_from_spec(_spec); _spec.loader.exec_module(LONG)
# Batches 8 on (each a module beside this one with CSS and section(runs); a missing one is skipped). Their sections come
# after the overnight run's, in this order.
EXTRAS = []
for _name in ["duels", "coop", "seeds", "goals", "mash", "rebind", "swarm", "places"]:
    _path = os.path.join(os.path.dirname(os.path.abspath(__file__)), _name + ".py")
    if os.path.exists(_path):
        import importlib.util as _u
        _spec = _u.spec_from_file_location("bot_" + _name, _path)
        _m = _u.module_from_spec(_spec); _spec.loader.exec_module(_m)
        EXTRAS.append(_m)
WEAPON = {"sword": "Sword", "bow": "Bow", "hammer": "Hammer", "staff": "Staff"}
WHAT = {"goblins": "goblins", "hounds": "hounds", "creatures": "moor creatures", "wildlife": "wildlife"}
END = {"won": "Won", "fell": "Fell", "time": "Out of time", "unreached": "Couldn't reach them", "gone": "Game closed"}
SLOW_MS = 16.7


def esc(s):
    return html.escape(str(s), quote=True)


def picture(path, most=(1280, 720), q=80):
    """A run's picture as a small JPEG data URI (the PNGs are big)."""
    try:
        from PIL import Image
        im = Image.open(path).convert("RGB")
        im.thumbnail(most)
        buf = io.BytesIO()
        im.save(buf, "JPEG", quality=q)
        data = buf.getvalue()
        kind = "jpeg"
    except Exception:
        data = open(path, "rb").read()
        kind = "png"
    return "data:image/%s;base64,%s" % (kind, base64.b64encode(data).decode())


def plain(note):
    """A note as the page says it: game bugs and the bot's own troubles told apart."""
    n = note.replace("PROBLEM: ", "")
    if n.startswith("GAME BUG: "):
        return "bug", n[len("GAME BUG: "):]
    if note.startswith("PROBLEM: "):
        return "stuck" if n.startswith("stuck ") else "trouble", n
    return "note", n


def fight_table(runs):
    """Every fight of every run: weapon, against what, how it ended, how long, damage taken, dodges, runes."""
    rows = []
    for r in runs:
        for f in r.get("fights", []):
            foes = ", ".join("%d %s" % (n, k.replace("_", " ")) for k, n in f.get("enemies", {}).items())
            rows.append("<tr><td>%s<span class=\"seeds\">world %s</span></td><td>%s<span class=\"seeds\">%s</span></td><td class=\"%s\">%s</td><td>%.0f s</td><td>%d/%d</td><td>%.0f</td><td>%d</td><td>%d</td></tr>" % (
                esc(WEAPON.get(f["weapon"], f["weapon"])), esc(r["seed"]), esc(WHAT.get(f["what"], f["what"])), esc(foes),
                "won" if f["end"] == "won" else "lost", esc(END.get(f["end"], f["end"])), f["seconds"], f["kills"], f["foes"],
                f["taken"], f["dodges"], f["runes"]))
    if not rows:
        return ""
    # One line for each weapon: how often it won.
    tally = {}
    for r in runs:
        for f in r.get("fights", []):
            w = tally.setdefault(f["weapon"], [0, 0, f["what"]])
            w[0] += f["end"] == "won"
            w[1] += 1
    summary = "; ".join("%s won %d of %d against %s" % (WEAPON.get(k, k), v[0], v[1], WHAT.get(v[2], v[2])) for k, v in tally.items())
    return ('<p><b>%s.</b></p>' % esc(summary)) + ('<div class="tbl"><table><thead><tr><th>Weapon</th><th>Against</th><th>Result</th><th>Time</th><th>Beaten</th>'
            '<th>Damage taken</th><th>Dodges</th><th>Runes</th></tr></thead><tbody>%s</tbody></table></div>'
            '<p class="what">Health is 100. Each fight starts at full health. "Fell" is how the fight ended, not a bug.</p>' % "".join(rows))


def boss_table(runs):
    """Rattlecrown's runs: fair (to the first fall) and with health topped up (to see every phase)."""
    rows = []
    for r in runs:
        for b in r.get("boss", []):
            ph = b.get("phases", {})
            cells = "".join("<td>%s</td>" % ("%.0f s" % ph[str(n)] if str(n) in ph else "&ndash;") for n in (1, 2, 3, 4))
            res = END.get(b["end"], b["end"])
            if b["end"] == "won":
                res = "Won" + ("" if b.get("twice", True) else " (no thread!)")
            elif b.get("phase_end", 0) > 1:
                res += " (him %.0f/%.0f)" % (b.get("boss_hp", 0), b.get("boss_max", 0))
            rows.append("<tr><td>%s<span class=\"seeds\">world %s</span></td>%s<td class=\"%s\">%s</td><td>%.0f s</td><td>%.0f</td></tr>" % (
                "Topped up" if b.get("topped") else "Fair", esc(r["seed"]), cells, "won" if b["end"] == "won" else "lost",
                esc(res), b["seconds"], b["taken"]))
    if not rows:
        return ""
    return ('<div class="tbl"><table><thead><tr><th>Run</th><th>Phase 1</th><th>2</th><th>3</th><th>4</th><th>Result</th>'
            '<th>Time</th><th>Damage taken</th></tr></thead><tbody>%s</tbody></table></div>'
            '<p class="what">Phase columns say when each phase began. "Fair" stops at the first fall. "Topped up" refills health below half, to check every phase and the win work.</p>' % "".join(rows))


def hurt_summary(runs):
    """What hurt the bot most over every topped-up Rattlecrown run (the bot's best guess from who was near), and the
    health each phase cost on average."""
    hurt = {}
    phase = {}
    n = 0
    for r in runs:
        for b in r.get("boss", []):
            if not b.get("topped") or b["end"] != "won":
                continue
            n += 1
            for k, v in b.get("hurt", {}).items():
                hurt[k] = hurt.get(k, 0.0) + v
            for k, v in b.get("by_phase", {}).items():
                phase[k] = phase.get(k, 0.0) + v
    if not n:
        return ""
    total = sum(hurt.values()) or 1.0
    top = sorted(hurt.items(), key=lambda kv: -kv[1])[:8]
    items = "".join("<li>%s: <b>%.0f%%</b></li>" % (esc(k[0].upper() + k[1:]), v * 100.0 / total) for k, v in top)
    ph = ", ".join("phase %s %.1f" % (k, phase[k] / n / 100.0) for k in sorted(phase))
    return ('<div class="two"><div><h4>What hurt most</h4><ul class="facts">%s</ul><p class="what">Share of all the health lost in the %d '
            'wins. A best guess: the game does not say who hit, so the bot goes by who was near and what they were doing.</p></div>'
            '<div><h4>Health bars each phase costs</h4><p>%s</p><p class="what">On average over the wins, in whole bars of 100. '
            'A bar or more in a phase means a fair player would fall there.</p></div></div>' % (items, n, esc(ph)))


def sim_table(runs):
    """The boss simulator (batch 3): every weapon a player can make or find against Rattlecrown, one fair run (to the
    first fall) and one topped-up run (to the win). Grouped by weapon, quickest kill first."""
    builds = {}
    for r in runs:
        for b in r.get("boss", []):
            if "build" not in b:
                continue
            e = builds.setdefault(b["build"], {"kind": b["weapon"], "source": b.get("source", ""), "damage": b.get("damage", 0)})
            e["topped" if b.get("topped") else "fair"] = b
    if not builds:
        return ""
    def his_time(t):
        ph = t.get("phases", {})
        return t["seconds"] - ph["2"] if t["end"] == "won" and "2" in ph else None
    out = []
    best = []
    for kind in ["sword", "bow", "hammer", "staff"]:
        rows = [(n, e) for n, e in builds.items() if e["kind"] == kind]
        if not rows:
            continue
        def key(ne):
            t = ne[1].get("topped")
            h = his_time(t) if t else None
            return h if h is not None else 1e9
        rows.sort(key=key)
        if key(rows[0]) < 1e9:
            best.append("%s: %s (%.0f s on him)" % (WEAPON[kind], rows[0][0], key(rows[0])))
        trs = []
        for n, e in rows:
            t = e.get("topped")
            f = e.get("fair")
            if t and t["end"] == "won":
                ph = t.get("phases", {})
                h = his_time(t)
                won = "<td class=\"won\">%.0f s</td><td>%s</td><td>%s</td><td>%.1f</td><td>%s</td>" % (
                    t["seconds"], ("%.0f s" % ph["2"]) if "2" in ph else "&ndash;", ("%.0f s" % h) if h is not None else "&ndash;",
                    t["taken"] / 100.0, ("%.0f" % (t.get("boss_dealt", 0) / h * 60.0)) if h else "&ndash;")
            elif t:
                why = " (the bot kept walking into a wall: its own fault, not the weapon's)" if t.get("press_ins", 0) > 100 else ""
                won = "<td class=\"lost\" colspan=\"5\">not beaten in %.0f min, stopped in phase %d%s</td>" % (t["seconds"] / 60.0, t.get("phase_end", 0), why)
            else:
                won = "<td colspan=\"5\">&ndash;</td>"
            fair = "&ndash;"
            if f:
                fair = "Won!" if f["end"] == "won" else "phase %d, %.0f s" % (f.get("phase_end", 0), f["seconds"])
            trs.append("<tr><td>%s<span class=\"seeds\">%s</span></td><td>%.1f</td>%s<td>%s</td></tr>" % (
                esc(n), esc(e["source"]), e["damage"], won, esc(fair)))
        out.append("<h4>%s</h4><div class=\"tbl\"><table><thead><tr><th>Weapon</th><th>Damage</th><th>Beat him in</th><th>Champions</th>"
                   "<th>Him (phases 2-4)</th><th>Lives used</th><th>His health lost a minute</th><th>Fair run got to</th></tr></thead><tbody>%s</tbody></table></div>" % (
                       WEAPON[kind], "".join(trs)))
    head = ("<p><b>Quickest on him with each weapon: %s.</b></p>" % esc("; ".join(best))) if best else ""
    return (head + hurt_summary(runs) + "".join(out) +
            '<p class="what">Each weapon is fought once with health topped up (to the win) and once fair (to the first fall). '
            '"Damage" is the weapon\'s own number. "Champions" is how long phase 1 took. "Him" is from his getting up to his fall. '
            '"Lives used" is the health the win cost, in whole health bars of 100. One run each, so a few seconds either way is luck.</p>')


AREA_CAP = {"mouth": "The cave mouth", "quarry": "The Old Quarry", "watchpost": "The Watchpost", "roost": "The Slinger Roost",
            "den": "The Hound Den", "cairns": "The Cairns", "gorge": "The Gorge", "fault": "The Fault", "scrapyard": "Outside the Scrapyard"}
MENU_CAP = {"menu_pause": "Pause menu", "menu_inventory": "Inventory", "menu_character": "Character page", "menu_map": "Whole map",
            "menu_lab": "Lab", "menu_forge": "Forge", "menu_smelter": "Smelter", "menu_workbench": "Workbench", "menu_anvil": "Anvil"}


def menu_table(runs):
    rows = [m for r in runs for m in r.get("look", {}).get("menus", [])]
    if not rows:
        return ""
    out = []
    for m in rows:
        notes = [n.replace("PROBLEM: ", "").replace("GAME BUG: ", "") for n in m["notes"]]
        out.append("<tr><td>%s</td><td>%s</td><td class=\"%s\">%s</td><td>%s</td><td>%s</td></tr>" % (
            esc(m["screen"]), esc(m["button"]), "won" if m["ok"] else "lost", "Works" if m["ok"] else "Problem",
            "%.0f ms" % m["open_ms"] if m["open_ms"] >= 0 else "", esc("; ".join(notes))))
    return '<h4>Every screen on the controller</h4><div class="tbl"><table><tr><th>Screen</th><th>Opened with</th><th></th><th>Took to open</th><th>What the bot saw</th></tr>%s</table></div>' % "".join(out)


def tour_table(runs):
    rows = [t for r in runs for t in r.get("look", {}).get("tour", [])]
    if not rows:
        return ""
    out = []
    for t in rows:
        out.append("<tr><td>%s</td><td>%.1f ms</td><td>%.1f ms</td><td class=\"%s\">%.0f ms</td><td>%.0f ms</td><td class=\"%s\">%.1f s</td><td class=\"%s\">%d</td><td>%d</td><td>%.0f MB</td></tr>" % (
            esc(t["area"]), t["mean_ms"], t["p95_ms"], "lost" if t["worst_ms"] > SLOW_MS * 2 else "", t["worst_ms"],
            t["settle"]["worst_ms"], "lost" if t["arrive_s"] > 1.0 else "", t["arrive_s"], "lost" if t.get("grey_frames", 0) else "", t.get("grey_frames", 0), t["nodes"], t["memory_mb"]))
    return ('<h4>Each place, walking about it</h4><div class="tbl"><table><tr><th>Place</th><th>Average frame</th><th>95%% of frames under</th><th>Worst frame</th>'
            '<th>Worst in the first 2 s there</th><th>Ground grey after jumping there</th><th>Frames with grey ground while walking</th><th>Things in the game</th><th>Memory</th></tr>%s</table></div>'
            '<p class="facts">A frame must take under %.1f ms for 60 a second. These are the game&rsquo;s own work on the bot&rsquo;s computer, without drawing (it has no graphics card), so your Steam Deck will differ: the numbers are for comparing places and versions.</p>') % ("".join(out), SLOW_MS)


def load_table(runs):
    rows = [l for r in runs for l in r.get("loading", [])]
    if not rows:
        return ""
    # The same screen many times (the overnight run saves and loads 166 times): one row, the middle and the range.
    seen = {}
    for n, sec in rows:
        seen.setdefault(n, []).append(sec)
    def took(xs):
        if len(xs) == 1:
            return "%.1f s" % xs[0]
        xs = sorted(xs)
        return "%.1f s (%d times, %.1f to %.1f s)" % (xs[len(xs) // 2], len(xs), xs[0], xs[-1])
    return '<h4>Loading times</h4><div class="tbl"><table><tr><th>What</th><th>Took</th></tr>%s</table></div>' % "".join(
        "<tr><td>%s</td><td>%s</td></tr>" % (esc(n), took(xs)) for n, xs in seen.items())


def looks_section(shown, out_dir):
    """Batch 4's pictures: the automatic checks, Claude's own look at the contact sheets, the sheets and pictures."""
    run = next((r for r in shown if os.path.exists(os.path.join(r["dir"], "look.json"))), None)
    if run is None:
        return ""
    lj = json.load(open(os.path.join(run["dir"], "look.json")))
    review = []
    for cand in [os.path.join(out_dir, "review.json"), os.path.join(run["dir"], "review.json")]:
        if os.path.exists(cand):
            review = json.load(open(cand))
            break
    parts = []
    probs = lj.get("problems", [])
    auto = "".join('<li class="stuck">%s</li>' % esc(p) for p in probs) or '<li>Nothing: no one-frame flashes, no blank frames, no black or dark pictures.</li>'
    old = [c for c in lj.get("census", []) if c["old"]]
    old_rows = "".join("<tr><td><code>%s</code></td><td>%s</td><td>%s</td></tr>" % (
        esc(c["path"].replace("res://", "")), esc(c["known"] or "not on the list of known old art"), esc(", ".join(sorted(c["steps"])[:4]))) for c in old)
    parts.append('<section class="card wide"><header><h3>How it looks</h3><span class="chip %s">%s</span></header>'
                 '<p class="what">The bot filmed each action in a window and checked every frame; Claude then looked at the contact sheets below.</p>'
                 '%s<h4>Automatic checks</h4><ul class="probs">%s</ul>%s</section>' % (
                     "bug" if any(v.get("kind") == "bug" for v in review) else ("stuck" if probs or old else "good"),
                     "Problems seen" if any(v.get("kind") == "bug" for v in review) else ("Needs a look" if probs or old else "Looks right"),
                     ('<h4>What Claude saw in the sheets</h4><ul class="probs">%s</ul>' % "".join(
                         '<li class="%s"><b>%s</b> %s</li>' % ("bug" if v.get("kind") == "bug" else ("stuck" if v.get("kind") == "look" else "ok"),
                                                              {"bug": "Problem:", "look": "Worth a look:"}.get(v.get("kind"), "Fine:"), esc(v["text"])) for v in review)) if review else "",
                     auto,
                     ('<h4>Old-look pictures still on the screen</h4><div class="tbl"><table><tr><th>Picture</th><th>What it is</th><th>Seen in</th></tr>%s</table></div>' % old_rows) if old_rows else ""))
    sheets = "".join('<figure class="sheet"><img src="%s" alt="%s"><figcaption>%s: %d frames, one every %d frame%s of the game</figcaption></figure>' % (
        picture(f["sheet"], (1400, 2400), 72), esc(f["title"]), esc(f["title"]), f["frames"], f["every"], "" if f["every"] == 1 else "s") for f in lj.get("films", []))
    if sheets:
        parts.append('<h2>Contact sheets</h2><p class="sub">Each action cut out round the player, frame by frame (numbered), left to right.</p><div class="sheets">%s</div>' % sheets)
    pics = []
    for nm, cap in list(MENU_CAP.items()) + [("area_" + k, v) for k, v in AREA_CAP.items()]:
        pth = os.path.join(run["dir"], nm + ".png")
        if os.path.exists(pth):
            pics.append('<figure><img src="%s" alt="%s"><figcaption>%s</figcaption></figure>' % (picture(pth, (960, 540), 75), esc(cap), esc(cap)))
    if pics:
        parts.append('<h2>Every screen and place</h2><div class="shots">%s</div>' % "".join(pics))
    return "".join(parts)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("runs", nargs="+")
    ap.add_argument("--out", required=True)
    ap.add_argument("--title", default="")
    a = ap.parse_args()

    runs = []
    for d in a.runs:
        p = os.path.join(d, "report.json")
        if os.path.exists(p):
            r = json.load(open(p))
            r["dir"] = d
            runs.append(r)
    if not runs:
        raise SystemExit("no report.json in " + ", ".join(a.runs))
    # A run with a window is there for its pictures: the counts and timings come from the runs without one.
    shown = runs
    played = [r for r in runs if not r.get("window")] or runs
    runs = played
    version = runs[0].get("version", "?")

    # Gather each section's steps over every run.
    by = {s[0]: [] for s in SECTIONS}
    for r in runs:
        for st in r["steps"]:
            by.setdefault(st.get("section", "Other"), []).append((r, st))

    # Problems are told once, however many runs met them, with the worlds they came up in.
    def problems(items):
        out = {}
        for r, st in items:
            for n in st["notes"]:
                kind, text = plain(n)
                if kind == "note":
                    continue
                key = (kind, text.split(" at tile ")[0] if kind == "stuck" else text)
                out.setdefault(key, {"kind": kind, "text": text, "seeds": []})["seeds"].append(r["seed"])
        return list(out.values())

    all_errors = {}
    for r in runs:
        for e in r.get("errors", []):
            if e["kind"] == "warning":
                continue
            k = (e["what"], e["where"])
            all_errors.setdefault(k, {"e": e, "seeds": []})["seeds"].append(r["seed"])

    # Frames and loading.
    frames = []
    worst = (0.0, "")
    slow = 0
    total = 0
    timed = runs
    for r in timed:
        for st in r["steps"]:
            f = st["frames"]
            total += f["n"]
            slow += f["slow"]
            if f["n"]:
                frames.append(f["mean_ms"])
            if f["worst_ms"] > worst[0]:
                worst = (f["worst_ms"], st["name"])
    loads = [l for r in timed for l in r.get("loading", [])]

    cards = []
    bug_count = 0
    for name, what in SECTIONS:
        items = by.get(name, [])
        if not items and all(r.get("sim") or r.get("long") or r.get("focus") for r in runs):
            continue           # (the boss simulator plays only Rattlecrown: the other sections are not part of it)
        if not items:
            cards.append(dict(name=name, what=what, state="later", line="Not tested yet: comes in %s." % LATER.get(name, "a later batch"), probs=[], facts=[]))
            continue
        probs = problems(items)
        bug_count += sum(1 for p in probs if p["kind"] == "bug")
        ok = sum(1 for _, st in items if st["ok"])
        facts = []
        # A few telling facts from the first run, in plain words.
        first = [st for r, st in items if r is runs[0]]
        for st in first:
            for n in st["notes"]:
                kind, text = plain(n)
                if kind == "note" and not text.startswith("the bot ") and not text.startswith("saved characters"):
                    facts.append(text[0].upper() + text[1:])
        state = "good" if not probs else ("bug" if any(p["kind"] == "bug" for p in probs) else probs[0]["kind"])
        if name in ("Fighting", "Rattlecrown", "Speed round the land"):
            facts = []          # (these two get a table of their own instead)
        line = "%d of %d steps played through cleanly over %d run%s." % (ok, len(items), len(runs), "" if len(runs) == 1 else "s")
        cards.append(dict(name=name, what=what, state=state, line=line, probs=probs, facts=facts[:7]))

    mean_ms = statistics.mean(frames) if frames else 0.0
    perf_probs = []
    if slow:
        perf_probs.append("%d of %d frames took longer than %.1f ms (the game's own work, without drawing)." % (slow, total, SLOW_MS))
    perf_line = "Average frame %.1f ms of the game's own work (a smooth 60 frames a second needs under %.1f). Worst: %.0f ms, during \"%s\"." % (mean_ms, SLOW_MS, worst[0], worst[1])
    load_line = ""
    if loads:
        new = [s for n, s in loads if "new" in n.lower()]
        old = [s for n, s in loads if "load" in n.lower()]
        bits = []
        if new:
            bits.append("a new world %.0f s" % statistics.mean(new))
        if old:
            bits.append("a saved world %.0f s" % statistics.mean(old))
        load_line = "Loading screens on the bot's computer: " + ", ".join(bits) + ". (Your Steam Deck will differ.)"

    errs = list(all_errors.values())
    total_problems = bug_count + len(errs)
    headline = ("%d problem%s found" % (total_problems, "" if total_problems == 1 else "s")) if total_problems else "No problems found"
    seeds = ", ".join(dict.fromkeys(str(r["seed"]) for r in runs))

    pics = []
    for r in sorted(shown, key=lambda r: not r.get("window")):
        for nm in ["arrived", "mined", "felled", "fought", "boss", "loaded"]:
            p = os.path.join(r["dir"], nm + ".png")
            if os.path.exists(p):
                pics.append((nm, picture(p)))
        if pics:
            break
    hero = pics[1][1] if len(pics) > 1 else (pics[0][1] if pics else "")
    cap = {"arrived": "Arriving at the cave mouth", "mined": "After mining rock and tin", "felled": "After felling a pine", "fought": "After the fights", "boss": "In Rattlecrown's Throne Room", "loaded": "Back in after loading the save"}

    chip = {"good": ("Played fine", "good"), "bug": ("Bug found", "bug"), "stuck": ("Bot got stuck", "stuck"), "trouble": ("Needs a look", "stuck"), "later": ("Not tested yet", "later")}
    tag = {"bug": "Bug:", "stuck": "Stuck:", "trouble": "Needs a look:"}
    sec_html = []
    for c in cards:
        label, cls = chip[c["state"]]
        probs = "".join(
            '<li class="%s"><b>%s</b> %s<span class="seeds">World%s %s</span></li>' % (
                "bug" if p["kind"] == "bug" else "stuck", tag[p["kind"]], esc(p["text"]), "" if len(p["seeds"]) == 1 else "s",
                esc(", ".join(str(s) for s in p["seeds"]))) for p in c["probs"])
        facts = "".join("<li>%s</li>" % esc(f) for f in c["facts"])
        sec_html.append(
            '<section class="card %s%s"><header><h3>%s</h3><span class="chip %s">%s</span></header><p class="what">%s</p><p>%s</p>%s%s%s</section>' % (
                cls, " wide" if c["name"] in ("Fighting", "Rattlecrown", "Speed round the land", "Menus and controller") and c["state"] != "later" else "", esc(c["name"]), cls, label, esc(c["what"]), esc(c["line"]),
                '<ul class="probs">%s</ul>' % probs if probs else "",
                '<ul class="facts">%s</ul>' % facts if facts else "",
                fight_table(runs) if c["name"] == "Fighting" else ((sim_table(runs) or (boss_table(runs) + hurt_summary(runs))) if c["name"] == "Rattlecrown" else (
                    tour_table(runs) if c["name"] == "Speed round the land" else (menu_table(runs) if c["name"] == "Menus and controller" else "")))))
    perf_state = "good" if not total or slow / total < 0.005 else "stuck"
    if all(r.get("sim") for r in runs) and len(runs) > 1:
        perf_state = "later"
        perf_probs = ["%d games ran side by side on the bot's 4 cores to save time, so these frames are slower than one game alone. Batch 4 times frames properly." % len(runs)]
    sec_html.append(
        '<section class="card %s"><header><h3>Speed</h3><span class="chip %s">%s</span></header><p class="what">How hard the game works each frame, and how long the loading screens take.</p><p>%s</p>%s<p>%s</p></section>' % (
            perf_state, perf_state, ("Smooth" if not slow else "Smooth, a few hitches") if perf_state == "good" else ("Not timed here" if perf_state == "later" else "Some slow frames"), esc(perf_line),
            '<ul class="probs">%s</ul>' % "".join('<li class="stuck">%s</li>' % esc(p) for p in perf_probs) if perf_probs else "",
            esc(load_line) + load_table(runs)))
    err_html = ""
    if errs:
        err_html = '<section class="errs"><h2>Script errors</h2><ul>%s</ul></section>' % "".join(
            "<li><b>%s</b><br><code>%s</code> &middot; %d time%s, in &ldquo;%s&rdquo;</li>" % (
                esc(x["e"]["what"]), esc(x["e"]["where"]), x["e"]["count"], "" if x["e"]["count"] == 1 else "s", esc(x["e"]["first_step"])) for x in errs)
    else:
        err_html = '<section class="errs ok"><h2>Script errors</h2><p>None. The game printed no script errors in any run.</p></section>'
    gallery = "".join('<figure><img src="%s" alt="%s"><figcaption>%s</figcaption></figure>' % (src, esc(cap.get(n, n)), esc(cap.get(n, n))) for n, src in pics)

    title = a.title or "Test bot rundown: version %s" % version
    page = """<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>%(title)s</title>
<meta name="claude:search" content="A rundown of an automated test run of a pixel-art crafting game prototype. Each section of the game (menus, moving, gathering, saving, crafting, fighting, the boss, speed) gets a status and its problems in plain words, with screenshots from the run. Like a QA test report.">
<link rel="preconnect" href="https://fonts.googleapis.com"><link href="https://fonts.googleapis.com/css2?family=Silkscreen&family=Inter:wght@400;600&display=swap" rel="stylesheet">
<style>
:root{color-scheme:dark;--bg:#19142a;--plate:#241d3a;--ink:#e8e4bc;--dim:#a9b59c;--amber:#ffc850;--verd:#8ba688;--red:#f0604a;--blue:#7fb2d8}
*{box-sizing:border-box;min-width:0}
body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.55 Inter,system-ui,sans-serif;overflow-x:clip}
.wrap{max-width:1240px;margin:0 auto;padding:0 18px}
.top{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1.25fr);gap:28px;align-items:center;padding:28px 0}
@media(max-width:820px){.top{grid-template-columns:minmax(0,1fr)}}
h1{font:400 clamp(30px,5vw,48px)/1.05 Silkscreen,monospace;margin:0 0 14px;color:var(--amber)}
.sub{color:var(--dim);margin:0 0 18px}
.big{display:flex;gap:22px;flex-wrap:wrap;margin:0 0 6px}
.big div{background:var(--plate);border:2px solid #3a3058;padding:10px 14px}
.big b{display:block;font:400 28px/1.1 Silkscreen,monospace;color:var(--ink)}
.big .bad b{color:var(--red)}
.big span{font-size:13px;color:var(--dim)}
.hero{width:100%%;border:3px solid #3a3058;image-rendering:pixelated;display:block}
h2{font:400 22px/1.2 Silkscreen,monospace;color:var(--amber);margin:30px 0 12px}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%%,360px),1fr));gap:16px}
.card{background:var(--plate);border:2px solid #3a3058;padding:14px 16px}
.card header{display:flex;justify-content:space-between;gap:10px;align-items:center;flex-wrap:wrap}
.card h3{margin:0;font:600 18px/1.2 Inter,sans-serif}
.what{color:var(--dim);font-size:14px;margin:6px 0}
.chip{font:400 12px/1 Silkscreen,monospace;padding:6px 8px;background:#2f2748}
.chip.good{color:#9fe07f}.chip.bug{color:var(--red)}.chip.stuck{color:var(--amber)}.chip.later{color:var(--dim)}
.card.later{opacity:.7}
ul{padding-left:18px;margin:8px 0}
.probs li{margin:6px 0}.probs .bug b{color:var(--red)}.probs .stuck b{color:var(--amber)}
.facts{color:var(--dim);font-size:14px}
.seeds{display:block;font-size:12px;color:var(--dim)}
.errs{margin-top:8px}.errs.ok p{color:#9fe07f}
code{font-size:13px;overflow-wrap:anywhere;color:var(--blue)}
.shots{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%%,280px),1fr));gap:14px;margin-bottom:30px}
figure{margin:0}figure img{width:100%%;display:block;border:2px solid #3a3058}figcaption{font-size:13px;color:var(--dim);margin-top:4px}
.tbl{overflow-x:auto;margin:10px 0 4px}table{border-collapse:collapse;font-size:13px;width:100%%}
th,td{text-align:left;padding:5px 6px;border-bottom:1px solid #3a3058;vertical-align:top}th{color:var(--dim);font-weight:600}
td.won{color:#9fe07f}td.lost{color:var(--amber)}
.card.wide{grid-column:1/-1}
.sheets{display:grid;gap:18px;margin-bottom:24px}.sheet img{image-rendering:pixelated;max-width:100%%;width:auto}
.two{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%%,300px),1fr));gap:18px}
h4{margin:16px 0 4px;color:var(--amber);font:400 15px/1.2 Silkscreen,monospace}
footer{color:var(--dim);font-size:13px;padding:20px 0 40px}
%(recipes_css)s
%(long_css)s
%(extras_css)s
</style></head><body><div class="wrap">
<div class="top"><div>
<h1>%(headline)s</h1>
<p class="sub">Version %(version)s, played by the test bot on a pretend controller. %(nruns)d run%(s)s, world number%(ws)s %(seeds)s.</p>
<div class="big"><div class="%(bugcls)s"><b>%(bugs)d</b><span>game bugs</span></div><div class="%(errcls)s"><b>%(errs)d</b><span>script errors</span></div><div><b>%(steps_ok)d/%(steps)d</b><span>steps played clean</span></div></div>
</div>%(hero)s</div>
%(long)s
%(extras)s
<h2>Section by section</h2>
<div class="grid">%(sections)s</div>
%(recipes)s
%(looks)s
%(errors)s
%(gallery)s
<footer>The bot plays from the title screen with controller presses only, faster than real time and with no screen (pictures come from a second run with one). It can't judge feel, fun, balance or art, and it is not your Steam Deck: its timings are for spotting changes between versions.</footer>
</div></body></html>""" % dict(
        recipes_css=RECIPES.CSS, long_css=LONG.CSS, long=LONG.section(runs),
        extras_css="".join(m.CSS for m in EXTRAS), extras="".join(m.section(runs) for m in EXTRAS), title=esc(title), headline=esc(headline), version=esc(version), nruns=len(runs), s="" if len(runs) == 1 else "s", ws="" if "," not in seeds else "s",
        seeds=esc(seeds), bugs=bug_count, errs=len(errs), bugcls="bad" if bug_count else "", errcls="bad" if errs else "",
        steps_ok=sum(1 for r in runs for st in r["steps"] if st["ok"]), steps=sum(len(r["steps"]) for r in runs),
        hero='<img class="hero" src="%s" alt="The Highlands during the run">' % hero if hero else "",
        sections="".join(sec_html), errors=err_html, recipes=RECIPES.section(runs), looks=looks_section(shown, os.path.dirname(os.path.abspath(a.out))),
        gallery=('<h2>Pictures from the run</h2><div class="shots">%s</div>' % gallery) if gallery else "")
    with open(a.out, "w") as f:
        f.write(page)
    print("rundown written: %s (%d runs, %d game bugs, %d script errors)" % (a.out, len(runs), bug_count, len(errs)))


if __name__ == "__main__":
    main()
