#!/usr/bin/env python3
"""The role trees' strength, side by side (tests/bot/perk_power.sh writes one folder a plan, each a duels report).
   python3 tests/bot/perk_power.py <folder> [--json out.json]
For each plan against its plan without perks (same metal and crit): the middle time to kill a pack, health lost, damage
dealt a second, the share of blows that crit, crits a minute, the biggest blow against the enemy's whole health, and
blows that killed from full health (one-blow kills)."""
import json, os, sys, statistics as st

def load(folder):
    plans = {}
    for name in sorted(os.listdir(folder)):
        p = os.path.join(folder, name, "report.json")
        if os.path.isfile(p):
            d = json.load(open(p))
            plans[name] = [r for r in d.get("duels", {}).get("results", d.get("duels", [])) if isinstance(r, dict)] if isinstance(d.get("duels"), dict) else d.get("duels", [])
    return plans

def mid(xs):
    xs = [x for x in xs if x is not None]
    return st.median(xs) if xs else None

def sums(rows):
    won = [r for r in rows if r.get("killed")]
    secs = [float(r.get("seconds") or 0) for r in rows]
    dealt = [float(r.get("dealt") or 0) / max(float(r.get("seconds") or 1), 0.1) for r in rows]
    blows = [r.get("blows") or {} for r in rows]
    n = sum(int(b.get("n", 0)) for b in blows)
    crits = sum(int(b.get("crits", 0)) for b in blows)
    one = sum(1 for r in rows if r.get("killed") and int(r.get("hits", 0)) == 1)
    big = max([float(b.get("biggest", 0)) / max(float(r.get("foe_hp", 1)), 1) for r, b in zip(rows, blows)] or [0])
    return {"fights": len(rows), "won": len(won), "kill_s": mid([float(r["kill_s"]) for r in won]),
            "taken": mid([float(r.get("taken") or 0) for r in rows]), "dps": mid(dealt), "crit_share": crits / max(n, 1),
            "crits_min": mid([float(b.get("crits_a_minute", 0)) for b in blows]), "one_blow": one, "biggest_share": big,
            "seconds": mid(secs)}

def base_of(name, plans):
    for b in ["crit_none" if name.startswith("crit_") else None, "none_bronze" if name.endswith("_whole") else None, "none"]:
        if b and b in plans:
            return b
    return None

def pct(a, b):
    return None if a is None or b in (None, 0) else 100.0 * (a - b) / b

def main():
    folder = sys.argv[1]
    plans = load(folder)
    out = {}
    print("%-16s %6s %8s %8s %8s %7s %7s %5s %6s   vs none: kill time, health lost, damage a second" % ("plan", "won", "kill s", "lost", "dmg/s", "crit%", "crit/m", "1-hit", "big"))
    for name, rows in plans.items():
        s = sums(rows)
        b = base_of(name, plans)
        if b and b != name:
            bs = sums(plans[b])
            s["vs"] = {"base": b, "kill_s": pct(s["kill_s"], bs["kill_s"]), "taken": pct(s["taken"], bs["taken"]), "dps": pct(s["dps"], bs["dps"])}
        out[name] = s
        vs = s.get("vs")
        f = lambda v, w="%6.1f": (w % v) if v is not None else "  -  "
        print("%-16s %3d/%-3d %8s %8s %8s %6.0f%% %7s %5d %5.0f%%   %s" % (name, s["won"], s["fights"], f(s["kill_s"]), f(s["taken"]), f(s["dps"]),
              100 * s["crit_share"], f(s["crits_min"]), s["one_blow"], 100 * s["biggest_share"],
              "" if not vs else "%s %s%%, %s%%, %s%%" % (vs["base"], f(vs["kill_s"], "%+.0f"), f(vs["taken"], "%+.0f"), f(vs["dps"], "%+.0f"))))
    if "--json" in sys.argv:
        json.dump(out, open(sys.argv[sys.argv.index("--json") + 1], "w"), indent=1)

if __name__ == "__main__":
    main()
