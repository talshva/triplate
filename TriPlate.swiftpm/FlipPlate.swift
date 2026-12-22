import SwiftUI

/// The target plate. Its back lists the open skipped numbers; the capture screen turns it over.
struct TargetPlate: View {
    let text: String
    let size: CGFloat
    let skipped: [Int]
    let flipped: Bool

    var body: some View {
        FlipCard(angle: flipped ? 180 : 0) {
            NumberPlate(text: text, size: size)
                .id(text)
                .transition(.asymmetric(insertion: .scale(scale: 1.4).combined(with: .opacity),
                                        removal: .opacity))
        } back: {
            GeometryReader { geo in
                let numbers = skipped.sorted()
                let row = geo.size.height * 0.88 / CGFloat(max(numbers.count, 1))
                VStack(spacing: 0) {
                    ForEach(numbers, id: \.self) { number in
                        Text(GameStore.label(number))
                            .font(.system(size: min(size, row * 1.05), weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(Theme.ink)
                            .fixedSize()
                            .frame(height: row)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .background(Theme.plate)
            .overlay(Rectangle().stroke(Theme.ink, lineWidth: max(1.5, size * 0.06)))
        }
    }
}

/// A two-sided card. The angle is animated frame by frame, so the sides swap exactly edge-on.
private struct FlipCard<Front: View, Back: View>: View, Animatable {
    var angle: Double
    @ViewBuilder let front: () -> Front
    @ViewBuilder let back: () -> Back

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        let showBack = angle > 90
        return ZStack { front() }
            .opacity(showBack ? 0 : 1)
            .overlay {
                back()
                    // Already turned once, so it reads the right way round when the card is over.
                    .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                    .opacity(showBack ? 1 : 0)
            }
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
    }
}
