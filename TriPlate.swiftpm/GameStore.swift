import CryptoKit
import Foundation

/// A sticker in the album: the three digits that counted, the time and the car's details.
/// The full plate number is kept only for rare plates, on this phone, because the pattern is the prize.
struct CarCard: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    /// The three-digit number this car advanced the hunt with, if it did.
    var number: String?
    var rareHe: String?
    var rareEn: String?
    var points = 0
    var make = ""
    var model = ""
    var color = ""
    var year: Int?
    /// The full plate, kept only on rare cards.
    var plate: String?
    /// Set on the card that completed a lap (999), to the lap number.
    var lap: Int?
    /// True when the plate was not in the registry and the player confirmed it by hand.
    var unverified: Bool?
    /// True when this find filled in a number the player had skipped earlier in the lap.
    var recovered: Bool?
}

/// What one scan did to the game.
struct ScanOutcome: Equatable {
    var foundNumber: String?
    var alreadyUsed = false
    var finished = false
    var lastNumber: String?
    var lastSeen = 0
    var skipEarned = false
    var rarity: Rarity?
    var rarePoints = 0
    var cardID: UUID?
}

final class GameStore: ObservableObject {
    /// Skips a new player starts with, to use on any number they're stuck on.
    static let startingSkips = 5
    /// A full lap's finds come to about 110,000; finishing it adds this. The real prize is the medal.
    static let lapBonus = 9_999
    static func findPoints(_ number: Int) -> Int { NumberStats.points(number) }
    static let sightingsForSkip = 3

    struct Saved: Codable {
        var target = 0
        /// Completed laps of 000 to 999. Optional so that older saves still load.
        var laps: Int?
        /// Skips bought with points this lap; each one costs more. Optional for older saves.
        var skipsBought: Int?
        /// Skips in the bank. Starts at 5; 3 different cars with the previous number add one.
        var skips = GameStore.startingSkips
        var points = 0
        var cards: [CarCard] = []
        /// Random value that makes the car fingerprints below meaningless off this phone.
        var salt = UUID().uuidString
        /// Fingerprints of the different cars seen showing the number just before the target.
        var lastCars: [String] = []
        var skipGivenForLast = false
        /// Fingerprints of cars that already advanced the hunt, or already scored as rare.
        var findCars: [String] = []
        var scoredCars: [String] = []
        /// Numbers skipped in the current lap. Optional so that older saves still load.
        var skipped: [Int]?
    }

    @Published private(set) var saved: Saved
    /// The card being celebrated on screen right now. Not saved.
    @Published var celebration: UUID?

    private static let key = "triplate.game.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: GameStore.key),
           let value = try? JSONDecoder().decode(Saved.self, from: data) {
            saved = value
        } else {
            saved = Saved()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(saved) {
            UserDefaults.standard.set(data, forKey: GameStore.key)
        }
    }

    static func label(_ number: Int) -> String { String(format: "%03d", number) }

    var target: Int { saved.target }
    var finished: Bool { saved.target > 999 }
    var targetLabel: String { GameStore.label(min(saved.target, 999)) }
    var laps: Int { saved.laps ?? 0 }
    var skips: Int { saved.skips }

    /// Skip shop: the first skip of a lap costs 300 points (about 3 finds), each further one 150 more.
    static let skipBasePrice = 300
    static let skipPriceStep = 150
    /// The same everywhere: skipping a hard number already costs more, in the points it would have paid.
    var skipPrice: Int { GameStore.skipBasePrice + GameStore.skipPriceStep * (saved.skipsBought ?? 0) }

    /// At most this many skipped numbers may be open at once; finding one frees a place.
    /// Simulated on the registry: it doesn't slow normal play, and stops skipping dozens of hard numbers.
    static let maxOpenHoles = 3
    var holesFull: Bool { skipped.count >= GameStore.maxOpenHoles }

    /// Buy a skip with points. Returns false if there aren't enough, or 3 holes are open.
    @discardableResult
    func buySkip() -> Bool {
        let price = skipPrice
        guard saved.points >= price, !holesFull else { return false }
        saved.points -= price
        saved.skips += 1
        saved.skipsBought = (saved.skipsBought ?? 0) + 1
        save()
        return true
    }
    var points: Int { saved.points }
    var cards: [CarCard] { saved.cards }
    var lastSeen: Int { saved.lastCars.count }

