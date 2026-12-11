import SwiftUI

/// The opening window: a car with plate 12-345-67 drives away from the camera into the distance.
struct SplashView: View {
    let done: () -> Void
    @State private var shown = false
    @State private var drive = false

    var body: some View {
        ZStack {
            Theme.asphalt.ignoresSafeArea()
            VStack(spacing: 14) {
                RoadScene(drive: drive)
                    .frame(width: 280, height: 290)
                    .clipped()
                    .overlay(Rectangle().stroke(Theme.ink, lineWidth: 3))
                HStack(spacing: 10) {
                    LogoPlate(size: 26)
                    Text("TriPlate")
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundColor(Theme.chalk)
                }
                .environment(\.layoutDirection, .leftToRight)
                Text("מ-000 עד 999")
                    .font(.headline)
                    .foregroundColor(Theme.muted)
            }
            .padding(20)
            .background(Theme.panel)
            .overlay(Rectangle().stroke(Theme.line, lineWidth: 2))
            .scaleEffect(shown ? 1 : 0.85)
            .opacity(shown ? 1 : 0)
        }
        .contentShape(Rectangle())
        .onTapGesture { done() }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) { shown = true }
            withAnimation(.easeIn(duration: 2.3).delay(0.5)) { drive = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) { done() }
        }
    }
}

private struct RoadScene: View {
    let drive: Bool

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let horizon = h * 0.38
            ZStack {
                LinearGradient(colors: [Color(red: 0.98, green: 0.62, blue: 0.30), Color(red: 0.36, green: 0.27, blue: 0.47)],
                               startPoint: .bottom, endPoint: .top)
                    .frame(height: horizon)
                    .frame(maxHeight: .infinity, alignment: .top)
                Color(red: 0.24, green: 0.36, blue: 0.24)
                    .frame(height: h - horizon)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                Path { p in
                    p.move(to: CGPoint(x: w / 2 - 6, y: horizon))
                    p.addLine(to: CGPoint(x: w / 2 + 6, y: horizon))
                    p.addLine(to: CGPoint(x: w * 0.98, y: h))
                    p.addLine(to: CGPoint(x: w * 0.02, y: h))
                    p.closeSubpath()
                }
                .fill(Color(red: 0.20, green: 0.21, blue: 0.24))
                Path { p in
                    // Lane marks that shrink toward the horizon.
                    var y = h
                    var len = h * 0.16
                    while y > horizon + 4 {
                        let spread = (y - horizon) / (h - horizon)
                        p.addRect(CGRect(x: w / 2 - 3 * spread, y: y - len, width: 6 * spread, height: len))
                        y -= len * 1.9
                        len *= 0.62
                    }
                }
                .fill(Theme.chalk.opacity(0.85))
                CarBack()
                    .scaleEffect(drive ? 0.04 : 1)
                    .position(x: w / 2, y: drive ? horizon + 2 : h * 0.70)
            }
        }
    }
}

/// A simple car seen from behind, with plate 12-345-67.
private struct CarBack: View {
    var body: some View {
        ZStack {
            HStack(spacing: 112) {
                wheel
                wheel
            }
            .offset(y: 44)
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(red: 0.82, green: 0.20, blue: 0.20))
                .frame(width: 168, height: 58)
                .offset(y: 16)
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(red: 0.72, green: 0.16, blue: 0.17))
                .frame(width: 128, height: 52)
                .offset(y: -28)
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(red: 0.55, green: 0.75, blue: 0.85))
                .frame(width: 106, height: 34)
                .offset(y: -28)
            HStack(spacing: 104) {
                light
                light
            }
            .offset(y: 6)
            PlateView(read: PlateRead(digits: "1234567"), size: 13)
                .offset(y: 28)
        }
        .frame(width: 180, height: 130)
    }

    private var wheel: some View {
        RoundedRectangle(cornerRadius: 5)
            .fill(Theme.ink)
            .frame(width: 26, height: 30)
    }

    private var light: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(Color(red: 1, green: 0.85, blue: 0.3))
            .frame(width: 24, height: 12)
    }
}
