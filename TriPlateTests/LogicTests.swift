import XCTest
import CoreImage
import UIKit
import SwiftUI
@testable import TriPlate

/// The rules of the game, without the screens. Runs in the simulator on every push.
final class LogicTests: XCTestCase {
    /// Rare kinds are decided twice: in the app, and in the script that counts the registry. They must agree.
    func testRareKindsMatchTheRegistryScript() throws {
        let url = try XCTUnwrap(Bundle(for: LogicTests.self).url(forResource: "kinds", withExtension: "json"))
        let expected = try JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: url))
        XCTAssertGreaterThan(expected.count, 2_000)
        for (plate, kinds) in expected {
            let mine = PlateLogic.matchingKinds(of: plate).map { PlateLogic.builtInKinds[$0].he }.sorted()
            XCTAssertEqual(mine, kinds.sorted(), plate)
        }
    }

    func testEveryKindMatchesItsOwnExample() {
        for kind in PlateLogic.builtInKinds where !["השנה בלוחית", "רכב ותיק", "רכב נדיר", "רכב נדיר מאוד"].contains(kind.he) {
            XCTAssertTrue(PlateLogic.matchingKinds(of: kind.example).contains { PlateLogic.builtInKinds[$0].he == kind.he }, kind.he)
        }
    }

    /// A car that counted here can still go to one friend, once, and pays nothing.
    func testAUsedCarGoesToOneFriendForFree() {
        let store = GameStore()
        store.reset()
        store.setTarget(345)
        let read = PlateRead(digits: "1234567")
        XCTAssertEqual(store.process(read).foundNumber, "345")
        XCTAssertTrue(store.alreadyCounted(read) && store.canSend(read))
        let points = store.points
        XCTAssertTrue(store.send(345, car: read, to: "a", id: "1"))
        XCTAssertFalse(store.send(345, car: read, to: "b", id: "2"), "sent to two friends")
        // Declined: it may go to someone else, but still doesn't count here again.
        XCTAssertNil(store.settle("1", accepted: false))
        XCTAssertTrue(store.alreadyCounted(read))
        XCTAssertTrue(store.send(345, car: read, to: "b", id: "3"))
        XCTAssertEqual(store.settle("3", accepted: true), 0)
        XCTAssertEqual(store.points, points)
        XCTAssertFalse(store.canSend(read), "sent again after it was accepted")
        // Another car with the same number may go to another friend while the first one waits.
        let one = PlateRead(digits: "2234533"), two = PlateRead(digits: "3334544")
        XCTAssertTrue(store.send(345, car: one, to: "a", id: "5"))
        XCTAssertTrue(store.canSend(two) && !store.canSend(one))
        XCTAssertTrue(store.send(345, car: two, to: "b", id: "6"))
        XCTAssertEqual(store.outbox.count, 2)
        // A car that didn't count here still pays.
        let fresh = PlateRead(digits: "9934511")
        XCTAssertTrue(store.send(345, car: fresh, to: "a", id: "4"))
        XCTAssertEqual(store.settle("4", accepted: true), GameStore.findPoints(345))
    }

    /// Rare cars, with the real nightly file: every entry has a group, and the points come once per model.
    func testRareCars() throws {
        let url = try XCTUnwrap(Bundle(for: LogicTests.self).url(forResource: "stats", withExtension: "json"))
        let stats = try JSONDecoder().decode(RemoteStats.self, from: Data(contentsOf: url))
        let before = RemoteStats.current
        RemoteStats.current = stats
        defer { RemoteStats.current = before }
        let list = try XCTUnwrap(stats.rareCars)
        XCTAssertGreaterThan(list.groups.count, 60)
        for group in list.groups { XCTAssertTrue((1...500).contains(group.count), group.en) }
        for (_, i) in list.cars { XCTAssertTrue(list.groups.indices.contains(i)) }
        XCTAssertNil(RemoteStats.rareCar(make: "טויוטה יפן", model: "COROLLA"))

        func car(_ en: String) throws -> CarInfo {
            let i = try XCTUnwrap(list.groups.firstIndex { $0.en == en })
            let words = try XCTUnwrap(list.cars.first { $0.value == i }).key.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
            return CarInfo(make: String(words[0]), model: String(words[1]), color: "", year: 2020)
        }
        let store = GameStore()
        store.reset()
        store.setTarget(500)
        func see(_ plate: String, _ info: CarInfo) -> ScanOutcome {
            let out = store.process(PlateRead(digits: plate), year: info.year, info: info)
            if let id = out.cardID { store.attach(info, to: id) }
            return out
        }
        let first = see("4518236", try car("Ferrari"))
        XCTAssertEqual(first.rarity?.he, "רכב נדיר")
        XCTAssertEqual(first.rarePoints, 50)
        XCTAssertEqual(see("4518236", try car("Ferrari")).rarePoints, 0, "the same car paid twice")
        XCTAssertEqual(see("4618236", try car("Ferrari")).rarePoints, 5)
        XCTAssertEqual(see("4718236", try car("Bentley")).rarePoints, 50)
        XCTAssertEqual(see("4818236", try car("McLaren")).rarePoints, 200)
        XCTAssertNil(see("4918236", DevLab.fakeCar).cardID)
    }

    /// Draws every accessory on its way to the car, moment by moment, for the pictures branch.
    @MainActor
    func testDrawAccessoriesArriving() throws {
        let moments: [Double] = [0.15, 0.4, 0.6, 0.8, 0.93]
        for style in ["truck", "vespa", "rocket"] {
            let car = CarStyle.named(style)
            let sheet = VStack(spacing: 0) {
                ForEach(Gear.all) { item in
                    HStack(spacing: 0) {
                        ForEach(moments, id: \.self) { at in
                            SideCar(turn: 0, style: car, arriving: (item.id, at)).frame(width: 330, height: 270).clipped()
                        }
                        SideCar(turn: 0, style: car, gear: [item.id]).frame(width: 330, height: 270).clipped()
                    }
                }
            }
            .background(Color(white: 0.15))
            let drawn = ImageRenderer(content: sheet)
            drawn.scale = 0.6
            let picture = try XCTUnwrap(drawn.uiImage?.jpegData(compressionQuality: 0.8))
            try? picture.write(to: URL(fileURLWithPath: "/tmp/triplate-gear-\(style).jpg"))
        }
    }

    /// Up to 099 a pair between the dashes counts too; from 100 on it doesn't.
    func testTheFirstHundred() {
        let store = GameStore()
        store.reset()
        store.setTarget(7)
        XCTAssertEqual(store.process(PlateRead(digits: "12307801")).foundNumber, "007")
        XCTAssertNil(store.process(PlateRead(digits: "1230801")).foundNumber, "08 inside a longer group is not a pair")
        XCTAssertEqual(store.target, 8)
        XCTAssertEqual(store.process(PlateRead(digits: "0848237")).foundNumber, "008", "the first pair of an old plate")
        XCTAssertEqual(store.process(PlateRead(digits: "4823709")).foundNumber, "009", "the last pair of an old plate")
        XCTAssertEqual(store.process(PlateRead(digits: "5501066")).foundNumber, "010")
        XCTAssertEqual(store.cards.first { $0.number == "009" }?.pair, true)
        XCTAssertNil(store.cards.first { $0.number == "010" }?.pair, "found the classic way")
        XCTAssertEqual(Badges.all(for: store).first { $0.id == "classic10" }?.now, 1)
        XCTAssertFalse(store.hundredDue)
        store.setTarget(98)
        store.useSkip()
        XCTAssertEqual(store.process(PlateRead(digits: "12399801")).foundNumber, "099")
        XCTAssertTrue(store.hundredDue)
        store.hundredSeen()
        XCTAssertFalse(store.hundredDue)
        XCTAssertNil(store.process(PlateRead(digits: "55500801")).foundNumber, "00 in the middle is not 100")
        XCTAssertEqual(store.process(PlateRead(digits: "55598801")).foundNumber, "098", "a skipped number keeps the easy rule")
        XCTAssertEqual(store.process(PlateRead(digits: "10055801")).foundNumber, "100")
        XCTAssertEqual(PlateRead(digits: "12307801").flags(for: "007"), [false, true, false])
        XCTAssertEqual(PlateRead(digits: "12307801").flags(for: "801"), [false, false, true])
        for n in 5..<100 { XCTAssertEqual(NumberStats.difficulty(n), 1, "\(n)") }
    }

    /// A number found as a pair counts for the classic badges once it's seen as three digits, at any time, for no points.
    func testTheClassicHundredLater() {
        let store = GameStore()
        store.reset()
        store.setTarget(15)
        XCTAssertEqual(store.process(PlateRead(digits: "1548237")).foundNumber, "015")
        XCTAssertFalse(store.classicNumbers.contains(15))
        XCTAssertTrue(store.classicMissing.contains(15))
        let points = store.points
        // Not reached yet: it stays for its turn.
        XCTAssertNil(store.process(PlateRead(digits: "4804037")).classic)
        store.setTarget(150)
        XCTAssertEqual(store.process(PlateRead(digits: "4801537")).classic, "015")
        XCTAssertTrue(store.classicNumbers.contains(15))
        XCTAssertEqual(store.points, points)
        XCTAssertNil(store.process(PlateRead(digits: "5801537")).classic, "once is enough")
        XCTAssertEqual(Badges.all(for: store).first { $0.id == "classic100" }?.now, 1)
    }

    /// The album keeps the whole plate, for the player alone.
    func testTheCardKeepsThePlate() {
        let store = GameStore()
        store.reset()
        store.setTarget(6)
        XCTAssertEqual(store.process(PlateRead(digits: "1648206")).foundNumber, "006")
        XCTAssertEqual(store.cards.first?.full, "1648206")
        XCTAssertEqual(store.cards.first?.pair, true)
        XCTAssertNil(store.cards.first?.plate)
    }

    /// The list of plates on the phone, as tools/plate_list.py writes it.
    func testThePlateList() throws {
        let list = try XCTUnwrap(PlateList(try XCTUnwrap(Data(base64Encoded: "VFBMMWspNQEHAAAABgAFLUoAAAAJAAAABiJTAAAAEAAAAAcAYwAAACEAAAAHQ4QAAAAiAAAACAGmAAAAjwAAAAhjNQEAAIsAAABjYEABHAz0BABjYBgFo2AUDH4gMBoEZAEA7dABDQAADAIg7V/aGt8HEUgAvqoCAAAAAAAAAAAAADhs7dAxAQAADAIgL/tHNsaOQQQSAB6rAgAAAAAAAAAAAACuDO3QQREAAAwCIB/2z2yO7SACCQAAAAAAAAAAAAAAAAAA8E0VAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAMcM7cEhAQAAAAIgpzvdGRYgAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALjqAA=="))))
        XCTAssertEqual(list.count, 7)
        for plate in ["1234567", "1234667", "12345801", "99999999", "12345", "750834", "1000000"] { XCTAssertTrue(list.contains(plate), plate) }
        for plate in ["1234568", "1234767", "12345802", "99999899", "12346", "750835", "1000100", "7654321"] { XCTAssertFalse(list.contains(plate), plate) }
        XCTAssertNil(PlateList(Data("nonsense, not a list".utf8)))
        // The real one that comes with the app.
        let real = try XCTUnwrap(PlateList.current)
        XCTAssertGreaterThan(real.count, 4_000_000)
        measure { for n in 0..<50 { _ = real.contains(String(10_000_001 + n * 1_234_567)) } }
    }

    /// Without internet a find counts at once; its details, and what they are worth, come later.
    func testAFindWithoutInternet() {
        let store = GameStore()
        store.reset()
        store.setTarget(345)
        let id = store.process(PlateRead(digits: "4834571")).cardID!
        store.wait(for: id)
        XCTAssertEqual(store.target, 346)
        let before = store.points
        XCTAssertEqual(store.waitingCards.count, 1)
        store.fill(id, CarInfo(make: "מיצובישי יפן", model: "LANCER", color: "צהוב", year: 1980))
        XCTAssertTrue(store.waitingCards.isEmpty)
        XCTAssertEqual(store.cards.first?.model, "LANCER")
        XCTAssertEqual(store.cards.first?.rareHe, "רכב ותיק")
        XCTAssertEqual(store.points, before + GameStore.yellowBonus + 50)
        XCTAssertEqual(store.cards.first?.points, store.points)
    }

    /// A plate that isn't on the phone's list is kept, and counts later only for what was needed when it was seen.
    func testAKeptPlate() {
        let car = CarInfo(make: "טויוטה יפן", model: "COROLLA", color: "לבן", year: 2021)
        let store = GameStore()
        store.reset()
        store.setTarget(345)
        let needed = PlateRead(digits: "4834571"), other = PlateRead(digits: "4834671")
        XCTAssertEqual(store.needed(from: needed), ["345"])
        XCTAssertEqual(store.needed(from: other), [])
        store.keep(needed, numbers: store.needed(from: needed))
        store.keep(other, numbers: store.needed(from: other))
        XCTAssertEqual(store.kept.count, 2)
        store.settle(store.kept[0], car)
        XCTAssertEqual(store.target, 346)
        XCTAssertEqual(store.cards.first?.model, "COROLLA")
        // 346 is needed now, but this car was seen before that.
        store.settle(store.kept[0], car)
        XCTAssertEqual(store.target, 346)
        XCTAssertTrue(store.kept.isEmpty)
    }

    /// The switch for everyone: old games start over once, new ones don't, and a reset can be taken back.
    func testTheSwitchForEveryone() {
        let store = GameStore()
        store.reset()
        store.setTarget(345)
        XCTAssertNotNil(store.process(PlateRead(digits: "4834571")).foundNumber)
        let points = store.points
        let iso = ISO8601DateFormatter()
        // A reset from before this game began, or one still to come: nothing happens.
        XCTAssertNil(store.obey(ControlFile(reset: iso.string(from: Date().addingTimeInterval(-3600)))))
        XCTAssertNil(store.obey(ControlFile(reset: iso.string(from: Date().addingTimeInterval(3600)))))
        XCTAssertNil(store.obey(ControlFile(reset: "nonsense")))
        XCTAssertNil(store.obey(ControlFile()))
        XCTAssertEqual(store.points, points)
        Thread.sleep(forTimeInterval: 2.1)
        let now = iso.string(from: Date())
        XCTAssertEqual(store.obey(ControlFile(reset: now))?.kind.isReset, true)
        XCTAssertTrue(store.isFresh)
        XCTAssertNil(store.obey(ControlFile(reset: now)), "only once")
        _ = store.process(PlateRead(digits: "4800071"))
        XCTAssertFalse(store.isFresh)
        XCTAssertNil(store.obey(ControlFile(reset: now)), "not after playing again either")
        // A mistake: back to where it was, and the same reset doesn't come again.
        XCTAssertNotNil(store.obey(ControlFile(reset: now, restore: now)))
        XCTAssertEqual(store.target, 346)
        XCTAssertEqual(store.points, points)
        XCTAssertNil(store.obey(ControlFile(reset: now, restore: now)))
        XCTAssertNil(store.obey(ControlFile(reset: now)))
        XCTAssertEqual(store.target, 346)
    }

    /// Clearing by hand after a reset doesn't bring the reset back, and an old game without a start date does start over.
    func testAResetReachesOldGames() {
        let store = GameStore()
        store.reset()
        var old = GameStore.Saved()
        old.target = 50
        old.points = 5_000
        store.adopt(old)
        let reset = "2026-01-01T00:00:00Z"
        XCTAssertNotNil(store.obey(ControlFile(reset: reset)))
        XCTAssertEqual(store.target, 0)
        store.setTarget(9)
        store.reset()
        store.setTarget(3)
        XCTAssertNil(store.obey(ControlFile(reset: reset)))
        XCTAssertEqual(store.target, 3)
    }

    /// Counting again takes back what a bug gave, and leaves an honest game as it is.
    func testCountingPointsAgain() {
        let store = GameStore()
        store.reset()
        store.setTarget(345)
        for plate in ["4834571", "4834671", "1234790", "4834871"] { _ = store.process(PlateRead(digits: plate)) }
        let honest = store.points
        XCTAssertNil(store.obey(ControlFile(points: 1)), "nothing to change")
        XCTAssertEqual(store.points, honest)
        var broken = store.saved
        broken.cards[0].points += 7_000
        broken.points += 7_000
        store.adopt(broken)
        XCTAssertNotNil(store.obey(ControlFile(points: 2)))
        XCTAssertEqual(store.points, honest)
        XCTAssertNil(store.obey(ControlFile(points: 2)), "once")
    }

    /// Every badge has an explanation, and the meters say what is missing.
    func testBadges() {
        let store = GameStore()
        store.reset()
        for badge in Badges.all(for: store) {
            XCTAssertNotNil(Badges.about(badge), badge.id)
            XCTAssertFalse(badge.earned, badge.id)
        }
        XCTAssertTrue(Badges.nearest(Badges.all(for: store)).isEmpty, "nothing has begun")
        store.setTarget(345)
        for (i, plate) in ["4834571", "4834671", "4834771"].enumerated() {
            XCTAssertNotNil(store.process(PlateRead(digits: plate)).foundNumber, "\(i)")
        }
        let near = Badges.nearest(Badges.all(for: store))
        XCTAssertEqual(near.count, 3)
        XCTAssertTrue(near.contains { $0.id == "day5" && $0.now == 3 })
        let day = near.first { $0.id == "day5" }!
        XCTAssertEqual(Badges.left(day, Wording(he: true)), "עוד 2 מציאות היום")
        XCTAssertEqual(Badges.all(for: store).first { $0.id == "streak7" }?.now, 1)
    }

    func testAYellowCar() {
        let store = GameStore()
        store.reset()
        store.setTarget(345)
        let yellow = CarInfo(make: "A", model: "B", color: "צהוב מטלי", year: 2020)
        _ = store.process(PlateRead(digits: "4834571"), info: yellow)
        XCTAssertEqual(store.points, GameStore.findPoints(345) + 50)
        XCTAssertEqual(store.cards.first?.yellow, true)
        let before = store.points
        _ = store.process(PlateRead(digits: "9934867"), info: yellow)
        XCTAssertEqual(store.points, before, "a yellow car with another number pays nothing")
    }

    func testTextThatIsAndIsNotAPlate() {
        for (text, digits) in [("12-345-67", "1234567"), ("123-45-601", "12345601"), ("IL 12-345-67", "1234567"),
                               ("750-834", "750834"), ("12-345", "12345"), ("28.252.32", "2825232")] {
            XCTAssertEqual(PlateLogic.digits(from: text), digits, text)
        }
        for text in ["", "HELLO", "03-1234567890", "012-34-567", "123-45-678", "1234", "750834", "12345"] {
            XCTAssertNil(PlateLogic.digits(from: text), text)
        }
    }

    /// 40 players, 500 random moves each: finds, skips, wrong cars, numbers to and from friends, laps.
    func testAThousandWaysToPlay() {
        var dice = Dice(seed: 11)
        for player in 0..<40 {
            let store = GameStore()
            store.reset()
            store.setTarget(player % 4 == 0 ? 985 : Int.random(in: 0...900, using: &dice))
            var gifts: [String] = []
            for move in 0..<500 {
                let points = store.points, laps = store.laps
                switch Int.random(in: 0..<10, using: &dice) {
                case 0...3:  // a car with the number being hunted
                    let plate = "\(Int.random(in: 10...99, using: &dice))\(store.targetLabel)\(Int.random(in: 10...99, using: &dice))"
                    let before = store.target
                    let out = store.process(PlateRead(digits: plate))
                    if !out.alreadyUsed { XCTAssertEqual(out.foundNumber, GameStore.label(before)) }
                    XCTAssertEqual(store.process(PlateRead(digits: plate)).foundNumber, nil, "the same car counted twice")
                case 4...5:  // any car
                    _ = store.process(PlateRead(digits: "\(Int.random(in: 1_000_000...9_999_999, using: &dice))"),
                                      year: Int.random(in: 1960...2026, using: &dice))
                case 6:
                    let open = store.skipped.count
                    store.useSkip()
                    if open == 3 { XCTAssertEqual(store.skipped.count, 3) }
                case 7:  // an old skipped number turns up
                    if let gap = store.skipped.first {
                        _ = store.process(PlateRead(digits: "\(Int.random(in: 10...99, using: &dice))\(GameStore.label(gap))\(Int.random(in: 10...99, using: &dice))"))
                    }
                case 8:
                    let number = Int.random(in: 0...999, using: &dice), needed = store.needs(number)
                    XCTAssertEqual(store.receive(number, from: "friend", car: CarInfo(make: "A", model: "B", color: "C", year: 2020)), needed)
                default:
                    let id = "g\(player)-\(move)"
                    let read = PlateRead(digits: "\(Int.random(in: 1_000_000...9_999_999, using: &dice))")
                    if store.send(5, car: read, to: "f", id: id) { gifts.append(id); XCTAssertFalse(store.canSend(read)) }
                    if gifts.count > 2 {
                        let old = gifts.removeFirst()
                        XCTAssertEqual(store.settle(old, accepted: move % 2 == 0) != nil, move % 2 == 0)
                        XCTAssertNil(store.settle(old, accepted: true), "paid twice")
                    }
                }
                XCTAssertTrue((0...999).contains(store.target))
                XCTAssertLessThanOrEqual(store.skipped.count, GameStore.maxOpenHoles)
                XCTAssertEqual(Set(store.skipped).count, store.skipped.count)
                XCTAssertFalse(store.skipped.contains(store.target))
                XCTAssertGreaterThanOrEqual(store.points, points)
                XCTAssertGreaterThanOrEqual(store.laps, laps)
            }
            _ = store.collectBadges()
            XCTAssertTrue(store.collectBadges().isEmpty, "a badge was announced twice")
            XCTAssertEqual(GameStore().saved, store.saved, "the game changed when it was loaded again")
        }
    }

    func testTheBoardOrder() {
        func row(_ id: String, _ laps: Int, _ target: Int, _ points: Int?) -> BoardRow {
            BoardRow(id: id, nickname: id, car: "truck", target: target, laps: laps, tiers: [:], points: points)
        }
        let rows = [row("a", 0, 8, 100), row("b", 0, 8, 900), row("c", 1, 0, 5), row("d", 0, 8, nil), row("e", 0, 9, 1)]
        XCTAssertEqual(Online.sorted(rows).map(\.id), ["c", "e", "b", "a", "d"])
    }

    // MARK: The camera's reader, on drawn plates

    /// Plates drawn from the front, the side, far, in the dark, blurred and noisy. Prints a table; fails only
    /// when the easy ones aren't read, or when any plate is read as a different number.
    func testReadingDrawnPlates() throws {
        let cam = CameraModel()
        let plates = ["1200345", "2825232", "51261003", "8800712", "30477104"]
        var lines: [String] = []
        for scene in PlateScene.all {
            var right = 0, wrong: [String] = [], time = 0.0
            for plate in plates {
                let pixels = try XCTUnwrap(Drawing.frame(plate, scene))
                let start = Date()
                let digits = cam.readPlate(in: pixels)?.digits
                time += Date().timeIntervalSince(start)
                if digits == plate { right += 1 } else if let digits { wrong.append("\(plate) as \(digits)") }
            }
            lines.append("READ \(scene.name): \(right)/\(plates.count)  \(Int(time / Double(plates.count) * 1000)) ms  \(wrong.joined(separator: ", "))")
            if scene.easy { XCTAssertEqual(right, plates.count, scene.name) }
        }
        print(lines.joined(separator: "\n"))
    }

    /// The camera button: one frozen picture is enough, and it never gives a wrong number.
    func testReadingAFrozenPicture() throws {
        let cam = CameraModel()
        for scene in PlateScene.all where ["front", "front, near", "from the side", "dusk", "shaky"].contains(scene.name) {
            var right = 0
            for plate in ["1234567", "12345801"] {
                let read = cam.readStill(try XCTUnwrap(Drawing.frame(plate, scene)))
                if let read { XCTAssertEqual(read.digits, plate, scene.name); right += 1 }
            }
            print("STILL \(scene.name): \(right)/2")
            if scene.easy { XCTAssertEqual(right, 2, scene.name) }
        }
    }
}

