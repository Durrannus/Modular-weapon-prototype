#!/usr/bin/env python3
"""BATCH 14 OF THE TEST BOT, THOUSANDS OF FAST PLAY SESSIONS (Darren, 17 December 2026: "thousands of fast simulated
play sessions, data on balance and progress speed: where runs stall, which weapon everyone relies on").

The real game takes minutes a session even headless, so thousands of real sessions would take days. So this plays
thousands of PRETEND sessions in a few seconds, built from what the other bots MEASURED in the real game:
  - batch 8 (duels): how long each weapon, in tin, copper and bronze, takes to kill each enemy and what it costs in health
  - batch 3 (boss simulator): each weapon's runs against Rattlecrown (fair, and topped up to the end)
  - batch 10 (many worlds): how far the places, the copper and the tin are from the cave mouth in 100 random worlds
  - batch 5 (recipes): how long ore and wood take to get
Each pretend player has a favourite weapon, a skill (how much better or worse than the bot they fight) and a world,
and goes through the game's goals in order: free Pip, make a copper weapon, the Warhorn's three pieces, light the
Watch, make a bronze weapon, the Scrapyard, Rattlecrown. A fight is the measured duels added up; falling three times
at one goal is a stall, and a stalled player either swaps to another weapon (it carries all four) or gives up there.

Everything the model guesses is in GUESSES below and on the page, as Claude's.

  python3 tests/bot/swarm.py gather [--duels /tmp/duels] [--boss /tmp/sim130b --boss /tmp/simham] [--seeds /tmp/seeds]
                                    [--recipes /tmp/recipes130b] [--out tests/bot/swarm_numbers.json]
  python3 tests/bot/swarm.py run [--numbers tests/bot/swarm_numbers.json] [--sessions 5000] [--seed 1] --out DIR
  tests/bot/swarm.sh (both, then the rundown page)

This file is also batch 14's part of the rundown page (CSS and section(runs), used by rundown.py).
"""
import argparse
import glob
import html
import json
import math
import os
import random
import statistics

KINDS = ["sword", "bow", "hammer", "staff"]
METALS = ["tin", "copper", "bronze"]
WEAPON = {"sword": "Sword", "bow": "Bow", "hammer": "Hammer", "staff": "Staff"}
TILES_A_SECOND = 220.0 / 32.0      # the player's walk (recipes' walk_speed) in tiles

# Claude's guesses (the model's knobs): none of these is measured.
GUESSES = {
    "detour": 1.3,            # walking takes this times the shortest path (stops, rock in the way)
    "skill_median": 1.0,      # the middle player fights as well as the bot...
    "skill_spread": 0.35,     # ...and players spread this much either way (log-normal)
    "group_pile_on": 0.25,    # each extra enemy in a group makes every hit taken this share more likely
    "potions": 2,             # healing potions drunk at each goal (each 40% of health, the game's POTION_HEAL)
    "boss_potions": 3,        # and at Rattlecrown
    "falls_to_stall": 3,      # falls at one goal before the player is stuck there
    "swap_when_stuck": 0.6,   # a stuck player tries another weapon this often (else gives up there)
    "craft_s": 20.0,          # seconds at the smelter and anvil for one thing
    "ore_s": 18.0,            # seconds an ore when there is no recipes run (batch 5 measured 18 s copper)
}
# What is fought at each goal: encounters, each a list of [enemy kind, how many] fought at once. From the world plan
# (the roost's group, the two elites' groups; the roost's elite slinger carries the third piece); the Scrapyard's rooms
# are cut to five average rooms (Claude's). Health is full again between encounters (walking between them), the
# potions are shared over the goal.
FIGHTS = {
    "pip": [[["slinger_elite", 1], ["slinger", 3], ["scrap_brute", 1]]],
    "horn": [[["scrap_brute_elite", 1], ["goblin", 2]], [["hound_elite", 1], ["hound", 3]]],
    "scrapyard": [[["goblin", 2], ["slinger", 2]], [["goblin", 2], ["scrap_hound", 2]], [["shaman", 2], ["goblin", 2], ["scrap_brute", 1]],
                  [["slinger", 2], ["scrap_brute", 1]], [["shaman_elite", 1], ["goblin", 2]]],
}
STAGES = [
    ("pip", "Free Pip"),
    ("copper", "Make a copper weapon"),
    ("horn", "The Warhorn's three pieces"),
    ("watch", "Light the Watch"),
    ("bronze", "Make a bronze weapon"),
    ("scrapyard", "Through the Scrapyard"),
    ("boss", "Beat Rattlecrown"),
]
# Bars a weapon of each kind takes (stations.gd PART_NEEDS: head + grip + pommel-type part).
BARS = {"sword": 5, "bow": 4, "hammer": 6, "staff": 4}