    /// A one-way fingerprint, so the phone can tell two cars apart without keeping plate numbers.
    private func fingerprint(_ digits: String) -> String {
        let hash = SHA256.hash(data: Data((saved.salt + digits).utf8))
        return hash.prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    func process(_ read: PlateRead, verified: Bool = true, year: Int? = nil) -> ScanOutcome {
        var out = ScanOutcome()
        // The plate's own pattern, or a veteran car (30+ years, from the registry), whichever is rarer.
        var rarity = read.rarity
        if verified, PlateLogic.isVeteran(year: year), let veteran = PlateLogic.veteranRarity {
            // A veteran always gets its card, unless the plate itself earns a bigger one.
            if !(rarity?.collectible ?? false) || veteran.points > (rarity?.points ?? 0) {
                rarity = veteran
            }
        }
        if verified, let onPlate = PlateLogic.yearRarity(digits: read.digits, year: year),
           onPlate.points > (rarity?.points ?? 0) {
            rarity = onPlate
        }
        let car = fingerprint(read.digits)
        let numbers = read.countingNumbers
        var card = CarCard()
        if !verified { card.unverified = true }
        var keepCard = false

        let previous: Int? = saved.target > 0 ? saved.target - 1 : ((saved.laps ?? 0) > 0 ? 999 : nil)
        // A plate the registry doesn't know never moves the hunt forward; it can only score as rare.
        if !verified {
        } else if numbers.contains(GameStore.label(saved.target)) {
            if saved.findCars.contains(car) {
                out.alreadyUsed = true
            } else {
                out.foundNumber = GameStore.label(saved.target)
                saved.findCars.append(car)
                saved.lastCars = [car]
                saved.skipGivenForLast = false
                let worth = GameStore.findPoints(saved.target)
                saved.points += worth
                card.number = out.foundNumber
                card.points += worth
                keepCard = true
                if saved.target >= 999 {
                    // A full lap: big bonus, then the hunt starts again from 000.
                    let lap = (saved.laps ?? 0) + 1
                    saved.laps = lap
                    saved.skipsBought = 0  // a new lap, fresh prices
                    saved.target = 0
                    saved.findCars = []
                    saved.skipped = []
                    saved.points += GameStore.lapBonus
                    card.points += GameStore.lapBonus
                    card.lap = lap
                    out.finished = true
                } else {
                    saved.target += 1
                }
            }
        } else if let gap = (saved.skipped ?? []).first(where: { numbers.contains(GameStore.label($0)) }) {
            // A number skipped earlier in this lap turned up after all: fill the hole in the wall.
            if saved.findCars.contains(car) {
                out.alreadyUsed = true
            } else {
                out.foundNumber = GameStore.label(gap)
                saved.findCars.append(car)
                saved.skipped = (saved.skipped ?? []).filter { $0 != gap }
                let worth = GameStore.findPoints(gap)
                saved.points += worth
                card.number = out.foundNumber
                card.points += worth
                card.recovered = true
                keepCard = true
            }
        } else if let previous = previous, numbers.contains(GameStore.label(previous)) {
            out.lastNumber = GameStore.label(previous)
            if !saved.lastCars.contains(car) {
                saved.lastCars.append(car)
            }
            // Stuck on the same old number: the third different car with it earns a skip for the bank.
            if saved.lastCars.count >= GameStore.sightingsForSkip, !saved.skipGivenForLast {
                saved.skips += 1
                saved.skipGivenForLast = true
                out.skipEarned = true
            }
            out.lastSeen = saved.lastCars.count
        }

        if let rare = rarity {
            out.rarity = rare
            if !saved.scoredCars.contains(car) {
                // A plate the registry doesn't know may join the album, but it earns no points.
                if verified {
                    saved.scoredCars.append(car)
                    let first = !saved.cards.contains { $0.rareHe == rare.he }
                    let worth = rare.award(first: first)
                    saved.points += worth
                    out.rarePoints = worth
                    card.points += worth
                }
                if rare.collectible {
                    card.rareHe = rare.he
                    card.rareEn = rare.en
                    card.plate = read.digits
                    keepCard = true
                }
            }
        }

        if keepCard {
            saved.cards.insert(card, at: 0)
            out.cardID = card.id
            celebration = card.id
        }
        save()
        return out
    }

    func card(_ id: UUID) -> CarCard? {
        saved.cards.first { $0.id == id }
    }

    func attach(_ info: CarInfo, to cardID: UUID) {
        guard let index = saved.cards.firstIndex(where: { $0.id == cardID }) else { return }
        saved.cards[index].make = info.make
        saved.cards[index].model = info.model
        saved.cards[index].color = info.color
        saved.cards[index].year = info.year
        save()
    }

    func useSkip() {
        guard saved.skips > 0, !finished, !holesFull else { return }
        saved.skips -= 1
        saved.skipped = (saved.skipped ?? []) + [saved.target]
        if saved.target >= 999 {
            saved.laps = laps + 1
            saved.target = 0
            saved.findCars = []
            saved.skipped = []
            saved.points += GameStore.lapBonus
        } else {
            saved.target += 1
        }
        saved.lastCars = []
        saved.skipGivenForLast = false
        save()
    }

    // TEMP (testing): jump straight to any target. Remove before release.
    func setTarget(_ number: Int) {
        saved.target = min(max(number, 0), 999)
        saved.lastCars = []
        saved.skipGivenForLast = false
        save()
    }

    /// Test lab: as if the next `count` numbers had been found in order. With `oneADay`, one find
    /// per day ending today, to test streaks. The cards have no car details.
    func devAddFinds(_ count: Int, oneADay: Bool = false) {
        let calendar = Calendar.current
        for i in 0..<count {
            var card = CarCard()
            if oneADay { card.date = calendar.date(byAdding: .day, value: -(count - 1 - i), to: Date()) ?? Date() }
            card.number = GameStore.label(saved.target)
            let worth = GameStore.findPoints(saved.target)
            card.points = worth
            card.make = "בדיקה"
            saved.points += worth
            saved.cards.insert(card, at: 0)
            if saved.target >= 999 {
                saved.laps = (saved.laps ?? 0) + 1
                saved.target = 0
            } else {
                saved.target += 1
            }
        }
        saved.lastCars = []
        saved.skipGivenForLast = false
        save()
    }

    func reset() {
        PlateCrops.deleteAll()
        saved = Saved()
        save()
    }

    // MARK: Pace, activity and records

    var skipped: [Int] { saved.skipped ?? [] }

    private var findDates: [Date] { saved.cards.filter { $0.number != nil }.map { $0.date } }

    /// Every find so far, across laps.
    var totalFinds: Int { findDates.count }

    /// Finds per week, from the last 30 days (or since the first find, if that is more recent).
    var pacePerWeek: Double? {
        let dates = findDates
        guard dates.count >= 3, let first = dates.min() else { return nil }
        let now = Date()
        let start = max(first, now.addingTimeInterval(-30 * 86_400))
        let days = max(1, now.timeIntervalSince(start) / 86_400)
        let recent = dates.filter { $0 >= start }.count
        guard recent > 0 else { return nil }
        return Double(recent) / days * 7
    }

    /// When the player reaches 999 at the current pace.
    var projectedFinish: Date? {
        guard let pace = pacePerWeek, pace > 0 else { return nil }
        let remaining = Double(1000 - min(saved.target, 1000))
        return Date().addingTimeInterval(remaining / pace * 7 * 86_400)
    }

    /// Finds in each of the last `count` weeks, oldest first; the last entry is this week.
    func findsPerWeek(_ count: Int) -> [Int] {
        let calendar = Calendar.current
        let dates = findDates
        return (0..<count).reversed().map { back in
            guard let day = calendar.date(byAdding: .weekOfYear, value: -back, to: Date()),
                  let week = calendar.dateInterval(of: .weekOfYear, for: day) else { return 0 }
            return dates.filter { week.contains($0) }.count
        }
    }

    private var findDays: [Date: Int] {
        let calendar = Calendar.current
        var days: [Date: Int] = [:]
        for date in findDates { days[calendar.startOfDay(for: date), default: 0] += 1 }
        return days
    }

    /// The most finds in a single day.
    var bestDay: Int { findDays.values.max() ?? 0 }

    /// The longest run of days in a row with at least one find.
    var bestStreak: Int {
        let calendar = Calendar.current
        let days = findDays.keys.sorted()
        var best = 0
        var run = 0
        var previous: Date?
        for day in days {
            if let last = previous, let next = calendar.date(byAdding: .day, value: 1, to: last), next == day {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previous = day
        }
        return best
    }

    // MARK: Week and streak

    private var thisWeek: [CarCard] {
        guard let week = Calendar.current.dateInterval(of: .weekOfYear, for: Date()) else { return [] }
        return saved.cards.filter { week.contains($0.date) }
    }

    var weekFinds: Int { thisWeek.filter { $0.number != nil }.count }
    var weekPoints: Int { thisWeek.reduce(0) { $0 + $1.points } }

    /// Days in a row, ending today or yesterday, with at least one find.
    var streak: Int {
        let calendar = Calendar.current
        let days = Set(saved.cards.filter { $0.number != nil }.map { calendar.startOfDay(for: $0.date) })
        var day = calendar.startOfDay(for: Date())
        if !days.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var count = 0
        while days.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }
}
