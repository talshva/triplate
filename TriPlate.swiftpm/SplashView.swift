import SwiftUI

/// The full-screen opening, used as a loading bar: a car drives from left to right
/// while the plate below counts from 12-000-67 to 12-999-67. Then the plate's middle 999
/// grows into the logo plate and the name TriPlate appears above it.
struct SplashView: View {
    let done: () -> Void
    @AppStorage("carStyle") private var carStyle = "red"
    @AppStorage("lang") private var lang = "he"
    /// nil while downloading the latest registry numbers, then whether that worked.
    @State private var updated: Bool?
    @State private var start = Date()
    private let delay = 0.2
    private let duration = 1.6
    /// The 999 growing into the logo, and the name appearing; then a short hold.
    private let outro = 0.8
    private let hold = 0.4

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = timeline.date.timeIntervalSince(start)
            let progress = min(max((elapsed - delay) / duration, 0), 1)
            let ending = min(max((elapsed - delay - duration) / outro, 0), 1)
            GeometryReader { geo in
                LoadingScene(progress: progress, outro: ending, size: geo.size, style: CarStyle.named(carStyle))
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
            updated = await RemoteStats.refresh()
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
        switch updated {
        case nil: text = t("מעדכן את המידע ממאגר הנתונים…", "Updating from the vehicle registry…")
        case true?: text = t("המידע מעודכן", "Data is up to date")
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
            .animation(.easeInOut(duration: 0.25), value: updated)
    }
}

private struct LoadingScene: View {
    let progress: Double
    /// 0 while the car drives, then up to 1 as the 999 becomes the logo.
    let outro: Double
    let size: CGSize
    let style: CarStyle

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

            // About 4 turns across the screen: matches the distance driven, and slow enough
            // that the spokes don't seem to spin backwards (the wagon-wheel effect).
            SideCar(turn: progress * 4, style: style)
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

/// A red car seen from the side, facing right.
private struct SideCar: View {
    /// How many turns the wheels have made.
    let turn: Double
    let style: CarStyle

    var body: some View {
        ZStack {
            // Cabin and windows.
            RoundedRectangle(cornerRadius: 22)
                .fill(style.cabin)
                .frame(width: 120, height: 52)
                .offset(x: -8, y: -32)
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(red: 0.70, green: 0.88, blue: 0.98))
                    .frame(width: 48, height: 30)
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(red: 0.70, green: 0.88, blue: 0.98))
                    .frame(width: 48, height: 30)
            }
            .offset(x: -8, y: -34)
            // Body.
            RoundedRectangle(cornerRadius: 18)
                .fill(style.body)
                .frame(width: 220, height: 52)
            // Headlight and tail light.
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(red: 1, green: 0.92, blue: 0.55))
                .frame(width: 14, height: 10)
                .offset(x: 103, y: -8)
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(red: 1, green: 0.45, blue: 0.2))
                .frame(width: 10, height: 12)
                .offset(x: -105, y: -8)
            wheel.offset(x: -62, y: 26)
            wheel.offset(x: 64, y: 26)
        }
        .frame(width: 220, height: 130)
    }

    private var wheel: some View {
        ZStack {
            Circle()
                .fill(Color(white: 0.1))
                .frame(width: 48, height: 48)
            Circle()
                .fill(Color(white: 0.75))
                .frame(width: 22, height: 22)
            ForEach(0..<4, id: \.self) { i in
                Rectangle()
                    .fill(Color(white: 0.45))
                    .frame(width: 4, height: 30)
                    .rotationEffect(.degrees(Double(i) * 45))
            }
        }
        .rotationEffect(.degrees(turn * 360))
    }
}
