import Foundation

/// Registry statistics refreshed every night by a GitHub Action (tools/update_stats.py) and
/// published in the repo as data/stats.json. The app downloads the file at startup, keeps
/// the last good copy on the phone, and falls back to the numbers built into the app.
struct RemoteStats: Codable {
    struct Brand: Codable { let he: String; let en: String }
    struct Fact: Codable { let he: String; let en: String }
    /// One rare-plate kind, by its Hebrew name: how many vehicles have it, and its points.
    struct Rare: Codable { let he: String; let count: Int; let oneIn: Int; let points: Int }

    /// A make or model with few cars in Israel, like Ferrari: how many there are, counted in the registry.
    struct RareCar: Codable, Equatable {
        let he: String
        let en: String
        let count: Int
        var heLine: String { count == 1 ? "\(he) · היחיד בישראל" : "\(he) · רק \(count) בישראל" }
        var enLine: String { count == 1 ? "\(en) · the only one in Israel" : "\(en) · only \(count) in Israel" }
    }
    /// `cars` says which group a registry entry ("make|model", in the registry's own words) belongs to.
    struct RareCars: Codable { let groups: [RareCar]; let cars: [String: Int] }

    let version: String
    let total: Int
    let cars: [Int]
    /// 000 to 099 with the middle pair of new plates. `cars` keeps the older rule. Missing in older files.
    let early: [Int]?
    let brands: [Brand]
    let topBrand: [Int]
    let facts: [Fact]
    /// Missing in files from before rare counts were added.
    let rare: [Rare]?
    /// Missing in files from before rare cars were counted.
    let rareCars: RareCars?

    /// The rare group a car belongs to, if any.
    static func rareCar(make: String, model: String) -> RareCar? {
        guard let list = current?.rareCars, let i = list.cars[make + "|" + model], list.groups.indices.contains(i) else { return nil }
        return list.groups[i]
    }

    var isValid: Bool {
        cars.count == 1000 && (early?.count ?? 100) == 100 && topBrand.count == 1000 && total > 1_000_000
            && topBrand.allSatisfy { $0 >= 0 && $0 < brands.count }
    }

    /// The copy in use, if one has been downloaded; nil means the built-in numbers.
    static var current: RemoteStats? = loadSaved()

    private static let url = URL(string: "https://raw.githubusercontent.com/talshva/triplate/main/data/stats.json")!

    private static var savedFile: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("stats.json")
    }

    private static func loadSaved() -> RemoteStats? {
        guard let data = try? Data(contentsOf: savedFile),
              let stats = try? JSONDecoder().decode(RemoteStats.self, from: data), stats.isValid else { return nil }
        return stats
    }

    /// Downloads the latest file and saves it when it is newer. Returns false when the
    /// file couldn't be fetched (offline, or not published yet).
    @discardableResult
    static func refresh() async -> Bool {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let stats = try? JSONDecoder().decode(RemoteStats.self, from: data), stats.isValid else { return false }
        // Compare the whole file, not the version date: the file can change twice in a day.
        if let saved = try? Data(contentsOf: savedFile), saved == data, current != nil { return true }
        try? data.write(to: savedFile, options: .atomic)
        await MainActor.run { current = stats }
        return true
    }
}
