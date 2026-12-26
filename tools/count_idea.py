#!/usr/bin/env python3
"""Counts an idea in the registry before it is built. Run by hand: Actions -> "Count an idea"; the answer is in the log.
This time: how colours are written, and how many vehicles are yellow."""
import collections
import json
import threading

from update_stats import HEAVY, IMPORT, MAIN, MOTO, PUBLIC, scan

lock = threading.Lock()
for name, table in dict(main=MAIN, public=PUBLIC, imports=IMPORT, heavy=HEAVY, moto=MOTO).items():
    c, makes = collections.Counter(), collections.Counter()

    def row(r):
        with lock:
            v = str(r.get("tzeva_rechev") or "").strip()
            c[v] += 1
            if "צהוב" in v:
                makes[str(r.get("tozeret_nm")).split()[0]] += 1

    try:
        scan(table, "mispar_rechev,tzeva_rechev,tozeret_nm", row)
    except Exception as e:
        print("IDEA", name, "no colour field:", str(e)[:120])
        continue
    print("IDEA", name, sum(c.values()), json.dumps({k: n for k, n in c.items() if "צהוב" in k}, ensure_ascii=False),
          json.dumps(c.most_common(14), ensure_ascii=False), json.dumps(makes.most_common(8), ensure_ascii=False))
