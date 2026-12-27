import Foundation

/// One confirmed reading of a plate. Nothing here is stored outside the running app.
struct PlateRead: Identifiable, Equatable {
    let id = UUID()
    let digits: String
    let date = Date()

    /// Old plates are 7 digits (12-345-67), new ones 8 (123-45-678), collector plates 6 (750-834).
    var groups: [String] {
        let sizes = digits.count == 5 ? [2, 3] : digits.count == 6 ? [3, 3] : digits.count == 7 ? [2, 3, 2] : [3, 2, 3]
        var out: [String] = []
        var rest = Substring(digits)
        for n in sizes {
            out.append(String(rest.prefix(n)))
            rest = rest.dropFirst(n)
        }
        return out
    }

    /// Which groups count for the 000 to 999 hunt:
    /// the middle three of an old plate, the first and last three of a new one or a collector plate.
    var countingFlags: [Bool] {
        switch digits.count {
        case 5: return [false, true]        // historic plate 12-345: the three
        case 6: return [true, true]         // collector plate 750-834: either three
        case 7: return [false, true, false] // old plate: the middle three
        default: return [true, false, true] // new plate: first or last three
        }
    }

    var countingNumbers: [String] {
        zip(groups, countingFlags).filter { $0.1 }.map { $0.0 }
    }

    /// The easy start: up to 099 a pair between the dashes counts too, so 15-482-37 and 123-15-801 are also 015.
    var pairNumbers: [String] { groups.filter { $0.count == 2 }.map { "0" + $0 } }

    /// Everything this plate can count for.
    var allNumbers: [String] { countingNumbers + pairNumbers }

    /// The groups that carry this number.
    func flags(for number: String) -> [Bool] {
        zip(groups, countingFlags).map { ($1 && $0 == number) || ($0.count == 2 && "0" + $0 == number) }
    }

    /// The counting numbers for display, kept left to right ("123 / 434") even inside Hebrew text.
    var shownNumbers: String { shown(countingNumbers) }
    /// With the pairs, while they matter, in the order of the plate.
    var shownAllNumbers: String {
        shown(zip(groups, countingFlags).compactMap { $1 ? $0 : ($0.count == 2 ? "0" + $0 : nil) })
    }
    /// The whole plate, "16-002-06".
    var shownPlate: String { "\u{2066}" + groups.joined(separator: "-") + "\u{2069}" }
    private func shown(_ numbers: [String]) -> String {
        "\u{2066}" + numbers.joined(separator: " / ") + "\u{2069}"
    }

    var rarity: Rarity? { PlateLogic.rarity(of: digits) }
}

struct Rarity: Equatable {
    /// The table's rarity weight (about one point per 10 vehicles). Used to rank kinds and to
    /// decide which earn a card; the points a player gets come from `award(first:)`.
    let points: Int
    var oneIn: Int = 0
    let he: String
    let en: String
    /// Rare enough to earn its own card in the album and a celebration. Veteran cars always are:
    /// they're common in the registry (1 in ~150) but special to spot, so they get a card anyway.
    var collectible: Bool { points >= 20 || he == "רכב ותיק" }

    /// Points for spotting it, in round tiers (like a new Pokédex entry): the first plate of a
    /// kind pays the full tier, a repeat pays a tenth. No single plate beats five hard finds.
    func award(first: Bool) -> Int {
        let tier: Int
        if he == "רכב ותיק" { tier = 50 }
        else if oneIn >= 100_000 { tier = 1_000 }
        else if oneIn >= 10_000 { tier = 500 }
        else if oneIn >= 1_000 { tier = 200 }
        else if oneIn >= 200 { tier = 50 }
        else { tier = 0 }
        return first ? tier : tier / 10
    }
}

/// One row of the rare-plate table.
struct RareKind {
    var points: Int
    let he: String
    let en: String
    let heRule: String
    let enRule: String
    /// An example plate, digits only.
    let example: String
    /// About one vehicle in this many has the pattern.
    var oneIn: Int
    /// Vehicles in Israel with the pattern.
    var count: Int
    /// Points for the first plate of this kind (a repeat pays a tenth).
    var award: Int { Rarity(points: points, oneIn: oneIn, he: he, en: en).award(first: true) }
}

enum PlateLogic {
    /// Letters the text reader commonly produces in place of digits.
    private static let lookalikes: [Character: Character] = [
        "O": "0", "o": "0", "D": "0", "Q": "0",
        "I": "1", "l": "1", "|": "1",
        "Z": "2", "S": "5", "B": "8"
    ]

