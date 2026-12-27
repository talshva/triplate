import CryptoKit
import Foundation

/// A sticker in the album: the three digits that counted, the time and the car's details.
/// The full plate number is for the player alone (Tal, 27 Dec); only rare plates are shown to others.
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
    /// The full plate, on rare cards only: this one is shown to other players.
    var plate: String?
    /// The full plate of a number found, for the player's own album. Never sent to the board. Older cards have none.
    var full: String?
    /// Found the easy way, as a pair of digits (15 for 015).
    var pair: Bool?
    /// Counted without internet: the car's details are still to come.
    var waiting: Bool?
    /// Found on a yellow car, with its bonus.
    var yellow: Bool?
    /// Set on the card that completed a lap (999), to the lap number.
    var lap: Int?
    /// True when the plate was not in the registry and the player confirmed it by hand.
    var unverified: Bool?
    /// True when this find filled in a number the player had skipped earlier in the lap.
    var recovered: Bool?
    /// The friend who sent this number. It counts in the hunt, but not as a find, and earns no points.
    var from: String?
}

/// A number sent to a friend, waiting for the answer.
struct SentNumber: Codable, Equatable, Identifiable {
    let id: String
    let to: String
    let number: Int
    /// The car's fingerprint, to free the car again if the friend says no.
    let car: String
    /// The car had already counted for the sender, so it earns no points.
    var free: Bool?
}

/// A plate read without internet, to be checked later.
struct KeptPlate: Codable, Equatable {
    let digits: String
    let date: Date
    /// The numbers it could count for at that moment, when it isn't on the phone's own list. Empty when only the car itself
    /// is still of interest (a rare or veteran one).
    let numbers: [String]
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
    /// A number up to 099, already behind the player, now seen as three digits: it counts for the classic badges.
    var classic: String?
    var cardID: UUID?
}

final class GameStore: ObservableObject {
    /// A full lap's finds come to about 110,000; finishing it adds this. The real prize is the medal.
    static let lapBonus = 9_999
    /// A number found on a yellow car.
    static let yellowBonus = 50

    static func findPoints(_ number: Int) -> Int { NumberStats.points(number) }

    struct Saved: Codable, Equatable {
        var target = 0
        /// The screen between the first hundred and the rest was shown.
        var hundred: Bool?
        /// Completed laps of 000 to 999. Optional so that older saves still load.
        var laps: Int?
        /// Skips bought with points this lap; each one costs more. Optional for older saves.
        var skipsBought: Int?
        /// Skips in the bank. Starts at 5; 3 different cars with the previous number add one.
        var skips = 0  // unused since skips became a window of 3; kept for older saves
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
        /// Numbers sent to friends and not answered yet. Optional for older saves.
        var outbox: [SentNumber]?
        /// Fingerprints of cars already sent to a friend this lap: each goes to one friend only.
        var given: [String]?
        // All optional, so that older saves still load.
        /// Badges already earned: they stay earned, and only new ones are announced.
        var badges: [String]?
        /// Accessories on the car, at most one per place.
        var gear: [String]?
        /// Numbers friends accepted from this player.
        var shared: Int?
        /// The most friends at one time.
        var friends: Int?
        /// Five different cars showed the same number while the next one was being hunted.
        var badLuck: Bool?
        /// Plates read without internet, waiting for the registry.
        var kept: [KeptPlate]?
        /// Numbers up to 099 seen as three digits after they were already found or passed.
        var classic: [Int]?
        /// When this game began. Missing in games from before build 11.
        var started: Date?
        /// The last reset for everyone this game went through (Control.swift).
        var resetSeen: String?
        /// The last time points were counted again for everyone.
        var counted: Int?

        static func new() -> Saved {
            var game = Saved()
            game.started = Date()
            return game
        }
    }

    @Published private(set) var saved: Saved
    /// The card being celebrated on screen right now. Not saved.
    @Published var celebration: UUID?

    private static let key = "triplate.game.v1"
    private static let editsKey = "triplate.edits"

    /// Counts the changes to the game on this phone, so the cloud save knows when there is something new.
    @Published private(set) var edits = UserDefaults.standard.integer(forKey: GameStore.editsKey)
    /// The game as last written to the phone.
    private var written: Saved?

