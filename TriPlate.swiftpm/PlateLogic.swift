import Foundation

/// One confirmed reading of a plate. Nothing here is stored outside the running app.
struct PlateRead: Identifiable, Equatable {
    let id = UUID()
    let digits: String
    let date = Date()

    /// Old plates are 7 digits (12-345-67), new ones 8 (123-45-678).
    var groups: [String] {
        let sizes = digits.count == 7 ? [2, 3, 2] : [3, 2, 3]
        var out: [String] = []
        var rest = Substring(digits)
        for n in sizes {
            out.append(String(rest.prefix(n)))
            rest = rest.dropFirst(n)
        }
        return out
    }

    /// Which groups count for the 000 to 999 hunt:
    /// the middle three of an old plate, the first and last three of a new one.
    var countingFlags: [Bool] {
        digits.count == 7 ? [false, true, false] : [true, false, true]
    }

    var countingNumbers: [String] {
        zip(groups, countingFlags).filter { $0.1 }.map { $0.0 }
    }

    var rarity: Rarity? { PlateLogic.rarity(of: digits) }
}

struct Rarity: Equatable {
    let points: Int
    let he: String
    let en: String
    /// Rare enough to earn its own card in the album and a celebration.
    var collectible: Bool { points >= 30 }
}

/// One row of the rare-plate table.
struct RareKind {
    let points: Int
    let he: String
    let en: String
    let example: String
    let odds: String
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
        let text = raw.replacingOccurrences(of: "IL", with: " ")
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
        guard out.count == 7 || out.count == 8, swapped <= 1 else { return nil }
        return out
    }

    /// Best first. A plate scores only its best match. Odds are for old 7-digit plates.
    static let kinds: [RareKind] = [
        RareKind(points: 5000, he: "רצף מלא", en: "Full straight", example: "12-345-67", odds: "1:1,250,000"),
        RareKind(points: 4000, he: "כל הספרות זהות", en: "All the same", example: "77-777-77", odds: "1:1,000,000"),
        RareKind(points: 1500, he: "זיגזג מלא", en: "Full zigzag", example: "35-353-53", odds: "1:111,000"),
        RareKind(points: 1000, he: "רצף של 6", en: "Straight of 6", example: "81-234-56", odds: "1:52,000"),
        RareKind(points: 1000, he: "6 זהות ברצף", en: "6 of a kind", example: "40-000-00", odds: "1:53,000"),
        RareKind(points: 300, he: "קפיצות של 2", en: "Jumps of 2", example: "13-579-24", odds: "1:8,300"),
        RareKind(points: 200, he: "5 זהות ברצף", en: "5 of a kind", example: "18-888-82", odds: "1:3,600"),
        RareKind(points: 200, he: "רצף של 5", en: "Straight of 5", example: "93-456-71", odds: "1:2,900"),
        RareKind(points: 100, he: "פלינדרום", en: "Palindrome", example: "12-343-21", odds: "1:1,000"),
        RareKind(points: 100, he: "תאומים", en: "Twins", example: "401-45-401", odds: "1:1,000"),
        RareKind(points: 80, he: "רק שתי ספרות", en: "Only two digits", example: "55-855-58", odds: "1:640"),
        RareKind(points: 50, he: "זיגזג", en: "Zigzag", example: "40-404-91", odds: "1:400"),
        RareKind(points: 40, he: "4 זהות ברצף", en: "4 of a kind", example: "26-666-19", odds: "1:270"),
        RareKind(points: 30, he: "פול האוס", en: "Full house", example: "33-888-14", odds: "1:200"),
        RareKind(points: 5, he: "3 זהות ברצף", en: "3 in a row", example: "50-222-71", odds: "1:22"),
        RareKind(points: 5, he: "שני זוגות", en: "Two pairs", example: "41-155-60", odds: "1:29")
    ]

    static func rarity(of digits: String) -> Rarity? {
        let d = digits.compactMap { $0.wholeNumberValue }
        let n = d.count
        guard n == digits.count, n >= 7 else { return nil }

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
        let fullHouse = (0...(n - 5)).contains { i in
            (d[i] == d[i + 1] && d[i + 1] != d[i + 2] && d[i + 2] == d[i + 3] && d[i + 3] == d[i + 4]) ||
            (d[i] == d[i + 1] && d[i + 1] == d[i + 2] && d[i + 2] != d[i + 3] && d[i + 3] == d[i + 4])
        }
        let twoPairs = (0...(n - 4)).contains { i in
            d[i] == d[i + 1] && d[i + 1] != d[i + 2] && d[i + 2] == d[i + 3]
        }
        let twins = n == 8 && Array(d[0..<3]) == Array(d[5..<8])

        // Same order as `kinds`.
        let matches: [Bool] = [
            straight == n,
            same == n,
            zigzag == n,
            straight >= 6,
            same >= 6,
            jumps >= 5,
            same >= 5,
            straight >= 5,
            d == Array(d.reversed()),
            twins,
            Set(d).count == 2,
            zigzag >= 5,
            same >= 4,
            fullHouse,
            same >= 3,
            twoPairs
        ]
        guard let i = matches.firstIndex(of: true) else { return nil }
        return Rarity(points: kinds[i].points, he: kinds[i].he, en: kinds[i].en)
    }

    // MARK: Facts

    /// Facts about Israeli plates, shown one at a time on the Capture screen.
    static let facts: [(he: String, en: String)] = [
        ("מספר הרישוי של מונית מסתיים תמיד ב-25 או ב-26.",
         "A taxi's plate number always ends in 25 or 26."),
        ("בלוחיות החדשות, שתי הספרות האחרונות הן מספר סדרה: 01 התחילה ביולי 2017, 02 ביולי 2019, 03 ב-2022 ו-04 ב-2024.",
         "On new plates, the last two digits are a series number: 01 began in July 2017, 02 in July 2019, 03 in 2022 and 04 in 2024."),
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
        ("רכב אספנות שיוצר עד 1960 יכול לקבל לוחית היסטורית בת חמש ספרות.",
         "A collector car built up to 1960 can get a historic five-digit plate."),
        ("יש רק 10 לוחיות ישנות שכל הספרות בהן זהות, מ-00-000-00 עד 99-999-99. סיכוי של 1 למיליון.",
         "Only 10 old plates have all digits the same, from 00-000-00 to 99-999-99. Odds of 1 in a million."),
        ("יש רק 8 לוחיות ישנות עם רצף מלא, כמו 12-345-67 או 76-543-21.",
         "Only 8 old plates are a full straight, like 12-345-67 or 76-543-21."),
        ("בערך 1 מכל 1,000 לוחיות ישנות היא פלינדרום, כמו 12-343-21.",
         "About 1 in 1,000 old plates is a palindrome, like 12-343-21."),
        ("בערך 1 מכל 22 לוחיות ישנות יש שלוש ספרות זהות ברצף.",
         "About 1 in 22 old plates has three identical digits in a row."),
        ("כל מספר בין 000 ל-999 מופיע בערך על 1 מכל 1,000 לוחיות ישנות.",
         "Each number from 000 to 999 appears on about 1 in 1,000 old plates."),
        ("בלוחיות החדשות, שלוש הספרות האחרונות הן תמיד מספר שמסתיים ב-01 עד 04, כמו 401 או 903.",
         "On new plates, the last three digits always end in 01 to 04, like 401 or 903."),
        ("בלוחית בת 8 ספרות יש מקום ל-100 מיליון מספרים, פי 10 מהלוחית הישנה.",
         "An 8-digit plate has room for 100 million numbers, 10 times the old plate.")
    ]

    /// What a plate's ending says about the vehicle, when it says something.
    static func hint(for digits: String) -> (he: String, en: String)? {
        let ending = String(digits.suffix(2))
        if ending == "25" || ending == "26" {
            return ("סיומת \(ending): זו כנראה מונית!", "Ending \(ending): probably a taxi!")
        }
        return nil
    }
}