    /// Turns recognised text into plate digits, or nil when it does not look like a plate.
    static func digits(from raw: String) -> String? {
        // The blue band on the left of the plate reads "IL".
        var text = raw.replacingOccurrences(of: "IL", with: " ")
        // Collector plates carry the words "רכב אספנות" next to the digits. Drop whole words
        // with no digit in them (unless they're a short run of digit look-alikes, like "OO").
        text = text.split(separator: " ").filter { word in
            if word.contains(where: { $0.isASCII && $0.isNumber }) { return true }
            let lettersOnly = word.filter { $0.isLetter }
            return lettersOnly.isEmpty || (word.count <= 3 && word.allSatisfy { lookalikes[$0] != nil || !$0.isLetter })
        }.joined(separator: " ")
        var out = ""
        var swapped = 0
        for ch in text {
            if ch.isASCII, ch.isNumber {
                out.append(ch)
            } else if let d = lookalikes[ch] {
                out.append(d)
                swapped += 1
            } else if ch.isLetter {
                return nil
            }
        }
        guard (5...8).contains(out.count), swapped <= 1 else { return nil }
        // When the text shows its groups (66:251-13, 721-19 302), they must match a real layout:
        // 2-3-2 for old plates, 3-2-3 for new ones, 3-3 for collector plates.
        // "750:62•83" is a new plate missing a digit.
        var groups: [Int] = []
        var run = 0
        for ch in text {
            if (ch.isASCII && ch.isNumber) || lookalikes[ch] != nil { run += 1 }
            else if run > 0 { groups.append(run); run = 0 }
        }
        if run > 0 { groups.append(run) }
        if out.count == 5 {
            // Five digits only as a historic plate's 2-3 (12-345).
            guard groups == [2, 3] else { return nil }
        }
        if out.count == 6 {
            // Six digits only as a collector plate's 3-3 (750-834); never a guess.
            guard groups == [3, 3] else { return nil }
        }
        if groups.count == 3 {
            guard groups == [2, 3, 2] || groups == [3, 2, 3] else { return nil }
        }
        if out.count == 8 {
            // New plates start with an importer code (never 0) and end in series 01 to 05.
            let digits = Array(out)
            guard digits[0] != "0", digits[6] == "0", ("1"..."5").contains(digits[7]) else { return nil }
        }
        return out
    }

