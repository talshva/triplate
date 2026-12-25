#!/usr/bin/env python3
"""Reports what the open vehicle registry really holds: the fields of every table the game uses,
their most common values, and how many vehicles there are of each model. Run by hand from the
Actions tab; the answer goes to the branch registry-report. No plate numbers are written."""
import collections
import json
import sys
import urllib.parse
import urllib.request

from update_stats import API, GONE, HEAVY, IMPORT, MAIN, MOTO, PUBLIC, brand_of, fetch, scan

out = {}
SECRET = {"mispar_rechev", "misgeret", "_id", "mispar_manoa"}


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "TriPlate-stats/1.0 (github.com/talshva/triplate)"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.load(r)["result"]


for name, table in dict(main=MAIN, public=PUBLIC, imports=IMPORT, heavy=HEAVY, moto=MOTO, gone=GONE).items():
    r = get(API + "?" + urllib.parse.urlencode({"resource_id": table, "limit": 5000}))
    fields = [f["id"] for f in r["fields"]]
    seen = {}
    for f in fields:
        if f in SECRET:
            seen[f] = "(kept out of the report)"
            continue
        c = collections.Counter(str(x.get(f)).strip() for x in r["records"])
        seen[f] = {"different": len(c), "common": c.most_common(6)}
    out[name] = {"total": r.get("total"), "fields": seen}
    print(name, r.get("total"), fields)

counts = {}
for name, table in dict(main=MAIN, imports=IMPORT, moto=MOTO, heavy=HEAVY, public=PUBLIC).items():
    fields = list(out[name]["fields"])
    model = "kinuy_mishari" if "kinuy_mishari" in fields else "degem_nm"
    ask = ["tozeret_nm", model] + [f for f in ("degem_nm", "shnat_yitzur") if f in fields and f != model]
    c, no_name = collections.Counter(), [0]

    def row(x):
        m = str(x.get(model) or "").strip().upper()
        if not m:
            no_name[0] += 1
            return
        c[(brand_of(x.get("tozeret_nm")), m)] += 1

    scan(table, ",".join(ask), row)
    total = sum(c.values()) + no_name[0]
    ladder = {}
    for top in (1, 3, 5, 10, 20, 50, 100, 200, 500, 1000):
        few = [n for n in c.values() if n <= top]
        ladder[top] = {"models": len(few), "vehicles": sum(few), "oneIn": round(total / max(sum(few), 1))}
    order = sorted(c.items(), key=lambda t: t[1])
    pick = lambda lo, hi: [[*k, n] for k, n in order if lo <= n <= hi]
    step = lambda l, k=60: l[::max(1, len(l) // k)][:k]
    counts[name] = {"field": model, "total": total, "noModelName": no_name[0], "models": len(c), "ladder": ladder,
                    "one": step(pick(1, 1)), "to10": step(pick(2, 10)), "to50": step(pick(11, 50)),
                    "to200": step(pick(51, 200)), "top": [[*k, n] for k, n in c.most_common(25)]}
out["counts"] = counts

# Everything needed to group the messy names: every model name and brand with its count.
full = {}
for name, table, ask in (("main", MAIN, "tozeret_nm,kinuy_mishari,shnat_yitzur"), ("public", PUBLIC, "tozeret_nm,kinuy_mishari,sug_rechev_nm"),
                         ("imports", IMPORT, "tozeret_nm,degem_nm,sug_rechev_nm"), ("heavy", HEAVY, "tozeret_nm,degem_nm,kvutzat_sug_rechev")):
    c = collections.Counter()

    def row(x):
        c["|".join(str(x.get(f) or "").strip() for f in ask.split(",")[:2]) + "|" +
          (str(x.get(ask.split(",")[2]) or "") if name != "main" else "")] += 1

    scan(table, ask, row)
    full[name] = c.most_common()
json.dump(full, open(sys.argv[2], "w"), ensure_ascii=False)
json.dump(out, open(sys.argv[1], "w"), ensure_ascii=False, indent=1)