# --- Gathering the measured numbers ------------------------------------------------------------

def _reports(d):
    out = []
    for p in sorted(glob.glob(os.path.join(d, "**", "report.json"), recursive=True)):
        try:
            out.append(json.load(open(p)))
        except Exception:
            pass
    return out


def gather(a):
    n = {"duels": {}, "boss": {}, "worlds": [], "ore_s": {}, "made_from": {}}
    for r in _reports(a.duels):
        for d in (r.get("duels") or {}).get("duels", []):
            n["duels"].setdefault(d["kind"], {}).setdefault(d["metal"], {}).setdefault(d["foe"], []).append(
                {"s": round(d.get("kill_s", d.get("seconds", 0)), 2), "killed": bool(d.get("killed")), "taken": round(d.get("taken", 0), 1)})
    boss = {}
    for i, bd in enumerate(a.boss or []):
        got = {}
        for r in _reports(bd):
            for b in r.get("boss") or []:
                if b.get("source", "made") != "made":
                    continue
                got.setdefault(b["weapon"], {}).setdefault(b["metal"], []).append(
                    {"topped": bool(b.get("topped")), "s": round(b.get("seconds", 0), 1), "taken": round(b.get("taken", 0), 1),
                     "end": b.get("end"), "phase": b.get("phase_end", 0)})
        for k in got:      # a later folder wins for the weapons it has (the hammer-only run after the hammer cut)
            boss[k] = got[k]
        n["made_from"]["boss_%d" % i] = bd
    n["boss"] = boss
    for r in _reports(a.seeds):
        for w in (r.get("seeds") or {}).get("worlds", []):
            pl = w.get("places", {})
            n["worlds"].append({"seed": w.get("seed"), "copper": w.get("copper_walk"), "tin": w.get("tin_walk"),
                "roost": pl.get("roost") or pl.get("Pip's cage"), "quarry": pl.get("quarry"), "den": pl.get("den"),
                "waystone": pl.get("the waystone"), "gate": pl.get("the Scrapyard gate")})
    ore = {}
    for r in _reports(a.recipes):
        t = (r.get("recipes") or {}).get("timings", {})
        for k in ["copper_ore", "tin_ore", "wood"]:
            if k in t and t[k].get("got"):
                ore.setdefault(k, []).append(t[k]["seconds"] / max(1, t[k]["got"]))
    n["ore_s"] = {k: round(statistics.median(v), 1) for k, v in ore.items()}
    n["made_from"].update({"duels": a.duels, "seeds": a.seeds, "recipes": a.recipes})
    json.dump(n, open(a.out, "w"), indent=1)
    print("numbers written: %s (%d duel kinds, %d boss weapons, %d worlds)" % (a.out, len(n["duels"]), len(n["boss"]), len(n["worlds"])))


# --- One pretend session -----------------------------------------------------------------------

