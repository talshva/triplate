"""Rare cars: makes and models with few vehicles in Israel.

The registry's model names are typed by hand: "MINI COOPER" appears once, "CARAVLLE" once, and every
trim has a name of its own. Counting them as they are would call ordinary cars "the only one in
Israel". So this list only says which entries belong together; how many there are, and therefore
whether a car is rare at all, is always counted in the registry. A group that grows past RARE_MAX
drops out by itself, and one that shrinks comes in.

Personal imports often carry a factory code and no name ("2Z21" is a BMW i8). The codes here are those
the registry itself writes beside the name in other entries, so those cars are counted too.
"""
import collections
import re

RARE_MAX = 500      # this many in Israel, or fewer: a rare car
VERY_RARE_MAX = 50  # a very rare car

# (Hebrew, English, [(make starts with, model pattern or None for every model), ...])
GROUPS = [
    # Makes
    ("פרארי", "Ferrari", [("פרארי", None)]),
    ("למבורגיני", "Lamborghini", [("למבורגיני", None)]),
    ("בנטלי", "Bentley", [("בנטלי", None)]),
    ("רולס רויס", "Rolls-Royce", [("רולס", None)]),
    ("אסטון מרטין", "Aston Martin", [("אסטון", None)]),
    ("מקלארן", "McLaren", [("מקלארן", None)]),
    ("מזראטי", "Maserati", [("מזארטי", None), ("קרייזלר מזארטי", None)]),
    ("לוטוס", "Lotus", [("לוטוס", None)]),
    ("מורגן", "Morgan", [("מורגן", None)]),
    ("קייטרהאם", "Caterham", [("קטרהאם", None), ("קאטרהם", None)]),
    ("דונקרוורט", "Donkervoort", [("דונקוורט", None)]),
    ("אלפין", "Alpine", [("אלפין", None)]),
    ("האמר", "Hummer", [("האמר", None), ("", r"\bHUMMER\b")]),
    ("אינאוס", "Ineos", [("אינאוס", None)]),
    ("לינקולן", "Lincoln", [("לינקולן", None), ("פורד", r"LINCOLN|NAVIGATOR|\bMK[CSTXZ]\b")]),
    ("פונטיאק", "Pontiac", [("פונטיאק", None)]),
    ("אולדסמוביל", "Oldsmobile", [("אולדסמוביל", None)]),
    ("פלימות'", "Plymouth", [("פלימוט", None)]),
    ("דלוריאן", "DeLorean", [("דלוריאן", None)]),
    ("סטודבייקר", "Studebaker", [("סטודבייקר", None)]),
    ("פקארד", "Packard", [("פאקארד", None), ("פקרד", None)]),
    ("הדסון", "Hudson", [("הדסון", None)]),
    ("דה סוטו", "DeSoto", [("דה סוטו", None)]),
    ("אדסל", "Edsel", [("אדסל", None)]),
    ("רמבלר", "Rambler", [("רמבלר", None)]),
    ("קייזר", "Kaiser", [("קייזר", None)]),
    ("ויליס", "Willys", [("וויליס", None)]),
    ("סאאב", "Saab", [("סאאב", None)]),
    ("לנצ'יה", "Lancia", [("לנציה", None), ("לנצ'יה", None)]),
    ("אוטוביאנקי", "Autobianchi", [("אוטוביאנקי", None)]),
    ("אינוצ'נטי", "Innocenti", [("אינוצ'נטי", None)]),
    ("סימקה", "Simca", [("סימקה", None)]),
    ("טלבו", "Talbot", [("טלבוט", None)]),
    ("NSU", "NSU", [("אן.אס.יו", None)]),
    ("טריומף", "Triumph", [("טריאומף", None), ("טריומף", None)]),
    ("אוסטין", "Austin", [("אוסטין", None)]),
    ("מוריס", "Morris", [("מוריס", None)]),
    ("הילמן", "Hillman", [("הילמן", None)]),
    ("סאנבים", "Sunbeam", [("סאנבים", None)]),
    ("ווקסהול", "Vauxhall", [("ווקסהול", None)]),
    ("רליאנט", "Reliant", [("רליאנט", None)]),
    ("ג'נסן", "Jensen", [("ג'נסן", None)]),
    ("וולגה", "Volga", [("וולגה", None), ("גאז", None)]),
    ("לאדה", "Lada", [("ואז", None)]),
    ("אקסקליבר", "Excalibur", [("אקסקליבר", None)]),
    ("אקורה", "Acura", [("אקורה", None), ("הונדה", r"\bACURA\b")]),
    ("אינפיניטי", "Infiniti", [("אינפיניטי", None), ("ניסאן", r"INFINIT|אינפיניטי")]),
    ("דייהו", "Daewoo", [("דייהו", None)]),
    ("סוסיתא וכרמל", "Sussita and Carmel", [("אוטוקרס", None), ("רום כרמל", None)]),
    ("קארמה", "Karma", [("קארמה", None)]),
    ("פולסטאר", "Polestar", [("פולסטאר", None)]),
    ("נטע", "Neta", [("נטע", None)]),
    ("ניאו", "Nio", [("ניאו", None)]),
    ("אוואטר", "Avatr", [("אוואטר", None)]),
    ("ארקפוקס", "Arcfox", [("ארקפוקס", None)]),
    ("אקסלנטיקס", "Exlantix", [("אקסלנטיקס", None)]),
    ("אייקאר", "iCar", [("אייקאר", None)]),
    ("גרייט וול", "Great Wall", [("גרייט וול", None)]),
    ("רוקס", "Rox", [("באו", r"\bROX\b")]),
    ("מונית לונדונית", "London taxi", [("אל אי וי סי", None), ("אל.טי.איי", None)]),
    # Models
    ("ניסאן GT-R", "Nissan GT-R", [("ניסאן", r"\bGT-?\s?R\b|\bR35\b|SKYLINE|סקייליין")]),
    ("ניסאן Z", "Nissan Z", [("ניסאן", r"\b3[057]0\s?-?Z|\bZ\b|\b2[4-8]0\s?Z|AZ3[46]|\bAZ4E|\bZ4EH")]),
    ("טויוטה סופרה", "Toyota Supra", [("טויוטה", r"SUPRA|סופרה|JZA80|\bDB[0-9][0-9C]\b")]),
    ("טויוטה GT86", "Toyota GT86", [("טויוטה", r"\bGT\s?-?86\b|\bGR\s?-?86\b|\b86\b")]),
    ("טויוטה MR2", "Toyota MR2", [("טויוטה", r"\bMR\s?-?2\b|\bSW2[01]|\bAW11")]),
    ("טויוטה FJ קרוזר", "Toyota FJ Cruiser", [("טויוטה", r"\bFJ\b|FJ CRU|GSJ1[05]")]),
    ("טויוטה סקויה", "Toyota Sequoia", [("טויוטה", r"SEQU|סקויה|[UV]SK65")]),
    ("טויוטה קראון", "Toyota Crown", [("טויוטה", r"CROWN|קראון")]),
    ("הונדה S2000", "Honda S2000", [("הונדה", r"\bS\s?-?2000\b|\bAP1")]),
    ("הונדה NSX", "Honda NSX", [("הונדה", r"\bNSX\b"), ("אקורה", r"\bNSX\b")]),
    ("הונדה פרלוד", "Honda Prelude", [("הונדה", r"PRELUDE|פרלוד|\bBB2\b")]),
    ("הונדה סיוויק טייפ R", "Honda Civic Type R", [("הונדה", r"TYPE\s?-?R\b|\bTYPE\b")]),
    ("מאזדה MX-5", "Mazda MX-5", [("מ", r"\bMX\s?-?5\b|MIATA|מיאטה")]),
    ("סובארו WRX", "Subaru WRX", [("סובארו", r"\bWRX\b|\bSTI\b")]),
    ("מיצובישי אבולושן", "Mitsubishi Evolution", [("מיצובישי", r"\bEVO\b|EVOLUTION|אבולושן")]),
    ("קיה סטינגר", "Kia Stinger", [("קיה", r"STINGER")]),
    ("שברולט קורבט", "Chevrolet Corvette", [("שברולט", r"CORVET|קורבט|STINGRAY"), ("ג'י.אמ", r"CORVET|קורבט"), ("גי.אמ", r"CORVET|קורבט")]),
    ("שברולט קמארו", "Chevrolet Camaro", [("שברולט", r"CAMARO|קמארו|קאמרו|\bF[A-K][1-3][A-Z]{1,2}\d*\b"), ("ג'י.אמ", r"CAMARO|קמארו")]),
    ("דודג' צ'לנג'ר", "Dodge Challenger", [("דודג", r"CHALL?EN|צ'לנג'ר|\bC?DZ[A-Z]{2}\b"), ("קרייזלר", r"CHALL?EN|צ'לנג'ר|\bC?DZ[A-Z]{2}\b")]),
    ("דודג' צ'ארג'ר", "Dodge Charger", [("דודג", r"CHARGER|צ'ארג'ר|\bC?DX[A-Z]{2}\b"), ("קרייזלר", r"CHARGER|צ'ארג'ר|\bC?DX[A-Z]{2}\b")]),
    ("אאודי R8", "Audi R8", [("א", r"\bR8\b|\b42[39]0\d")]),
    ("אאודי RS5", "Audi RS5", [("א", r"\bRS\s?-?5\b")]),
    ("אאודי RS6", "Audi RS6", [("א", r"\bRS\s?-?6\b")]),
    ("אאודי RS7", "Audi RS7", [("א", r"\bRS\s?-?7\b")]),
    ("אאודי TT RS", "Audi TT RS", [("א", r"\bTT\s?-?RS\b")]),
    ("ב.מ.וו i8", "BMW i8", [("ב מ וו", r"\bI\s?-?8\b|(?<![.\d])8I\b|\b2Z[24]1\b")]),
    ("ב.מ.וו i3", "BMW i3", [("ב מ וו", r"\bI\s?-?3\s?S?\b|\b(1Z|7Z|8P|XP|8D)[246]1\b")]),
    ("ב.מ.וו Z3", "BMW Z3", [("ב מ וו", r"\bZ\s?-?3\b|\bS?C[HJKN]\d{1,2}\b")]),
    ("ב.מ.וו M5", "BMW M5", [("ב מ וו", r"\bM5\b|\bFV9|\bNB9[13]")]),
    ("ב.מ.וו M6", "BMW M6", [("ב מ וו", r"\bM6\b|\bEH93|\bLZ9")]),
    ("ב.מ.וו M8", "BMW M8", [("ב מ וו", r"\bM8\b")]),
    ("ב.מ.וו XM", "BMW XM", [("ב מ וו", r"\bXM\b")]),
    ("מרצדס SLS", "Mercedes SLS", [("מרצדס", r"\bSLS|\b197\.[34]77")]),
    ("מרצדס AMG GT", "Mercedes-AMG GT", [("מרצדס", r"\bGT\s?-?(43|50|53|55|63|S|C|R)?S?\b|\bGTS\b")]),
    ("מרצדס מייבאך", "Mercedes-Maybach", [("מרצדס", r"MAYBACH|מייבאך")]),
    ("יגואר XK", "Jaguar XK", [("יגואר", r"\bXK(?!E)|\bXKEE")]),
    ("יגואר F-Type", "Jaguar F-Type", [("יגואר", r"F\s?-?TYPE")]),
    ("יגואר E-Type", "Jaguar E-Type", [("יגואר", r"\bE\s?-?TYPE|1[SR]-?E-?TYPE|P2R-ETYPE|XKE")]),
    ("אלפא רומיאו 4C", "Alfa Romeo 4C", [("אלפא", r"\b4C\b")]),
    ("פורשה קאררה GT", "Porsche Carrera GT", [("פורשה", r"CARRERA GT\b")]),
    ("פולקסווגן EOS", "Volkswagen Eos", [("פולקסווגן", r"\bEOS\b")]),
    ("פולקסווגן ID. Buzz", "Volkswagen ID. Buzz", [("פולקסווגן", r"BUZZ")]),
    ("טסלה סייברטראק", "Tesla Cybertruck", [("טסלה", r"CYBER|סייבר")]),
    ("טסלה רודסטר", "Tesla Roadster", [("טסלה", r"ROADSTER|רודסטר")]),
    ("ג'יפ גלדיאטור", "Jeep Gladiator", [("ג'יפ", r"GLADIATOR|\bJTA?B?E?G\b"), ("קרייזלר", r"GLADIATOR|\bJTA?B?E?G\b")]),
    ("פורד ת'נדרבירד", "Ford Thunderbird", [("פורד", r"THUNDE?R? ?B|ת'?נדרבירד|טנדרבירד")]),
]
_COMPILED = [(he, en, [(m, re.compile(p) if p else None) for m, p in rules]) for he, en, rules in GROUPS]


