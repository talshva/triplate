import Foundation

struct CarInfo: Equatable {
    let make: String
    let model: String
    let color: String
    let year: Int?
}

enum CarState: Equatable {
    case idle
    case loading
    case found(CarInfo)
    case notFound
    /// On the phone's own list, but the registry can't be reached: a real car, details later.
    case listed
    case failed
}

/// Looks a plate up in the Ministry of Transport's open vehicle registry on data.gov.il.
/// The registry returns vehicle details only; it never includes the owner.
enum Registry {
    /// Private and light commercial vehicles first: nearly every car. Then buses and taxis with
    /// motorcycles, then personal imports with heavy trucks. Deregistered vehicles are left out on purpose.
    private static let tables = [
        ["053cea08-09bc-40ec-8f7a-156f0677aff3"],
        ["cf29862d-ca25-4691-84f6-1be60dcb4a1e", "bf9df4e2-d90d-4c0a-a400-19e15af8e95f"],
        ["03adc637-b6fe-402b-9937-7c3d3afc9140", "cd3acc5c-03c3-4c89-9c54-d40f93c0d790"]
    ]
    private static let answers = RegistryAnswers()

    /// For a plate just read. A plate on the phone's own list never waits long: without an answer in two seconds it counts,
    /// and its details come later.
    static func lookup(_ digits: String) async -> CarState {
        guard PlateList.knows(digits) else { return await ask(digits) }
        guard Connection.online else { return .listed }
        let first = await withCheckedContinuation { (reply: CheckedContinuation<CarState, Never>) in
            let once = Once(reply)
            Task { once.answer(await ask(digits)) }
            Task {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                once.answer(.listed)
            }
        }
        if case .failed = first { return .listed }
        return first
    }

    /// The registry itself, however long it takes.
    static func ask(_ digits: String) async -> CarState {
        // Test lab (developer mode only): a forced answer instead of the real registry.
        if let forced = DevLab.forcedLookup() { return forced }
        return await answers.answer(digits)
    }

    /// The first of two answers wins.
    private final class Once: @unchecked Sendable {
        private var reply: CheckedContinuation<CarState, Never>?
        private let lock = NSLock()
        init(_ reply: CheckedContinuation<CarState, Never>) { self.reply = reply }
        func answer(_ state: CarState) {
            lock.lock()
            let waiting = reply
            reply = nil
            lock.unlock()
            waiting?.resume(returning: state)
        }
    }

    /// Asks ahead, while the camera is still making sure of the number.
    static func prefetch(_ digits: String) {
        guard DevLab.forcedLookup() == nil else { return }
        Task { await answers.prefetch(digits) }
    }

    fileprivate static func search(_ digits: String) async -> CarState {
        var failed = false
        for group in tables {
            let found = await withTaskGroup(of: CarState.self) { tasks -> [CarState] in
                for table in group { tasks.addTask { await patient(digits, in: table) } }
                var all: [CarState] = []
                for await answer in tasks { all.append(answer) }
                return all
            }
            for answer in found {
                switch answer {
                case .found: return answer
                case .failed: failed = true
                default: break
                }
            }
        }
        return failed ? .failed : .notFound
    }

    /// The registry often refuses a quick burst of requests; one retry after a pause keeps a real
    /// car from being turned away because of it.
    private static func patient(_ digits: String, in table: String) async -> CarState {
        let answer = await lookup(digits, in: table)
        guard case .failed = answer else { return answer }
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        return await lookup(digits, in: table)
    }

    private static func lookup(_ digits: String, in resource: String) async -> CarState {
        guard let number = Int(digits),
              var parts = URLComponents(string: "https://data.gov.il/api/3/action/datastore_search") else {
            return .failed
        }
        parts.queryItems = [
            URLQueryItem(name: "resource_id", value: resource),
            URLQueryItem(name: "filters", value: "{\"mispar_rechev\":\"\(number)\"}"),
            URLQueryItem(name: "limit", value: "1")
        ]
        guard let url = parts.url else { return .failed }
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 12
            let (data, _) = try await URLSession.shared.data(for: request)
            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let result = root["result"] as? [String: Any],
                  let records = result["records"] as? [[String: Any]] else {
                return .failed
            }
            guard let rec = records.first else { return .notFound }
            func text(_ keys: String...) -> String {
                for key in keys {
                    if let s = rec[key] as? String, !s.trimmingCharacters(in: .whitespaces).isEmpty {
                        return s.trimmingCharacters(in: .whitespaces)
                    }
                    if let n = rec[key] as? NSNumber { return n.stringValue }
                }
                return ""
            }
            let year = Int(text("shnat_yitzur"))
            return .found(CarInfo(make: text("tozeret_nm", "tozeret"), model: text("kinuy_mishari", "degem_nm"),
                                  color: text("tzeva_rechev"), year: year))
        } catch {
            return .failed
        }
    }
}

/// Shares one search between the early question and the real one, and remembers cars already found.
private actor RegistryAnswers {
    private var searches: [String: Task<CarState, Never>] = [:]
    private var lastEarly = Date.distantPast

    func prefetch(_ digits: String) {
        // A plate that is still flickering between numbers shouldn't flood the registry.
        guard searches[digits] == nil, Date().timeIntervalSince(lastEarly) > 1.5 else { return }
        lastEarly = Date()
        begin(digits)
    }

    func answer(_ digits: String) async -> CarState {
        if let early = searches[digits] {
            let answer = await early.value
            if case .failed = answer {} else { return keep(digits, answer) }
        }
        return keep(digits, await begin(digits).value)
    }

    @discardableResult
    private func begin(_ digits: String) -> Task<CarState, Never> {
        if searches.count > 60 { searches.removeAll() }
        let task = Task { await Registry.search(digits) }
        searches[digits] = task
        return task
    }

    /// Only found cars are remembered: anything else is asked again next time.
    private func keep(_ digits: String, _ answer: CarState) -> CarState {
        if case .found = answer {} else { searches[digits] = nil }
        return answer
    }
}

extension CarInfo {
    var isYellow: Bool { color.contains("צהוב") }
}