    /// Best first. A plate scores only its best match. Odds come from counting every vehicle
    /// in the registry (Dec 2026, 4.72 million). Points: about 1 for every 10 cars a player
    /// would have to see, capped at 250,000 so a full lap stays the top prize.
    /// Counted from the whole registry in December 2026 (every vehicle, every kind it matches).
    /// The nightly statistics download replaces points, odds and counts; see `kinds`.
    static let builtInKinds: [RareKind] = [
        RareKind(points: 240_000, he: "רצף מלא", en: "Full straight",
                 heRule: "כל הספרות עולות או יורדות באחת", enRule: "Every digit goes up or down by one",
                 example: "1234567", oneIn: 2_359_485, count: 2),
        RareKind(points: 160_000, he: "פאי", en: "Pi",
                 heRule: "π = 3.14159… והספרות 314159 מופיעות בלוחית", enRule: "π = 3.14159… and the digits 314159 appear on the plate",
                 example: "31415901", oneIn: 1_572_990, count: 3),
        RareKind(points: 120_000, he: "כל הספרות זהות", en: "All the same",
                 heRule: "אותה ספרה בכל הלוחית", enRule: "The same digit everywhere",
                 example: "7777777", oneIn: 1_179_742, count: 4),
        RareKind(points: 31_000, he: "סולם", en: "Ladder",
                 heRule: "כל ספרה גדולה מהקודמת (או כולן קטנות), גם בקפיצות", enRule: "Every digit is higher than the one before (or all lower), even with gaps",
                 example: "1346789", oneIn: 314_598, count: 15),
        RareKind(points: 43_000, he: "תאומים דו-ספרתיים", en: "Two-digit twins",
                 heRule: "לוחית חדשה עם שתי ספרות בלבד, ו-3 הראשונות זהות ל-3 האחרונות", enRule: "A new plate with only two digits, and the first 3 match the last 3",
                 example: "30303303", oneIn: 428_997, count: 11),
        RareKind(points: 21_000, he: "זיגזג מלא", en: "Full zigzag",
                 heRule: "שתי ספרות מתחלפות לכל האורך", enRule: "Two digits take turns all the way",
                 example: "3535353", oneIn: 205_173, count: 23),
        RareKind(points: 5_400, he: "רצף של 6", en: "Straight of 6",
                 heRule: "6 ספרות צמודות שעולות או יורדות באחת", enRule: "6 digits in a row going up or down by one",
                 example: "8123456", oneIn: 53_625, count: 88),
        RareKind(points: 4_500, he: "6 זהות", en: "6 of a kind",
                 heRule: "6 ספרות זהות צמודות", enRule: "6 identical digits side by side",
                 example: "4000000", oneIn: 44_943, count: 105),
        RareKind(points: 2_600, he: "פלינדרום דו-ספרתי", en: "Two-digit palindrome",
                 heRule: "רק שתי ספרות, והלוחית נקראת אותו דבר משני הכיוונים", enRule: "Only two digits, and the plate reads the same both ways",
                 example: "6222226", oneIn: 26_072, count: 181),
        RareKind(points: 1_900, he: "קבוצות אחידות", en: "Solid groups",
                 heRule: "כל קבוצה בלוחית בנויה מספרה אחת, כמו 55-777-66", enRule: "Every group of the plate is one repeated digit, like 55-777-66",
                 example: "5577766", oneIn: 19_261, count: 245),
        RareKind(points: 640, he: "קפיצות של 2", en: "Jumps of 2",
                 heRule: "5 ספרות צמודות בקפיצות של 2", enRule: "5 digits in a row going up or down by two",
                 example: "1357924", oneIn: 6_386, count: 739),
        RareKind(points: 310, he: "רק שתי ספרות", en: "Only two digits",
                 heRule: "כל הלוחית בנויה משתי ספרות בלבד", enRule: "The whole plate uses just two digits",
                 example: "5585558", oneIn: 3_058, count: 1_543),
        RareKind(points: 360, he: "שתי שלישיות", en: "Two trios",
                 heRule: "שתי שלישיות של ספרות זהות, כמו 222 ו-777", enRule: "Two runs of three identical digits, like 222 and 777",
                 example: "2225777", oneIn: 3_644, count: 1_295),
        RareKind(points: 330, he: "5 זהות", en: "5 of a kind",
                 heRule: "5 ספרות זהות צמודות", enRule: "5 identical digits side by side",
                 example: "1888882", oneIn: 3_347, count: 1_410),
        RareKind(points: 290, he: "רצף של 5", en: "Straight of 5",
                 heRule: "5 ספרות צמודות שעולות או יורדות באחת", enRule: "5 digits in a row going up or down by one",
                 example: "9345671", oneIn: 2_906, count: 1_624),
        RareKind(points: 190, he: "פלינדרום", en: "Palindrome",
                 heRule: "נקראת אותו דבר משני הכיוונים", enRule: "Reads the same both ways",
                 example: "1234321", oneIn: 1_934, count: 2_440),
        RareKind(points: 180, he: "תאומים", en: "Twins",
                 heRule: "בלוחית חדשה: 3 הראשונות זהות ל-3 האחרונות", enRule: "New plate: the first 3 match the last 3",
                 example: "40145401", oneIn: 1_810, count: 2_607),
        RareKind(points: 73, he: "פול האוס", en: "Full house",
                 heRule: "זוג ושלישייה בקבוצות הלוחית, כמו 22-333", enRule: "A pair and a triple in the plate's own groups, like 22-333",
                 example: "2233314", oneIn: 732, count: 6_450),
        RareKind(points: 32, he: "זיגזג", en: "Zigzag",
                 heRule: "5 ספרות צמודות לפחות ששתיים מהן מתחלפות", enRule: "At least 5 digits in a row with two taking turns",
                 example: "4040491", oneIn: 322, count: 14_665),
        RareKind(points: 26, he: "4 זהות", en: "4 of a kind",
                 heRule: "4 ספרות זהות צמודות", enRule: "4 identical digits side by side",
                 example: "2666619", oneIn: 259, count: 18_227),
        RareKind(points: 21, he: "זוגות בקצוות", en: "Pairs at the ends",
                 heRule: "שתי קבוצות של זוג ספרות זהות, כמו 55-328-66", enRule: "Two groups that are each a pair, like 55-328-66",
                 example: "5532866", oneIn: 205, count: 23_006),
        RareKind(points: 3, he: "3 זהות", en: "3 of a kind",
                 heRule: "3 ספרות זהות צמודות", enRule: "3 identical digits side by side",
                 example: "5022271", oneIn: 21, count: 220_400),
        RareKind(points: 3, he: "שני זוגות", en: "Two pairs",
                 heRule: "שני זוגות צמודים", enRule: "Two pairs side by side",
                 example: "4115560", oneIn: 29, count: 165_081),
        RareKind(points: 3, he: "כולן שונות", en: "All different",
                 heRule: "אין שתי ספרות זהות בלוחית", enRule: "No digit appears twice",
                 example: "1938475", oneIn: 27, count: 175_870),
        RareKind(points: 190, he: "דז׳ה וו", en: "Déjà vu",
                 heRule: "אותו זוג ספרות מופיע 3 פעמים, כמו 34-534-34", enRule: "The same pair of digits three times, like 34-534-34",
                 example: "3453434", oneIn: 1_857, count: 2_648),
        RareKind(points: 17_000, he: "דז׳ה וו כפול", en: "Double déjà vu",
                 heRule: "אותו גוש שלוש פעמים, כמו 501-01-501", enRule: "The same block three times, like 501-01-501",
                 example: "50101501", oneIn: 169_607, count: 29),
        RareKind(points: 140, he: "חיבור", en: "Addition",
                 heRule: "החלק הראשון ועוד האמצעי שווה לאחרון, כמו 23-014-37", enRule: "The first group plus the middle equals the last, like 23-014-37",
                 example: "2301437", oneIn: 1_351, count: 3_641),
        RareKind(points: 120, he: "חיסור", en: "Subtraction",
                 heRule: "החלק הראשון פחות האמצעי שווה לאחרון, כמו 85-032-53", enRule: "The first group minus the middle equals the last, like 85-032-53",
                 example: "8503253", oneIn: 1_222, count: 4_024),
        RareKind(points: 11000, he: "כפל", en: "Multiplication",
                 heRule: "החלק הראשון כפול האמצעי שווה לאחרון, כמו 12-004-48", enRule: "The first group times the middle equals the last, like 12-004-48",
                 example: "1200448", oneIn: 109_302, count: 45),
        RareKind(points: 2000, he: "חילוק", en: "Division",
                 heRule: "החלק הראשון חלקי האמצעי שווה לאחרון, כמו 840-20-042", enRule: "The first group divided by the middle equals the last, like 840-20-042",
                 example: "84020042", oneIn: 19_596, count: 251),
        RareKind(points: 82000, he: "פיבונאצ'י", en: "Fibonacci",
                 heRule: "הספרות 112358 מופיעות בלוחית, כמו סדרת פיבונאצ'י", enRule: "The digits 112358 appear, like the Fibonacci sequence",
                 example: "11235801", oneIn: 819_766, count: 6),
        RareKind(points: 5700, he: "יחס הזהב", en: "Golden ratio",
                 heRule: "φ = 1.61803… והספרות 161803 מופיעות בלוחית", enRule: "φ = 1.61803… and the digits 161803 appear",
                 example: "1618035", oneIn: 57_193, count: 86),
        RareKind(points: 120000, he: "המספר e", en: "The number e",
                 heRule: "e = 2.71828… והספרות 271828 מופיעות בלוחית", enRule: "e = 2.71828… and the digits 271828 appear",
                 example: "2718283", oneIn: 1_229_650, count: 4),
        RareKind(points: 12000, he: "בינארי", en: "Binary",
                 heRule: "רק הספרות 0 ו-1", enRule: "Only the digits 0 and 1",
                 example: "1011001", oneIn: 119_966, count: 41),
        RareKind(points: 1700, he: "חצאים", en: "Halves",
                 heRule: "4 הספרות הראשונות חוזרות, כמו 340-13-401", enRule: "The first 4 digits repeat, like 340-13-401",
                 example: "34013401", oneIn: 17_319, count: 284),
        RareKind(points: 1500, he: "קבוצות רצף", en: "Straight groups",
                 heRule: "כל קבוצה בלוחית היא רצף, כמו 23-567-89", enRule: "Every group is a straight, like 23-567-89",
                 example: "2356789", oneIn: 14_552, count: 338),
        RareKind(points: 270, he: "השנה בלוחית", en: "Year on the plate",
                 heRule: "שנת הייצור של הרכב כתובה בלוחית, לפי המאגר", enRule: "The car's year of manufacture is on its plate, by the registry",
                 example: "12020205", oneIn: 2_659, count: 1_850),
        RareKind(points: 430, he: "זיגזג של 6", en: "Zigzag of 6",
                 heRule: "6 ספרות צמודות ששתיים מהן מתחלפות, כמו 4-50-50-50-1", enRule: "6 digits in a row alternating between two, like 4-50-50-50-1",
                 example: "45050501", oneIn: 4_299, count: 1_144),
        RareKind(points: 390, he: "אפסים", en: "Zeros",
                 heRule: "5 אפסים או יותר בלוחית", enRule: "5 or more zeros on the plate",
                 example: "10000003", oneIn: 3_876, count: 1_269),
        RareKind(points: 170, he: "מראה משולשת", en: "Triple mirror",
                 heRule: "הקבוצה האחרונה היא הראשונה הפוכה, כמו 123-45-321", enRule: "The last group is the first reversed, like 123-45-321",
                 example: "12345321", oneIn: 1_695, count: 2_902),
        RareKind(points: 120, he: "בלי ירידות", en: "Never down",
                 heRule: "הספרות רק עולות (או רק יורדות), כמו 11-235-99", enRule: "The digits only go up (or only down), like 11-235-99",
                 example: "1123599", oneIn: 1_211, count: 4_062),
        RareKind(points: 99, he: "קבוצות פלינדרום", en: "Palindrome groups",
                 heRule: "כל קבוצה בלוחית נקראת אותו דבר משני הכיוונים, כמו 33-505-77", enRule: "Every group reads the same both ways, like 33-505-77",
                 example: "3350577", oneIn: 994, count: 4_946),
        RareKind(points: 27, he: "מראה", en: "Mirror",
                 heRule: "הזוג האחרון הוא הראשון הפוך, כמו 12-345-21", enRule: "The last pair is the first reversed, like 12-345-21",
                 example: "1234521", oneIn: 266, count: 18_512),
        RareKind(points: 24, he: "קצוות זהים", en: "Same ends",
                 heRule: "הזוג הראשון חוזר בסוף, כמו 12-345-12", enRule: "The first pair comes back at the end, like 12-345-12",
                 example: "1234512", oneIn: 243, count: 20_264),
        RareKind(points: 23, he: "ג'קפוט", en: "Jackpot",
                 heRule: "777 בלוחית", enRule: "777 on the plate",
                 example: "1277734", oneIn: 229, count: 21_500),
        RareKind(points: 97, he: "כן ולא", en: "On and off",
                 heRule: "אותה ספרה בכל מקום שני, לכל אורך הלוחית, כמו 28-252-32", enRule: "The same digit in every other place, all along the plate, like 28-252-32",
                 example: "2825232", oneIn: 966, count: 5_093),
        RareKind(points: 4_400, he: "מדרגות", en: "Stairs",
                 heRule: "שלוש הקבוצות עולות או יורדות ב-1, ב-10 או ב-11, כמו 31-032-33 או 50-040-30", enRule: "The three groups go up or down by 1, 10 or 11, like 31-032-33 or 50-040-30",
                 example: "3103233", oneIn: 44_308, count: 111),
        RareKind(points: 82, he: "לוחית אספנות", en: "Collector plate",
                 heRule: "לוחית ותיקה עם 6 ספרות בלבד, כמו של רכבי אספנות (750-834)", enRule: "An old plate with only 6 digits, like collector cars carry (750-834)",
                 example: "750834", oneIn: 816, count: 6_032),
        RareKind(points: 780, he: "לוחית היסטורית", en: "Historic plate",
                 heRule: "לוחית בת 5 ספרות בלבד, מימי הלוחיות הראשונות (12-345)", enRule: "A plate with only 5 digits, from the earliest plates (12-345)",
                 example: "12345", oneIn: 7_846, count: 627),
        // Judged by the registry's year of manufacture, not by the digits.
        RareKind(points: 3, he: "רכב ותיק", en: "Veteran car",
                 heRule: "רכב שיוצר לפני 30 שנה או יותר, לפי שנת הייצור במאגר", enRule: "A vehicle made 30 or more years ago, by its year in the registry",
                 example: "4518236", oneIn: 147, count: 33_404),
        // Judged by the registry's make and model: see tools/rare_cars.py.
        RareKind(points: 88, he: "רכב נדיר", en: "Rare car",
                 heRule: "דגם או מותג שיש ממנו בארץ 500 רכבים או פחות, לפי המאגר", enRule: "A make or model with 500 cars or fewer in Israel, by the registry",
                 example: "4518236", oneIn: 883, count: 5_567),
        RareKind(points: 460, he: "רכב נדיר מאוד", en: "Very rare car",
                 heRule: "דגם או מותג שיש ממנו בארץ 50 רכבים או פחות, לפי המאגר", enRule: "A make or model with 50 cars or fewer in Israel, by the registry",
                 example: "4518236", oneIn: 4_562, count: 1_078)
    ]

