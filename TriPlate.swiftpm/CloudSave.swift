import SwiftUI
#if canImport(FirebaseAuth)
import FirebaseCore
@preconcurrency import FirebaseFirestore
#endif

/// Keeps a signed-in player's whole game in their account, so a new phone carries on from the same
/// place. One private document, players/{uid}/private/save, that only the owner can read or write.
///
/// Every saved version has a number (`rev`), and the rules only accept the next number, so two phones
/// can't silently overwrite each other. When both really moved on separately, the player chooses.
@MainActor
final class CloudSave: ObservableObject {
    static let shared = CloudSave()

    /// Both sides of a choice, when the account and this phone hold different games.
    struct Conflict: Equatable {
        let account: Summary
        let phone: Summary
    }
    struct Summary: Equatable {
        let laps: Int
        let target: Int
        let finds: Int
        let points: Int

        init(_ saved: GameStore.Saved) {
            laps = saved.laps ?? 0
            target = min(saved.target, 999)
            finds = saved.cards.filter { $0.number != nil && $0.from == nil }.count
            points = saved.points
        }
    }

    /// True once this phone's game and the account's are known to agree. Until then nothing is
    /// published, so signing in on a new phone can't wipe the player's row or plates.
    @Published private(set) var ready = false
    @Published private(set) var conflict: Conflict?
    @Published private(set) var lastBackup = UserDefaults.standard.object(forKey: "cloud.date") as? Date
    @Published private(set) var problem: String?

    private weak var store: GameStore?
    private var uid: String?
    private var running = false
    private var again = false
    private var timer: Task<Void, Never>?

    /// Called with the store at launch, and whenever the account changes.
    func connect(_ store: GameStore, uid: String?) {
        self.store = store
        guard uid != self.uid else { return }
        self.uid = uid
        ready = false
        conflict = nil
        problem = nil
        timer?.cancel()
        if uid != nil { sync() }
    }

    /// The game changed: save it soon, joining quick changes into one write.
    func changed() { schedule(after: 5) }