class Session:
    def __init__(self, n, rng):
        self.n = n
        self.r = rng
        self.fav = rng.choice(KINDS)
        self.kind = self.fav
        self.skill = math.exp(rng.gauss(math.log(GUESSES["skill_median"]), GUESSES["skill_spread"]))
        self.world = rng.choice(n["worlds"]) if n["worlds"] else {}
        self.metal = {k: "tin" for k in KINDS}    # the starting kit carries all four in tin
        self.t = 0.0
        self.log = []           # [{stage, seconds, falls, kind, metal}]
        self.stalled = ""
        self.swaps = []
        self.fights = {k: 0 for k in KINDS}

    def walk(self, steps):
        return (steps or 150) / TILES_A_SECOND * GUESSES["detour"]

    def _duel(self, foe):
        """One enemy with the weapon in hand: (seconds, health lost, killed?)."""
        by = self.n["duels"].get(self.kind, {})
        rows = by.get(self.metal[self.kind], {}).get(foe) or by.get("tin", {}).get(foe)
        if not rows:
            return 8.0, 5.0, True
        d = self.r.choice(rows)
        s = d["s"] * self.r.uniform(0.8, 1.25) / math.sqrt(self.skill)
        taken = d["taken"] * self.r.uniform(0.7, 1.4) / self.skill
        killed = d["killed"] or self.r.random() < max(0.0, 1.0 - 1.0 / self.skill) * 0.5
        return s, taken, killed

    def fight(self, stage):
        """A goal's fights: (seconds, fell?)."""
        heal = GUESSES["potions"]
        total = 0.0
        for enc in FIGHTS[stage]:
            hp = 100.0
            n = sum(c for _, c in enc)
            pile = 1.0 + GUESSES["group_pile_on"] * (min(n, 5) - 1)
            for foe, count in enc:
                for _ in range(count):
                    s, taken, killed = self._duel(foe)
                    total += s
                    hp -= taken * pile
                    while hp <= 0 and heal > 0:
                        hp += 40.0
                        heal -= 1
                    if hp <= 0 or not killed:
                        return total, True
        self.fights[self.kind] += 1
        return total, False

    def boss(self):
        rows = self.n["boss"].get(self.kind, {}).get(self.metal[self.kind]) or self.n["boss"].get(self.kind, {}).get("tin") or []
        tops = [b for b in rows if b["topped"] and b["end"] == "won"]
        fair = [b for b in rows if not b["topped"]]
        if not tops or not fair:
            return 300.0, True
        top = self.r.choice(tops)
        f = self.r.choice(fair)
        rate = f["taken"] / max(5.0, f["s"])          # health a second while he lives
        need = top["s"] * self.r.uniform(0.85, 1.2) / math.sqrt(self.skill)
        lost = rate * need * self.r.uniform(0.8, 1.25) / self.skill
        have = 100.0 + 40.0 * GUESSES["boss_potions"]
        if lost < have:
            self.fights[self.kind] += 1
            return need, False
        return min(need, have / max(rate, 0.01) * self.skill), True

    def gather_bars(self, ore, bars):
        per = self.n["ore_s"].get(ore, GUESSES["ore_s"])
        return bars * 2 * per + GUESSES["craft_s"] * 2

    def swap(self):
        others = [k for k in KINDS if k != self.kind]
        new = self.r.choice(others)
        self.swaps.append([self.kind, new])
        self.kind = new
        # (its metal is what was made for it: a swapped weapon starts in tin unless made since)

    def play(self):
        w = self.world
        for stage, _ in STAGES:
            t0 = self.t
            falls = 0
            done = False
            while not done:
                if stage == "pip":
                    self.t += self.walk(w.get("roost"))
                    s, fell = self.fight("pip")
                    self.t += s
                    if not fell:
                        self.t += self.walk(w.get("roost"))     # back with Pip
                elif stage == "copper":
                    self.t += self.walk(w.get("copper")) * 2 + self.gather_bars("copper_ore", BARS[self.kind])
                    self.metal[self.kind] = "copper"
                    fell = False
                elif stage == "horn":
                    self.t += self.walk(w.get("quarry")) + self.walk(w.get("den")) + self.walk(w.get("roost"))
                    s, fell = self.fight("horn")
                    self.t += s
                elif stage == "watch":
                    self.t += self.walk(w.get("copper")) * 2 + self.gather_bars("copper_ore", 5) + self.walk(w.get("waystone"))
                    fell = False
                elif stage == "bronze":
                    bars = math.ceil(BARS[self.kind] / 2)
                    self.t += self.walk(w.get("copper")) * 2 + self.gather_bars("copper_ore", bars * 1.5) + self.gather_bars("tin_ore", bars * 0.5)
                    self.metal[self.kind] = "bronze"
                    fell = False
                elif stage == "scrapyard":
                    self.t += self.walk(w.get("gate"))
                    s, fell = self.fight("scrapyard")
                    self.t += s
                else:
                    self.t += 30.0
                    s, fell = self.boss()
                    self.t += s
                if not fell:
                    done = True
                    break
                falls += 1
                self.t += 15.0      # waking at the cave mouth
                if falls >= GUESSES["falls_to_stall"]:
                    if self.r.random() < GUESSES["swap_when_stuck"] and len(self.swaps) < 3:
                        self.swap()
                        if self.metal[self.kind] == "tin" and stage not in ("pip",):
                            # makes the new weapon in the metal they are at
                            best = "bronze" if any(m == "bronze" for m in self.metal.values()) else "copper"
                            self.t += self.gather_bars("copper_ore", BARS[self.kind])
                            self.metal[self.kind] = best
                        falls = 0
                        continue
                    self.stalled = stage
                    self.log.append({"stage": stage, "s": self.t - t0, "falls": falls, "kind": self.kind, "metal": self.metal[self.kind], "done": False})
                    return
            self.log.append({"stage": stage, "s": self.t - t0, "falls": falls, "kind": self.kind, "metal": self.metal[self.kind], "done": True})