    /// The kinds a car belongs to for being one of few, rarest first.
    static func rareCarKinds(_ car: RemoteStats.RareCar?) -> [RareKind] {
        guard let car else { return [] }
        let names = car.count <= 50 ? ["רכב נדיר מאוד", "רכב נדיר"] : ["רכב נדיר"]
        return names.compactMap { name in kinds.first { $0.he == name } }
    }
    static func isCarKind(_ he: String?) -> Bool { he == "רכב נדיר" || he == "רכב נדיר מאוד" }

    private static var cachedKinds: (version: String?, kinds: [RareKind])?

    /// The kinds with the newest points, odds and counts available. Order matches `matchingKinds`.
    static var kinds: [RareKind] {
        let version = RemoteStats.current.map { "\($0.version)/\($0.total)/\($0.rare?.count ?? 0)" }
        if let cached = cachedKinds, cached.version == version { return cached.kinds }
        var list = builtInKinds
        if let rare = RemoteStats.current?.rare {
            let byName = Dictionary(rare.map { ($0.he, $0) }, uniquingKeysWith: { a, _ in a })
            for i in list.indices {
                if let r = byName[list[i].he], r.count > 0, r.points > 0 {
                    list[i].points = r.points
                    list[i].oneIn = r.oneIn
                    list[i].count = r.count
                }
            }
        }
        cachedKinds = (version, list)
        return list
    }

