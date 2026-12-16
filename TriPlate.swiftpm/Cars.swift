import SwiftUI

// MARK: Unlockable cars for the opening animation

/// A car that can drive across the opening screen. They get wilder as the player finds more plates.
struct CarStyle: Identifiable {
    enum Kind { case old, hatchback, sedan, jeep, sports, race, monster, hover }

    let id: String
    let he: String
    let en: String
    /// Finds needed to unlock it. 1,000 means a full lap (000 to 999).
    let finds: Int
    let kind: Kind

    static let all: [CarStyle] = [
        CarStyle(id: "old", he: "ותיקה", en: "Old timer", finds: 0, kind: .old),
        CarStyle(id: "hatchback", he: "משפחתית", en: "Hatchback", finds: 10, kind: .hatchback),
        CarStyle(id: "sedan", he: "סדאן", en: "Sedan", finds: 25, kind: .sedan),
        CarStyle(id: "jeep", he: "ג׳יפ שטח", en: "Off-roader", finds: 50, kind: .jeep),
        CarStyle(id: "sports", he: "ספורט", en: "Sports car", finds: 100, kind: .sports),
        CarStyle(id: "race", he: "מרוץ", en: "Race car", finds: 250, kind: .race),
        CarStyle(id: "monster", he: "מפלצת", en: "Monster truck", finds: 500, kind: .monster),
        CarStyle(id: "hover", he: "מרחפת", en: "Hover car", finds: 1000, kind: .hover)
    ]

    static func named(_ id: String) -> CarStyle {
        all.first { $0.id == id } ?? all[0]
    }

    func unlocked(finds: Int, laps: Int) -> Bool {
        self.finds >= 1000 ? laps > 0 : finds >= self.finds
    }

    /// The car unlocked exactly at this number of finds, if any (the hover car comes with the lap).
    static func unlocked(at finds: Int) -> CarStyle? {
        all.first { $0.finds == finds && $0.finds > 0 && $0.finds < 1000 }
    }
}

/// A car seen from the side, facing right, drawn in a 220 x 130 box; the ground is at y = 115.
struct SideCar: View {
    /// Wheel turns, for a wheel of radius 22; bigger wheels turn more slowly.
    let turn: Double
    let style: CarStyle

    var body: some View {
        Canvas { ctx, _ in draw(&ctx) }
            .frame(width: 220, height: 130)
    }

    // MARK: Drawing helpers

    private func fill(_ ctx: inout GraphicsContext, _ points: [CGPoint], _ color: Color) {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        ctx.fill(path, with: .color(color))
    }

    private func box(_ ctx: inout GraphicsContext, _ rect: CGRect, _ radius: CGFloat, _ color: Color) {
        ctx.fill(Path(roundedRect: rect, cornerRadius: radius), with: .color(color))
    }

