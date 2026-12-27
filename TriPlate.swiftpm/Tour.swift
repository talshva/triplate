import SwiftUI

/// The tour after the opening screens. The camera page first shows as it is, then goes dark except for the part explained,
/// with dim arrows at the sides. A tap anywhere goes on, at any moment. The tab bar stays lit, with a ring around the open tab.
enum Tour {
    enum Spot: Hashable { case number, albumTabs, map, boardTabs }

    struct Step {
        let tab: Int
        let spot: Spot
        /// Which part of the spot, from its first side (the right in Hebrew): 0 to 1 is all of it.
        var part: ClosedRange<CGFloat> = 0...1
        /// Shows the moving picture of two friends above the words.
        var friends = false
        let he: (title: String, text: String)
        let en: (title: String, text: String)
    }

    static let steps: [Step] = [
        Step(tab: 0, spot: .number,
             he: ("זה המספר שמחפשים", "מכוונים את המצלמה ללוחית של רכב, והיא נקראת באופן אוטומטי."),
             en: ("This is the number to find", "Point the camera at a car's plate and it's read automatically.")),
        Step(tab: 1, spot: .albumTabs, part: 0...0.5,
             he: ("כל מציאה נשמרת כאן", "כרטיס לכל רכב שמצאתם, וקיר עם כל המספרים מ-000 עד 999."),
             en: ("Every find is kept here", "A card for each car you found, and a wall of all the numbers from 000 to 999.")),
        Step(tab: 1, spot: .albumTabs, part: 0.5...1,
             he: ("לוחיות נדירות והישגים", "לוחיות עם דפוס מיוחד ורכבים נדירים שווים יותר נקודות. הישגים נותנים אביזרים לרכב."),
             en: ("Rare plates and badges", "Plates with a special pattern and rare cars are worth more points. Badges give car accessories.")),
        Step(tab: 1, spot: .map,
             he: ("המפה שלכם", "איפה מצאתם כל לוחית."),
             en: ("Your map", "Where you found each plate.")),
        Step(tab: 2, spot: .boardTabs, part: 0...(1.0 / 3),
             he: ("טבלת השיאים", "התחרו מול אנשים נוספים במירוץ ל-999."),
             en: ("The leaderboard", "Compete with other people in the race to 999.")),
        Step(tab: 2, spot: .boardTabs, part: (1.0 / 3)...(2.0 / 3),
             he: ("הפרופיל שלי", "כאן רואים את ההתקדמות ומעצבים את הרכב."),
             en: ("My profile", "See your progress and customize your car here.")),
        // Friends come last, with the number that travels between two cars.
        Step(tab: 2, spot: .boardTabs, part: (2.0 / 3)...1, friends: true,
             he: ("ביחד מוצאים מהר יותר", "הוסיפו חברים: כשאתם רואים מספר שחסר להם, שולחים להם אותו ומקבלים את הנקודות. והם יעזרו לכם באותה דרך."),
             en: ("Faster together", "Add friends: when you spot a number they need, send it and get the points. They'll help you the same way."))
    ]
}

/// Where the explained parts are on the screen.
final class TourSpots: ObservableObject {
    static let shared = TourSpots()
    @Published private var frames: [Tour.Spot: CGRect] = [:]

    fileprivate func set(_ spot: Tour.Spot, _ frame: CGRect) {
        if frames[spot] != frame { frames[spot] = frame }
    }

    /// The lit part of a step, in the screen's own left and right.
    func lit(_ step: Tour.Step, width: CGFloat, he: Bool) -> CGRect? {
        guard var frame = frames[step.spot], frame.width > 0 else { return nil }
        // The map's button is on the left in Hebrew and on the right in English. A mirrored measure is turned back.
        if step.spot == .map, (frame.midX < width / 2) != he { frame.origin.x = width - frame.maxX }
        let from = he ? 1 - step.part.upperBound : step.part.lowerBound
        let share = step.part.upperBound - step.part.lowerBound
        let part = CGRect(x: frame.minX + frame.width * from, y: frame.minY, width: frame.width * share, height: frame.height)
        return part.insetBy(dx: -6, dy: -7)
    }
}

extension View {
    /// A part of the page that the tour explains.
    func tourSpot(_ spot: Tour.Spot) -> some View {
        background(
            GeometryReader { geo in
                let frame = geo.frame(in: .global)
                Color.clear
                    .onAppear { TourSpots.shared.set(spot, frame) }
                    .onChange(of: frame) { TourSpots.shared.set(spot, $0) }
            }
        )
    }
}

/// Everything dark but one part, which glides from place to place.
private struct Shade: Shape {
    var lit: CGRect
    var animatableData: CGRect.AnimatableData {
        get { lit.animatableData }
        set { lit.animatableData = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRoundedRect(in: lit, cornerSize: CGSize(width: 14, height: 14))
        return path
    }
}

private struct Frame: Shape {
    var lit: CGRect
    var animatableData: CGRect.AnimatableData {
        get { lit.animatableData }
        set { lit.animatableData = newValue }
    }

