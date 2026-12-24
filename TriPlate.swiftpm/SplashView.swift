import SwiftUI

/// The full-screen opening, used as a loading bar: a car drives from left to right
/// while the plate below counts from 12-000-67 to 12-999-67. Then the plate's middle 999
/// grows into the logo plate and the name TriPlate appears above it.
struct SplashView: View {
    let done: () -> Void
    @AppStorage("carStyle") private var carStyle = "truck"
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    /// nil while downloading the latest registry numbers, then whether that worked.
    @State private var updated: Bool?
    /// Which sentence is shown while the numbers are being updated.
    @State private var step = 0
    /// The first sentence is always the points; the others change from one opening to the next.
    @State private var order = [0] + [1, 2, 3, 4].shuffled()
    /// The sentences are over: show how the update ended.
    @State private var told = false
    @State private var start = Date()
    private let delay = 0.2
    /// The drive takes as long as the chosen car needs: the truck is slow, the rocket flies.
    private var duration: Double { CarStyle.named(carStyle).drive }
    /// The 999 growing into the logo, and the name appearing; then a short hold.
    private let outro = 0.8
    private let hold = 1.0

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = timeline.date.timeIntervalSince(start)
            let progress = min(max((elapsed - delay) / duration, 0), 1)
            let ending = min(max((elapsed - delay - duration) / outro, 0), 1)
            GeometryReader { geo in
                LoadingScene(progress: progress, outro: ending, size: geo.size, style: CarStyle.named(carStyle), gear: store.gear)
            }
        }
        .overlay(alignment: .bottom) { status }
        .ignoresSafeArea()
        .environment(\.layoutDirection, .leftToRight)
        .contentShape(Rectangle())
        .onTapGesture { done() }
        .task {
            // Fetch the newest registry numbers while the car drives; the app goes on
            // without waiting if this takes longer.
            // Test lab: a forced status instead of the real update.
            switch DevLab.shared.splashStatus {
            case .auto: updated = await RemoteStats.refresh()
            case .updating: break
            case .updated: try? await Task.sleep(nanoseconds: 600_000_000); updated = true
            case .failed: try? await Task.sleep(nanoseconds: 600_000_000); updated = false
            }
        }
        .task {
            // As many sentences as fit before the last second, long enough each to read.
            let time = delay + duration + outro
            let count = min(max(Int(time / 0.8), 2), 4)
            for next in 1...count {
                try? await Task.sleep(nanoseconds: UInt64(time / Double(count) * 1_000_000_000))
                if Task.isCancelled { return }
                if next < count { step = next } else { told = true }
            }
        }
        .onAppear {
            start = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + delay + duration + outro + hold) { done() }
        }
    }
}

extension SplashView {
    private var status: some View {
        let t = Wording(he: lang == "he")
        let text: String
        // What the downloaded file brings: points, rare counts, difficulty and facts, all counted from the registry.
        let steps = [
            t("מעדכנים נקודות ופרסים לפי המאגר…", "Updating points and rewards from the registry…"),
            t("מנרמלים את הנקודות…", "Normalizing points…"),
            t("סופרים לוחיות נדירות…", "Counting rare plates…"),
            t("בודקים כמה קשה כל מספר…", "Checking how hard each number is…"),
            t("אוספים עובדות חדשות…", "Collecting new facts…")
        ]
        switch updated {
        case true? where told:
            let total = (RemoteStats.current?.total ?? 0).formatted()
            text = t("הכול מעודכן: \(total) רכבים במאגר", "All up to date: \(total) vehicles in the registry")
        case nil, true?: text = steps[order[min(step, order.count - 1)]]
        case false?: text = t("לא ניתן לעדכן כרגע. משתמשים במידע השמור.", "Couldn't update right now. Using the saved data.")
        }
        return Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Color.black.opacity(0.35), in: Capsule())
            .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
            .padding(.bottom, 28)
            .animation(.easeInOut(duration: 0.25), value: text)
    }
}

private struct LoadingScene: View {
    let progress: Double
    /// 0 while the car drives, then up to 1 as the 999 becomes the logo.
    let outro: Double
    let size: CGSize
    let style: CarStyle
    let gear: [String]