    /// A car this old (by the registry's year of manufacture) is a "רכב ותיק".
    static func isVeteran(year: Int?, at date: Date = Date()) -> Bool {
        guard let year = year, year > 1880 else { return false }
        return year <= Calendar.current.component(.year, from: date) - 30
    }

    /// "השנה בלוחית": the registry's year of manufacture is written on the plate.
    static func yearRarity(digits: String, year: Int?) -> Rarity? {
        guard let y = year, y > 1900, digits.count >= 7, digits.contains(String(y)) else { return nil }
        return kinds.first { $0.he == "השנה בלוחית" }.map { Rarity(points: $0.points, oneIn: $0.oneIn, he: $0.he, en: $0.en) }
    }

    static var veteranRarity: Rarity? {
        kinds.first { $0.he == "רכב ותיק" }.map { Rarity(points: $0.points, oneIn: $0.oneIn, he: $0.he, en: $0.en) }
    }

    static func rarity(of digits: String) -> Rarity? {
        guard let i = matchingKinds(of: digits).first else { return nil }
        return Rarity(points: kinds[i].points, oneIn: kinds[i].oneIn, he: kinds[i].he, en: kinds[i].en)
    }

    /// Every kind in `kinds` the plate matches, rarest first. A plate scores only the first,
    /// but it belongs to all of them in the album (62-222-26 is also a palindrome and 5 of a kind).
    static func matchingKinds(of digits: String) -> [Int] {
        let d = digits.compactMap { $0.wholeNumberValue }
        let n = d.count
        guard n == digits.count, n >= 5 else { return [] }
        // Short plates are their own kinds; the patterns below are for 7 and 8 digits.
        if n == 5 { return builtInKinds.indices.filter { builtInKinds[$0].he == "לוחית היסטורית" } }
        if n == 6 { return builtInKinds.indices.filter { builtInKinds[$0].he == "לוחית אספנות" } }

        /// Longest stretch of consecutive positions where `ok` holds.
        func longest(_ count: Int, _ ok: (Int) -> Bool) -> Int {
            var best = 0
            var current = 0
            for i in 0..<count {
                current = ok(i) ? current + 1 : 0
                best = max(best, current)
            }
            return best
        }
        func steps(_ step: Int) -> Int {
            max(longest(n - 1, { d[$0 + 1] - d[$0] == step }),
                longest(n - 1, { d[$0 + 1] - d[$0] == -step })) + 1
        }
        let same = longest(n - 1, { d[$0 + 1] == d[$0] }) + 1
        let straight = steps(1)
        let jumps = steps(2)
        let zigzag = longest(n - 2, { d[$0 + 2] == d[$0] && d[$0 + 1] != d[$0] }) + 2
        // Full house: one of the plate's groups is a pair and the next a triple (or the other way),
        // of two different digits, e.g. 22-333-xx or 444-55-xxx.
        let sizes = n == 7 ? [2, 3, 2] : [3, 2, 3]
        var groups: [[Int]] = []
        var start = 0
        for size in sizes { groups.append(Array(d[start..<(start + size)])); start += size }
        let solidGroups = groups.allSatisfy { Set($0).count == 1 }
        let groupPairs = groups.filter { $0.count == 2 && $0[0] == $0[1] }.count >= 2
        let fullHouse = (0..<2).contains { (k: Int) -> Bool in
            let a = groups[k], b = groups[k + 1]
            return a.count != b.count && Set(a).count == 1 && Set(b).count == 1 && a[0] != b[0]
        }
        // Two trios: two separate runs of three or more identical digits.
        var runs: [Int] = []
        var run = 1
        for i in 1...n {
            if i < n && d[i] == d[i - 1] { run += 1 } else { runs.append(run); run = 1 }
        }
        let twoTrios = runs.filter { $0 >= 3 }.count >= 2
        // Written out step by step: some versions of Xcode give up on these as one expression.
        var twoPairs = false
        for i in 0...(n - 4) {
            let a: Int = d[i], b: Int = d[i + 1], c: Int = d[i + 2], e: Int = d[i + 3]
            if a == b, b != c, c == e { twoPairs = true }
        }
        let twins = n == 8 && Array(d[0..<3]) == Array(d[5..<8])
        // Echo: the same pair of different digits three times, not overlapping, like 34-534-34.
        func pairTimes(_ a: Int, _ b: Int) -> Int {
            var k = 0, i = 0
            while i < n - 1 { if d[i] == a && d[i + 1] == b { k += 1; i += 2 } else { i += 1 } }
            return k
        }
        // Maths: first (op) middle = last, left to right, without trivial 0 and 1 operands.
        let cut = n == 7 ? [2, 5] : [3, 5]
        func value(_ r: Range<Int>) -> Int { d[r].reduce(0) { $0 * 10 + $1 } }
        let ga = value(0..<cut[0]), gb = value(cut[0]..<cut[1]), gc = value(cut[1]..<n)
        let mathAdd = gb > 0 && ga + gb == gc
        let mathSub = gb > 0 && ga - gb == gc
        let mathMul = ga > 1 && gb > 1 && ga * gb == gc
        let mathDiv = gb > 1 && ga % gb == 0 && ga / gb == gc
        func climbs(_ group: [Int], by step: Int) -> Bool {
            for i in 1..<group.count where group[i] - group[i - 1] != step { return false }
            return true
        }
        let straightGroups = groups.allSatisfy { climbs($0, by: 1) } || groups.allSatisfy { climbs($0, by: -1) }
        var echo = false
        for i in 1..<n where d[i - 1] != d[i] {
            if pairTimes(d[i - 1], d[i]) >= 3 { echo = true }
        }

        // On and off: the same digit in every other place across the whole plate, like 28-252-32.
        func alternates(from first: Int) -> Bool {
            stride(from: first, to: n, by: 2).allSatisfy { d[$0] == d[first] }
        }
        let everyOther = same != n && (alternates(from: 0) || (n == 8 && alternates(from: 1)))

        var up = true, down = true, neverDown = true, neverUp = true
        for i in 1..<n {
            let step: Int = d[i] - d[i - 1]
            if step <= 0 { up = false }
            if step >= 0 { down = false }
            if step < 0 { neverDown = false }
            if step > 0 { neverUp = false }
        }

        // Same order as `kinds`.
        // One at a time: as a single list it is too much for the compiler.
        var matches: [Bool] = []
        func add(_ hit: Bool) { matches.append(hit) }
        add(straight == n)
        add(digits.contains("314159"))
        add(same == n)
        add(up || down)
        add(Set(d).count == 2 && twins)
        add(zigzag == n)
        add(straight >= 6)
        add(same >= 6)
        add(Set(d).count == 2 && d == Array(d.reversed()))
        add(solidGroups)
        add(jumps >= 5)
        add(Set(d).count == 2)
        add(twoTrios)
        add(same >= 5)
        add(straight >= 5)
        add(d == Array(d.reversed()))
        add(twins)
        add(fullHouse)
        add(zigzag >= 5)
        add(same >= 4)
        add(groupPairs)
        add(same >= 3)
        add(twoPairs)
        add(Set(d).count == n)
        add(echo)
        add(twins && d[3] == d[1] && d[4] == d[2])  // echo twins: abc-bc-abc, like 501-01-501
        add(mathAdd)
        add(mathSub)
        add(mathMul)
        add(mathDiv)
        add(digits.contains("112358"))
        add(digits.contains("161803"))
        add(digits.contains("271828"))
        add(d.allSatisfy { $0 <= 1 })
        add(n == 8 && Array(d[0..<4]) == Array(d[4..<8]))
        add(straightGroups)
        add(false)  // year on the plate: needs the registry's year, see yearRarity
        add(zigzag >= 6)
        add(d.filter { $0 == 0 }.count >= 5)
        let mirror3: Bool = n == 8 && Array(d.prefix(3)) == Array(d.suffix(3).reversed())
        add(mirror3 && !twins)
        add(neverDown || neverUp)
        let allMirrored: Bool = groups.allSatisfy { $0 == Array($0.reversed()) }
        let mixed: Bool = groups.contains { Set($0).count > 1 }
        add(allMirrored && mixed && Set(groups).count > 1)
        let first = Array(d.prefix(2)), last = Array(d.suffix(2))
        let uneven: Bool = n == 7 && first[0] != first[1]
        add(uneven && first == Array(last.reversed()))
        add(uneven && first == last)
        add(digits.contains("777"))
        add(everyOther)
        let rise = gb - ga
        add(gc - gb == rise && [1, 10, 11].contains(abs(rise)))
        add(false)  // collector plate: 6 digits, handled above
        add(false)  // historic plate: 5 digits, handled above
        // Rarest first, by current points, so a plate scores its best match.
        let all = kinds
        return matches.indices.filter { matches[$0] }.sorted { all[$0].points > all[$1].points }
    }

