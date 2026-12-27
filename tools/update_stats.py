#!/usr/bin/env python3
"""Scans the Ministry of Transport's open vehicle registry on data.gov.il and writes
data/stats.json: how many vehicles carry each number 000-999, the most common brand for
each number, and the data-driven facts shown in the app. Run every night by a GitHub Action.

Only standard-library Python. Usage: python3 tools/update_stats.py [output path]
"""
import collections
import concurrent.futures
import datetime
import json
import os
import sys
import time
import urllib.parse
import urllib.request

from plate_list import PlateList
from rare_cars import RareCars

API = "https://data.gov.il/api/3/action/datastore_search"
PAGE = 32000
VETERAN_AGE = 30  # "רכב ותיק": made this many years ago or more
MAIN = "053cea08-09bc-40ec-8f7a-156f0677aff3"      # private and light commercial
PUBLIC = "cf29862d-ca25-4691-84f6-1be60dcb4a1e"    # buses and taxis
IMPORT = "03adc637-b6fe-402b-9937-7c3d3afc9140"    # personal imports
HEAVY = "cd3acc5c-03c3-4c89-9c54-d40f93c0d790"     # heavy vehicles
MOTO = "bf9df4e2-d90d-4c0a-a400-19e15af8e95f"      # motorcycles
GONE = "851ecab1-0622-4dbe-a6c7-f950cf82abf9"      # deregistered

BRAND_EN = {
    "טויוטה": "Toyota", "יונדאי": "Hyundai", "קיה": "Kia", "מאזדה": "Mazda", "סקודה": "Skoda",
    "מיצובישי": "Mitsubishi", "סוזוקי": "Suzuki", "ניסאן": "Nissan", "סיאט": "Seat", "הונדה": "Honda",
    "רנו": "Renault", "פולקסווגן": "Volkswagen", "שברולט": "Chevrolet", "סובארו": "Subaru",
    "צ'רי": "Chery", "סיטרואן": "Citroën", "BYD": "BYD", "פיג'ו": "Peugeot", "פורד": "Ford",
    "ג'אקו": "Jaecoo", "ג'ילי": "Geely", "MG": "MG", "טסלה": "Tesla", "מרצדס": "Mercedes",
    "אקספנג": "Xpeng", "ג'אק": "JAC", "קרייזלר": "Chrysler", "איסוזו": "Isuzu", "דונגפנג": "Dongfeng",
    "רובר": "Rover", "לנדרובר": "Land Rover", "ב.מ.וו": "BMW", "אאודי": "Audi", "וולבו": "Volvo",
    "אופל": "Opel", "דאצ'יה": "Dacia", "פיאט": "Fiat", "לקסוס": "Lexus", "ג'יפ": "Jeep",
    "דייהטסו": "Daihatsu", "זיקר": "Zeekr", "דיפאל": "Deepal", "לינק": "Lynk & Co", "פורשה": "Porsche",
    "SYM": "SYM", "קימקו": "Kymco", "KTM": "KTM", "ימאהה": "Yamaha", "פיאג'ו": "Piaggio",
}
COUNTRY_EN = {"יפן": "Japan", "קוריאה": "Korea", "צ'כיה": "Czechia", "טורקיה": "Turkey", "סין": "China",
              "ספרד": "Spain", "צרפת": "France", "אנגליה": "England", "סלובקיה": "Slovakia",
              "הונגריה": "Hungary", "תאילנד": "Thailand", "גרמניה": "Germany", "הודו": "India"}


# Rare-plate kinds, in the same order as PlateLogic.builtInKinds in the app (matched by Hebrew name).
# Keep these rules in step with PlateLogic.matchingKinds.
RARE_NAMES = ["רצף מלא", "פאי", "כל הספרות זהות", "סולם", "תאומים דו-ספרתיים", "זיגזג מלא", "רצף של 6",
              "6 זהות", "פלינדרום דו-ספרתי", "קבוצות אחידות", "קפיצות של 2", "רק שתי ספרות", "שתי שלישיות",
              "5 זהות", "רצף של 5", "פלינדרום", "תאומים", "פול האוס", "זיגזג", "4 זהות", "זוגות בקצוות",
              "3 זהות", "שני זוגות", "כולן שונות", "דז׳ה וו", "דז׳ה וו כפול", "חיבור", "חיסור", "כפל", "חילוק", "פיבונאצ'י", "יחס הזהב", "המספר e", "בינארי", "חצאים", "קבוצות רצף", "השנה בלוחית", "זיגזג של 6", "אפסים", "מראה משולשת", "בלי ירידות", "קבוצות פלינדרום", "מראה", "קצוות זהים", "ג'קפוט", "כן ולא", "מדרגות", "לוחית אספנות", "לוחית היסטורית"]