    init() {
        if let data = UserDefaults.standard.data(forKey: GameStore.key),
           let value = try? JSONDecoder().decode(Saved.self, from: data) {
            saved = value
        } else {
            saved = Saved.new()
        }
        written = saved
        RareSeen.shared.start(with: saved.cards)
    }

    /// Nothing played yet on this phone.
    var isFresh: Bool {
        cards.isEmpty && saved.target == 0 && laps == 0 && saved.points == 0 && skipped.isEmpty
    }

    /// Takes the game kept in the player's account.
    func adopt(_ other: Saved) {
        celebration = nil
        saved = other
        // Plates found on another phone aren't news here.
        RareSeen.shared.read(other.cards)
        save()
        Task { @MainActor in Control.shared.obey() }
    }

    private func save() {
        guard saved != written else { return }
        written = saved
        edits += 1
        UserDefaults.standard.set(edits, forKey: GameStore.editsKey)
        if let data = try? JSONEncoder().encode(saved) {
            UserDefaults.standard.set(data, forKey: GameStore.key)
        }
    }

    static func label(_ number: Int) -> String { String(format: "%03d", number) }

    var target: Int { saved.target }
    var finished: Bool { saved.target > 999 }
    var targetLabel: String { GameStore.label(min(saved.target, 999)) }
    var laps: Int { saved.laps ?? 0 }
    /// Skips are a window: up to 3 skipped numbers can be open at once, and finding one frees its place.
    var skips: Int { max(GameStore.maxOpenHoles - skipped.count, 0) }

    /// At most this many skipped numbers may be open at once; finding one frees a place.
    /// Simulated on the registry: it doesn't slow normal play, and stops skipping dozens of hard numbers.
    static let maxOpenHoles = 3
    var holesFull: Bool { skipped.count >= GameStore.maxOpenHoles }

    var points: Int { saved.points }
    /// Cards from before 22 Dec 2026 for plates the registry didn't know stay in the save but are never shown.
    var cards: [CarCard] { saved.cards.filter { $0.unverified != true } }
    var lastSeen: Int { saved.lastCars.count }