    var body: some View {
        let w = size.width
        let h = size.height
        let roadTop = h * 0.56
        let roadHeight = h * 0.12
        let scale = min(1, w / 390)
        let carWidth = 220 * scale
        let carX = -carWidth / 2 + (w + carWidth) * CGFloat(progress)
        let number = Int((progress * 999).rounded())
        return ZStack {
            // Everything that doesn't move is drawn into one picture the size of the screen.
            Canvas { ctx, _ in
                ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
                         with: .linearGradient(Gradient(colors: [Color(red: 0.36, green: 0.66, blue: 0.95),
                                                                 Color(red: 0.80, green: 0.92, blue: 1.0)]),
                                               startPoint: .zero, endPoint: CGPoint(x: 0, y: roadTop)))
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.78 - 45, y: h * 0.2 - 45, width: 90, height: 90)),
                         with: .color(Theme.plate))
                ctx.fill(Path(ellipseIn: CGRect(x: -w * 0.3, y: roadTop - h * 0.15, width: w * 1.1, height: h * 0.3)),
                         with: .color(Color(red: 0.42, green: 0.72, blue: 0.38)))
                ctx.fill(Path(ellipseIn: CGRect(x: w * 0.35, y: roadTop - h * 0.11, width: w, height: h * 0.24)),
                         with: .color(Color(red: 0.32, green: 0.62, blue: 0.32)))
                ctx.fill(Path(CGRect(x: 0, y: roadTop, width: w, height: h - roadTop)),
                         with: .color(Color(red: 0.33, green: 0.58, blue: 0.30)))
                ctx.fill(Path(CGRect(x: 0, y: roadTop, width: w, height: roadHeight)),
                         with: .color(Color(red: 0.22, green: 0.23, blue: 0.26)))
                // The part of the road already driven turns yellow, like a loading bar.
                let middle = roadTop + roadHeight / 2
                ctx.fill(Path(CGRect(x: 0, y: middle - 3, width: max(0, carX), height: 6)),
                         with: .color(Theme.plate))
                var x: CGFloat = 10
                while x < w {
                    if x > carX {
                        ctx.fill(Path(CGRect(x: x, y: middle - 2, width: 26, height: 4)),
                                 with: .color(.white.opacity(0.85)))
                    }
                    x += 48
                }
            }
            .frame(width: w, height: h)

            // About 3.5 turns (of a normal wheel) in the 1.5 s drive: slow enough
            // that the spokes don't seem to spin backwards (the wagon-wheel effect).
            SideCar(turn: progress * 3.5, style: style, gear: gear)
                .scaleEffect(scale)
                .position(x: carX, y: roadTop - 26 * scale)

            // The counting plate at the bottom; it fades out as its 999 becomes the logo.
            let plateSize = min(40, w / 10)
            let plateY = h * 0.9 - plateSize * 0.75
            PlateView(read: PlateRead(digits: "12" + String(format: "%03d", number) + "67"), size: plateSize)
                .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                .opacity(1 - ease(outro / 0.25))
                .position(x: w / 2, y: plateY)

            // The logo: appears over the plate's middle digits, then grows and rises.
            let grow = ease((outro - 0.2) / 0.6)
            let logoY = plateY + (h * 0.44 - plateY) * grow
            let logoScale = 1 + 1.3 * grow
            LogoPlate(size: plateSize)
                .scaleEffect(logoScale)
                .shadow(color: .black.opacity(0.3), radius: 10, y: 5)
                .opacity(ease(outro / 0.2))
                // The plate's middle group sits a little right of its centre (the blue IL band
                // is on the left), so the logo starts there and slides to the middle.
                .position(x: w / 2 + plateSize * 0.31 * (1 - grow), y: logoY)

            // The name, above the logo, once the logo has arrived.
            let title = ease((outro - 0.55) / 0.45)
            Text("TriPlate")
                .font(.system(size: 52, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.3), radius: 6)
                .opacity(title)
                .scaleEffect(0.85 + 0.15 * title)
                .position(x: w / 2, y: h * 0.44 - plateSize * logoScale * 0.75 - 46 + (1 - title) * 12)
        }
        .frame(width: w, height: h)
        .clipped()
    }
}

/// Smooth start and stop, for a value clamped to 0...1.
private func ease(_ t: Double) -> Double {
    let x = min(max(t, 0), 1)
    return x * x * (3 - 2 * x)
}
