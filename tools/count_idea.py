#!/usr/bin/env python3
"""Counts an idea for a rare kind in the registry before it is built. Run by hand: Actions -> "Count an idea".
Change `idea` to the pattern in question; the counts are printed in the log."""
import collections
import threading

from update_stats import HEAVY, IMPORT, MAIN, MOTO, PUBLIC, RARE_NAMES, rare_matches, scan, split_groups


def idea(s):
    """The three groups as numbers go up or down by the same step: 31-032-33, 50-040-30."""
    a, b, c = (int(g) for g in split_groups(s))
    if b - a == c - b and a != b:
        return b - a
    return None


lock = threading.Lock()
total, steps, lens, also, seen = [0], collections.Counter(), collections.Counter(), collections.Counter(), {}


def row(r):
    s = str(r.get("mispar_rechev") or "")
    with lock:
        if len(s) in (5, 6, 7, 8):
            total[0] += 1
            lens[len(s)] += 1
        if len(s) not in (7, 8):
            return
        step = idea(s)
        if step is None:
            return
        steps[(len(s), step)] += 1
        if abs(step) in (1, 10):
            seen.setdefault((len(s), step), []).append("-".join(split_groups(s)))
            hits = [n for n, h in zip(RARE_NAMES, rare_matches(s)) if h]
            also[(abs(step), " + ".join(hits) or "nothing yet")] += 1


for table in (MAIN, PUBLIC, IMPORT, HEAVY, MOTO):
    scan(table, "mispar_rechev", row)
print("IDEA total", total[0], dict(lens))
for size in (1, 2, 3, 5, 10, 11, 20, 100):
    n = sum(c for (_, st), c in steps.items() if abs(st) == size)
    print("IDEA step", size, "all", n, "one in", round(total[0] / max(n, 1)),
          {f"{l} digits {'up' if st > 0 else 'down'}": c for (l, st), c in sorted(steps.items()) if abs(st) == size})
n = sum(c for (_, st), c in steps.items() if abs(st) in (1, 10))
print("IDEA 1 or 10 together", n, "one in", round(total[0] / max(n, 1)))
n = sum(steps.values())
print("IDEA any equal step", n, "one in", round(total[0] / max(n, 1)))
for k, v in sorted(also.items(), key=lambda t: -t[1]):
    print("IDEA already", k, v)
for k, v in sorted(seen.items()):
    print("IDEA example", k, len(v), len(set(v)), sorted(v)[:: max(1, len(v) // 6)][:6])
for s in ("3103233", "5004030"):
    print("IDEA asked", s, [n for n, h in zip(RARE_NAMES, rare_matches(s)) if h], s in {x.replace("-", "") for v in seen.values() for x in v})
