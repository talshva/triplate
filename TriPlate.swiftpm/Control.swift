import SwiftUI

/// What the developer can ask of every copy of the app after it is out: data/control.json in the repo
/// (control-dev.json for TriPlate Dev). For the day a bug gives away points or finds. How to use it: docs/CONTROL.md.
struct ControlFile: Codable, Equatable {
    /// Games started before this moment start over, once. "2026-12-27T20:00:00Z"; empty: nobody does.
    var reset: String?
    /// The same words as `reset`: that reset was a mistake. Whoever had it gets the game from before it back.
    var restore: String?
    /// Raise by one to count everybody's points again from their cards, by the rules of their version.
    var points: Int?
    /// Older builds than this must update before going on.
    var minBuild: Int?
    /// Where the update is.
    var link: String?
    /// Why, in the players' words. Without them there is a general line.
    var he: String?
    var en: String?
}

/// Told to the player after the game changed under their hands.
struct ControlNotice: Equatable {
    enum Kind { case reset, restored, points(Int) }
    let kind: Kind
    var he: String?
    var en: String?

    static func == (a: ControlNotice, b: ControlNotice) -> Bool { "\(a.kind)" == "\(b.kind)" && a.he == b.he && a.en == b.en }
}

@MainActor
final class Control: ObservableObject {
    static let shared = Control()
    @Published var notice: ControlNotice?
    /// This build is too old to go on.
    @Published private(set) var mustUpdate = false
    private(set) var file = ControlFile()
    private weak var store: GameStore?
    private var asked = Date.distantPast

    private static let key = "control"
    private static var source: URL {
        #if DEBUG
        URL(string: "https://raw.githubusercontent.com/talshva/triplate/main/data/control-dev.json")!
        #else
        URL(string: "https://raw.githubusercontent.com/talshva/triplate/main/data/control.json")!
        #endif
    }
    static var build: Int { Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? .max }
    static let fallbackLink = "https://testflight.apple.com/join/4Gym6TpE"

    func start(_ store: GameStore) {
        self.store = store
        // The last file is kept, so being offline is no way around it.
        if let data = UserDefaults.standard.data(forKey: Control.key), let last = try? JSONDecoder().decode(ControlFile.self, from: data) { take(last) }
        check()
    }

    /// At every opening, and on coming back to the app, at most every ten minutes.
    func check() {
        #if DEBUG
        if ProcessInfo.processInfo.environment["TRIPLATE_TEST"] != nil { return }
        #endif
        guard store != nil, Date().timeIntervalSince(asked) > 600 else { return }
        asked = Date()
        Task {
            var request = URLRequest(url: Control.source, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
            request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
            guard let (data, response) = try? await URLSession.shared.data(for: request),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let fresh = try? JSONDecoder().decode(ControlFile.self, from: data) else {
                asked = .distantPast
                return
            }
            UserDefaults.standard.set(data, forKey: Control.key)
            take(fresh)
        }
    }

    func take(_ fresh: ControlFile) {
        file = fresh
        mustUpdate = (fresh.minBuild ?? 0) > Control.build
        obey()
    }

    /// Also after a game arrives from the account: it may be from before a reset.
    func obey() {
        guard let store else { return }
        Task {
            // Never in the middle of a celebration.
            while store.celebration != nil || !store.newGear.isEmpty { try? await Task.sleep(nanoseconds: 500_000_000) }
            if let told = store.obey(file) { notice = told }
        }
    }
}

/// The game as it was before a reset, kept on the phone in case the reset is taken back.
enum BeforeReset {
    private static var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("BeforeReset", isDirectory: true)
    }
    private struct Kept: Codable { let reset: String; let game: GameStore.Saved }