    // MARK: Facts

    /// Facts about Israeli plates, shown one at a time on the Capture screen.
    /// Facts that don't change with the registry.
    static let historyFacts: [(he: String, en: String)] = [
        ("מספר הרישוי של מונית מסתיים כמעט תמיד ב-26, ולעיתים נדירות ב-25.",
         "A taxi's plate number almost always ends in 26, and rarely in 25."),
        ("בלוחיות החדשות, שתי הספרות האחרונות הן מספר סדרה: 01 התחילה ביולי 2017, 02 ביולי 2019, 03 ב-2022, 04 ב-2024, ו-05 כבר על הכביש.",
         "On new plates, the last two digits are a series number: 01 began in July 2017, 02 in July 2019, 03 in 2022, 04 in 2024, and 05 is already on the road."),
        ("ב-1980 עברו הלוחיות לשבע ספרות, והסיומת סימנה את שנת הייצור. בשנות ה-90 השיטה בוטלה.",
         "In 1980 plates went to seven digits, and the ending marked the production year. The system was dropped in the 1990s."),
        ("מוניות לשעבר, רכבים דיפלומטיים לשעבר ורכבי ייבוא אישי נרשמים ישירות במשרד הרישוי, והמספר שלהם תמיד מתחיל ב-9.",
         "Ex-taxis, ex-diplomatic cars and personal imports are registered directly by the Licensing Office, and their numbers always start with 9."),
        ("הרבה רכבי ייבוא אישי ומשאיות מסתיימים ב-00.",
         "Many self-imported cars and trucks end in 00."),
        ("אצל אוטובוסים הסיומת משתנה, אבל רבים מהם מסתיימים ב-01.",
         "Bus endings vary, but many end in 01."),
        ("ב-1958 היו לכל הרכבים בישראל חמש ספרות, עם סדרת מספרים לכל אזור. ב-1961 עברו לשש ספרות.",
         "In 1958 every car in Israel had five digits, with a number series per region. In 1961 plates went to six digits."),
        ("בלוחית בת 8 ספרות יש מקום ל-100 מיליון מספרים, פי 10 מהלוחית הישנה.",
         "An 8-digit plate has room for 100 million numbers, 10 times the old plate.")
    ]