    /// A one-way fingerprint, so the phone can tell two cars apart without keeping plate numbers.
    private func fingerprint(_ digits: String) -> String {
        let hash = SHA256.hash(data: Data((saved.salt + digits).utf8))
        return hash.prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    /// The best rare kind of a plate and its car.
    static func rarity(of read: PlateRead, year: Int?, info: CarInfo?) -> Rarity? {
        // The plate's own pattern, or a veteran car (30+ years, from the registry), whichever is rarer.
        var rarity = read.rarity
        if PlateLogic.isVeteran(year: year), let veteran = PlateLogic.veteranRarity {
            // A veteran always gets its card, unless the plate itself earns a bigger one.
            if !(rarity?.collectible ?? false) || veteran.points > (rarity?.points ?? 0) {
                rarity = veteran
            }
        }
        if let onPlate = PlateLogic.yearRarity(digits: read.digits, year: year),
           onPlate.points > (rarity?.points ?? 0) {
            rarity = onPlate
        }
        // One of few in Israel, like a Ferrari.
        let few = info.flatMap { RemoteStats.rareCar(make: $0.make, model: $0.model) }
        if let kind = PlateLogic.rareCarKinds(few).first, kind.points > (rarity?.points ?? 0) {
            rarity = Rarity(points: kind.points, oneIn: kind.oneIn, he: kind.he, en: kind.en)
        }
        return rarity
    }

    /// Whether a rare kind is the player's first. For rare cars, the first of each make or model is a first.
    private func isFirst(_ rare: Rarity, _ few: RemoteStats.RareCar?, besides card: UUID? = nil) -> Bool {
        let isCar = PlateLogic.isCarKind(rare.he)
        return !cards.contains {
            $0.id != card && $0.rareHe == rare.he && (!isCar || RemoteStats.rareCar(make: $0.make, model: $0.model)?.he == few?.he)
        }
    }

    /// Only for plates the registry knows (or the phone's own list); any other plate never gets here.
    /// A plate checked later gives the moment it was seen, and only the numbers it could count for then.
    func process(_ read: PlateRead, year: Int? = nil, info: CarInfo? = nil, seen: Date? = nil, only: [String]? = nil) -> ScanOutcome {
        var out = ScanOutcome()
        let few = info.flatMap { RemoteStats.rareCar(make: $0.make, model: $0.model) }
        let rarity = GameStore.rarity(of: read, year: year, info: info)
        let car = fingerprint(read.digits)
        let numbers = read.allNumbers.filter { only?.contains($0) ?? true }
        let yellow = info?.isYellow == true
        var card = CarCard()
        if let seen { card.date = seen }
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
                let worth = GameStore.findPoints(saved.target) + (yellow ? GameStore.yellowBonus : 0)
                card.yellow = yellow ? true : nil
                saved.points += worth
                card.number = out.foundNumber
                card.full = read.digits
                card.pair = read.countingNumbers.contains(out.foundNumber ?? "") ? nil : true
                card.points += worth
                keepCard = true
                if saved.target >= 999 {
                    // A full lap: big bonus, then the hunt starts again from 000.
                    let lap = (saved.laps ?? 0) + 1
                    saved.laps = lap
                    saved.target = 0
                    saved.findCars = []
                    saved.given = nil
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
                let worth = GameStore.findPoints(gap) + (yellow ? GameStore.yellowBonus : 0)
                card.yellow = yellow ? true : nil
                saved.points += worth
                card.number = out.foundNumber
                card.full = read.digits
                card.pair = read.countingNumbers.contains(out.foundNumber ?? "") ? nil : true
                card.points += worth
                card.recovered = true
                keepCard = true
            }
        } else if let previous = previous, numbers.contains(GameStore.label(previous)) {
            out.lastNumber = GameStore.label(previous)
            if !saved.lastCars.contains(car) {
                saved.lastCars.append(car)
            }
            out.lastSeen = saved.lastCars.count
            if saved.lastCars.count >= 5 { saved.badLuck = true }
        }

        if let rare = rarity {
            out.rarity = rare
            if !saved.scoredCars.contains(car) {
                // Without its details the car may still turn out to be a rare one: only a real prize uses it up.
                if rare.collectible || info != nil { saved.scoredCars.append(car) }
                let first = isFirst(rare, few)
                let worth = rare.award(first: first)
                saved.points += worth
                out.rarePoints = worth
                card.points += worth
                if rare.collectible {
                    card.rareHe = rare.he
                    card.rareEn = rare.en
                    card.plate = read.digits
                    keepCard = true
                }
            }
        }

        // The classic badges can be completed at any time, with no points: 015 found as a pair counts once it's seen as three digits.
        for number in read.countingNumbers.compactMap({ Int($0) })
        where number < 100 && (number < saved.target || laps > 0) && GameStore.label(number) != out.foundNumber && !classicNumbers.contains(number) {
            saved.classic = (saved.classic ?? []) + [number]
            out.classic = GameStore.label(number)
        }

        if keepCard {
            saved.cards.insert(card, at: 0)
            out.cardID = card.id
            celebration = card.id
        }
        save()
        return out
    }

    // MARK: The first hundred

    /// The hunt has just passed 099: from here the middle pair of a new plate no longer counts.
    var hundredDue: Bool { saved.target >= 100 && laps == 0 && saved.hundred != true }
    func hundredSeen() {
        saved.hundred = true
        save()
    }

    // MARK: Numbers between friends

    var outbox: [SentNumber] { saved.outbox ?? [] }

    /// Numbers friends accepted from this player.
    var sharedCount: Int { saved.shared ?? 0 }
    var mostFriends: Int { saved.friends ?? 0 }

    func noteFriends(_ count: Int) {
        guard count > mostFriends else { return }
        saved.friends = count
        save()
    }

    // MARK: Badges and accessories

    var badgesEarned: Set<String> { Set(saved.badges ?? []) }
    var hadBadLuck: Bool { saved.badLuck ?? false }