def is_car(kind):
    """Cars only: no motorcycles, trailers, tractors, trucks or buses."""
    return kind is None or kind.startswith(("פרטי", "מרכב אחוד", "רכב סיור", "מונית", "מסחרי", "רכב שטח"))


def groups_of(make, model):
    name = model.upper()
    return [i for i, (_, _, rules) in enumerate(_COMPILED)
            if any(make.startswith(m) and (p is None or p.search(name)) for m, p in rules)]


class RareCars:
    def __init__(self):
        self.names = collections.Counter()

    def add(self, make, model, kind=None):
        """The same words the app gets from the registry for this car."""
        if is_car(kind):
            self.names[((make or "").strip(), (model or "").strip())] += 1

    def result(self):
        """{"groups": [{he, en, count}], "cars": {"make|model": group}, "rare": n, "veryRare": n}; rare counts the very rare too."""
        found = {k: groups_of(*k) for k in self.names}
        count = collections.Counter()
        for k, gs in found.items():
            for g in gs:
                count[g] += self.names[k]
        keep = [i for i in range(len(GROUPS)) if 0 < count[i] <= RARE_MAX]
        place = {g: n for n, g in enumerate(keep)}
        cars, rare, very = {}, 0, 0
        for k, gs in found.items():
            gs = [g for g in gs if g in place]
            if gs:
                g = min(gs, key=lambda x: count[x])  # a rare model of a rare make: the rarer
                cars["|".join(k)] = place[g]
                rare += self.names[k]
                very += self.names[k] if count[g] <= VERY_RARE_MAX else 0
        return {"groups": [{"he": GROUPS[g][0], "en": GROUPS[g][1], "count": count[g]} for g in keep],
                "cars": dict(sorted(cars.items())), "rare": rare, "veryRare": very}
