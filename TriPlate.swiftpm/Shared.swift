import AuthenticationServices
import SwiftUI
import UIKit

enum Theme {
    /// A colour that follows the light or dark appearance.
    private static func dynamic(_ dark: (CGFloat, CGFloat, CGFloat), _ light: (CGFloat, CGFloat, CGFloat)) -> Color {
        Color(UIColor { traits in
            let c = traits.userInterfaceStyle == .light ? light : dark
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }

    static let asphalt = dynamic((0.13, 0.14, 0.17), (0.94, 0.93, 0.90))
    static let panel = dynamic((0.19, 0.21, 0.25), (1.0, 1.0, 1.0))
    static let line = dynamic((0.33, 0.36, 0.42), (0.78, 0.78, 0.80))
    static let chalk = dynamic((0.95, 0.94, 0.90), (0.10, 0.10, 0.12))
    static let muted = dynamic((0.68, 0.70, 0.75), (0.38, 0.40, 0.45))
    /// The plate's yellow, for words and symbols: on a light background it turns to a dark amber that can be read.
    static let accent = dynamic((0.98, 0.79, 0.02), (0.55, 0.40, 0.0))
    // These stay the same in both appearances.
    static let plate = Color(red: 0.98, green: 0.79, blue: 0.02)
    static let signBlue = Color(red: 0.11, green: 0.30, blue: 0.64)
    static let go = Color(red: 0.25, green: 0.78, blue: 0.47)
    /// Numbers that came from friends.
    static let friend = Color(red: 0.38, green: 0.70, blue: 0.98)
    static let ink = Color(red: 0.07, green: 0.07, blue: 0.08)
    static let paper = Color(red: 0.97, green: 0.96, blue: 0.92)
}

/// The appearance chosen in settings: "system", "dark" or "light".
func appearanceScheme(_ appearance: String) -> ColorScheme? {
    switch appearance {
    case "dark": return .dark
    case "light": return .light
    default: return nil
    }
}

/// An Israeli plate: blue band, yellow field, black digits. The groups that count for the game are boxed.
struct PlateView: View {
    let read: PlateRead
    let size: CGFloat
    /// Fills the counting groups with green, to show which digits count.
    var highlight = false
    /// Draws a box around the counting groups.
    var boxes = true
    /// The number found on it: only its own group is boxed.
    var number: String? = nil
    /// How strongly the pairs are marked as counting, 0 to 1.
    var pair: Double = 0

    var body: some View {
        let band = size * 0.62
        let found = number.map { read.flags(for: $0) }
        let flags = found?.contains(true) == true ? found! : read.countingFlags
        let groups = read.groups
        func green(_ i: Int) -> Double { highlight && flags[i] ? 1 : (groups[i].count == 2 ? pair : 0) }
        func frame(_ i: Int) -> Double { boxes && flags[i] ? 1 : (groups[i].count == 2 ? pair : 0) }
        return HStack(spacing: size * 0.08) {
            ForEach(Array(read.groups.enumerated()), id: \.offset) { index, group in
                if index > 0 {
                    Text("-")
                        .font(.system(size: size * 0.8, weight: .heavy, design: .rounded))
                        .foregroundColor(Theme.ink)
                }
                Text(group)
                    .font(.system(size: size, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(Theme.ink)
                    .padding(.horizontal, size * 0.08)
                    .background(Theme.go.opacity(0.75 * green(index)))
                    .overlay(
                        Rectangle()
                            .stroke(Theme.ink, lineWidth: max(1.5, size * 0.06))
                            .opacity(frame(index))
                    )
            }
        }
        .padding(.leading, band + size * 0.3)
        .padding(.trailing, size * 0.3)
        .padding(.vertical, size * 0.14)
        .background(Theme.plate)
        .overlay(alignment: .leading) {
            ZStack {
                Theme.signBlue
                Text("IL")
                    .font(.system(size: size * 0.3, weight: .bold))
                    .foregroundColor(.white)
            }
            .frame(width: band)
        }
        .overlay(Rectangle().stroke(Theme.ink, lineWidth: max(1.5, size * 0.07)))
        .fixedSize()
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// A plate that shows only a three-digit number: the target, or a found number on a card.
struct NumberPlate: View {
    let text: String
    let size: CGFloat

    var body: some View {
        let band = size * 0.5
        return Text(text)
            .font(.system(size: size, weight: .heavy, design: .rounded))
            .monospacedDigit()
            .foregroundColor(Theme.ink)
            .padding(.leading, band + size * 0.3)
            .padding(.trailing, size * 0.3)
            .padding(.vertical, size * 0.1)
            .background(Theme.plate)
            .overlay(alignment: .leading) {
                ZStack {
                    Theme.signBlue
                    Text("IL")
                        .font(.system(size: max(8, size * 0.22), weight: .bold))
                        .foregroundColor(.white)
                }
                .frame(width: band)
            }
            .overlay(Rectangle().stroke(Theme.ink, lineWidth: max(1.5, size * 0.06)))
            .fixedSize()
            .environment(\.layoutDirection, .leftToRight)
    }
}

/// Picks the Hebrew or the English wording.
struct Wording {
    let he: Bool
    func callAsFunction(_ hebrew: String, _ english: String) -> String { he ? hebrew : english }
}

extension Int {
    /// "+50", kept together: inside Hebrew the plus would jump to the other side of the number.
    var plus: String { "\u{2066}+\(formatted())\u{2069}" }
}

extension String {
    /// A player's name after a Hebrew prefix letter: "לנועם", but "ל-tav". Kept as its own run of
    /// text, so a Latin name doesn't turn the rest of the line around.
    var afterPrefix: String {
        let hebrew = unicodeScalars.first.map { (0x05D0...0x05EA).contains($0.value) } ?? true
        return (hebrew ? "" : "-") + "\u{2068}" + self + "\u{2069}"
    }
}

/// The game's logo: a black 999 on a yellow plate with a black outline.
struct LogoPlate: View {
    let size: CGFloat

    var body: some View {
        Text("999")
            .font(.system(size: size, weight: .heavy, design: .rounded))
            .monospacedDigit()
            .foregroundColor(Theme.ink)
            .padding(.horizontal, size * 0.35)
            .padding(.vertical, size * 0.08)
            .background(Theme.plate)
            .overlay(Rectangle().stroke(Theme.ink, lineWidth: max(2, size * 0.1)).padding(2))
            .fixedSize()
            .environment(\.layoutDirection, .leftToRight)
    }
}

/// A small boxed figure with a caption.
struct StatBox: View {
    let value: String
    let caption: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(Theme.chalk)
            Text(caption)
                .font(.caption)
                .foregroundColor(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }
}

/// A car card in the album: the number it advanced, the car, and any rare pattern.
/// The full plate is only on the player's own cards (or as the prize, when it's rare).
struct StickerCard: View {
    let card: CarCard
    var large = false
    /// Another player's card: its photo comes from the board, and it shows no date.
    var shared = false
    var sharedPhoto: UIImage? = nil
    /// A tap on the blue rare line opens that kind, as in the Rare tab.
    var opensKind = false
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        let rare = lang == "he" ? card.rareHe : card.rareEn
        let details = [card.year.map { String($0) } ?? "", card.color].filter { !$0.isEmpty }
        return VStack(spacing: large ? 10 : 6) {
            if let lap = card.lap {
                Text(t("סיבוב \(lap) הושלם!", "Lap \(lap) complete!"))
                    .font((large ? Font.headline : Font.caption).weight(.heavy))
                    .foregroundColor(Theme.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Theme.go)
            }
            if let photo = shared ? sharedPhoto : PlateCrops.image(for: card.id) {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(height: large ? 110 : 52)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .overlay(Rectangle().stroke(Theme.ink, lineWidth: large ? 2 : 1))
            }
            // The whole plate, with a box around the digits that counted. Cards from before 27 Dec have only the number.
            if let plate = card.plate ?? card.full {
                PlateView(read: PlateRead(digits: plate), size: large ? 27 : 16, boxes: card.number != nil, number: card.number)
            } else if let number = card.number {
                // Found as a pair: the plate shows the two digits that were on the car.
                NumberPlate(text: card.pair == true ? String(number.suffix(2)) : number, size: large ? 52 : 28)
                if card.pair == true {
                    Text(verbatim: number)
                        .font((large ? Font.title3 : Font.caption).weight(.bold))
                        .monospacedDigit()
                        .foregroundColor(Theme.ink.opacity(0.75))
                }
            } else {
                Image(systemName: "sparkles")
                    .font(.system(size: large ? 46 : 26, weight: .bold))
                    .foregroundColor(Theme.signBlue)
            }
            Text(card.waiting == true ? t("הפרטים יגיעו כשיהיה חיבור", "Details come when you're online")
                 : card.make.isEmpty ? t("רכב", "Car") : MakeName.display(card.make, model: card.model))
                .font(large ? .title3.weight(.heavy) : .subheadline.weight(.bold))
                .foregroundColor(Theme.ink)
                .multilineTextAlignment(.center)
            if !card.model.isEmpty {
                Text(card.model)
                    .font(large ? .body : .caption)
                    .foregroundColor(Theme.ink.opacity(0.75))
                    .multilineTextAlignment(.center)
            }
            if !details.isEmpty {
                Text(details.joined(separator: " · "))
                    .font(large ? .body : .caption)
                    .foregroundColor(Theme.ink.opacity(0.75))
            }
            if card.yellow == true {
                Text(t("מכונית צהובה · \(GameStore.yellowBonus.plus) נק׳", "Yellow car · +\(GameStore.yellowBonus) pts"))
                    .font((large ? Font.subheadline : Font.caption).weight(.bold))
                    .foregroundColor(Theme.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Theme.plate)
            }
            if let few = RemoteStats.rareCar(make: card.make, model: card.model) {
                Text(lang == "he" ? few.heLine : few.enLine)
                    .font((large ? Font.headline : Font.caption).weight(.heavy))
                    .foregroundColor(Theme.ink)
                    .multilineTextAlignment(.center)
            }
            if opensKind, let name = card.rareHe, let rare {
                KindLink(name: name, title: rare, large: large)
            } else if let rare = rare {
                Text(rare)
                    .font((large ? Font.subheadline : Font.caption).weight(.bold))
                    .foregroundColor(Theme.chalk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Theme.signBlue)
            }
            HStack {
                if !shared { Text(card.date.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: t("he_IL", "en_GB"))))) }
                Spacer()
                Text(card.from.map { t("מ\($0.afterPrefix)", "From \($0)") } ?? t("\(card.points.plus) נק׳", "+\(card.points) pts"))
                    .lineLimit(1)
            }
            .font(.caption.weight(.semibold))
            .foregroundColor(Theme.ink.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
        .padding(large ? 18 : 10)
        .background(Theme.paper)
        .overlay(Rectangle().stroke(Theme.ink, lineWidth: large ? 3 : 2))
    }
}

/// The language switch on the opening screens; later it is a row in settings.
struct LanguageButton: View {
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        Button(lang == "he" ? "EN" : "עב") { lang = lang == "he" ? "en" : "he" }
            .font(.system(size: 15, weight: .bold))
            .foregroundColor(Theme.chalk)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .overlay(Rectangle().stroke(Theme.line, lineWidth: 1.5))
    }
}

/// The bar at the top of every tab: title and settings (rules and language are inside).
struct TopBar<Title: View>: View {
    @EnvironmentObject private var store: GameStore
    @EnvironmentObject private var drive: DriveMonitor
    @State private var showSettings = false
    @AppStorage("lang") private var lang = "he"
    /// Set only in the Collection: opens the player's map.
    private let map: (() -> Void)?
    private let title: Title

    init(map: (() -> Void)? = nil, @ViewBuilder title: () -> Title) {
        self.map = map
        self.title = title()
    }

    var body: some View {
        HStack(spacing: 8) {
            title
            Spacer()
            if let map { barButton("map.fill", action: map).tourSpot(.map) }
            barButton("gearshape.fill") { showSettings = true }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(store)
                .environmentObject(drive)
        }
    }

    private func barButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(Theme.chalk)
                .frame(width: 34, height: 32)
                .overlay(Rectangle().stroke(Theme.line, lineWidth: 1.5))
        }
        .accessibilityLabel(icon == "map.fill" ? (lang == "he" ? "מפה" : "Map") : (lang == "he" ? "הגדרות" : "Settings"))
    }
}

/// The app logo next to its name, used as the Capture tab's title.
struct LogoTitle: View {
    var body: some View {
        HStack(spacing: 8) {
            LogoPlate(size: 15)
            Text("TriPlate")
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundColor(Theme.chalk)
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// A large tab title.
struct TabTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 26, weight: .heavy, design: .rounded))
            .foregroundColor(Theme.chalk)
    }
}

/// Apple's sign-in button is white in the dark appearance and black in the light one, or it disappears.
struct AppleButtonLook: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        // The style is only read when the button is made, so a new appearance makes a new button.
        content
            .signInWithAppleButtonStyle(scheme == .dark ? .white : .black)
            .id(scheme)
    }
}