def split_groups(s):
    return (s[:2], s[2:5], s[5:]) if len(s) == 7 else (s[:3], s[3:5], s[5:])


def math_kinds(s):
    """first (op) middle = last, read left to right: + - x /. Trivial 0 and 1 operands don't count."""
    a, b, c = (int(g) for g in split_groups(s))
    return [b > 0 and a + b == c, b > 0 and a - b == c, a > 1 and b > 1 and a * b == c,
            b > 1 and a % b == 0 and a // b == c]


def every_other(s):
    """The same digit in every other place across the whole plate, like 28-252-32 (all-the-same is its own kind)."""
    starts = (0,) if len(s) == 7 else (0, 1)
    return len(set(s)) > 1 and any(len(set(s[i::2])) == 1 for i in starts)


def stairs(s):
    """The three groups, as numbers, go up or down by the same 1, 10 or 11, like 31-032-33 and 50-040-30."""
    a, b, c = (int(g) for g in split_groups(s))
    return b - a == c - b and abs(b - a) in (1, 10, 11)


def pal_groups(d):
    sizes = [2, 3, 2] if len(d) == 7 else [3, 2, 3]
    groups, st = [], 0
    for z in sizes:
        groups.append(tuple(d[st:st + z])); st += z
    return all(g == g[::-1] for g in groups) and len(set(groups)) > 1 and any(len(set(g)) > 1 for g in groups)


def straight_groups(d):
    sizes = [2, 3, 2] if len(d) == 7 else [3, 2, 3]
    groups, st = [], 0
    for z in sizes:
        groups.append(d[st:st + z]); st += z
    return any(all(all(g[i + 1] - g[i] == step for i in range(len(g) - 1)) for g in groups) for step in (1, -1))


YEAR_KIND = RARE_NAMES.index("השנה בלוחית") if "השנה בלוחית" in RARE_NAMES else -1


def rare_matches(s):
    d = [int(c) for c in s]
    n = len(d)
    if n in (5, 6):  # historic 2-3 and collector 3-3 plates; the other patterns are for 7 and 8 digits
        return [name == ("לוחית היסטורית" if n == 5 else "לוחית אספנות") for name in RARE_NAMES]

    def longest(count, ok):
        best = cur = 0
        for i in range(count):
            cur = cur + 1 if ok(i) else 0
            best = max(best, cur)
        return best

    def steps(st):
        return max(longest(n - 1, lambda i: d[i + 1] - d[i] == st), longest(n - 1, lambda i: d[i + 1] - d[i] == -st)) + 1

    same = longest(n - 1, lambda i: d[i + 1] == d[i]) + 1
    straight, jumps = steps(1), steps(2)
    zigzag = longest(n - 2, lambda i: d[i + 2] == d[i] and d[i + 1] != d[i]) + 2
    sizes = [2, 3, 2] if n == 7 else [3, 2, 3]
    groups, start = [], 0
    for z in sizes:
        groups.append(d[start:start + z])
        start += z
    solid = all(len(set(g)) == 1 for g in groups)
    gpairs = sum(1 for g in groups if len(g) == 2 and g[0] == g[1]) >= 2
    fh = any(len(groups[k]) != len(groups[k + 1]) and len(set(groups[k])) == 1 and len(set(groups[k + 1])) == 1
             and groups[k][0] != groups[k + 1][0] for k in range(2))
    runs, run = [], 1
    for i in range(1, n + 1):
        if i < n and d[i] == d[i - 1]:
            run += 1
        else:
            runs.append(run)
            run = 1
    two_trios = sum(1 for r in runs if r >= 3) >= 2
    two_pairs = any(d[i] == d[i + 1] and d[i + 1] != d[i + 2] and d[i + 2] == d[i + 3] for i in range(n - 3))
    twins = n == 8 and s[:3] == s[5:]

    def pair_times(p):
        k = i = 0
        while i < n - 1:
            if s[i:i + 2] == p:
                k, i = k + 1, i + 2
            else:
                i += 1
        return k
    echo = any(s[i] != s[i + 1] and pair_times(s[i:i + 2]) >= 3 for i in range(n - 1))
    rev = s == s[::-1]
    two = len(set(d)) == 2
    up = all(d[i] > d[i - 1] for i in range(1, n))
    down = all(d[i] < d[i - 1] for i in range(1, n))
    return [straight == n, "314159" in s, same == n, up or down, two and twins, zigzag == n, straight >= 6,
            same >= 6, two and rev, solid, jumps >= 5, two, two_trios, same >= 5, straight >= 5, rev, twins, fh,
            zigzag >= 5, same >= 4, gpairs, same >= 3, two_pairs, len(set(d)) == n, echo, twins and s[3:5] == s[1:3],
            *math_kinds(s), "112358" in s, "161803" in s, "271828" in s, set(s) <= {"0", "1"},
            n == 8 and s[:4] == s[4:], straight_groups(d), False,
            zigzag >= 6, d.count(0) >= 5, n == 8 and s[:3] == s[5:][::-1] and s[:3] != s[5:], sorted(d) == d or sorted(d, reverse=True) == d, pal_groups(d), n == 7 and s[:2] == s[5:][::-1] and s[0] != s[1], n == 7 and s[:2] == s[5:] and s[0] != s[1], "777" in s, every_other(s), stairs(s), False, False]


def candidate_kinds(s, year=None):
    """Patterns we might add as rare kinds; counted for the log only."""
    d = [int(c) for c in s]
    n = len(d)
    out = []
    def longest(count, ok):
        best = cur = 0
        for i in range(count):
            cur = cur + 1 if ok(i) else 0
            best = max(best, cur)
        return best
    zig = longest(n - 2, lambda i: d[i + 2] == d[i] and d[i + 1] != d[i]) + 2
    if zig >= 6: out.append("zigzag of 6")
    if n == 7 and s[:2] == s[5:] and s[0] != s[1]: out.append("same ends (ab-xxx-ab)")
    if n == 7 and s[:2] == s[5:][::-1] and s[0] != s[1]: out.append("mirror ends (ab-xxx-ba)")
    if n == 8 and s[:3] == s[5:][::-1] and s[:3] != s[5:]: out.append("mirror ends (abc-xx-cba)")
    if n == 8 and s[:4] == s[4:]: out.append("halves (abcd-abcd)")
    if "271828" in s: out.append("e 271828")
    if "161803" in s: out.append("phi 161803")
    if "11235" in s: out.append("fibonacci 11235")
    if "777" in s: out.append("jackpot 777")
    if "000" in s: out.append("000 anywhere")
    if s.count("0") >= 5: out.append("5+ zeros")
    if set(s) <= {"0", "1"}: out.append("binary (0/1 only)")
    if all(x % 2 == 0 for x in d): out.append("all even")
    if all(x % 2 == 1 for x in d): out.append("all odd")
    sizes = [2, 3, 2] if n == 7 else [3, 2, 3]
    groups, st = [], 0
    for z in sizes:
        groups.append(d[st:st + z]); st += z
    if all(all(g[i + 1] - g[i] == 1 for i in range(len(g) - 1)) for g in groups) or \
       all(all(g[i + 1] - g[i] == -1 for i in range(len(g) - 1)) for g in groups):
        out.append("every group a straight")
    if all(g == g[::-1] for g in groups) and len({tuple(g) for g in groups}) > 1 and any(len(set(g)) > 1 for g in groups):
        out.append("every group a palindrome")
    if year and str(year) in s: out.append("plate shows its own year")
    if year and len(str(year)) == 4 and str(year)[2:] in (s[:2], s[-2:]) and n == 7: out.append("7-digit starts/ends with year's last 2")
    if sum(d) == 7 * n // 1 and False: pass
    if len(set(d)) == 3: out.append("only three digits")
    if sorted(d) == d or sorted(d, reverse=True) == d: out.append("never goes down (or never up)")
    if n == 8 and s[:3] == s[3:5] + s[5]: pass
    if n == 8 and s[1:3] == s[3:5] == s[5:7]: out.append("abc-bc-bcd (pair 3x in a row)")
    a, b, c = (int(s[:2]), int(s[2:5]), int(s[5:])) if n == 7 else (int(s[:3]), int(s[3:5]), int(s[5:]))
    if b and a + b == c: out.append("math: a + b = c")
    if b and a - b == c: out.append("math: a - b = c")
    if b > 1 and a > 1 and a * b == c: out.append("math: a x b = c")
    if b > 1 and a % b == 0 and a // b == c: out.append("math: a / b = c")
    return out


def nice_points(one_in):
    """About 1 point per 10 vehicles you'd have to see, rounded to two significant digits; at least 3."""
    x = one_in / 10
    if x < 20:
        return 3
    m = 10 ** (len(str(int(x))) - 2)
    return int(round(x / m) * m)


def brand_of(make):
    """'קיה ד. קוריאה' -> 'קיה'; a few makers have names of more than one word."""
    words = (make or "?").split()
    first = words[0] if words else "?"
    return {"בי": "BYD", "ב": "ב.מ.וו", "מ.ג'י": "MG", "מזדה": "מאזדה", "לנד": "לנדרובר",
            "סאן": "SYM", "קואנג": "קימקו", "קי.טי.אמ": "KTM"}.get(first, first)


def country_of(make):
    rest = " ".join((make or "").split()[1:])
    if "קור" in rest:
        return "קוריאה"
    return rest or "?"


def fetch(resource, offset, fields, want_total=False):
    query = {"resource_id": resource, "limit": PAGE, "offset": offset, "fields": fields,
             "include_total": "true" if want_total else "false"}
    url = API + "?" + urllib.parse.urlencode(query)
    for attempt in range(10):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "TriPlate-stats/1.0 (github.com/talshva/triplate)"})
            with urllib.request.urlopen(req, timeout=120) as resp:
                data = json.load(resp)
            if data.get("success"):
                return data["result"]
        except Exception as e:  # network hiccups are retried
            print(f"  retry {resource[:8]} @{offset}: {e}", file=sys.stderr)
        # The site answers 403 for a while when it sees too many requests; wait it out.
        time.sleep(min(30 * (attempt + 1), 180))
    raise RuntimeError(f"failed: {resource} offset {offset}")


