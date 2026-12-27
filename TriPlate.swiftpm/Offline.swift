import Compression
import Foundation
import Network
import SwiftUI

/// The plates of every vehicle in the registry (tools/plate_list.py), so finds count without internet.
/// Only numbers. A copy comes with the app; about once a week a fresh one is downloaded, on Wi-Fi only.
struct PlateList {
    private let data: Data
    private let series: [Int: (at: Int, size: Int)]
    let day: Int
    let count: Int

    /// The list in use: the downloaded one, or the one that came with the app, whichever is newer.
    private(set) static var current: PlateList? = {
        let copies = [savedFile, Bundle.main.url(forResource: "plates", withExtension: "dat")]
            .compactMap { $0 }.compactMap { try? Data(contentsOf: $0, options: .mappedIfSafe) }.compactMap { PlateList($0) }
        return copies.max { $0.day < $1.day }
    }()

    init?(_ data: Data) {
        func number(_ at: Int, _ bytes: Int) -> Int {
            (0..<bytes).reduce(0) { $0 | Int(data[data.startIndex + at + $1]) << (8 * $1) }
        }
        guard data.count > 14, data.prefix(4) == Data("TPL1".utf8) else { return nil }
        let many = number(12, 2)
        guard data.count >= 14 + 10 * many else { return nil }
        var series: [Int: (at: Int, size: Int)] = [:]
        for i in 0..<many {
            let row = 14 + 10 * i
            let at = number(row + 2, 4), size = number(row + 6, 4)
            guard size > 0, at + size <= data.count else { return nil }
            series[number(row, 1) * 100 + number(row + 1, 1)] = (at, size)
        }
        self.data = data
        self.series = series
        day = number(4, 4)
        count = number(8, 4)
    }

    func contains(_ digits: String) -> Bool {
        guard let plate = Int(digits) else { return false }
        let length = String(plate).count
        guard (5...8).contains(length), let place = series[length * 100 + plate % 100] else { return false }
        let room = length == 8 ? 125_000 : length == 7 ? 12_500 : length == 6 ? 1_250 : 125
        var bits = [UInt8](repeating: 0, count: room)
        let start = data.startIndex + place.at
        let packed = [UInt8](data[start..<start + place.size])
        let got = compression_decode_buffer(&bits, room, packed, packed.count, nil, COMPRESSION_ZLIB)
        let i = plate / 100
        guard got == room, i >> 3 < room else { return false }
        return bits[i >> 3] >> UInt8(i & 7) & 1 == 1
    }

    static func knows(_ digits: String) -> Bool {
        #if DEBUG
        // Automatic tests: every made-up plate is a real one.
        if ProcessInfo.processInfo.environment["TRIPLATE_TEST"] == "offline" { return true }
        #endif
        return current?.contains(digits) ?? false
    }

    // MARK: The weekly copy

    private static let source = URL(string: "https://raw.githubusercontent.com/talshva/triplate/plates/plates.bin")!
    private static var savedFile: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("plates.bin")
    }

    /// The list's age in days.
    private static var age: Int {
        guard let day = current?.day,
              let date = Calendar.current.date(from: DateComponents(year: day / 10_000, month: day / 100 % 100, day: day % 100)) else { return .max }
        return Calendar.current.dateComponents([.day], from: date, to: Date()).day ?? .max
    }

    static func refresh() async {
        guard age >= 7 else { return }
        var request = URLRequest(url: source, timeoutInterval: 60)
        request.allowsExpensiveNetworkAccess = false
        request.allowsConstrainedNetworkAccess = false
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let fresh = PlateList(data), fresh.count > 4_000_000, fresh.day > (current?.day ?? 0) else { return }
        let folder = savedFile.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: savedFile, options: .atomic)
        await MainActor.run { current = fresh }
    }
}

/// Whether the phone has any connection, known without waiting for a request to fail.
enum Connection {
    private static let monitor = NWPathMonitor()
    private(set) static var online = true

    static func start(back: @escaping @MainActor @Sendable () -> Void) {
        monitor.pathUpdateHandler = { path in
            let now = path.status == .satisfied
            Task { @MainActor in
                let returned = now && !online
                online = now
                if returned { back() }
            }
        }
        monitor.start(queue: DispatchQueue(label: "triplate.connection"))
    }
}

/// Finishes what was seen without internet: the details of cards that counted, and plates kept to be checked.
@MainActor
final class CatchUp {
    static let shared = CatchUp()
    private weak var store: GameStore?
    private var running = false

    /// A kept plate was checked and is real: a friend may need its number.
    static let checked = Notification.Name("plateChecked")
    struct Checked { let read: PlateRead; let info: CarInfo }

    func start(_ store: GameStore) {
        guard self.store == nil else { return }
        self.store = store
        Connection.start { self.run() }
        run()
        Task { await PlateList.refresh() }
    }

    func run(after seconds: Double = 0) {
        guard !running else { return }
        running = true
        Task {
            if seconds > 0 { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
            await work()
            running = false
        }
    }

    private func work() async {
        guard let store else { return }
        for card in store.waitingCards {
            guard let digits = card.full ?? card.plate else { continue }
            switch await Registry.ask(digits) {
            case .found(let info): store.fill(card.id, info)
            case .notFound: store.fill(card.id, nil)
            default: return  // still no connection: next time
            }
            // The registry refuses quick bursts.
            try? await Task.sleep(nanoseconds: 700_000_000)
        }
        for item in store.kept {
            let answer = await Registry.ask(item.digits)
            // One celebration at a time.
            while store.celebration != nil { try? await Task.sleep(nanoseconds: 500_000_000) }
            switch answer {
            case .found(let info):
                store.settle(item, info)
                NotificationCenter.default.post(name: CatchUp.checked, object: Checked(read: PlateRead(digits: item.digits), info: info))
            case .notFound: store.settle(item, nil)
            default: return
            }
            try? await Task.sleep(nanoseconds: 700_000_000)
        }
    }
}