    /// Facts counted from the registry in December 2026; replaced by the nightly download.
    static let builtInDataFacts: [(he: String, en: String)] = [
        ("רק 2 רכבים בארץ נושאים רצף מלא, ואחד מהם הוא 12-345-67.",
         "Only 2 cars in Israel carry a full straight, and one of them is 12-345-67."),
        ("בכל הארץ יש רק 4 רכבים שכל הספרות בלוחית שלהם זהות.",
         "In all of Israel only 4 cars have a plate with every digit the same."),
        ("המספר הכי קשה לציד הוא 056: רק 1,948 רכבים נושאים אותו. הכי קל הוא 601, עם 76,391.",
         "The hardest number to hunt is 056: only 1,948 cars carry it. The easiest is 601, with 76,391."),
        ("4 מכל 10 רכבים בארץ לבנים. אחריהם כסף, שחור ואפור.",
         "4 in 10 cars in Israel are white. Silver, black and grey follow."),
        ("טויוטה היא המותג הנפוץ בארץ, עם כ-575 אלף רכבים. יונדאי צמודה אליה, וקיה שלישית.",
         "Toyota is Israel's most common brand, with about 575,000 cars. Hyundai is right behind, and Kia is third."),
        ("הדגם הנפוץ בארץ הוא קיה פיקנטו: יותר מ-126 אלף רכבים.",
         "Israel's most common model is the Kia Picanto: over 126,000 cars."),
        ("אחד מכל חמישה רכבים בארץ יוצר ביפן. קוריאה במקום השני.",
         "One in five cars in Israel was made in Japan. Korea is second."),
        ("מהרכבים שיוצרו ב-2024, אחד מכל ארבעה חשמלי. מאלה שיוצרו ב-2011 יש בארץ רק 3.",
         "Of the cars built in 2024, one in four is electric. Of those built in 2011, Israel has just 3."),
        ("ינואר הוא החודש העמוס ביותר לרכבים חדשים: כמעט פי 5 מדצמבר.",
         "January is the busiest month for new cars: almost 5 times December."),
        ("כ-7% מהרכבים בארץ הם רכבי ליסינג.",
         "About 7% of the cars in Israel are leased."),
        ("בכל שנה יורדים מהכביש כ-125 אלף רכבים. הגיל הנפוץ ביותר לפרידה: 17.",
         "About 125,000 cars leave the road every year. The most common age to go: 17."),
        ("בלוחיות שמסתיימות ב-01 עד 03 המותג הנפוץ הוא קיה. בסדרה 04 זו צ'רי הסינית, וב-05 ג'ילי.",
         "On plates ending 01 to 03 the most common brand is Kia. In series 04 it's China's Chery, and in 05 Geely."),
        ("רוב הרכבים שנושאים את המספרים 900 עד 999 הם מאזדה.",
         "Most cars that carry the numbers 900 to 999 are Mazdas."),
        ("יש בארץ כ-28 אלף מוניות וכ-37 אלף אוטובוסים. המותג הנפוץ ביניהם: מרצדס.",
         "Israel has about 28,000 taxis and 37,000 buses. Their most common brand: Mercedes."),
        ("ברשימת רכבי הייבוא האישי יש פורד משנת 1919, הוותיק ביותר במאגר.",
         "The personal-import list includes a 1919 Ford, the oldest car in the registry."),
        ("יש בארץ כ-195 אלף אופנועים, והנפוץ שבהם הוא SYM הטייוואני.",
         "Israel has about 195,000 motorcycles, and the most common is Taiwan's SYM."),
        ("במאגר יש 316 יצרנים ומפעלים ויותר מ-5,000 דגמים.",
         "The registry lists 316 makers and factories and over 5,000 models."),
        ("כמעט 4 מכל 10 רכבים שיוצרו ב-2026 הם היברידיים או חשמליים.",
         "Almost 4 in 10 cars built in 2026 are hybrid or electric.")
    ]