def scan(resource, fields, handle):
    first = fetch(resource, 0, fields, want_total=True)
    total = first["total"]
    for r in first["records"]:
        handle(r)
    offsets = list(range(PAGE, total, PAGE))
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        for records in pool.map(lambda o: fetch(resource, o, fields)["records"], offsets):
            for r in records:
                handle(r)
    print(f"scanned {resource[:8]}: {total}", file=sys.stderr)
    return total


def main(out_path):
    cars = [0] * 1000
    num_brand = [collections.Counter() for _ in range(1000)]
    # 000-099 as the game counts them: also any pair between the dashes (15-482-37 and 123-15-801 are 015).
    early = [0] * 100
    eight = [0]
    yellow, coloured = [0], [0]
    counted = [0]
    cand = collections.Counter()  # what-if: candidate rare kinds, reported to the log only
    rare_count = [0] * len(RARE_NAMES)
    rare_cars = RareCars()
    plates = PlateList()

    def count_number(r):
        s = str(r.get("mispar_rechev") or "")
        plates.add(s)
        if len(s) == 5:  # historic plate, 12-345
            nums = [s[2:5]]
        elif len(s) == 6:  # collector plate, 750-834
            nums = [s[0:3], s[3:6]]
        elif len(s) == 7:
            nums = [s[2:5]]
        elif len(s) == 8:
            nums = [s[0:3], s[5:8]]
        else:
            return
        counted[0] += 1
        for i, hit in enumerate(rare_matches(s)):
            if hit:
                rare_count[i] += 1
        y = r.get("shnat_yitzur")
        if y and len(s) in (7, 8) and str(y) in s:
            rare_count[YEAR_KIND] += 1
        if len(s) in (7, 8):
            for name in candidate_kinds(s, r.get("shnat_yitzur")):
                cand[name] += 1
        brand = brand_of(r.get("tozeret_nm"))
        for n in nums:
            cars[int(n)] += 1
            num_brand[int(n)][brand] += 1
        # `cars` keeps the old rule, for app versions before build 8.
        small = {int(n) for n in nums if int(n) < 100}
        if len(s) == 8:
            eight[0] += 1
        for text in {5: [s[:2]], 7: [s[:2], s[5:]], 8: [s[3:5]]}.get(len(s), []):
            pair = int(text)
            if pair not in small:
                small.add(pair)
                num_brand[pair][brand] += 1
        for n in small:
            early[n] += 1

    def count_colour(r):
        colour = (r.get("tzeva_rechev") or "").strip()
        coloured[0] += 1
        if "צהוב" in colour:
            yellow[0] += 1

    # Main table: numbers and most of the facts.
    m = dict(brand=collections.Counter(), model=collections.Counter(), color=collections.Counter(),
             country=collections.Counter(), month=collections.Counter(), own=collections.Counter(),
             year=collections.Counter(), year_fuel=collections.defaultdict(collections.Counter),
             end_brand=collections.defaultdict(collections.Counter), makes=set(), models=set())

    def main_row(r):
        count_number(r)
        count_colour(r)
        rare_cars.add(r.get("tozeret_nm"), r.get("kinuy_mishari"))
        make = (r.get("tozeret_nm") or "?").strip()
        brand = brand_of(make)
        m["brand"][brand] += 1
        m["makes"].add(make)
        m["models"].add(make + "|" + (r.get("kinuy_mishari") or ""))
        m["model"][(brand, (r.get("kinuy_mishari") or "").strip())] += 1
        m["color"][(r.get("tzeva_rechev") or "?").strip()] += 1
        m["country"][country_of(make)] += 1
        m["own"][r.get("baalut") or "?"] += 1
        month = (r.get("moed_aliya_lakvish") or "").split("-")
        if len(month) == 2 and month[1]:
            m["month"][int(month[1])] += 1
        y = r.get("shnat_yitzur") or 0
        m["year"][y] += 1
        m["year_fuel"][y][r.get("sug_delek_nm") or "?"] += 1
        s = str(r.get("mispar_rechev") or "")
        if len(s) == 8:
            m["end_brand"][s[6:8]][brand] += 1

    total_main = scan(MAIN, "mispar_rechev,tozeret_nm,kinuy_mishari,shnat_yitzur,tzeva_rechev,sug_delek_nm,baalut,moed_aliya_lakvish", main_row)

    public = dict(type=collections.Counter(), brand=collections.Counter())

    def public_row(r):
        count_number(r)
        count_colour(r)
        rare_cars.add(r.get("tozeret_nm"), (r.get("kinuy_mishari") or "").strip() or r.get("degem_nm"), r.get("sug_rechev_nm") or "")
        public["type"][r.get("sug_rechev_nm") or "?"] += 1
        public["brand"][brand_of(r.get("tozeret_nm"))] += 1

    scan(PUBLIC, "mispar_rechev,tozeret_nm,sug_rechev_nm,kinuy_mishari,degem_nm,tzeva_rechev", public_row)

    oldest = [9999, "?"]
    # "רכב ותיק": vehicles made 30 or more years ago, in the tables that give a year.
    old_cut = datetime.date.today().year - VETERAN_AGE
    old_cars = [0]
    other_years = collections.Counter()

    def count_old(r):
        y = r.get("shnat_yitzur") or 0
        other_years[y] += 1
        if 1880 < y <= old_cut:
            old_cars[0] += 1

    def import_row(r):
        count_number(r)
        rare_cars.add(r.get("tozeret_nm"), r.get("degem_nm"), r.get("sug_rechev_nm") or "")
        count_old(r)
        y = r.get("shnat_yitzur") or 9999
        if 1880 < y < oldest[0]:
            oldest[0], oldest[1] = y, brand_of(r.get("tozeret_nm"))

    scan(IMPORT, "mispar_rechev,tozeret_nm,shnat_yitzur,degem_nm,sug_rechev_nm", import_row)
    def heavy_row(r):
        count_number(r)
        rare_cars.add(r.get("tozeret_nm"), r.get("degem_nm"), r.get("kvutzat_sug_rechev") or "")
        count_old(r)

    scan(HEAVY, "mispar_rechev,tozeret_nm,shnat_yitzur,degem_nm,kvutzat_sug_rechev", heavy_row)

    moto = collections.Counter()
    def moto_row(r):
        count_number(r)  # motorcycle plates count in the game too
        moto[brand_of(r.get("tozeret_nm"))] += 1

    moto_total = scan(MOTO, "mispar_rechev,tozeret_nm", moto_row)

    gone_year = collections.Counter()
    gone_age = collections.Counter()

    def gone_row(r):
        d = r.get("bitul_dt") or ""
        if len(d) >= 4 and d[:4].isdigit():
            by = int(d[:4])
            gone_year[by] += 1
            y = r.get("shnat_yitzur") or 0
            if y:
                gone_age[max(0, by - y)] += 1

    try:
        scan(GONE, "shnat_yitzur,bitul_dt", gone_row)
    except RuntimeError as e:  # only one fact depends on this table
        print(f"skipping deregistered vehicles: {e}", file=sys.stderr)
        gone_year.clear()

    # ---------- build the output ----------
    brands = []
    index = {}
    top_brand = []
    for n in range(1000):
        b = num_brand[n].most_common(1)[0][0] if num_brand[n] else "?"
        if b not in index:
            index[b] = len(brands)
            brands.append({"he": b, "en": BRAND_EN.get(b, b)})
        top_brand.append(index[b])

    def en(b):
        return BRAND_EN.get(b, b)

    def k(n):  # 575,521 -> "575 אלף" / "575,000"
        return f"{round(n / 1000)} אלף", f"{round(n / 1000) * 1000:,}"

    facts = []
    T = total_main

    def fact(he, en_text):
        facts.append({"he": he, "en": en_text})

    # Colours, grouped by their main word.
    groups = collections.Counter()
    for c, v in m["color"].items():
        for word in ("לבן", "כסף", "כסוף", "שחור", "אפור", "כחול", "אדום"):
            if word in c:
                groups["כסף" if word == "כסוף" else word] += v
                break
    white = groups["לבן"] / T
    others = [g for g, _ in groups.most_common() if g != "לבן"][:3]
    names_en = {"כסף": "silver", "שחור": "black", "אפור": "grey", "כחול": "blue", "אדום": "red"}
    fact(f"{round(white * 10)} מכל 10 רכבים בארץ לבנים. אחריהם {others[0]}, {others[1]} ו{others[2]}.",
         f"{round(white * 10)} in 10 cars in Israel are white. {names_en[others[0]].capitalize()}, {names_en[others[1]]} and {names_en[others[2]]} follow.")

    (b1, n1), (b2, _), (b3, _) = m["brand"].most_common(3)
    fact(f"{b1} היא המותג הנפוץ בארץ, עם כ-{k(n1)[0]} רכבים. אחריה {b2} ו{b3}.",
         f"{en(b1)} is Israel's most common brand, with about {k(n1)[1]} cars. {en(b2)} and {en(b3)} follow.")

    (mb, mk), mn = m["model"].most_common(1)[0]
    fact(f"הדגם הנפוץ בארץ הוא {mb} {mk.title()}: {mn:,} רכבים.",
         f"Israel's most common model is the {en(mb)} {mk.title()}: {mn:,} cars.")

    (c1, cn1), (c2, _) = m["country"].most_common(2)
    share = cn1 / T
    fact(f"בערך אחד מכל {round(1 / share)} רכבים בארץ יוצר ב{c1}. {c2} במקום השני.",
         f"About one in {round(1 / share)} cars in Israel was made in {COUNTRY_EN.get(c1, c1)}. {COUNTRY_EN.get(c2, c2)} is second.")

    this_year = datetime.date.today().year
    y2 = this_year - 2
    yf = m["year_fuel"]
    if sum(yf[y2].values()):
        e_share = yf[y2].get("חשמל", 0) / sum(yf[y2].values())
        fact(f"מהרכבים שיוצרו ב-{y2}, בערך אחד מכל {round(1 / e_share)} חשמלי. מאלה שיוצרו ב-2011 יש בארץ רק {yf[2011].get('חשמל', 0)}.",
             f"Of the cars built in {y2}, about one in {round(1 / e_share)} is electric. Of those built in 2011, Israel has just {yf[2011].get('חשמל', 0)}.")
    latest = max(y for y in yf if sum(yf[y].values()) > T * 0.02)
    green = sum(v for f_, v in yf[latest].items() if "חשמל" in f_) / sum(yf[latest].values())
    fact(f"בערך {round(green * 10)} מכל 10 רכבים שיוצרו ב-{latest} הם היברידיים או חשמליים.",
         f"About {round(green * 10)} in 10 cars built in {latest} are hybrid or electric.")

    jan, dec = m["month"].get(1, 0), m["month"].get(12, 1)
    busiest = max(m["month"], key=m["month"].get)
    he_months = ["", "ינואר", "פברואר", "מרץ", "אפריל", "מאי", "יוני", "יולי", "אוגוסט", "ספטמבר", "אוקטובר", "נובמבר", "דצמבר"]
    en_months = ["", "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    quiet = min(m["month"], key=m["month"].get)
    ratio = m["month"][busiest] / m["month"][quiet]
    fact(f"{he_months[busiest]} הוא החודש העמוס ביותר לרכבים חדשים: כמעט פי {round(ratio)} מ{he_months[quiet]}.",
         f"{en_months[busiest]} is the busiest month for new cars: almost {round(ratio)} times {en_months[quiet]}.")

    lease = m["own"].get("ליסינג", 0) / T
    fact(f"כ-{round(lease * 100)}% מהרכבים בארץ הם רכבי ליסינג.", f"About {round(lease * 100)}% of the cars in Israel are leased.")

    full_years = [y for y in gone_year if y < this_year][-5:]
    if full_years:
        per_year = sum(gone_year[y] for y in full_years) / len(full_years)
        age = gone_age.most_common(1)[0][0]
        fact(f"בכל שנה יורדים מהכביש כ-{k(per_year)[0]} רכבים. הגיל הנפוץ ביותר לפרידה: {age}.",
             f"About {k(per_year)[1]} cars leave the road every year. The most common age to go: {age}.")

    series = sorted(e for e in m["end_brand"] if sum(m["end_brand"][e].values()) > 500)
    parts_he = [f"{e} {m['end_brand'][e].most_common(1)[0][0]}" for e in series]
    parts_en = [f"{e} {en(m['end_brand'][e].most_common(1)[0][0])}" for e in series]
    fact("המותג הנפוץ בכל סדרה של הלוחיות החדשות: " + ", ".join(parts_he) + ".",
         "The most common brand in each new-plate series: " + ", ".join(parts_en) + ".")

    best = None
    for h in range(10):
        c = collections.Counter(top_brand[h * 100:(h + 1) * 100])
        i, cnt = c.most_common(1)[0]
        if not best or cnt > best[2]:
            best = (h, i, cnt)
    if best and best[2] >= 70:
        h, i, _ = best
        fact(f"רוב הרכבים שנושאים את המספרים {h}00 עד {h}99 הם {brands[i]['he']}.",
             f"Most cars that carry the numbers {h}00 to {h}99 are made by {brands[i]['en']}.")

    taxis = public["type"].get("מונית", 0)
    buses = sum(v for t_, v in public["type"].items() if "אוטובוס" in t_)
    pb = public["brand"].most_common(1)[0][0]
    fact(f"יש בארץ כ-{k(taxis)[0]} מוניות וכ-{k(buses)[0]} אוטובוסים. המותג הנפוץ ביניהם: {pb}.",
         f"Israel has about {k(taxis)[1]} taxis and {k(buses)[1]} buses. Their most common brand: {en(pb)}.")

    if oldest[0] < 1950:
        fact(f"ברשימת רכבי הייבוא האישי יש {oldest[1]} משנת {oldest[0]}, הוותיק ביותר במאגר.",
             f"The personal-import list includes a {oldest[0]} {en(oldest[1])}, the oldest car in the registry.")

    mb1 = moto.most_common(1)[0][0]
    fact(f"יש בארץ כ-{k(moto_total)[0]} אופנועים, והמותג הנפוץ שבהם הוא {mb1}.",
         f"Israel has about {k(moto_total)[1]} motorcycles, and the most common brand is {en(mb1)}.")

    fact(f"במאגר יש {len(m['makes'])} יצרנים ומפעלים ויותר מ-{len(m['models']) // 1000 * 1000:,} דגמים.",
         f"The registry lists {len(m['makes'])} makers and factories and over {len(m['models']) // 1000 * 1000:,} models.")

    rare = []
    for name, c in zip(RARE_NAMES, rare_count):
        if c:
            one_in = round(counted[0] / c)
            rare.append({"he": name, "count": c, "oneIn": one_in, "points": nice_points(one_in)})
    for y, c in m["year"].items():  # the main table's years were counted with its facts
        if y and 1880 < y <= old_cut:
            old_cars[0] += c
    all_years = m["year"] + other_years
    this = datetime.date.today().year
    for age in (25, 30, 35, 40, 45, 50):
        c = sum(v for y, v in all_years.items() if y and 1880 < y <= this - age)
        print(f"vehicles {age}+ years old: {c} (1 in {round(counted[0] / max(c, 1))})", file=sys.stderr)
    if old_cars[0]:
        one_in = round(counted[0] / old_cars[0])
        rare.append({"he": "רכב ותיק", "count": old_cars[0], "oneIn": one_in, "points": nice_points(one_in)})
    few = rare_cars.result()
    for name, c in (("רכב נדיר", few["rare"]), ("רכב נדיר מאוד", few["veryRare"])):
        if c:
            one_in = round(counted[0] / c)
            rare.append({"he": name, "count": c, "oneIn": one_in, "points": nice_points(one_in)})
    by = dict(zip(RARE_NAMES, rare_count))
    fact(f"רק {by['רצף מלא']} רכבים בארץ נושאים רצף מלא, כמו 12-345-67.",
         f"Only {by['רצף מלא']} cars in Israel carry a full straight, like 12-345-67.")
    fact(f"בכל הארץ יש רק {by['כל הספרות זהות']} רכבים שכל הספרות בלוחית שלהם זהות.",
         f"In all of Israel only {by['כל הספרות זהות']} cars have a plate with every digit the same.")

    share8 = round(100 * eight[0] / counted[0])
    fact(f"{share8}% מכלי הרכב בארץ נושאים לוחית של 8 ספרות.", f"{share8}% of the vehicles in Israel have an 8-digit plate.")
    if yellow[0]:
        fact(f"יש בארץ רק {yellow[0]:,} מכוניות צהובות: אחת מכל {round(coloured[0] / yellow[0])}.",
             f"Israel has only {yellow[0]:,} yellow cars: one in {round(coloured[0] / yellow[0])}.")

    now = early + cars[100:]
    hard = min(range(1000), key=lambda n: now[n])
    easy = max(range(1000), key=lambda n: now[n])
    fact(f"המספר הכי קשה לציד הוא {hard:03d}: רק {now[hard]:,} רכבים נושאים אותו. הכי קל הוא {easy:03d}, עם {now[easy]:,}.",
         f"The hardest number to hunt is {hard:03d}: only {now[hard]:,} cars carry it. The easiest is {easy:03d}, with {now[easy]:,}.")

    out = {
        "version": datetime.date.today().isoformat(),
        "total": counted[0],
        "cars": cars,
        "early": early,
        "brands": brands,
        "topBrand": top_brand,
        "facts": facts,
        "rare": rare,
        "rareCars": {"groups": few["groups"], "cars": few["cars"]},
    }
    assert len(cars) == 1000 and counted[0] > int(os.environ.get("MIN_VEHICLES", "4000000")), "scan looks incomplete"
    os.makedirs(os.path.dirname(out_path) or ".", exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
    if os.environ.get("PLATES_OUT"):
        print(plates.write(os.environ["PLATES_OUT"]), file=sys.stderr)
    rest = sorted(cars[100:])
    for name, c in sorted(cand.items(), key=lambda x: -x[1]):
        print(f"what-if kind: {name} | {c} | 1 in {round(counted[0] / max(c, 1))}", file=sys.stderr)
    print(f"wrote {out_path}: {counted[0]:,} vehicles, {len(facts)} facts", file=sys.stderr)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "data/stats.json")