    private func schedule(after seconds: Double) {
        guard uid != nil else { return }
        timer?.cancel()
        timer = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.sync()
        }
    }

    /// Leaving the app: finish the save now, with the little extra time iOS allows.
    func syncBeforeSleep() {
        guard uid != nil, store?.edits != syncedEdits else { return }
        endSleepJob()
        sleepJob = UIApplication.shared.beginBackgroundTask { [weak self] in
            Task { @MainActor in self?.endSleepJob() }
        }
        Task { @MainActor in
            await run()
            endSleepJob()
        }
    }

    private var sleepJob = UIBackgroundTaskIdentifier.invalid

    private func endSleepJob() {
        guard sleepJob != .invalid else { return }
        UIApplication.shared.endBackgroundTask(sleepJob)
        sleepJob = .invalid
    }

    func sync() { Task { @MainActor in await run() } }

    // MARK: What this phone last agreed on with the account

    private var defaults: UserDefaults { .standard }
    private var syncedUID: String? { defaults.string(forKey: "cloud.uid") }
    private var syncedRev: Int { defaults.integer(forKey: "cloud.rev") }
    private var syncedEdits: Int { defaults.integer(forKey: "cloud.edits") }

    private func agreed(uid: String, rev: Int, edits: Int) {
        defaults.set(uid, forKey: "cloud.uid")
        defaults.set(rev, forKey: "cloud.rev")
        defaults.set(edits, forKey: "cloud.edits")
        conflict = nil
        problem = nil
        ready = true
    }

    private func backedUp() {
        lastBackup = Date()
        defaults.set(lastBackup, forKey: "cloud.date")
    }

    /// Forgets the account on this phone, after it was deleted.
    func forget() {
        timer?.cancel()
        for key in ["cloud.uid", "cloud.rev", "cloud.edits", "cloud.date"] { defaults.removeObject(forKey: key) }
        lastBackup = nil
        ready = false
        conflict = nil
    }

    /// Deleting the account: nothing more may be written.
    func stop() {
        timer?.cancel()
        uid = nil
        ready = false
        conflict = nil
    }

    /// The account wasn't deleted after all: carry on saving.
    func resume(uid: String) {
        guard let store else { return }
        connect(store, uid: uid)
    }

    // MARK: Syncing

    private func run(choice: Choice? = nil) async {
        guard !running else { again = true; return }
        running = true
        await step(choice)
        running = false
        if again {
            again = false
            schedule(after: 1)
        }
    }

    enum Choice { case account, phone }

    /// The player's answer when both sides had moved on.
    func choose(_ choice: Choice) {
        conflict = nil
        Task { @MainActor in await run(choice: choice) }
    }

    private func step(_ choice: Choice?) async {
        #if canImport(FirebaseAuth)
        guard let uid, let store, FirebaseApp.app() != nil else { return }
        // Waiting for the player's answer: only that answer may move things.
        if conflict != nil && choice == nil { return }
        let player = Firestore.firestore().collection("players").document(uid)
        let place = player.collection("private").document("save")
        let device = UIDevice.current.identifierForVendor?.uuidString ?? "unknown"
        do {
            let snap = try await place.getDocument(source: .server)
            guard self.uid == uid else { return }
            let edits = store.edits

            guard snap.exists, let remote = snap.data(), let rev = remote["rev"] as? Int else {
                try await upload(store, to: place, uid: uid, rev: 1, device: device)
                return
            }
            let remoteEdits = remote["edits"] as? Int ?? 0
            // Written by this very phone, from this game or an earlier moment of it.
            let mine = remote["device"] as? String == device && remoteEdits <= edits
                && (syncedUID == uid || syncedUID == nil)
            let unchangedThere = syncedUID == uid && syncedRev == rev
            let unchangedHere = syncedUID == uid && syncedEdits == edits

            if choice == .phone {
                try await matchWall(player, uid: uid, photos: false)
                try await upload(store, to: place, uid: uid, rev: rev + 1, device: device)
            } else if choice == nil && mine && remoteEdits == edits {
                agreed(uid: uid, rev: rev, edits: edits)
            } else if choice == nil && unchangedThere && unchangedHere {
                agreed(uid: uid, rev: rev, edits: edits)
            } else if choice == nil && (mine || unchangedThere) {
                try await upload(store, to: place, uid: uid, rev: rev + 1, device: device)
            } else {
                guard let packed = remote["data"] as? Data,
                      let saved = try? CloudSave.unpack(packed) else {
                    // Most likely saved by a newer version of the app. Never overwrite it.
                    problem = "cloud save can't be read"
                    return
                }
                if choice == .account || unchangedHere || store.isFresh || saved == store.saved {
                    try await matchWall(player, uid: uid, photos: true)
                    guard self.uid == uid else { return }
                    // Something was found while the photos came down: look again from the start.
                    guard choice == .account || store.edits == edits else { again = true; return }
                    // A new phone: the player is known, so don't ask for the name, the terms or the guide again
                    // (a row on the board exists only for players who accepted the terms).
                    if (defaults.string(forKey: "nickname") ?? "").isEmpty,
                       let name = try await player.getDocument(source: .server).data()?["nickname"] as? String {
                        defaults.set(name, forKey: "nickname")
                        defaults.set(true, forKey: "introSeen")
                        defaults.set(true, forKey: "termsAccepted")
                    }
                    guard self.uid == uid else { return }
                    store.adopt(saved)
                    PlateCrops.keep(only: Set(saved.cards.map(\.id)))
                    if let car = remote["car"] as? String { defaults.set(car, forKey: "carStyle") }
                    agreed(uid: uid, rev: rev, edits: store.edits)
                    lastBackup = (remote["savedAt"] as? Timestamp)?.dateValue()
                    defaults.set(lastBackup, forKey: "cloud.date")
                } else {
                    ready = false
                    conflict = Conflict(account: Summary(saved), phone: Summary(store.saved))
                }
            }
        } catch {
            let code = (error as NSError).code
            // 14 unavailable, 4 deadline: no connection. 7 denied: another phone saved a moment ago.
            if ![14, 4].contains(code) { problem = error.localizedDescription }
            schedule(after: 60)
        }
        #endif
    }

    #if canImport(FirebaseAuth)
    private func upload(_ store: GameStore, to place: DocumentReference, uid: String, rev: Int, device: String) async throws {
        let edits = store.edits
        let packed = try CloudSave.pack(store.saved)
        guard self.uid == uid else { return }
        try await place.setData([
            "data": packed,
            "rev": rev,
            "edits": edits,
            "device": device,
            "car": String((defaults.string(forKey: "carStyle") ?? "truck").prefix(20)),
            "savedAt": FieldValue.serverTimestamp()
        ])
        guard self.uid == uid else { return }
        agreed(uid: uid, rev: rev, edits: edits)
        backedUp()
        if store.edits != edits { again = true }
    }

    /// Notes which rare plates are already on the player's online wall, so they aren't sent again,
    /// and brings their photos to this phone when it takes the account's game.
    private func matchWall(_ player: DocumentReference, uid: String, photos: Bool) async throws {
        let wall = try await player.collection("rares").getDocuments(source: .server).documents
        for doc in wall where photos {
            guard let id = UUID(uuidString: doc.documentID), let photo = doc.data()["photo"] as? Data,
                  PlateCrops.image(for: id) == nil else { continue }
            PlateCrops.save(photo, for: id)
        }
        defaults.set(wall.map(\.documentID), forKey: "sharedRares." + uid)
    }
    #endif

    // MARK: Packing

    static func pack(_ saved: GameStore.Saved) throws -> Data {
        let json = try JSONEncoder().encode(saved)
        return try (json as NSData).compressed(using: .zlib) as Data
    }

    static func unpack(_ data: Data) throws -> GameStore.Saved {
        let json = try (data as NSData).decompressed(using: .zlib) as Data
        return try JSONDecoder().decode(GameStore.Saved.self, from: json)
    }
}

