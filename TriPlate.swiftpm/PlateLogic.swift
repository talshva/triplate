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

    var rarity: Rarity? { PlateLogic.rarity(of: digits, counting: countingNumbers) }
}

struct Rarity: Equatable {
    let points: Int
    let he: String
    let en: String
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

    static func rarity(of digits: String, counting: [String]) -> Rarity? {
        let d = digits.compactMap { $0.wholeNumberValue }
        guard d.count == digits.count, d.count >= 7 else { return nil }
        let distinct = Set(d)
        if distinct.count == 1 {
            return Rarity(points: 1000, he: "כל הספרות זהות", en: "All digits the same")
        }
        let steps = zip(d, d.dropFirst()).map { $1 - $0 }
        if steps.allSatisfy({ $0 == 1 }) || steps.allSatisfy({ $0 == -1 }) {
            return Rarity(points: 1000, he: "רצף מושלם", en: "Perfect run")
        }
        if d == Array(d.reversed()) {
            return Rarity(points: 300, he: "פלינדרום", en: "Palindrome")
        }
        if distinct.count == 2 {
            return Rarity(points: 300, he: "רק שתי ספרות שונות", en: "Only two different digits")
        }
        if counting.contains(where: { Set($0).count == 1 }) {
            return Rarity(points: 100, he: "שלישייה זהה", en: "Triple digits")
        }
        if digits.count == 7, digits.prefix(2) == digits.suffix(2) {
            return Rarity(points: 100, he: "קצוות תואמים", en: "Matching ends")
        }
        return nil
    }
}
