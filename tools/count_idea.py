#!/usr/bin/env python3
"""Counts an idea in the registry before it is built. Run by hand: Actions -> "Count an idea"; the answer is in the log.
This time: 000-099 also from the middle pair of 8-digit plates (123-07-804 counts as 007)."""
import collections
import json
import threading

from update_stats import HEAVY, IMPORT, MAIN, MOTO, PUBLIC, scan

lock = threading.Lock()
total, lens = [0], collections.Counter()
now, pair, pair7 = [0] * 1000, [0] * 1000, [0] * 1000


def row(r):
    s = str(r.get("mispar_rechev") or "")
    cut = {5: [(2, 5)], 6: [(0, 3), (3, 6)], 7: [(2, 5)], 8: [(0, 3), (5, 8)]}.get(len(s))
    if not cut or not s.isdigit():
        return
    nums = {int(s[a:b]) for a, b in cut}
    mid = nums | ({int(s[3:5])} if len(s) == 8 else set())
    every = mid | ({int(s[:2]), int(s[5:])} if len(s) == 7 else set())
    with lock:
        total[0] += 1
        lens[len(s)] += 1
        for n in nums:
            now[n] += 1
        for n in mid:
            pair[n] += 1
        for n in every:
            pair7[n] += 1


for table in (MAIN, PUBLIC, IMPORT, HEAVY, MOTO):
    scan(table, "mispar_rechev", row)
print("IDEA " + json.dumps({"total": total[0], "lens": lens, "now": now, "pair": pair[:100], "pair7": pair7[:100]}))