/// Shown when the account and this phone hold two different games.
struct CloudChoiceView: View {
    let conflict: CloudSave.Conflict
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            Theme.asphalt.opacity(0.94).ignoresSafeArea()
            VStack(spacing: 16) {
                Text(t("באיזו התקדמות להמשיך?", "Which progress do you want to keep?"))
                    .font(.title2.weight(.heavy))
                    .foregroundColor(Theme.chalk)
                    .multilineTextAlignment(.center)
                Text(t("בחשבון שלכם ובטלפון הזה שמורים שני משחקים שונים. המשחק שלא תבחרו יימחק.",
                       "Your account and this phone hold two different games. The one you don't choose will be deleted."))
                    .foregroundColor(Theme.chalk.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                option(t("המשחק שבחשבון", "The game in your account"), conflict.account, t) {
                    CloudSave.shared.choose(.account)
                }
                option(t("המשחק שבטלפון הזה", "The game on this phone"), conflict.phone, t) {
                    CloudSave.shared.choose(.phone)
                }
            }
            .padding(20)
        }
    }

    private func option(_ title: String, _ game: CloudSave.Summary, _ t: Wording, pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(Theme.chalk)
                    Text(t("\(game.finds) מציאות · \(game.points.formatted()) נקודות",
                           "\(game.finds) finds · \(game.points.formatted()) points"))
                        .font(.subheadline)
                        .foregroundColor(Theme.muted)
                    if game.laps > 0 {
                        Text(t("סיבובים שהושלמו: \(game.laps)", "Laps completed: \(game.laps)"))
                            .font(.subheadline)
                            .foregroundColor(Theme.muted)
                    }
                }
                Spacer(minLength: 0)
                NumberPlate(text: GameStore.label(game.target), size: 26)
            }
            .padding(14)
            .background(Theme.panel)
            .overlay(Rectangle().stroke(Theme.plate, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }
}

/// Tells the cloud save about the account, the game and the app coming and going.
struct CloudHooks: ViewModifier {
    @ObservedObject var store: GameStore
    let publish: () -> Void
    @ObservedObject private var online = Online.shared
    @ObservedObject private var cloud = CloudSave.shared
    @AppStorage("termsAccepted") private var termsAccepted = false
    @Environment(\.scenePhase) private var phase

    init(store: GameStore, publish: @escaping () -> Void) {
        self.store = store
        self.publish = publish
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                if let conflict = cloud.conflict {
                    CloudChoiceView(conflict: conflict)
                        .transition(.opacity)
                }
            }
            .onAppear { cloud.connect(store, uid: online.uid) }
            .onChange(of: online.uid) { uid in cloud.connect(store, uid: uid) }
            .onChange(of: cloud.ready) { ready in
                if ready { publish() }
            }
            .onChange(of: termsAccepted) { _ in publish() }
            .onChange(of: store.edits) { _ in cloud.changed() }
            .onChange(of: phase) { now in
                // Coming back may find progress from another phone; leaving saves what is new.
                if now == .active { cloud.sync() } else if now == .background { cloud.syncBeforeSleep() }
            }
    }
}
