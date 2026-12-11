import SwiftUI

/// The full-screen opening: a black-and-white road, and a car driving away from the camera.
/// Only its plate is in colour, counting from 12-000-67 up to 12-999-67 as it goes.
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
                RoadScene(progress: progress, size: geo.size)
            }
        }
        .ignoresSafeArea()
        .overlay(alignment: .top) {
            Text("TriPlate")
                .font(.system(size: 40, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.5), radius: 6)
                .padding(.top, 40)
        }
        .contentShape(Rectangle())
        .onTapGesture { done() }
        .onAppear {
            start = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + delay + duration + 0.5) { done() }
        }
    }
}

private struct RoadScene: View {
    let progress: Double
    let size: CGSize

    var body: some View {
        let w = size.width
        let h = size.height
        let horizon = h * 0.42
        // Speeds up as it leaves, and shrinks with distance.
        let distance = CGFloat(pow(1 - progress, 1.6))
        let base = w / 180 * 0.8
        let number = Int((progress * 999).rounded())
        return ZStack {
            LinearGradient(colors: [Color(white: 0.82), Color(white: 0.45)], startPoint: .bottom, endPoint: .top)
                .frame(height: horizon)
                .frame(maxHeight: .infinity, alignment: .top)
            Color(white: 0.30)
                .frame(height: h - horizon)
                .frame(maxHeight: .infinity, alignment: .bottom)
            Path { p in
                p.move(to: CGPoint(x: w / 2 - 6, y: horizon))
                p.addLine(to: CGPoint(x: w / 2 + 6, y: horizon))
                p.addLine(to: CGPoint(x: w * 1.1, y: h))
                p.addLine(to: CGPoint(x: -w * 0.1, y: h))
                p.closeSubpath()
            }
            .fill(Color(white: 0.16))
            Path { p in
                // Lane marks that shrink toward the horizon.
                var y = h
                var len = h * 0.16
                while y > horizon + 4 {
                    let spread = (y - horizon) / (h - horizon)
                    p.addRect(CGRect(x: w / 2 - 4 * spread, y: y - len, width: 8 * spread, height: len))
                    y -= len * 1.9
                    len *= 0.62
                }
            }
            .fill(Color(white: 0.9))
            CarBack(digits: "12" + String(format: "%03d", number) + "67")
                .scaleEffect(base * max(distance, 0.025))
                .position(x: w / 2, y: horizon + (h * 0.74 - horizon) * distance)
        }
        .frame(width: w, height: h)
    }
}

/// A simple grey car seen from behind. Only the plate has colour.
private struct CarBack: View {
    let digits: String

    var body: some View {
        ZStack {
            HStack(spacing: 112) {
                wheel
                wheel
            }
            .offset(y: 44)
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(white: 0.62))
                .frame(width: 168, height: 58)
                .offset(y: 16)
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(white: 0.52))
                .frame(width: 128, height: 52)
                .offset(y: -28)
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(white: 0.80))
                .frame(width: 106, height: 34)
                .offset(y: -28)
            HStack(spacing: 104) {
                light
                light
            }
            .offset(y: 6)
            PlateView(read: PlateRead(digits: digits), size: 13)
                .offset(y: 28)
        }
        .frame(width: 180, height: 130)
    }

    private var wheel: some View {
        RoundedRectangle(cornerRadius: 5)
            .fill(Color(white: 0.08))
            .frame(width: 26, height: 30)
    }

    private var light: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(Color(white: 0.92))
            .frame(width: 24, height: 12)
    }
}