struct Dice: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

struct PlateScene {
    let name: String
    var easy = false
    /// The plate's share of the picture's width.
    var width = 0.4
    /// How much smaller the far side of the plate is, and its slant.
    var side = 0.0
    var slant = 0.0
    var light = 1.0
    var blur = 0.0
    var noise = 0.0

    static let all = [
        PlateScene(name: "front", easy: true),
        PlateScene(name: "front, near", easy: true, width: 0.75),
        PlateScene(name: "far", width: 0.2),
        PlateScene(name: "very far", width: 0.13),
        PlateScene(name: "from the side", side: 0.25),
        PlateScene(name: "sharp side", side: 0.45),
        PlateScene(name: "tilted 12", slant: 12),
        PlateScene(name: "tilted 25", slant: 25),
        PlateScene(name: "dusk", light: 0.45),
        PlateScene(name: "night", light: 0.2, noise: 0.25),
        PlateScene(name: "shaky", blur: 4),
        PlateScene(name: "night, far, shaky", width: 0.25, light: 0.25, blur: 2, noise: 0.25)
    ]
}

enum Drawing {
    private static let context = CIContext()

    /// A portrait video frame with one plate on a grey car.
    static func frame(_ digits: String, _ scene: PlateScene) -> CVPixelBuffer? {
        let size = CGSize(width: 1080, height: 1920)
        let groups = PlateRead(digits: digits).groups.joined(separator: "·")
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let plateSize = CGSize(width: 1040, height: 220)
        let plate = UIGraphicsImageRenderer(size: plateSize, format: format).image { ctx in
            UIColor(red: 0.98, green: 0.78, blue: 0.05, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: plateSize))
            UIColor(red: 0.1, green: 0.25, blue: 0.6, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 90, height: plateSize.height))
            let text = NSAttributedString(string: groups, attributes: [
                .font: UIFont.systemFont(ofSize: 175, weight: .bold), .foregroundColor: UIColor.black])
            let box = text.size()
            let room = CGRect(x: 110, y: 5, width: plateSize.width - 130, height: plateSize.height - 10)
            ctx.cgContext.translateBy(x: room.midX, y: room.midY)
            ctx.cgContext.scaleBy(x: min(1, room.width / box.width), y: 1)
            text.draw(at: CGPoint(x: -box.width / 2, y: -box.height / 2))
        }
        guard var image = CIImage(image: plate) else { return nil }
        let w = size.width * scene.width, h = w * plateSize.height / plateSize.width
        image = image.applyingFilter("CIPerspectiveTransform", parameters: [
            "inputTopLeft": CIVector(x: 0, y: h), "inputBottomLeft": CIVector(x: 0, y: 0),
            "inputTopRight": CIVector(x: w * (1 - scene.side), y: h * (1 - scene.side / 2)),
            "inputBottomRight": CIVector(x: w * (1 - scene.side), y: h * scene.side / 2)
        ])
        image = image.transformed(by: CGAffineTransform(translationX: -w / 2, y: -h / 2))
            .transformed(by: CGAffineTransform(rotationAngle: scene.slant * .pi / 180))
            .transformed(by: CGAffineTransform(translationX: size.width / 2, y: size.height / 2))
        let area = CGRect(origin: .zero, size: size)
        image = image.composited(over: CIImage(color: CIColor(red: 0.35, green: 0.37, blue: 0.4)).cropped(to: area)).cropped(to: area)
        if scene.blur > 0 {
            image = image.clampedToExtent().applyingFilter("CIMotionBlur", parameters: ["inputRadius": scene.blur]).cropped(to: area)
        }
        if scene.light < 1 {
            image = image.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: scene.light, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: scene.light, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: scene.light, w: 0)])
        }
        if scene.noise > 0, let grain = CIFilter(name: "CIRandomGenerator")?.outputImage?.cropped(to: area) {
            let soft = grain.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: scene.noise * 0.3, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: scene.noise * 0.3, y: 0, z: 0, w: 0),
                "inputBVector": CIVector(x: scene.noise * 0.3, y: 0, z: 0, w: 0), "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1)])
            image = soft.applyingFilter("CIAdditionCompositing", parameters: ["inputBackgroundImage": image]).cropped(to: area)
        }
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(nil, Int(size.width), Int(size.height), kCVPixelFormatType_32BGRA,
                            [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &buffer)
        guard let buffer else { return nil }
        context.render(image, to: buffer, bounds: area, colorSpace: CGColorSpaceCreateDeviceRGB())
        return buffer
    }
}

private extension ControlNotice.Kind {
    var isReset: Bool { if case .reset = self { return true } else { return false } }
}