    func path(in rect: CGRect) -> Path { Path(roundedRect: lit, cornerRadius: 14) }
}

/// The dark, under the tab bar.
struct TourShade: View {
    let step: Int
    /// No lit part while the next tab's button is the one to look at.
    let hole: Bool
    @ObservedObject private var spots = TourSpots.shared
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        GeometryReader { geo in
            let lit = spots.lit(Tour.steps[step], width: geo.size.width, he: lang == "he") ?? .zero
            // A little darker while the page under it changes, so the change itself isn't seen.
            let dark = Color.black.opacity(hole ? 0.74 : 0.93)
            ZStack {
                Shade(lit: lit).fill(dark, style: FillStyle(eoFill: true))
                Frame(lit: lit).stroke(Theme.plate, lineWidth: 2.5).opacity(hole ? 1 : 0)
                Frame(lit: lit).fill(dark).opacity(hole ? 0 : 1)
            }
        }
        .ignoresSafeArea()
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// The words, above everything.
struct TourCard: View {
    let step: Int
    /// The page is dark: the words show.
    let dark: Bool
    let next: () -> Void
    let back: () -> Void
    let end: () -> Void
    @ObservedObject private var spots = TourSpots.shared
    @ObservedObject private var friends = Friends.shared
    /// Where the card ends, so the arrows stay clear of it.
    @State private var cardEnd: CGFloat = 0
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        let words = lang == "he" ? Tour.steps[step].he : Tour.steps[step].en
        let last = step == Tour.steps.count - 1
        return GeometryReader { screen in
            let bottom = spots.lit(Tour.steps[step], width: screen.size.width, he: lang == "he")?.maxY ?? 280
            ZStack(alignment: .top) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(perform: next)
                if dark {
                    VStack(alignment: .leading, spacing: 6) {
                        if Tour.steps[step].friends {
                            FriendHandoff(playing: true)
                                .frame(maxWidth: .infinity)
                                .frame(height: 200)
                                .background(Theme.plate.opacity(0.16))
                                .clipped()
                                .padding(.bottom, 6)
                        }
                        Text(words.title)
                            .font(.title3.weight(.heavy))
                            .foregroundColor(Theme.chalk)
                        Text(words.text)
                            .font(.subheadline)
                            .foregroundColor(Theme.chalk.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                        // Only for players who signed in: an invite needs their code.
                        if Tour.steps[step].friends, let code = friends.code {
                            ShareLink(item: Friends.inviteText(code, t)) {
                                Label(t("הזמנת חבר", "Invite a friend"), systemImage: "person.badge.plus")
                                    .font(.headline)
                                    .foregroundColor(Theme.accent)
                                    .padding(.vertical, 6)
                            }
                        }
                        HStack(spacing: 5) {
                            ForEach(0..<Tour.steps.count, id: \.self) { i in
                                Circle()
                                    .fill(i == step ? Theme.plate : Theme.muted.opacity(0.5))
                                    .frame(width: 6, height: 6)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                        .accessibilityHidden(true)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.panel)
                    .overlay(Rectangle().stroke(Theme.plate, lineWidth: 2))
                    .background(
                        GeometryReader { card in
                            let end = card.frame(in: .global).maxY
                            Color.clear
                                .onAppear { cardEnd = end }
                                .onChange(of: end) { cardEnd = $0 }
                        }
                    )
                    .contentShape(Rectangle())
                    .onTapGesture(perform: next)
                    .padding(.horizontal, 18)
                    .padding(.top, max(bottom, 110) + 14)
                    .transition(.opacity)
                    // On and back, at the two edges, halfway down the screen: in Hebrew on is at the left.
                    HStack {
                        if step > 0 {
                            Button(action: back) { TourArrow(icon: "chevron.backward", word: t("הקודם", "Back")) }
                                .accessibilityLabel(t("הקודם", "Back"))
                        }
                        Spacer()
                        let on = last ? t("בואו נשחק", "Let's play") : t("הבא", "Next")
                        Button(action: next) { TourArrow(icon: "chevron.forward", word: on) }
                            .accessibilityLabel(on)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 12)
                    .padding(.top, max(UIScreen.main.bounds.height / 2 - 38, cardEnd + 8))
                    .transition(.opacity)
                }
            }
            .ignoresSafeArea()
        }
        // In the bottom corner, just above the tab bar.
        .overlay(alignment: .bottomLeading) {
            if !last {
                Button(action: end) {
                    Text(t("דלג על הסיור", "Skip the tour"))
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(Color.black.opacity(0.75)))
                        .overlay(Capsule().stroke(Color.white.opacity(0.35), lineWidth: 1))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.leading, 18)
                .padding(.bottom, 92)
            }
        }
    }
}

/// A dim arrow that blinks slowly at the edge of the screen, with a small word above it.
private struct TourArrow: View {
    let icon: String
    let word: String
    @State private var bright = false

    var body: some View {
        VStack(spacing: 6) {
            Text(word)
                .font(.footnote.weight(.semibold))
                .foregroundColor(.white.opacity(0.65))
            Image(systemName: icon)
                .font(.system(size: 34, weight: .bold))
                .foregroundColor(.white)
                .opacity(bright ? 0.6 : 0.12)
        }
        .fixedSize()
        .frame(minWidth: 64, minHeight: 76)
        .contentShape(Rectangle())
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { bright = true }
        }
    }
}
