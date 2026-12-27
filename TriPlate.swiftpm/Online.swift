import SwiftUI
import AuthenticationServices
import CryptoKit
#if canImport(FirebaseAuth)
import FirebaseCore
@preconcurrency import FirebaseAuth
@preconcurrency import FirebaseFirestore
#endif

/// One row of the online board.
struct BoardRow: Identifiable, Equatable {
    let id: String
    let nickname: String
    let car: String
    let target: Int
    let laps: Int
    let tiers: [String: Int]
    /// Open skipped numbers, so friends know what else is missing.
    var open: [Int] = []
    /// For the profile page. Missing for players on a version before 24 Dec 2026.
    var points: Int?
    var finds: Int?
    var streak: Int?
    var badges: Int?
    var gear: [String] = []

    var tierCounts: [RareTier: Int] {
        [.legendary: tiers["legendary"] ?? 0, .veryRare: tiers["veryRare"] ?? 0,
         .rare: tiers["rare"] ?? 0, .uncommon: tiers["uncommon"] ?? 0]
    }
}

/// A rare plate on another player's public page.
struct SharedRare: Identifiable {
    let card: CarCard
    let photo: UIImage?
    var id: UUID { card.id }
}

/// Answers once: with the server's reply, or when the wait is over.
/// Only ever touched on the main thread.
private final class FeedbackAnswer: @unchecked Sendable {
    private var waiting: CheckedContinuation<Online.Sent, Never>?
    init(_ waiting: CheckedContinuation<Online.Sent, Never>) { self.waiting = waiting }

    func give(_ result: Online.Sent) {
        waiting?.resume(returning: result)
        waiting = nil
    }
}

/// The opt-in online board: Sign in with Apple, then the player's progress (lap medals, the number
/// being hunted, rare plates per tier) is published to Firestore under players/{uid}.
/// Built only in the Xcode project (it has Firebase); the old Playground package compiles without it.
@MainActor
final class Online: ObservableObject {
    static let shared = Online()

    @Published private(set) var uid: String?
    @Published private(set) var board: [BoardRow] = []
    @Published var problem: String?
    @Published private(set) var busy = false

    var available: Bool {
        #if canImport(FirebaseAuth)
        return FirebaseApp.app() != nil
        #else
        return false
        #endif
    }
    var signedIn: Bool { uid != nil }

    /// The nonce for the Apple request; Firebase checks its hash inside Apple's token.
    private var nonce = ""
    #if canImport(FirebaseAuth)
    private var listener: ListenerRegistration?
    private var authHandle: AuthStateDidChangeListenerHandle?
    #endif