    private func dot(_ ctx: inout GraphicsContext, _ center: CGPoint, _ radius: CGFloat, _ color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                 with: .color(color))
    }

    /// A wheel standing on the ground at x, with spokes so the turning shows.
    private func wheel(_ ctx: inout GraphicsContext, x: CGFloat, r: CGFloat, rim: Color = Color(white: 0.75), tread: Bool = false) {
        let center = CGPoint(x: x, y: 115 - r)
        dot(&ctx, center, r, Color(white: 0.1))
        if tread {
            for i in 0..<16 {
                let a = Double(i) / 16 * 2 * .pi + turn * 2 * .pi * 22 / Double(r)
                dot(&ctx, CGPoint(x: center.x + CGFloat(cos(a)) * r * 0.92, y: center.y + CGFloat(sin(a)) * r * 0.92), r * 0.1, Color(white: 0.22))
            }
        }
        dot(&ctx, center, r * 0.46, rim)
        var c = ctx
        c.translateBy(x: center.x, y: center.y)
        c.rotate(by: .radians(turn * 2 * .pi * 22 / Double(r)))
        for i in 0..<4 {
            var s = c
            s.rotate(by: .degrees(Double(i) * 45))
            s.fill(Path(CGRect(x: -2, y: -r * 0.62, width: 4, height: r * 1.24)), with: .color(Color(white: 0.45)))
        }
    }

    private let glass = Color(red: 0.70, green: 0.88, blue: 0.98)
    private let lamp = Color(red: 1, green: 0.92, blue: 0.55)
    private let tail = Color(red: 1, green: 0.35, blue: 0.2)

    private func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    // MARK: The cars

    private func draw(_ ctx: inout GraphicsContext) {
        switch style.kind {
        case .old:
            // A boxy 1970s sedan in faded beige, with chrome bumpers and a bit of rust.
            let paint = Color(red: 0.86, green: 0.78, blue: 0.60)
            fill(&ctx, [p(55, 72), p(72, 42), p(150, 42), p(170, 72)], Color(red: 0.80, green: 0.71, blue: 0.53))
            fill(&ctx, [p(64, 70), p(76, 48), p(108, 48), p(108, 70)], glass)
            fill(&ctx, [p(114, 70), p(114, 48), p(146, 48), p(160, 70)], glass)
            box(&ctx, CGRect(x: 8, y: 70, width: 204, height: 30), 6, paint)
            dot(&ctx, p(40, 90), 4, Color(red: 0.62, green: 0.40, blue: 0.22))
            dot(&ctx, p(150, 94), 3, Color(red: 0.62, green: 0.40, blue: 0.22))
            box(&ctx, CGRect(x: 2, y: 92, width: 20, height: 6), 3, Color(white: 0.8))
            box(&ctx, CGRect(x: 198, y: 92, width: 20, height: 6), 3, Color(white: 0.8))
            dot(&ctx, p(203, 80), 6, lamp)
            box(&ctx, CGRect(x: 9, y: 76, width: 6, height: 10), 2, tail)
            wheel(&ctx, x: 58, r: 18, rim: Color(white: 0.85))
            wheel(&ctx, x: 162, r: 18, rim: Color(white: 0.85))

        case .hatchback:
            let paint = Color(red: 0.90, green: 0.22, blue: 0.22)
            fill(&ctx, [p(38, 70), p(66, 38), p(150, 38), p(188, 70)], Color(red: 0.80, green: 0.16, blue: 0.18))
            fill(&ctx, [p(52, 68), p(70, 44), p(106, 44), p(106, 68)], glass)
            fill(&ctx, [p(112, 68), p(112, 44), p(146, 44), p(174, 68)], glass)
            box(&ctx, CGRect(x: 12, y: 66, width: 196, height: 34), 14, paint)
            box(&ctx, CGRect(x: 196, y: 74, width: 12, height: 9), 4, lamp)
            box(&ctx, CGRect(x: 12, y: 72, width: 8, height: 12), 3, tail)
            wheel(&ctx, x: 60, r: 22)
            wheel(&ctx, x: 160, r: 22)

        case .sedan:
            let paint = Color(red: 0.20, green: 0.45, blue: 0.85)
            fill(&ctx, [p(50, 74), p(82, 44), p(148, 44), p(182, 74)], Color(red: 0.15, green: 0.36, blue: 0.72))
            fill(&ctx, [p(64, 72), p(86, 50), p(112, 50), p(112, 72)], glass)
            fill(&ctx, [p(118, 72), p(118, 50), p(144, 50), p(168, 72)], glass)
            box(&ctx, CGRect(x: 6, y: 72, width: 208, height: 28), 12, paint)
            box(&ctx, CGRect(x: 200, y: 78, width: 12, height: 8), 4, lamp)
            box(&ctx, CGRect(x: 7, y: 78, width: 8, height: 10), 3, tail)
            wheel(&ctx, x: 56, r: 21)
            wheel(&ctx, x: 168, r: 21)

        case .jeep:
            let paint = Color(red: 0.38, green: 0.47, blue: 0.26)
            box(&ctx, CGRect(x: 40, y: 26, width: 112, height: 36), 4, Color(red: 0.31, green: 0.39, blue: 0.21))
            box(&ctx, CGRect(x: 48, y: 32, width: 46, height: 22), 3, glass)
            box(&ctx, CGRect(x: 100, y: 32, width: 44, height: 22), 3, glass)
            box(&ctx, CGRect(x: 44, y: 20, width: 104, height: 5), 2, Color(white: 0.25))
            box(&ctx, CGRect(x: 14, y: 58, width: 192, height: 38), 6, paint)
            dot(&ctx, p(14, 70), 16, Color(white: 0.12))
            dot(&ctx, p(14, 70), 7, Color(white: 0.45))
            box(&ctx, CGRect(x: 194, y: 66, width: 12, height: 10), 3, lamp)
            wheel(&ctx, x: 62, r: 26, tread: true)
            wheel(&ctx, x: 162, r: 26, tread: true)

        case .sports:
            let paint = Color(red: 0.98, green: 0.78, blue: 0.10)
            fill(&ctx, [p(4, 98), p(10, 82), p(70, 74), p(100, 54), p(150, 52), p(186, 72), p(214, 82), p(216, 98)], paint)
            fill(&ctx, [p(104, 58), p(118, 74), p(176, 74), p(150, 57)], glass)
            box(&ctx, CGRect(x: 6, y: 60, width: 26, height: 5), 2, Color(white: 0.12))
            box(&ctx, CGRect(x: 16, y: 64, width: 4, height: 16), 1, Color(white: 0.12))
            box(&ctx, CGRect(x: 30, y: 84, width: 170, height: 4), 2, Color(white: 0.12))
            box(&ctx, CGRect(x: 200, y: 84, width: 12, height: 6), 3, lamp)
            wheel(&ctx, x: 52, r: 21, rim: Color(white: 0.3))
            wheel(&ctx, x: 172, r: 21, rim: Color(white: 0.3))

        case .race:
            let paint = Color(red: 0.86, green: 0.12, blue: 0.14)
            box(&ctx, CGRect(x: 4, y: 50, width: 32, height: 8), 2, Color(white: 0.12))
            box(&ctx, CGRect(x: 17, y: 57, width: 6, height: 24), 1, Color(white: 0.12))
            fill(&ctx, [p(30, 78), p(150, 72), p(214, 88), p(214, 96), p(150, 98), p(30, 100)], paint)
            box(&ctx, CGRect(x: 60, y: 76, width: 70, height: 20), 6, Color(red: 0.70, green: 0.08, blue: 0.10))
            dot(&ctx, p(112, 68), 10, Color(white: 0.95))
            box(&ctx, CGRect(x: 104, y: 64, width: 16, height: 5), 2, Color(red: 0.2, green: 0.25, blue: 0.35))
            box(&ctx, CGRect(x: 194, y: 98, width: 24, height: 5), 2, Color(white: 0.12))
            dot(&ctx, p(150, 86), 6, Color.white)
            wheel(&ctx, x: 48, r: 26, rim: Color(white: 0.3))
            wheel(&ctx, x: 178, r: 22, rim: Color(white: 0.3))

        case .monster:
            let paint = Color(red: 0.55, green: 0.32, blue: 0.80)
            box(&ctx, CGRect(x: 40, y: 54, width: 140, height: 8), 3, Color(white: 0.55))
            box(&ctx, CGRect(x: 108, y: 6, width: 72, height: 30), 6, Color(red: 0.45, green: 0.25, blue: 0.68))
            box(&ctx, CGRect(x: 118, y: 11, width: 54, height: 18), 3, glass)
            box(&ctx, CGRect(x: 14, y: 30, width: 192, height: 28), 8, paint)
            box(&ctx, CGRect(x: 20, y: 32, width: 180, height: 4), 2, Color(red: 1, green: 0.55, blue: 0.1))
            box(&ctx, CGRect(x: 194, y: 36, width: 12, height: 9), 3, lamp)
            wheel(&ctx, x: 54, r: 38, tread: true)
            wheel(&ctx, x: 168, r: 38, tread: true)

        case .hover:
            // No wheels: it floats, bobbing gently, with a glow under it and a jet behind.
            let bob = CGFloat(sin(turn * 2 * .pi)) * 3
            ctx.fill(Path(ellipseIn: CGRect(x: 40, y: 104, width: 150, height: 12)),
                     with: .color(Color(red: 0.3, green: 0.9, blue: 1).opacity(0.45)))
            var c = ctx
            c.translateBy(x: 0, y: bob)
            fill(&c, [p(24, 66), p(2, 74), p(24, 82)], Color(red: 1, green: 0.6, blue: 0.1))
            fill(&c, [p(24, 70), p(12, 74), p(24, 78)], Color(red: 1, green: 0.95, blue: 0.5))
            c.fill(Path(ellipseIn: CGRect(x: 70, y: 38, width: 90, height: 44)), with: .color(glass.opacity(0.9)))
            box(&c, CGRect(x: 24, y: 60, width: 190, height: 30), 15, Color(red: 0.80, green: 0.82, blue: 0.90))
            box(&c, CGRect(x: 40, y: 72, width: 160, height: 4), 2, Color(red: 0.3, green: 0.9, blue: 1))
            box(&c, CGRect(x: 200, y: 66, width: 12, height: 7), 3, lamp)
        }
    }
}