def run(a):
    n = json.load(open(a.numbers))
    rng = random.Random(a.seed)
    sessions = []
    for _ in range(a.sessions):
        s = Session(n, rng)
        s.play()
        sessions.append(s)
    out = summarise(sessions, n)
    os.makedirs(a.out, exist_ok=True)
    report = {"passed": True, "version": a.version, "seed": a.seed, "focus": "swarm", "errors": [], "stuck": 0, "falls": 0,
        "steps": [{"name": "%d pretend play sessions" % a.sessions, "section": "Many sessions", "ok": True, "seconds": 0,
                   "notes": out["notes"], "frames": {"n": 0, "slow": 0, "worst_ms": 0, "mean_ms": 0}}],
        "swarm": out}
    json.dump(report, open(os.path.join(a.out, "report.json"), "w"), indent=1)
    print("\n".join(out["notes"]))


def _pct(xs, p):
    if not xs:
        return 0.0
    xs = sorted(xs)
    return xs[min(len(xs) - 1, int(p * len(xs)))]


def summarise(sessions, n):
    N = len(sessions)
    reach = {st: 0 for st, _ in STAGES}
    stall = {st: 0 for st, _ in STAGES}
    times = {st: [] for st, _ in STAGES}
    total = []
    by_fav = {k: {"n": 0, "won": 0, "times": [], "kept": 0} for k in KINDS}
    end_kind = {k: 0 for k in KINDS}
    fights = {k: 0 for k in KINDS}
    swaps = {}
    by_skill = []
    for s in sessions:
        for e in s.log:
            if e["done"]:
                reach[e["stage"]] += 1
                times[e["stage"]].append(e["s"])
        if s.stalled:
            stall[s.stalled] += 1
        won = not s.stalled
        f = by_fav[s.fav]
        f["n"] += 1
        if won:
            f["won"] += 1
            f["times"].append(s.t)
            total.append(s.t)
            end_kind[s.kind] += 1
            if s.kind == s.fav:
                f["kept"] += 1
        for k in KINDS:
            fights[k] += s.fights[k]
        for x in s.swaps:
            key = "%s>%s" % (x[0], x[1])
            swaps[key] = swaps.get(key, 0) + 1
        by_skill.append([s.skill, won])
    bands = []
    for lo, hi, name in [(0, 0.8, "weaker than the bot"), (0.8, 1.25, "about as good as the bot"), (1.25, 9, "better than the bot")]:
        xs = [w for k, w in by_skill if lo <= k < hi]
        bands.append({"band": name, "n": len(xs), "won": sum(1 for w in xs if w)})
    stages = []
    for st, name in STAGES:
        stages.append({"id": st, "name": name, "reached": reach[st], "stalled": stall[st],
            "median_min": round(statistics.median(times[st]) / 60, 1) if times[st] else None,
            "slow_min": round(_pct(times[st], 0.9) / 60, 1) if times[st] else None})
    fav = []
    for k in KINDS:
        f = by_fav[k]
        fav.append({"kind": k, "n": f["n"], "won": f["won"], "kept": f["kept"],
            "median_min": round(statistics.median(f["times"]) / 60) if f["times"] else None})
    all_f = max(1, sum(fights.values()))
    worst = max(stages, key=lambda x: x["stalled"])
    won_n = sum(1 for s in sessions if not s.stalled)
    relied = max(KINDS, key=lambda k: fights[k])
    notes = [
        "%d pretend sessions from %d measured worlds; %d (%.0f%%) beat Rattlecrown" % (N, len(n["worlds"]), won_n, 100 * won_n / N),
        "most runs stall at: %s (%d of %d)" % (worst["name"], worst["stalled"], N),
        "the weapon relied on most: %s (%.0f%% of goals cleared)" % (WEAPON[relied], 100 * fights[relied] / all_f),
    ]
    if total:
        notes.append("time to beat him: median %.0f min, slowest tenth %.0f min or more" % (statistics.median(total) / 60, _pct(total, 0.9) / 60))
    return {"sessions": N, "worlds": len(n["worlds"]), "stages": stages, "by_fav": fav, "end_kind": end_kind,
        "fights": fights, "swaps": swaps, "skill": bands, "guesses": GUESSES, "notes": notes,
        "total_median_min": round(statistics.median(total) / 60, 1) if total else None, "won": won_n,
        "made_from": n.get("made_from", {})}


# --- The rundown page's section ----------------------------------------------------------------

CSS = ".bar{display:inline-block;height:10px;background:#5b7fa6;border-radius:2px;vertical-align:middle;margin-right:6px}"


def esc(s):
    return html.escape(str(s))


