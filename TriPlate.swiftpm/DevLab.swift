import SwiftUI

/// Developer test lab (developer mode only): force the registry's answer and show any screen
/// on demand, so every state of the app can be checked without going out to the street.
final class DevLab: ObservableObject {
    static let shared = DevLab()

    enum RegistryMode: String, CaseIterable { case auto, found, foundOld, foundRare, notFound, offline }
    enum SplashStatus: String, CaseIterable { case auto, updating, updated, failed }

    /// What the registry answers. Not saved: every launch starts with real lookups.
    @Published var registry: RegistryMode = .auto
    /// What the opening screen says about the data update.
    @Published var splashStatus: SplashStatus = .auto
    /// Ask the root view to play the opening screen again.
    @Published var replaySplash = false
    /// Ask the root view to show the new-car animation for this car.
    @Published var showCar: CarStyle?

    /// The fake car the registry returns in "found" mode.
    static let fakeCar = CarInfo(make: "טויוטה יפן", model: "COROLLA", color: "לבן שנהב", year: 2021)
    /// A veteran car (30+ years old), for the "רכב ותיק" kind.
    static let fakeOldCar = CarInfo(make: "מיצובישי יפן", model: "LANCER", color: "צהוב", year: 1993)

    /// A rare car, in the registry's own words: a Ferrari when the nightly file has one.
    static var fakeRareCar: CarInfo {
        let names = (RemoteStats.current?.rareCars?.cars.keys).map { $0.filter { $0.hasPrefix("פרארי") }.sorted() } ?? []
        let words = (names.first ?? "פרארי|ROMA").split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        return CarInfo(make: words[0], model: words.count > 1 ? words[1] : "", color: "אדום", year: 2021)
    }

    /// The registry answer to use instead of a real lookup, if one is forced.
    static func forcedLookup() -> CarState? {
        guard UserDefaults.standard.bool(forKey: "devMode") else { return nil }
        switch shared.registry {
        case .auto: return nil
        case .found: return .found(fakeCar)
        case .foundOld: return .found(fakeOldCar)
        case .foundRare: return .found(fakeRareCar)
        case .notFound: return .notFound
        case .offline: return .failed
        }
    }
}

/// The test lab section of settings.
struct DevLabSection: View {
    @EnvironmentObject private var store: GameStore
    @ObservedObject private var lab = DevLab.shared
    @AppStorage("lang") private var lang = "he"
    @AppStorage("nickname") private var nickname = ""
    @AppStorage("termsAccepted") private var termsAccepted = false
    /// The reset last tried here, for undoing it.
    @AppStorage("labReset") private var labReset = ""
    let close: () -> Void