    /// The Dev app talks to the triplate-dev project, the real app to triplate-307f6.
    static func configure() {
        #if canImport(FirebaseAuth)
        #if DEBUG
        let name = "GoogleService-Info-Dev"
        #else
        let name = "GoogleService-Info-Prod"
        #endif
        guard FirebaseApp.app() == nil,
              let path = Bundle.main.path(forResource: name, ofType: "plist"),
              let options = FirebaseOptions(contentsOfFile: path) else { return }
        FirebaseApp.configure(options: options)
        // iOS keeps the sign-in even when the app is deleted. A new install starts signed out.
        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: "installed") {
            if (defaults.string(forKey: "nickname") ?? "").isEmpty { try? Auth.auth().signOut() }
            defaults.set(true, forKey: "installed")
        }
        shared.start()
        #endif
    }

    private func start() {
        #if canImport(FirebaseAuth)
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in self?.uid = user?.uid }
        }
        listen()
        #endif
    }

    // MARK: Sign in with Apple

    func prepare(_ request: ASAuthorizationAppleIDRequest) {
        nonce = Online.randomNonce()
        request.requestedScopes = []
        request.nonce = Online.sha256(nonce)
    }

    func finish(_ result: Result<ASAuthorization, Error>, then publish: @escaping () -> Void) {
        #if canImport(FirebaseAuth)
        switch result {
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code != .canceled { problem = error.localizedDescription }
        case .success(let auth):
            guard let credential = credential(from: auth) else { return }
            busy = true
            Auth.auth().signIn(with: credential) { [weak self] result, error in
                Task { @MainActor in
                    self?.busy = false
                    if let error { self?.problem = error.localizedDescription; return }
                    self?.uid = result?.user.uid
                    publish()
                }
            }
        }
        #endif
    }

    // MARK: Publishing

    private var lastRow = ""

    /// Writes the player's row. The rank sorts the board: lap medals first, then the number hunted.
    func publish(nickname: String, car: String, store: GameStore) {
        #if canImport(FirebaseAuth)
        // Not before the account's own game was checked, or a new phone would overwrite the row with 000.
        guard let uid, CloudSave.shared.ready else { return }
        let name = String(nickname.trimmingCharacters(in: .whitespaces).prefix(24))
        guard !name.isEmpty else { return }
        let t = min(max(store.target, 0), 1000), l = min(max(store.laps, 0), 100)
        let row: [String: Any] = [
            "nickname": name,
            "car": String(car.prefix(20)),
            "target": t,
            "laps": l,
            "rank": l * 1000 + t,
            "tiers": RareTierCounts.online(store.cards),
            "open": Array(store.skipped.prefix(3)),
            "points": store.points,
            "finds": store.totalFinds,
            "streak": store.bestStreak,
            "badges": store.badgesEarned.count,
            "gear": Array(store.gear.prefix(8))
        ]
        // Called after every change in the game; only a row that really differs is written.
        let sent = uid + String(describing: row.sorted { $0.key < $1.key })
        guard sent != lastRow else { return }
        lastRow = sent
        var data = row
        data["updatedAt"] = FieldValue.serverTimestamp()
        Firestore.firestore().collection("players").document(uid).setData(data) { [weak self] error in
            if let error { Task { @MainActor in self?.problem = error.localizedDescription; self?.lastRow = "" } }
        }
        #endif
    }

    /// Keeps the public wall equal to the rare plates in the album: new ones are uploaded once,
    /// and ones no longer in the album (progress cleared) are removed.
    func syncRares(_ cards: [CarCard]) {
        #if canImport(FirebaseAuth)
        guard let uid, CloudSave.shared.ready else { return }
        let key = "sharedRares." + uid
        // One still waiting for its car's details goes up once it has them.
        let wanted = cards.filter { $0.rareHe != nil && $0.waiting != true }
        let wantedIDs = Set(wanted.map { $0.id.uuidString })
        let sent = Set(UserDefaults.standard.stringArray(forKey: key) ?? [])
        let wall = Firestore.firestore().collection("players").document(uid).collection("rares")

        for id in sent.subtracting(wantedIDs) {
            wall.document(id).delete { error in
                if error == nil { Task { @MainActor in Online.mark(id, sent: false, key: key) } }
            }
        }
        for card in wanted {
            let id = card.id.uuidString
            guard !sent.contains(id), !uploading.contains(id) else { continue }
            uploading.insert(id)
            var data: [String: Any] = [
                "kind": card.rareHe ?? "", "kindEn": card.rareEn ?? "",
                "plate": card.plate ?? "", "number": card.number ?? "",
                "points": card.points, "make": card.make, "model": card.model,
                "color": card.color, "year": card.year ?? 0
            ]
            if let photo = PlateCrops.shared(for: card.id) { data["photo"] = photo }
            wall.document(id).setData(data) { [weak self] error in
                Task { @MainActor in
                    self?.uploading.remove(id)
                    if let error { self?.problem = error.localizedDescription } else { Online.mark(id, sent: true, key: key) }
                }
            }
        }
        #endif
    }

    private var uploading: Set<String> = []

    private static func mark(_ id: String, sent: Bool, key: String) {
        var all = Set(UserDefaults.standard.stringArray(forKey: key) ?? [])
        if sent { all.insert(id) } else { all.remove(id) }
        UserDefaults.standard.set(Array(all), forKey: key)
    }

    /// A player's public wall, best plates first.
    func rares(of player: String) async throws -> [SharedRare] {
        if player.hasPrefix("lab") { return LabCrowd.rares }
        #if canImport(FirebaseAuth)
        let snap = try await Firestore.firestore().collection("players").document(player).collection("rares")
            .order(by: "points", descending: true).limit(to: 60).getDocuments()
        return snap.documents.compactMap { doc in
            guard let id = UUID(uuidString: doc.documentID) else { return nil }
            let d = doc.data()
            func text(_ field: String) -> String? {
                let value = d[field] as? String ?? ""
                return value.isEmpty ? nil : value
            }
            var card = CarCard()
            card.id = id
            card.rareHe = text("kind")
            card.rareEn = text("kindEn")
            card.plate = text("plate")
            card.number = text("number")
            card.points = d["points"] as? Int ?? 0
            card.make = text("make") ?? ""
            card.model = text("model") ?? ""
            card.color = text("color") ?? ""
            card.year = (d["year"] as? Int).flatMap { $0 > 0 ? $0 : nil }
            return SharedRare(card: card, photo: (d["photo"] as? Data).flatMap { UIImage(data: $0) })
        }
        #else
        return []
        #endif
    }

    /// Test lab: a full board of pretend players, until the app is closed.
    private(set) var labCrowd = false
    func labFill() {
        labCrowd = true
        board = (board.filter { $0.id == uid } + LabCrowd.players(99)).sorted { ($0.laps, $0.target) > ($1.laps, $1.target) }
    }

    // MARK: Reports

    /// Players and plates this phone reported: hidden here at once, whatever the review decides.
    @Published private(set) var hidden = Set(UserDefaults.standard.stringArray(forKey: "hiddenOnline") ?? [])

    func isHidden(player: String, card: String? = nil) -> Bool {
        hidden.contains(player) || card.map { hidden.contains(player + "_" + $0) } ?? false
    }

    func report(player: String, card: String?) {
        hidden.insert(card.map { player + "_" + $0 } ?? player)
        UserDefaults.standard.set(Array(hidden), forKey: "hiddenOnline")
        #if canImport(FirebaseAuth)
        guard let uid else { return }
        // One report per player or plate; reporting the same thing again is refused by the rules.
        let what = card ?? "profile"
        Firestore.firestore().collection("reports").document("\(uid)_\(player)_\(what)").setData([
            "by": uid, "player": player, "card": what, "at": FieldValue.serverTimestamp()
        ])
        #endif
    }

    // MARK: Feedback

    enum Sent { case sent, later, failed }

    /// Writes a message to the developer under feedback/{uid_number}. It is read in the Firebase console.
    func sendFeedback(kind: String, text: String, more: String, nickname: String, lang: String, photo: String?) async -> Sent {
        #if canImport(FirebaseAuth)
        guard let uid else { return .failed }
        let info = Bundle.main.infoDictionary
        let app = "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
        var system = utsname()
        uname(&system)
        let phone = withUnsafeBytes(of: &system.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        var data: [String: Any] = [
            "by": uid, "nickname": String(nickname.prefix(24)), "kind": kind, "text": text, "more": more,
            "app": app, "ios": UIDevice.current.systemVersion, "phone": phone, "lang": lang,
            "at": FieldValue.serverTimestamp()
        ]
        if let photo { data["photo"] = photo }
        let message = data
        // The number is random, so one that was already used is refused: then another is tried.
        for _ in 0..<3 {
            let note = Firestore.firestore().collection("feedback").document("\(uid)_\(Int.random(in: 0..<1000))")
            let result = await withCheckedContinuation { (waiting: CheckedContinuation<Sent, Never>) in
                let answer = FeedbackAnswer(waiting)
                note.setData(message) { error in
                    DispatchQueue.main.async { answer.give(error == nil ? .sent : .failed) }
                }
                // Offline, Firestore keeps the message and sends it once there is a connection.
                DispatchQueue.main.asyncAfter(deadline: .now() + (photo == nil ? 8 : 20)) { answer.give(.later) }
            }
            if result != .failed { return result }
        }
        #endif
        return .failed
    }

    func unhideAll() {
        hidden = []
        UserDefaults.standard.removeObject(forKey: "hiddenOnline")
    }

    #if canImport(FirebaseAuth)
    nonisolated static func row(_ doc: DocumentSnapshot) -> BoardRow {
        let d = doc.data() ?? [:]
        return BoardRow(id: doc.documentID,
                        nickname: d["nickname"] as? String ?? "",
                        car: d["car"] as? String ?? "truck",
                        target: d["target"] as? Int ?? 0,
                        laps: d["laps"] as? Int ?? 0,
                        tiers: d["tiers"] as? [String: Int] ?? [:],
                        open: d["open"] as? [Int] ?? [],
                        points: d["points"] as? Int, finds: d["finds"] as? Int,
                        streak: d["streak"] as? Int, badges: d["badges"] as? Int,
                        gear: d["gear"] as? [String] ?? [])
    }
    #endif

    /// The top 100, live.
    /// Laps and the number being hunted first; between players at the same number, more points are higher.
    nonisolated static func sorted(_ rows: [BoardRow]) -> [BoardRow] {
        rows.sorted { a, b in
            let x = a.laps * 1000 + a.target, y = b.laps * 1000 + b.target
            if x != y { return x > y }
            if (a.points ?? 0) != (b.points ?? 0) { return (a.points ?? 0) > (b.points ?? 0) }
            return a.id < b.id
        }
    }

    private func listen() {
        #if canImport(FirebaseAuth)
        listener?.remove()
        listener = Firestore.firestore().collection("players")
            .order(by: "rank", descending: true)
            .limit(to: 100)
            .addSnapshotListener { [weak self] snap, error in
                Task { @MainActor in
                    if let error { self?.problem = error.localizedDescription; return }
                    guard self?.labCrowd != true else { return }
                    self?.board = Online.sorted((snap?.documents ?? []).map { Online.row($0) })
                }
            }
        #endif
    }

    #if canImport(FirebaseAuth)
    private func credential(from auth: ASAuthorization) -> AuthCredential? {
        guard let apple = auth.credential as? ASAuthorizationAppleIDCredential,
              let tokenData = apple.identityToken,
              let token = String(data: tokenData, encoding: .utf8) else {
            problem = "Apple sign-in returned no token"
            return nil
        }
        return OAuthProvider.appleCredential(withIDToken: token, rawNonce: nonce, fullName: nil)
    }
    #endif

    /// Signs out on this phone. The row stays on the board, and signing in again picks it up.
    func signOut() {
        #if canImport(FirebaseAuth)
        do {
            try Auth.auth().signOut()
            uid = nil
            problem = nil
        } catch { problem = error.localizedDescription }
        #endif
    }

    /// Deletes the board row and the account (Apple requires a way to do this in the app).
    /// Firebase only deletes an account that signed in moments ago, so the player confirms with Apple first.
    func deleteAccount(_ result: Result<ASAuthorization, Error>, then done: @escaping () -> Void) {
        #if canImport(FirebaseAuth)
        switch result {
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code != .canceled { problem = error.localizedDescription }
        case .success(let auth):
            guard let user = Auth.auth().currentUser, let credential = credential(from: auth) else { return }
            busy = true
            problem = nil
            Task { @MainActor in
                defer { busy = false }
                do {
                    try await user.reauthenticate(with: credential)
                    CloudSave.shared.stop()
                    let row = Firestore.firestore().collection("players").document(user.uid)
                    try await Friends.shared.deleteAll(of: user.uid)
                    try await row.collection("private").document("save").delete()
                    for rare in try await row.collection("rares").getDocuments().documents {
                        try await rare.reference.delete()
                    }
                    let notes = Firestore.firestore().collection("feedback").whereField("by", isEqualTo: user.uid)
                    for note in try await notes.getDocuments().documents {
                        try await note.reference.delete()
                    }
                    try await row.delete()
                    UserDefaults.standard.removeObject(forKey: "sharedRares." + user.uid)
                    try await user.delete()
                    CloudSave.shared.forget()
                    uid = nil
                    done()
                } catch {
                    problem = error.localizedDescription
                    CloudSave.shared.resume(uid: user.uid)
                }
            }
        }
        #endif
    }

    // MARK: Helpers

    private static func randomNonce(length: Int = 32) -> String {
        let chars = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var out = ""
        while out.count < length {
            var byte: UInt8 = 0
            if SecRandomCopyBytes(kSecRandomDefault, 1, &byte) == errSecSuccess, Int(byte) < chars.count * 4 {
                out.append(chars[Int(byte) % chars.count])
            }
        }
        return out
    }

    private static func sha256(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

/// Tier counts as stored online.
extension RareTierCounts {
    static func online(_ cards: [CarCard]) -> [String: Int] {
        let c = counts(cards)
        return ["legendary": c[.legendary] ?? 0, "veryRare": c[.veryRare] ?? 0,
                "rare": c[.rare] ?? 0, "uncommon": c[.uncommon] ?? 0]
    }
}