def section(runs):
    facts = [r.get("swarm") for r in runs if r.get("swarm")]
    if not facts:
        return ""
    f = facts[0]
    N = f["sessions"]
    srows = []
    for st in f["stages"]:
        srows.append("<tr><td>%s</td><td><span class='bar' style='width:%dpx'></span>%d (%.0f%%)</td><td>%d</td><td>%s</td><td>%s</td></tr>" % (
            esc(st["name"]), int(140 * st["reached"] / N), st["reached"], 100 * st["reached"] / N, st["stalled"],
            "%s min" % st["median_min"] if st["median_min"] is not None else "-", "%s min" % st["slow_min"] if st["slow_min"] is not None else "-"))
    frows = []
    for x in f["by_fav"]:
        frows.append("<tr><td>%s</td><td>%d</td><td>%d (%.0f%%)</td><td>%d</td><td>%s</td></tr>" % (
            WEAPON[x["kind"]], x["n"], x["won"], 100 * x["won"] / max(1, x["n"]), x["kept"],
            "%s min" % x["median_min"] if x["median_min"] is not None else "-"))
    allf = max(1, sum(f["fights"].values()))
    rely = "".join("<tr><td>%s</td><td><span class='bar' style='width:%dpx'></span>%.0f%%</td><td>%d</td></tr>" % (
        WEAPON[k], int(200 * f["fights"][k] / allf), 100 * f["fights"][k] / allf, f["end_kind"][k]) for k in KINDS)
    sw = sorted(f["swaps"].items(), key=lambda kv: -kv[1])[:6]
    swaps = ", ".join("%s to %s %d times" % (WEAPON[k.split(">")[0]], WEAPON[k.split(">")[1]], v) for k, v in sw) or "none"
    skill = "".join("<tr><td>%s</td><td>%d</td><td>%.0f%%</td></tr>" % (esc(b["band"]), b["n"], 100 * b["won"] / max(1, b["n"])) for b in f["skill"])
    g = f["guesses"]
    return """<section class="card wide"><h2>Thousands of pretend play sessions</h2>
<p class="what">%d pretend players, each with a favourite weapon, a skill and one of %d measured worlds, play the goals in
order. Fights are the duels the bots measured in the real game added up; Rattlecrown is the boss simulator's runs.
It is a MODEL built on measured numbers, not the game itself: good for where runs stall and which weapon carries
people, not for exact minutes. Claude's guesses in it: walking %.1fx the shortest path, players spread about the
bot's skill, %d potions a goal (%d at him), %d falls at one goal is a stall, a stalled player swaps weapon %.0f%% of the time.</p>
<h3>How far they get</h3>
<div class="tbl"><table><tr><th>Goal</th><th>Got past it</th><th>Stalled there</th><th>Middle time</th><th>Slowest tenth</th></tr>%s</table></div>
<h3>By favourite weapon</h3>
<div class="tbl"><table><tr><th>Favourite</th><th>Players</th><th>Beat Rattlecrown</th><th>...still with it</th><th>Middle time to beat him</th></tr>%s</table></div>
<h3>Which weapon everyone relies on</h3>
<div class="tbl"><table><tr><th>Weapon</th><th>Goals cleared with it</th><th>Held when he fell</th></tr>%s</table></div>
<p class="what">Swaps when stuck: %s.</p>
<h3>By skill</h3>
<div class="tbl"><table><tr><th>Player</th><th>Players</th><th>Beat Rattlecrown</th></tr>%s</table></div></section>""" % (
        N, f["worlds"], g["detour"], g["potions"], g["boss_potions"], g["falls_to_stall"], 100 * g["swap_when_stuck"],
        "".join(srows), "".join(frows), rely, esc(swaps), skill)


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    gp = sub.add_parser("gather")
    gp.add_argument("--duels", default="/tmp/duels")
    gp.add_argument("--boss", action="append")
    gp.add_argument("--seeds", default="/tmp/seeds")
    gp.add_argument("--recipes", default="/tmp/recipes130b")
    gp.add_argument("--out", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "swarm_numbers.json"))
    rp = sub.add_parser("run")
    rp.add_argument("--numbers", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "swarm_numbers.json"))
    rp.add_argument("--sessions", type=int, default=5000)
    rp.add_argument("--seed", type=int, default=1)
    rp.add_argument("--version", default="?")
    rp.add_argument("--out", required=True)
    a = ap.parse_args()
    if a.cmd == "gather":
        if not a.boss:
            a.boss = ["/tmp/sim130b", "/tmp/simham"]
        gather(a)
    else:
        run(a)


if __name__ == "__main__":
    main()