/// Lets the player pick the car that drives across the opening screen.
struct CarPicker: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage("carStyle") private var carStyle = "old"

    var body: some View {
        let selected = CarStyle.named(carStyle).id
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(CarStyle.all) { style in
                let unlocked = style.unlocked(finds: store.totalFinds, laps: store.laps)
                Button(action: { if unlocked { carStyle = style.id } }) {
                    VStack(spacing: 4) {
                        ZStack {
                            Rectangle().fill(Theme.asphalt)
                            SideCar(turn: 0, style: style)
                                .scaleEffect(0.3)
                                .frame(width: 66, height: 39)
                                .opacity(unlocked ? 1 : 0.25)
                                .saturation(unlocked ? 1 : 0)
                            if !unlocked {
                                Image(systemName: "lock.fill").foregroundColor(Theme.muted)
                            }
                        }
                        .frame(height: 44)
                        .overlay(Rectangle().stroke(selected == style.id ? Theme.plate : Theme.line,
                                                    lineWidth: selected == style.id ? 3 : 1))
                        Text(unlocked ? (lang == "he" ? style.he : style.en)
                                      : style.finds >= 1000 ? (lang == "he" ? "סיבוב שלם" : "Full lap")
                                      : (lang == "he" ? "\(style.finds) מציאות" : "\(style.finds) finds"))
                            .font(.caption2)
                            .foregroundColor(unlocked ? Theme.chalk : Theme.muted)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
}
