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
    private static let resource = "053cea08-09bc-40ec-8f7a-156f0677aff3"

    static func lookup(_ digits: String) async -> CarState {
        guard let number = Int(digits),
              var parts = URLComponents(string: "https://data.gov.il/api/3/action/datastore_search") else {
            return .failed
        }
        parts.queryItems = [
            URLQueryItem(name: "resource_id", value: resource),
            URLQueryItem(name: "filters", value: "{\"mispar_rechev\":\(number)}"),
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
            func text(_ key: String) -> String {
                if let s = rec[key] as? String { return s.trimmingCharacters(in: .whitespaces) }
                if let n = rec[key] as? NSNumber { return n.stringValue }
                return ""
            }
            let year = (rec["shnat_yitzur"] as? NSNumber)?.intValue ?? Int(text("shnat_yitzur"))
            return .found(CarInfo(make: text("tozeret_nm"), model: text("kinuy_mishari"), color: text("tzeva_rechev"), year: year))
        } catch {
            return .failed
        }
    }
}