    /// Records badges earned since the last look, and returns them.
    func collectBadges() -> [Badge] {
        let new = Badges.all(for: self).filter { $0.earned && !badgesEarned.contains($0.id) }
        guard !new.isEmpty else { return [] }
        saved.badges = (saved.badges ?? []) + new.map(\.id)
        save()
        return new
    }

    var gear: [String] { saved.gear ?? [] }

    /// Accessories just won, waiting for their moment on the screen.
    @Published var newGear: [GearWin] = []

    /// Shown one by one, each with the question whether to put it on. Until then it waits in the garage.
    func win(_ wins: [GearWin]) { newGear += wins.filter { win in !newGear.contains { $0.id == win.id } } }

    func wear(_ item: Gear) {
        saved.gear = gear.filter { Gear.named($0)?.place != item.place } + [item.id]
        save()
    }

    /// Puts an accessory on or takes it off; a new one replaces whatever was in its place.
    func toggle(_ item: Gear) {
        if gear.contains(item.id) {
            saved.gear = gear.filter { $0 != item.id }
        } else {
            saved.gear = gear.filter { Gear.named($0)?.place != item.place } + [item.id]
        }
        save()
    }

    func needs(_ number: Int) -> Bool { number == saved.target || skipped.contains(number) }

    /// A car goes to one friend, once. It may have counted for this player too, but then it earns nothing.
    func canSend(_ read: PlateRead) -> Bool {
        let car = fingerprint(read.digits)
        return !(saved.given ?? []).contains(car) && !outbox.contains { $0.car == car }
    }
    func alreadyCounted(_ read: PlateRead) -> Bool { saved.findCars.contains(fingerprint(read.digits)) }

    /// Uses the car up for a friend. The points come when the friend accepts.
    func send(_ number: Int, car read: PlateRead, to friend: String, id: String) -> Bool {
        guard canSend(read) else { return false }
        let car = fingerprint(read.digits)
        let used = saved.findCars.contains(car)
        if !used { saved.findCars.append(car) }
        saved.given = (saved.given ?? []) + [car]
        saved.outbox = outbox + [SentNumber(id: id, to: friend, number: number, car: car, free: used ? true : nil)]
        save()
        return true
    }

    /// The friend's answer. Returns the points paid, if any; each number is settled only once.
    @discardableResult
    func settle(_ id: String, accepted: Bool) -> Int? {
        guard let sent = outbox.first(where: { $0.id == id }) else { return nil }
        saved.outbox = outbox.filter { $0.id != id }
        var paid: Int?
        if accepted {
            let worth = sent.free == true ? 0 : GameStore.findPoints(sent.number)
            saved.points += worth
            saved.shared = sharedCount + 1
            paid = worth
        } else {
            if sent.free != true { saved.findCars.removeAll { $0 == sent.car } }
            saved.given?.removeAll { $0 == sent.car }
        }
        save()
        return paid
    }

