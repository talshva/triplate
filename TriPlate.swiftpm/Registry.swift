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
    case failed
}

/// Looks a plate up in the Ministry of Transport's open vehicle registry on data.gov.il.
/// The registry returns vehicle details only; it never includes the owner.
enum Registry {
    /// Private and light commercial vehicles first, then public vehicles (buses, taxis),
    /// personal imports, heavy trucks and motorcycles. Deregistered vehicles are left out on purpose.
    private static let resources = [
        "053cea08-09bc-40ec-8f7a-156f0677aff3",
        "cf29862d-ca25-4691-84f6-1be60dcb4a1e",
        "03adc637-b6fe-402b-9937-7c3d3afc9140",
        "cd3acc5c-03c3-4c89-9c54-d40f93c0d790",
        "bf9df4e2-d90d-4c0a-a400-19e15af8e95f"   // motorcycles
    ]

    static func lookup(_ digits: String) async -> CarState {
        // Test lab (developer mode only): a forced answer instead of the real registry.
        if let forced = DevLab.forcedLookup() { return forced }
        var failed = false
        for resource in resources {
            var answer = await lookup(digits, in: resource)
            if case .failed = answer {
                // The registry often refuses a quick burst of requests; one retry after a pause
                // keeps a real car from being turned away because of it.
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                answer = await lookup(digits, in: resource)
            }
            switch answer {
            case .found(let info): return .found(info)
            case .failed: failed = true
            default: break
            }
        }
        return failed ? .failed : .notFound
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
