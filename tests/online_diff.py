#!/usr/bin/env python3
"""Lays the two computers' notes (tests/online_state.gd) side by side and names every variable that was ever different,
the first tick it was, and an example. Usage: online_diff.py host.state join.state [--all]"""
import sys
from collections import OrderedDict

def read(path):
    out = OrderedDict()
    for line in open(path, encoding="utf-8", errors="replace"):
        p = line.rstrip("\n").split("\t", 3)
        if len(p) == 4:
            out.setdefault(int(p[0]), {})[p[2]] = (p[1], p[3])
    return out

a, b = read(sys.argv[1]), read(sys.argv[2])
end = min(max(a, default=0), max(b, default=0))
now_a, now_b = {}, {}
found = {}
for tick in sorted(set(a) | set(b)):
    if tick > end:
        break
    ca, cb = a.get(tick, {}), b.get(tick, {})
    now_a.update(ca); now_b.update(cb)
    for path in set(ca) | set(cb):
        va, vb = now_a.get(path), now_b.get(path)
        if va == vb:
            continue
        what = (va or vb)[0]
        f = found.setdefault(what, {"tick": tick, "path": path, "a": va, "b": vb, "n": 0, "paths": set()})
        f["n"] += 1
        f["paths"].add(path)
rows = sorted(found.items(), key=lambda kv: kv[1]["tick"])
print("compared up to tick %d; %d variables ever differed" % (end, len(rows)))
for what, f in rows:
    print("%7d  %-46s %5dx  %s\n         host: %s\n         join: %s" % (f["tick"], what, f["n"], f["path"], (f["a"] or ("", "(nothing)"))[1][:150], (f["b"] or ("", "(nothing)"))[1][:150]))