    /// Takes a number a friend found: the hunt moves on, or a skipped number is filled. No points.
    func receive(_ number: Int, from friend: String, car: CarInfo) -> Bool {
        guard needs(number) else { return false }
        var card = CarCard()
        card.number = GameStore.label(number)
        card.from = friend
        card.make = car.make
        card.model = car.model
        card.color = car.color
        card.year = car.year
        if number == saved.target {
            saved.lastCars = []
            if number >= 999 {
                let lap = laps + 1
                saved.laps = lap
                saved.target = 0
                saved.findCars = []
                saved.given = nil
                saved.skipped = []
                saved.points += GameStore.lapBonus
                card.points = GameStore.lapBonus
                card.lap = lap
            } else {
                saved.target += 1
            }
        } else {
            saved.skipped = skipped.filter { $0 != number }
        }
        saved.cards.insert(card, at: 0)
        celebration = card.id
        save()
        return true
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

    // MARK: The classic hundred

    /// Numbers up to 099 seen as three digits: found that way, or seen that way later.
    var classicNumbers: Set<Int> {
        let found = cards.filter { $0.from == nil && $0.pair != true }.compactMap { $0.number.flatMap { Int($0) } }.filter { $0 < 100 }
        return Set(found).union(saved.classic ?? [])
    }

    /// Those already behind the player and still not seen as three digits.
    var classicMissing: [Int] {
        let seen = classicNumbers
        return (0..<(laps > 0 ? 100 : min(saved.target, 100))).filter { !seen.contains($0) }
    }

    // MARK: Without internet

    /// Cards that counted and still wait for the car's details.
    var waitingCards: [CarCard] { saved.cards.filter { $0.waiting == true } }
    var kept: [KeptPlate] { saved.kept ?? [] }

    func wait(for cardID: UUID) {
        guard let index = saved.cards.firstIndex(where: { $0.id == cardID }) else { return }
        saved.cards[index].waiting = true
        save()
    }

    /// The numbers a plate could count for right now.
    func needed(from read: PlateRead) -> [String] {
        guard !alreadyCounted(read) else { return [] }
        let open = Set((finished ? [] : [saved.target]) + skipped).map { GameStore.label($0) }
        return read.allNumbers.filter { open.contains($0) }
    }

    func keep(_ read: PlateRead, numbers: [String]) {
        var list = kept.filter { $0.digits != read.digits }
        list.append(KeptPlate(digits: read.digits, date: Date(), numbers: numbers))
        saved.kept = Array(list.suffix(150))
        save()
    }

    /// The details arrived: they go on the card, with the bonuses they bring. nil: the registry doesn't have it after all;
    /// the card stays, because the find was honest.
    func fill(_ cardID: UUID, _ info: CarInfo?) {
        guard let index = saved.cards.firstIndex(where: { $0.id == cardID }) else { return }
        saved.cards[index].waiting = nil
        guard let info else { save(); return }
        attach(info, to: cardID)
        var card = saved.cards[index]
        guard card.from == nil, let digits = card.full ?? card.plate else { return }
        let before = card.points
        let base = card.number.flatMap { Int($0) }.map { GameStore.findPoints($0) } ?? 0
        let forPattern = card.rareHe == nil ? 0 : max(0, before - base - (card.lap != nil ? GameStore.lapBonus : 0))
        if card.number != nil, info.isYellow, card.yellow != true {
            card.yellow = true
            card.points += GameStore.yellowBonus
        }
        let read = PlateRead(digits: digits)
        let few = RemoteStats.rareCar(make: info.make, model: info.model)
        if let rare = GameStore.rarity(of: read, year: info.year, info: info), rare.collectible, rare.he != card.rareHe {
            // A better kind than the plate's own pattern replaces it; only the difference is added.
            card.points += max(0, rare.award(first: isFirst(rare, few, besides: cardID)) - forPattern)
            card.rareHe = rare.he
            card.rareEn = rare.en
            card.plate = digits
            let car = fingerprint(digits)
            if !saved.scoredCars.contains(car) { saved.scoredCars.append(car) }
        }
        saved.points += card.points - before
        saved.cards[index] = card
        save()
    }

    /// A kept plate was checked: a real one counts as it would have then, if its number is still needed.
    func settle(_ item: KeptPlate, _ info: CarInfo?) {
        saved.kept = kept.filter { $0 != item }
        save()
        guard let info else { return }
        let out = process(PlateRead(digits: item.digits), year: info.year, info: info, seen: item.date, only: item.numbers)
        if let id = out.cardID { attach(info, to: id) }
    }

    func useSkip() {
        guard !finished, !holesFull else { return }
        saved.skipped = (saved.skipped ?? []) + [saved.target]
        if saved.target >= 999 {
            saved.laps = laps + 1
            saved.target = 0
            saved.findCars = []
            saved.given = nil
            saved.skipped = []
            saved.points += GameStore.lapBonus
        } else {
            saved.target += 1
        }
        saved.lastCars = []
        saved.skipGivenForLast = false
        save()
    }

    /// Test lab: every accessory joins the car in turn, or one. Nothing is really won.
    func labGear(_ id: String? = nil) {
        let badges = Badges.all(for: self)
        newGear += Gear.all.filter { id == nil || $0.id == id }.compactMap { item in
            badges.first { $0.id == item.badge }.map { GearWin(gear: item, badge: $0) }
        }
    }

    // TEMP (testing): jump straight to any target. Remove before release.
    func setTarget(_ number: Int) {
        saved.target = min(max(number, 0), 999)
        saved.lastCars = []
        saved.skipGivenForLast = false
        save()
    }

    /// Test lab: as if a bug had given 7,000 points too many on the last card, for the recount to take back.
    func devGiveTooMuch() {
        guard !saved.cards.isEmpty else { return }
        saved.cards[0].points += 7_000
        saved.points += 7_000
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
        Places.shared.deleteAll()
        RareSeen.shared.reset()
        UserDefaults.standard.removeObject(forKey: "plateFlipShown")
        // The better cars have to be earned again.
        UserDefaults.standard.set("truck", forKey: "carStyle")
        newGear = []
        var game = Saved.new()
        game.resetSeen = saved.resetSeen
        game.counted = saved.counted
        saved = game
        save()
    }

    // MARK: Asked of everyone (Control.swift)

    /// Does what the file asks, each thing once, and returns what to tell the player.
    func obey(_ file: ControlFile) -> ControlNotice? {
        if let undo = file.restore, !undo.isEmpty, saved.resetSeen == undo, let before = BeforeReset.bringBack(reset: undo) {
            if before.started != saved.started {
                var game = before
                game.resetSeen = undo
                adopt(game)
                return ControlNotice(kind: .restored)
            }
        }
        if let reset = file.reset, !reset.isEmpty, reset != file.restore, reset != saved.resetSeen, let moment = ISO8601DateFormatter().date(from: reset) {
            // Marked first: a phone with a wrong clock must not start over again and again.
            let old = (saved.started ?? .distantPast) < moment && Date() >= moment
            if old && !isFresh {
                BeforeReset.keep(saved, reset: reset)
                saved.resetSeen = reset
                self.reset()
                return ControlNotice(kind: .reset, he: file.he, en: file.en)
            }
            if Date() >= moment {
                saved.resetSeen = reset
                save()
            }
        }
        if let round = file.points, round > (saved.counted ?? 0) {
            saved.counted = round
            let change = countAgain()
            save()
            if change != 0 { return ControlNotice(kind: .points(change), he: file.he, en: file.en) }
        }
        return nil
    }

    /// Every card's points by today's rules, oldest first, because the first of a rare kind is worth more.
    /// Points without a card, such as numbers sent to friends, stay as they are.
    private func countAgain() -> Int {
        var change = 0
        var seen = Set<String>()
        for index in saved.cards.indices.sorted(by: { saved.cards[$0].date < saved.cards[$1].date }) {
            let card = saved.cards[index]
            guard card.from == nil, card.unverified != true else { continue }
            var worth = card.number.flatMap { Int($0) }.map { GameStore.findPoints($0) } ?? 0
            if card.yellow == true { worth += GameStore.yellowBonus }
            if card.lap != nil { worth += GameStore.lapBonus }
            if let name = card.rareHe {
                guard let kind = PlateLogic.kinds.first(where: { $0.he == name }) else { continue }
                let which = PlateLogic.isCarKind(name) ? RemoteStats.rareCar(make: card.make, model: card.model)?.he ?? "" : ""
                worth += seen.insert(name + "|" + which).inserted ? kind.award : kind.award / 10
            }
            change += worth - card.points
            saved.cards[index].points = worth
        }
        saved.points = max(0, saved.points + change)
        return change
    }

    // MARK: Pace, activity and records

    var skipped: [Int] { saved.skipped ?? [] }

    private var findDates: [Date] { saved.cards.filter { $0.number != nil && $0.from == nil }.map { $0.date } }

    /// Every find so far, across laps.
    var totalFinds: Int { findDates.count }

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

    /// Finds since midnight.
    var todayFinds: Int { findDays[Calendar.current.startOfDay(for: Date())] ?? 0 }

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

    var weekFinds: Int { thisWeek.filter { $0.number != nil && $0.from == nil }.count }
    var weekPoints: Int { thisWeek.reduce(0) { $0 + $1.points } }

    /// Days in a row, ending today or yesterday, with at least one find.
    var streak: Int {
        let calendar = Calendar.current
        let days = Set(saved.cards.filter { $0.number != nil && $0.from == nil }.map { calendar.startOfDay(for: $0.date) })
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
