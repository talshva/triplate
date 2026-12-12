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
    /// Points for finding the current target: harder numbers (on fewer cars) are worth more.
    var targetPoints: Int { NumberOdds.findPoints(saved.target) }
    /// A lap is a thousand finds of steady effort, so it is worth more than any single lucky plate.
    static let lapBonus = 500_000
    static let sightingsForSkip = 3

    struct Saved: Codable {
        var target = 0
        /// Completed laps of 000 to 999. Optional so that older saves still load.
        var laps: Int?
        var skips = 0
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
    var points: Int { saved.points }
    var cards: [CarCard] { saved.cards }
    var lastSeen: Int { saved.lastCars.count }

    /// A one-way fingerprint, so the phone can tell two cars apart without keeping plate numbers.
    private func fingerprint(_ digits: String) -> String {
        let hash = SHA256.hash(data: Data((saved.salt + digits).utf8))
        return hash.prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    func process(_ read: PlateRead, verified: Bool = true) -> ScanOutcome {
        var out = ScanOutcome()
        let car = fingerprint(read.digits)
        let numbers = read.countingNumbers
        var card = CarCard()
        if !verified { card.unverified = true }
        var keepCard = false

        let previous: Int? = saved.target > 0 ? saved.target - 1 : ((saved.laps ?? 0) > 0 ? 999 : nil)
        if numbers.contains(GameStore.label(saved.target)) {
            if saved.findCars.contains(car) {
                out.alreadyUsed = true
            } else {
                out.foundNumber = GameStore.label(saved.target)
                saved.findCars.append(car)
                saved.lastCars = [car]
                saved.skipGivenForLast = false
                let worth = NumberOdds.findPoints(saved.target)
                saved.points += worth
                card.number = out.foundNumber
                card.points += worth
                keepCard = true
                if saved.target >= 999 {
                    // A full lap: big bonus, then the hunt starts again from 000.
                    let lap = (saved.laps ?? 0) + 1
                    saved.laps = lap
                    saved.target = 0
                    saved.findCars = []
                    saved.points += GameStore.lapBonus
                    card.points += GameStore.lapBonus
                    card.lap = lap
                    out.finished = true
                } else {
                    saved.target += 1
                }
            }
        } else if let previous = previous, numbers.contains(GameStore.label(previous)) {
            out.lastNumber = GameStore.label(previous)
            if !saved.lastCars.contains(car) {
                saved.lastCars.append(car)
            }
            if saved.lastCars.count >= GameStore.sightingsForSkip, !saved.skipGivenForLast, saved.skips == 0 {
                saved.skips = 1
                saved.skipGivenForLast = true
                out.skipEarned = true
            }
            out.lastSeen = saved.lastCars.count
        }

        if let rare = read.rarity {
            out.rarity = rare
            if !saved.scoredCars.contains(car) {
                saved.scoredCars.append(car)
                saved.points += rare.points
                out.rarePoints = rare.points
                card.points += rare.points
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
        guard saved.skips > 0, !finished else { return }
        saved.skips -= 1
        if saved.target >= 999 {
            saved.laps = laps + 1
            saved.target = 0
            saved.findCars = []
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

    func reset() {
        saved = Saved()
        save()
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
