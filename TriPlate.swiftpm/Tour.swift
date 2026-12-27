import SwiftUI

/// The tour after the opening screens: it walks through the three tabs by itself, one tap anywhere for each step.
/// The page goes dark except for the part explained; the tab bar stays lit, with a ring around the open tab.
enum Tour {
    struct Step {
        let he: (title: String, text: String)
        let en: (title: String, text: String)
        /// How far the lit part reaches above and below its spot.
        let above: CGFloat
        let below: CGFloat
    }

    /// In the order of the tabs: Capture, Collection, Leaderboard.
    static let steps = [
        Step(he: ("זה המספר שמחפשים", "מכוונים את המצלמה ללוחית של רכב, והיא נקראת לבד. בלי ללחוץ על כלום."),
             en: ("This is the number to find", "Point the camera at a car's plate and it's read by itself. Nothing to press."),
             above: 6, below: 8),
        Step(he: ("כל מציאה נשמרת כאן", "הכרטיסים, הקיר עם כל המספרים, הלוחיות הנדירות וההישגים. למעלה: המפה שלכם."),
             en: ("Every find is kept here", "Your cards, the wall of all the numbers, rare plates and badges. At the top: your map."),
             above: 66, below: 44),
        Step(he: ("השיאים, החברים והפרופיל", "הוסיפו חברים ושלחו להם מספרים שחסרים להם. בפרופיל מעצבים את הרכב."),
             en: ("The board, friends and your profile", "Add friends and send them numbers they need. In your profile you customize your car."),
             above: 8, below: 8)
    ]
}

/// Where the explained parts are on the screen. Only the height matters: the lit part is as wide as the screen,
/// so nothing depends on left and right.
final class TourSpots: ObservableObject {
    static let shared = TourSpots()
    struct Span: Equatable { var top: CGFloat; var bottom: CGFloat }
    @Published var spans: [Int: Span] = [:]

    fileprivate func set(_ step: Int, _ frame: CGRect) {
        let span = Span(top: frame.minY, bottom: frame.maxY)
        if spans[step] != span { spans[step] = span }
    }
}

extension View {
    /// The part of the page explained at this step of the tour.
    func tourSpot(_ step: Int) -> some View {
        background(
            GeometryReader { geo in
                let frame = geo.frame(in: .global)
                Color.clear
                    .onAppear { TourSpots.shared.set(step, frame) }
                    .onChange(of: frame) { TourSpots.shared.set(step, $0) }
            }
        )
    }
}

/// The dark, under the tab bar.
struct TourShade: View {
    let step: Int
    @ObservedObject private var spots = TourSpots.shared

    var body: some View {
        GeometryReader { geo in
            Path { path in
                path.addRect(CGRect(origin: .zero, size: geo.size))
                if let lit = lit(geo.size.width) { path.addRoundedRect(in: lit, cornerSize: CGSize(width: 14, height: 14)) }
            }
            .fill(Color.black.opacity(0.72), style: FillStyle(eoFill: true))
            if let lit = lit(geo.size.width) {
                Path(roundedRect: lit, cornerRadius: 14).stroke(Theme.plate, lineWidth: 2)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func lit(_ width: CGFloat) -> CGRect? {
        guard let span = spots.spans[step], span.bottom > span.top else { return nil }
        let part = Tour.steps[step]
        return CGRect(x: 7, y: span.top - part.above, width: width - 14, height: span.bottom - span.top + part.above + part.below)
    }
}

/// The words, above everything. A tap anywhere goes on; "Got it" ends the tour.
struct TourCard: View {
    let step: Int
    let next: () -> Void
    let end: () -> Void
    @ObservedObject private var spots = TourSpots.shared
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        let part = Tour.steps[step]
        let words = lang == "he" ? part.he : part.en
        return GeometryReader { screen in
            ZStack(alignment: .top) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(perform: next)
                VStack(alignment: .leading, spacing: 6) {
                    Text(words.title)
                        .font(.title3.weight(.heavy))
                        .foregroundColor(Theme.chalk)
                    Text(words.text)
                        .font(.subheadline)
                        .foregroundColor(Theme.chalk.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button(action: next) {
                            Text(t("המשך", "Continue"))
                                .font(.headline)
                                .foregroundColor(Theme.accent)
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Spacer()
                        HStack(spacing: 5) {
                            ForEach(0..<Tour.steps.count, id: \.self) { i in
                                Circle()
                                    .fill(i == step ? Theme.plate : Theme.muted.opacity(0.5))
                                    .frame(width: 7, height: 7)
                            }
                        }
                        .accessibilityHidden(true)
                    }
                    .padding(.top, 4)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.panel)
                .overlay(Rectangle().stroke(Theme.plate, lineWidth: 2))
                .contentShape(Rectangle())
                .onTapGesture(perform: next)
                .padding(.horizontal, 18)
                .padding(.top, max(spots.spans[step]?.bottom ?? 280, 150) + part.below + 18)
                Button(action: end) {
                    Text(t("הבנתי", "Got it"))
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.black.opacity(0.75)))
                        .overlay(Capsule().stroke(Color.white.opacity(0.35), lineWidth: 1))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.top, screen.safeAreaInsets.top + 6)
            }
            .ignoresSafeArea()
        }
    }
}