    /// Everything shown in the fact box, with the newest registry numbers available.
    static var facts: [(he: String, en: String)] {
        let data = RemoteStats.current.map { $0.facts.map { (he: $0.he, en: $0.en) } } ?? builtInDataFacts
        return historyFacts + data
    }

    /// What a plate's ending says about the vehicle, when it says something.
    static func hint(for digits: String) -> (he: String, en: String)? {
        let ending = String(digits.suffix(2))
        if ending == "26" {
            return ("סיומת 26: זו כנראה מונית!", "Ending 26: probably a taxi!")
        }
        if ending == "25" {
            return ("סיומת 25: אולי מונית, אבל זה נדיר.", "Ending 25: maybe a taxi, but that's rare.")
        }
        return nil
    }
}

/// The registry keeps maker and country in 15 characters, so names arrive cut off
/// ("מיצובישי תאילנ", "שברולט ד.קוריא"). This restores the country's full name for display.
enum MakeName {
    private static let countries = [
        "יפן", "קוריאה", "צ'כיה", "טורקיה", "סין", "ספרד", "צרפת", "אנגליה", "סלובקיה", "הונגריה",
        "תאילנד", "גרמניה", "איטליה", "ארה\"ב", "הודו", "מקסיקו", "רומניה", "שבדיה", "בלגיה", "הולנד",
        "אוסטריה", "פולין", "ברזיל", "טייוואן", "טאיוואן", "פורטוגל", "דרום אפריקה", "קנדה", "מרוקו",
        "סלובניה", "אוסטרליה", "אינדונזיה", "מלזיה", "ארגנטינה", "פינלנד", "רוסיה", "אוזבקיסטן",
        "סרביה", "וייטנאם", "דנמרק", "שוויץ", "ישראל"
    ]
    private static let brandFixes = ["מזדה": "מאזדה"]

    /// Letters only, so "ד. קורי", "ד.קוריא" and "ארהב\"" compare cleanly.
    private static func key(_ s: String) -> String {
        s.filter { $0.isLetter }
    }

    /// Brands the registry files under their parent company: Jeeps, Dodges and RAMs appear as
    /// "קרייזלר ארה"ב". The model name tells which one it really is.
    private static let modelBrands: [(models: [String], he: String)] = [
        (["GRAND CHEROKEE", "CHEROKEE", "WRANGLER", "COMPASS", "RENEGADE", "GLADIATOR", "COMMANDER",
          "PATRIOT", "LIBERTY", "AVENGER JEEP", "WAGONEER"], "ג׳יפ"),
        (["DURANGO", "CHALLENGER", "CHARGER", "JOURNEY", "CALIBER", "NITRO", "AVENGER", "VIPER"], "דודג׳"),
        (["RAM"], "ראם")
    ]

    /// The make to show, using the model name to correct parent-company entries.
    static func display(_ raw: String, model: String) -> String {
        let m = model.uppercased()
        if let brand = modelBrands.first(where: { $0.models.contains { m.hasPrefix($0) || m.contains(" " + $0) } }) {
            let shown = display(raw)
            // Keep the country the registry gives (e.g. ארה"ב), with the real brand in front.
            let country = countries.first { shown.hasSuffix(" " + $0) }
            return country.map { brand.he + " " + $0 } ?? brand.he
        }
        return display(raw)
    }

    /// The brand alone, and the country the registry adds after it.
    static func parts(_ raw: String, model: String) -> (brand: String, country: String?) {
        let shown = display(raw, model: model)
        guard let country = countries.first(where: { shown.hasSuffix(" " + $0) }) else { return (shown, nil) }
        return (String(shown.dropLast(country.count + 1)), country)
    }

    static func display(_ raw: String) -> String {
        let words = raw.split(separator: " ").map(String.init)
        guard words.count >= 2 else { return brandFixes[raw] ?? raw }
        // Try the last one, two or three words as the (cut) country.
        for k in 1...min(3, words.count - 1) {
            var tail = key(words.suffix(k).joined())
            if tail.hasPrefix("ד") && tail.count > 2 && key("קוריאה").hasPrefix(String(tail.dropFirst())) {
                tail = String(tail.dropFirst())  // "ד. קוריאה" is South Korea
            }
            guard tail.count >= 2,
                  let country = countries.first(where: { key($0).hasPrefix(tail) }) else { continue }
            var brandWords = Array(words.dropLast(k))
            // "קיה ד. קוריאה" and "יונדאי ד. קורי" both become "… קוריאה".
            if country == "קוריאה", let last = brandWords.last, key(last) == "ד", brandWords.count > 1 {
                brandWords.removeLast()
            }
            var brand = brandWords.joined(separator: " ")
            brand = brandFixes[brand] ?? brand
            return brand + " " + country
        }
        return raw
    }
}