    var body: some View {
        let t = Wording(he: lang == "he")
        return VStack(alignment: .leading, spacing: 12) {
            Text(t("מעבדת בדיקות", "Test lab"))
                .font(.headline)
                .foregroundColor(Theme.accent)

            Text(t("תשובת המאגר", "Registry answer"))
                .font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
            Picker("", selection: $lab.registry) {
                Text(t("אמיתי", "Real")).tag(DevLab.RegistryMode.auto)
                Text(t("נמצא", "Found")).tag(DevLab.RegistryMode.found)
                Text(t("ותיק צהוב", "Old, yellow")).tag(DevLab.RegistryMode.foundOld)
                Text(t("נדיר", "Rare")).tag(DevLab.RegistryMode.foundRare)
                Text(t("לא נמצא", "Not found")).tag(DevLab.RegistryMode.notFound)
                Text(t("אין רשת", "Offline")).tag(DevLab.RegistryMode.offline)
            }
            .pickerStyle(.segmented)
            Text(t("קריאה מדומה: בשורה שמתחת למצלמה מקלידים לוחית, והיא עוברת את כל המסלול כאילו צולמה.",
                   "Fake read: type a plate in the row under the camera and it goes through the whole path as if it were filmed."))
                .font(.caption).foregroundColor(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)

            Text(t("התקדמות", "Progress"))
                .font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
            HStack {
                labButton("+1") { store.devAddFinds(1) }
                labButton("+10") { store.devAddFinds(10) }
                labButton("+100") { store.devAddFinds(100) }
                labButton(t("רצף 7 ימים", "7-day streak")) { store.devAddFinds(7, oneADay: true) }
            }
            Text(t("מציאות: \(store.totalFinds) · סיבובים: \(store.laps) · נקודות: \(store.points)",
                   "Finds: \(store.totalFinds) · Laps: \(store.laps) · Points: \(store.points)"))
                .font(.caption).foregroundColor(Theme.chalk)

            Text(t("מסך הפתיחה", "Opening screen"))
                .font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
            Picker("", selection: $lab.splashStatus) {
                Text(t("אמיתי", "Real")).tag(DevLab.SplashStatus.auto)
                Text(t("מעדכן", "Updating")).tag(DevLab.SplashStatus.updating)
                Text(t("עודכן", "Updated")).tag(DevLab.SplashStatus.updated)
                Text(t("נכשל", "Failed")).tag(DevLab.SplashStatus.failed)
            }
            .pickerStyle(.segmented)
            labButton(t("הצגת מסך הפתיחה", "Play the opening screen")) {
                close()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { lab.replaySplash = true }
            }

            Text(t("רכב חדש", "New car"))
                .font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(CarStyle.all) { car in
                    labButton(t(car.he, car.en)) {
                        close()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { lab.showCar = car }
                    }
                }
            }

            Text(t("אביזר חדש", "New accessory"))
                .font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(Gear.all) { item in
                    labButton(t(item.he, item.en)) {
                        close()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { store.labGear(item.id) }
                    }
                }
            }

            Text(t("חברים (צריך להיות מחוברים)", "Friends (signed in only)"))
                .font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
            HStack {
                labButton(t("חבר שמחפש 345", "Friend after 345")) {
                    close()
                    lab.registry = .found
                    Friends.shared.labStart()
                }
                labButton(t("מספר מחבר", "Number from friend")) { close(); Friends.shared.labGift() }
            }

            labButton(t("הרבה שחקנים: 99 בטבלה, 40 חברים", "Crowd: 99 on the board, 40 friends")) {
                close()
                lab.registry = .found
                Online.shared.labFill()
                Friends.shared.labCrowd()
            }

            #if DEBUG
            labButton(t("פיזור כל הכרטיסים על המפה", "Scatter all cards on the map")) { Places.shared.labScatter(store.cards) }
            #endif

            #if DEBUG
            Text(t("מתג לכולם (רק בטלפון הזה)", "The switch for everyone (this phone only)"))
                .font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
            HStack {
                labButton(t("איפוס", "Reset")) { control { $0.reset = ISO8601DateFormatter().string(from: Date()); labReset = $0.reset ?? "" } }
                labButton(t("ביטול איפוס", "Undo it")) { control { $0.reset = labReset; $0.restore = labReset } }
                labButton(t("באג ותיקון", "Bug, fixed")) { store.devGiveTooMuch(); control { $0.points = (store.saved.counted ?? 0) + 1 } }
                labButton(t("חובת עדכון", "Must update")) { control { $0.minBuild = Control.build + 1 } }
            }
            #endif

            Text(t("כניסה מחדש", "First launch"))
                .font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
            HStack {
                labButton(t("כינוי", "Nickname")) { close(); nickname = "" }
                labButton(t("תנאים", "Terms")) { close(); termsAccepted = false }
            }
        }
    }

    #if DEBUG
    private func control(_ change: @escaping (inout ControlFile) -> Void) {
        close()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            var file = ControlFile()
            change(&file)
            Control.shared.take(file)
        }
    }
    #endif

    private func labButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .foregroundColor(Theme.ink)
                .background(Theme.plate)
        }
        .buttonStyle(.plain)
    }
}