    static func keep(_ game: GameStore.Saved, reset: String) {
        let files = FileManager.default
        try? files.removeItem(at: folder)
        try? files.createDirectory(at: folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(Kept(reset: reset, game: game)).write(to: folder.appendingPathComponent("game.json"), options: .atomic)
        try? files.copyItem(at: PlateCrops.folder, to: folder.appendingPathComponent("PlateCrops"))
        try? files.copyItem(at: Places.file, to: folder.appendingPathComponent("places.json"))
    }

    /// Puts the photos and the map back, and returns the game.
    static func bringBack(reset: String) -> GameStore.Saved? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("game.json")),
              let kept = try? JSONDecoder().decode(Kept.self, from: data), kept.reset == reset else { return nil }
        let files = FileManager.default
        for (from, to) in [("PlateCrops", PlateCrops.folder), ("places.json", Places.file)] {
            let copy = folder.appendingPathComponent(from)
            guard files.fileExists(atPath: copy.path) else { continue }
            try? files.removeItem(at: to)
            try? files.copyItem(at: copy, to: to)
        }
        Places.shared.reload()
        return kept.game
    }
}

/// Over everything: the notice after a change, or the wall of a version that must be updated.
struct ControlView: View {
    @ObservedObject private var control = Control.shared
    @AppStorage("lang") private var lang = "he"
    @Environment(\.openURL) private var openURL

    var body: some View {
        let t = Wording(he: lang == "he")
        ZStack {
            if control.mustUpdate {
                page(icon: "arrow.down.circle.fill", title: t("יש גרסה חדשה", "There's a new version"),
                     text: t("הגרסה הזאת כבר לא מתאימה. עדכנו כדי להמשיך לשחק. ההתקדמות שלכם נשמרת.",
                             "This version no longer fits. Update to go on playing. Your progress is kept."),
                     button: t("לעדכון", "Update")) {
                    if let url = URL(string: control.file.link ?? "") ?? URL(string: Control.fallbackLink) { openURL(url) }
                }
            } else if let notice = control.notice {
                page(icon: icon(notice), title: title(notice, t), text: text(notice, t), button: t("הבנתי", "Got it")) { control.notice = nil }
            }
        }
        .animation(.easeOut(duration: 0.2), value: control.notice)
        .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
    }

    private func icon(_ notice: ControlNotice) -> String {
        switch notice.kind {
        case .reset: return "flag.checkered"
        case .restored: return "arrow.uturn.backward.circle.fill"
        case .points: return "star.fill"
        }
    }

    private func title(_ notice: ControlNotice, _ t: Wording) -> String {
        switch notice.kind {
        case .reset: return t("כולם מתחילים מחדש", "Everyone starts over")
        case .restored: return t("ההתקדמות שלכם חזרה", "Your progress is back")
        case .points: return t("הנקודות חושבו מחדש", "Points were counted again")
        }
    }

    private func text(_ notice: ControlNotice, _ t: Wording) -> String {
        let own = (lang == "he" ? notice.he : notice.en) ?? ""
        switch notice.kind {
        case .reset:
            return own.isEmpty ? t("איפסנו את ההתקדמות של כל השחקנים, ומתחילים שוב מ-000. החברים שלכם נשארו.",
                                   "Every player's progress was reset, and the hunt starts again from 000. Your friends are still here.") : own
        case .restored:
            return t("האיפוס בוטל, והחזרנו את המשחק כמו שהיה לפניו.", "The reset was undone, and your game is as it was before it.")
        case .points(let change):
            let line = t("השינוי אצלכם: \u{2066}\(change > 0 ? "+" : "")\(change.formatted())\u{2069} נקודות. האוסף לא השתנה.",
                         "Your change: \(change > 0 ? "+" : "")\(change.formatted()) points. Your collection didn't change.")
            return own.isEmpty ? line : own + "\n" + line
        }
    }

    private func page(icon: String, title: String, text: String, button: String, action: @escaping () -> Void) -> some View {
        ZStack {
            Theme.asphalt.ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: icon)
                    .font(.system(size: 52, weight: .bold))
                    .foregroundColor(Theme.plate)
                Text(title)
                    .font(.title.weight(.heavy))
                    .foregroundColor(Theme.chalk)
                Text(text)
                    .font(.body)
                    .foregroundColor(Theme.chalk.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: action) {
                    Text(button)
                        .font(.headline)
                        .foregroundColor(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Theme.plate)
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
            }
            .multilineTextAlignment(.center)
            .padding(32)
        }
    }
}
