import SwiftUI

/// The full-screen opening, used as a loading bar: a car drives from left to right
/// while the plate below counts from 12-000-67 to 12-999-67.
struct SplashView: View {
    let done: () -> Void
    @State private var start = Date()
    private let delay = 0.3
    private let duration = 2.6

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = timeline.date.timeIntervalSince(start)
            let progress = min(max((elapsed - delay) / duration, 0), 1)
            GeometryReader { geo in
                LoadingScene(progress: progress, size: geo.size)
            }
        }
        .ignoresSafeArea()
        .environment(\.layoutDirection, .leftToRight)
        .contentShape(Rectangle())
        .onTapGesture { done() }
        .onAppear {
            start = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + delay + duration + 0.5) { done() }
        }
    }
}

private struct LoadingScene: View {
    let progress: Double
    let size: CGSize

    var body: some View {
        let w = size.width
        let h = size.height
        let roadTop = h * 0.56
        let roadHeight = h * 0.12
        let carWidth: CGFloat = 220
        let scale = min(1, w / 390)
        let carX = -carWidth * scale / 2 + (w + carWidth * scale) * CGFloat(progress)
        let number = Int((progress * 999).rounded())
        return ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(red: 0.36, green: 0.66, blue: 0.95), Color(red: 0.80, green: 0.92, blue: 1.0)],
                           startPoint: .top, endPoint: .bottom)
            Circle()
                .fill(Theme.plate)
                .frame(width: 90, height: 90)
                .shadow(color: Theme.plate.opacity(0.6), radius: 24)
                .position(x: w * 0.78, y: h * 0.2)
            Ellipse()
                .fill(Color(red: 0.42, green: 0.72, blue: 0.38))
                .frame(width: w * 1.1, height: h * 0.3)
                .position(x: w * 0.25, y: roadTop)
            Ellipse()
                .fill(Color(red: 0.32, green: 0.62, blue: 0.32))
                .frame(width: w * 1.0, height: h * 0.24)
                .position(x: w * 0.85, y: roadTop + 6)
            Color(red: 0.33, green: 0.58, blue: 0.30)
                .frame(width: w, height: h - roadTop)
                .offset(y: roadTop)
            Color(red: 0.22, green: 0.23, blue: 0.26)
                .frame(width: w, height: roadHeight)
                .offset(y: roadTop)
            // The part of the road already driven turns yellow, like a loading bar.
            Theme.plate
                .frame(width: max(0, carX), height: 6)
                .offset(y: roadTop + roadHeight / 2 - 3)
            HStack(spacing: 22) {
                ForEach(0..<20, id: \.self) { _ in
                    Rectangle()
                        .fill(Color.white.opacity(0.85))
                        .frame(width: 26, height: 4)
                }
            }
            .offset(x: 10, y: roadTop + roadHeight / 2 - 2)
            .mask(
                Rectangle()
                    .frame(width: w - max(0, carX))
                    .offset(x: max(0, carX))
                    .frame(width: w, alignment: .leading)
            )
            SideCar(turn: progress * 14)
                .scaleEffect(scale)
                .position(x: carX, y: roadTop - 26 * scale)

            VStack(spacing: 18) {
                Text("TriPlate")
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.25), radius: 6)
                Spacer()
                PlateView(read: PlateRead(digits: "12" + String(format: "%03d", number) + "67"), size: 40)
                    .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                Text("\(Int(progress * 100))%")
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.85))
            }
            .padding(.top, h * 0.1)
            .padding(.bottom, h * 0.1)
            .frame(width: w, height: h)
        }
        .frame(width: w, height: h)
    }
}

/// A red car seen from the side, facing right.
private struct SideCar: View {
    /// How many turns the wheels have made.
    let turn: Double

    var body: some View {
        ZStack {
            // Cabin and windows.
            RoundedRectangle(cornerRadius: 22)
                .fill(Color(red: 0.80, green: 0.16, blue: 0.18))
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
                .fill(Color(red: 0.90, green: 0.22, blue: 0.22))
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
