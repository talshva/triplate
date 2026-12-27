import SwiftUI
import UIKit

// MARK: Unlockable cars for the opening animation

/// A car that can drive across the opening screen. They get wilder as the player finds more plates.
struct CarStyle: Identifiable {
    enum Kind { case truck, vespa, old, hatchback, sports, formula, rocket }

    let id: String
    let he: String
    let en: String
    /// Finds needed to unlock it. 1,000 means a full lap (000 to 999).
    let finds: Int
    let kind: Kind
    /// Seconds to cross the screen: the first cars are slow, the last ones fly.
    let drive: Double

    static let all: [CarStyle] = [
        CarStyle(id: "truck", he: "משאית", en: "Truck", finds: 0, kind: .truck, drive: 2.2),
        CarStyle(id: "vespa", he: "טוסטוס", en: "Scooter", finds: 10, kind: .vespa, drive: 2.0),
        CarStyle(id: "old", he: "סובארו", en: "Subaru", finds: 50, kind: .old, drive: 1.8),
        CarStyle(id: "hatchback", he: "משפחתית", en: "Family car", finds: 100, kind: .hatchback, drive: 1.5),
        CarStyle(id: "sports", he: "ספורט", en: "Sports car", finds: 250, kind: .sports, drive: 1.1),
        CarStyle(id: "formula", he: "מירוץ", en: "Racer", finds: 500, kind: .formula, drive: 0.9),
        CarStyle(id: "rocket", he: "רקטה", en: "Rocket", finds: 1000, kind: .rocket, drive: 0.7)
    ]

    static func named(_ id: String) -> CarStyle {
        all.first { $0.id == id } ?? all[0]
    }

    func unlocked(finds: Int, laps: Int) -> Bool {
        self.finds >= 1000 ? laps > 0 : finds >= self.finds
    }

    /// The car unlocked exactly at this number of finds, if any (the rocket comes with the full lap).
    static func unlocked(at finds: Int) -> CarStyle? {
        all.first { $0.finds == finds && $0.finds > 0 && $0.finds < 1000 }
    }
}

/// A car seen from the side, facing right, drawn in a 220 x 130 box; the ground is at y = 115.
struct SideCar: View {
    /// Wheel turns, for a wheel of radius 22; bigger wheels turn more slowly.
    let turn: Double
    let style: CarStyle
    /// Accessories, drawn at each car's own roof, bonnet and tail.
    var gear: [String] = []
    /// An accessory on its way to its place: 0 is far away, 1 is just before it lands. Not in `gear` yet.
    var arriving: (id: String, at: Double)? = nil

    var body: some View {
        // The canvas is bigger than the 220 x 130 box, so a hat or a balloon isn't cut off.
        let room: CGFloat = arriving == nil ? 0 : 200
        Canvas { ctx, _ in
            ctx.translateBy(x: 40 + room, y: 60 + room)
            if gear.contains("neon") { glow(&ctx) }
            draw(&ctx)
            // The duck before the crown it may be wearing.
            for item in Gear.all where gear.contains(item.id) { accessory(item.id, &ctx) }
            if let arriving { arrive(arriving.id, CGFloat(arriving.at), ctx) }
        }
        .frame(width: 300 + 2 * room, height: 250 + 2 * room)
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
        if let special = Gear.all.first(where: { $0.place == .wheels && gear.contains($0.id) }) {
            rims(special.id, &ctx, center, r)
            return
        }
        dot(&ctx, center, r * 0.46, rim)
        // Fast cars: the spokes would seem to turn backwards, so show a blurred wheel instead.
        if style.drive < 1.2 {
            ctx.stroke(Path(ellipseIn: CGRect(x: center.x - r * 0.7, y: center.y - r * 0.7, width: r * 1.4, height: r * 1.4)),
                       with: .color(Color(white: 0.4).opacity(0.8)), lineWidth: r * 0.18)
            return
        }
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
        case .truck:
            // A slow delivery truck: a big box, a cab in front, three wheels and a puff of smoke.
            let puff = CGFloat((turn * 1.5).truncatingRemainder(dividingBy: 1))
            ctx.fill(Path(ellipseIn: CGRect(x: 2 - puff * 10, y: 14 - puff * 12, width: 12 + puff * 10, height: 12 + puff * 10)),
                     with: .color(Color(white: 0.55).opacity(0.6 * Double(1 - puff))))
            box(&ctx, CGRect(x: 8, y: 22, width: 4, height: 16), 1, Color(white: 0.3))
            box(&ctx, CGRect(x: 14, y: 20, width: 136, height: 76), 4, Color(white: 0.95))
            box(&ctx, CGRect(x: 14, y: 56, width: 136, height: 8), 0, Color(red: 0.95, green: 0.55, blue: 0.12))
            fill(&ctx, [p(152, 98), p(152, 40), p(186, 40), p(208, 66), p(208, 98)], Color(red: 0.95, green: 0.55, blue: 0.12))
            fill(&ctx, [p(160, 64), p(160, 46), p(182, 46), p(198, 64)], glass)
            box(&ctx, CGRect(x: 200, y: 76, width: 9, height: 9), 3, lamp)
            box(&ctx, CGRect(x: 12, y: 96, width: 198, height: 6), 2, Color(white: 0.3))
            wheel(&ctx, x: 40, r: 18)
            wheel(&ctx, x: 82, r: 18)
            wheel(&ctx, x: 182, r: 18)

        case .vespa:
            // A classic scooter: round rear body, floorboard, leg shield, handlebar and a round lamp.
            let paint = Color(red: 0.55, green: 0.82, blue: 0.72)
            box(&ctx, CGRect(x: 150, y: 36, width: 6, height: 50), 2, Color(white: 0.35))
            box(&ctx, CGRect(x: 138, y: 34, width: 34, height: 5), 2, Color(white: 0.2))
            dot(&ctx, p(170, 46), 7, lamp)
            fill(&ctx, [p(140, 96), p(150, 50), p(166, 50), p(162, 96)], paint)
            box(&ctx, CGRect(x: 90, y: 86, width: 64, height: 10), 4, paint)
            ctx.fill(Path(ellipseIn: CGRect(x: 30, y: 62, width: 84, height: 40)), with: .color(paint))
            box(&ctx, CGRect(x: 44, y: 54, width: 60, height: 10), 5, Color(red: 0.45, green: 0.28, blue: 0.18))
            box(&ctx, CGRect(x: 28, y: 76, width: 6, height: 8), 2, tail)
            box(&ctx, CGRect(x: 30, y: 98, width: 40, height: 4), 2, Color(white: 0.6))
            wheel(&ctx, x: 64, r: 14)
            wheel(&ctx, x: 164, r: 14)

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
            // Rear wing on two posts, on the short deck behind the cabin.
            if !gear.contains("spoiler") {
                box(&ctx, CGRect(x: 18, y: 56, width: 4, height: 12), 1, Color(white: 0.12))
                box(&ctx, CGRect(x: 32, y: 56, width: 4, height: 12), 1, Color(white: 0.12))
                box(&ctx, CGRect(x: 8, y: 52, width: 36, height: 6), 2, Color(white: 0.12))
            }
            box(&ctx, CGRect(x: 12, y: 66, width: 196, height: 34), 14, paint)
            box(&ctx, CGRect(x: 196, y: 74, width: 12, height: 9), 4, lamp)
            box(&ctx, CGRect(x: 12, y: 72, width: 8, height: 12), 3, tail)
            wheel(&ctx, x: 60, r: 22)
            wheel(&ctx, x: 160, r: 22)

        case .sports:
            let paint = Color(red: 0.98, green: 0.78, blue: 0.10)
            fill(&ctx, [p(4, 98), p(10, 82), p(70, 74), p(100, 54), p(150, 52), p(186, 72), p(214, 82), p(216, 98)], paint)
            fill(&ctx, [p(104, 58), p(118, 74), p(176, 74), p(150, 57)], glass)
            if !gear.contains("spoiler") {
                box(&ctx, CGRect(x: 6, y: 60, width: 26, height: 5), 2, Color(white: 0.12))
                box(&ctx, CGRect(x: 16, y: 64, width: 4, height: 16), 1, Color(white: 0.12))
            }
            box(&ctx, CGRect(x: 30, y: 84, width: 170, height: 4), 2, Color(white: 0.12))
            box(&ctx, CGRect(x: 200, y: 84, width: 12, height: 6), 3, lamp)
            // Race number.
            dot(&ctx, p(146, 82), 9, Color.white)
            ctx.draw(Text("7").font(.system(size: 13, weight: .heavy)).foregroundColor(Theme.ink), at: p(146, 82))
            wheel(&ctx, x: 52, r: 21, rim: Color(white: 0.3))
            wheel(&ctx, x: 172, r: 21, rim: Color(white: 0.3))

        case .formula:
            let paint = Color(red: 0.86, green: 0.12, blue: 0.14)
            if !gear.contains("spoiler") {
                box(&ctx, CGRect(x: 4, y: 50, width: 32, height: 8), 2, Color(white: 0.12))
                box(&ctx, CGRect(x: 17, y: 57, width: 6, height: 24), 1, Color(white: 0.12))
            }
            fill(&ctx, [p(30, 78), p(150, 72), p(214, 88), p(214, 96), p(150, 98), p(30, 100)], paint)
            box(&ctx, CGRect(x: 60, y: 76, width: 70, height: 20), 6, Color(red: 0.70, green: 0.08, blue: 0.10))
            dot(&ctx, p(112, 68), 10, Color(white: 0.95))
            box(&ctx, CGRect(x: 104, y: 64, width: 16, height: 5), 2, Color(red: 0.2, green: 0.25, blue: 0.35))
            box(&ctx, CGRect(x: 194, y: 98, width: 24, height: 5), 2, Color(white: 0.12))
            dot(&ctx, p(150, 86), 6, Color.white)
            wheel(&ctx, x: 48, r: 26, rim: Color(white: 0.3))
            wheel(&ctx, x: 178, r: 22, rim: Color(white: 0.3))

        case .rocket:
            // A rocket flying just above the road, with a flickering flame.
            let flicker = CGFloat(abs(sin(turn * 9)))
            let tailX: CGFloat = 40
            // No wheels here, so the special wheels change the flame instead.
            if let special = Gear.all.first(where: { $0.place == .wheels && gear.contains($0.id) }) {
                trail(special.id, &ctx, flicker)
            } else {
                fill(&ctx, [p(tailX, 64), p(tailX - 30 - flicker * 14, 75), p(tailX, 86)], Color(red: 1, green: 0.5, blue: 0.1))
                fill(&ctx, [p(tailX, 69), p(tailX - 16 - flicker * 8, 75), p(tailX, 81)], Color(red: 1, green: 0.95, blue: 0.55))
            }
            fill(&ctx, [p(52, 58), p(36, 44), p(70, 58)], Color(red: 0.85, green: 0.15, blue: 0.2))
            fill(&ctx, [p(52, 92), p(36, 106), p(70, 92)], Color(red: 0.85, green: 0.15, blue: 0.2))
            box(&ctx, CGRect(x: 40, y: 58, width: 140, height: 34), 10, Color(white: 0.93))
            fill(&ctx, [p(176, 58), p(218, 75), p(176, 92)], Color(red: 0.85, green: 0.15, blue: 0.2))
            dot(&ctx, p(146, 75), 9, Color(white: 0.4))
            dot(&ctx, p(146, 75), 6.5, glass)
            box(&ctx, CGRect(x: 60, y: 72, width: 70, height: 6), 3, Color(red: 0.85, green: 0.15, blue: 0.2))
        }
    }
}

// MARK: Accessories

/// Something to put on the car. Cars come from finds; accessories come from the other badges.
struct Gear: Identifiable {
    /// One accessory at a time in each place.
    enum Place { case roof, top, wing, tail, under, wheels, door }

    let id: String
    let he: String
    let en: String
    let place: Place
    /// The badge that gives it.
    let badge: String

    static let all: [Gear] = [
        Gear(id: "duck", he: "ברווז גומי", en: "Rubber duck", place: .roof, badge: "rare1"),
        Gear(id: "neon", he: "פסי ניאון", en: "Neon strips", place: .under, badge: "streak7"),
        Gear(id: "balloons", he: "בלונים", en: "Balloons", place: .tail, badge: "friends5"),
        Gear(id: "flag", he: "דגל מרוצים", en: "Racing flag", place: .tail, badge: "hundred"),
        Gear(id: "goldplate", he: "לוחית זהב", en: "Gold plate", place: .door, badge: "classic100"),
        Gear(id: "spoiler", he: "ספוילר", en: "Spoiler", place: .wing, badge: "points10000"),
        Gear(id: "crown", he: "כתר", en: "Crown", place: .top, badge: "gold1"),
        Gear(id: "donuts", he: "גלגלי דונאט", en: "Donut wheels", place: .wheels, badge: "day5"),
        Gear(id: "neonwheels", he: "גלגלי ניאון", en: "Neon wheels", place: .wheels, badge: "night"),
        Gear(id: "goldwheels", he: "גלגלי זהב", en: "Gold wheels", place: .wheels, badge: "shared10")
    ]

    static func named(_ id: String) -> Gear? { all.first { $0.id == id } }
    static func from(badge: String) -> Gear? { all.first { $0.badge == badge } }
}

extension SideCar {
    /// Where things sit on each car: the middle of the roof, the foot of the spoiler, the tail,
    /// and the stretch of the underside that carries the neon.
    private var spots: (roof: CGPoint, wing: CGPoint, tail: CGPoint, neon: CGRect) {
        switch style.kind {
        case .truck: return (CGPoint(x: 96, y: 20), CGPoint(x: 36, y: 20), CGPoint(x: 14, y: 84), CGRect(x: 102, y: 102, width: 60, height: 5))
        case .vespa: return (CGPoint(x: 92, y: 54), CGPoint(x: 42, y: 66), CGPoint(x: 32, y: 80), CGRect(x: 80, y: 97, width: 68, height: 5))
        case .old: return (CGPoint(x: 111, y: 42), CGPoint(x: 32, y: 70), CGPoint(x: 10, y: 82), CGRect(x: 78, y: 100, width: 64, height: 5))
        case .hatchback: return (CGPoint(x: 108, y: 38), CGPoint(x: 30, y: 67), CGPoint(x: 14, y: 82), CGRect(x: 84, y: 100, width: 52, height: 5))
        case .sports: return (CGPoint(x: 126, y: 53), CGPoint(x: 30, y: 79), CGPoint(x: 8, y: 88), CGRect(x: 75, y: 98, width: 74, height: 5))
        case .formula: return (CGPoint(x: 112, y: 58), CGPoint(x: 30, y: 80), CGPoint(x: 24, y: 84), CGRect(x: 76, y: 99, width: 78, height: 5))
        case .rocket: return (CGPoint(x: 124, y: 58), CGPoint(x: 66, y: 58), CGPoint(x: 46, y: 75), CGRect(x: 62, y: 92, width: 106, height: 5))
        }
    }

    private func oval(_ ctx: inout GraphicsContext, _ rect: CGRect, _ color: Color) {
        ctx.fill(Path(ellipseIn: rect), with: .color(color))
    }

    /// Neon light on the road; drawn before the car.
    private func glow(_ ctx: inout GraphicsContext) {
        let n = spots.neon
        oval(&ctx, CGRect(x: n.minX - 46, y: 103, width: n.width + 92, height: 24), Color(red: 0.15, green: 0.85, blue: 1.0).opacity(0.18))
        oval(&ctx, CGRect(x: n.minX - 22, y: 107, width: n.width + 44, height: 15), Color(red: 0.15, green: 0.85, blue: 1.0).opacity(0.35))
    }

    /// Special wheels, turning with the car.
    private func rims(_ id: String, _ ctx: inout GraphicsContext, _ c: CGPoint, _ r: CGFloat, rolled: Double = 0) {
        let spin = turn * 2 * .pi * 22 / Double(r) + rolled
        switch id {
        case "donuts":
            dot(&ctx, c, r, Color(red: 0.80, green: 0.54, blue: 0.27))
            dot(&ctx, c, r * 0.86, Color(red: 0.98, green: 0.47, blue: 0.68))
            for i in 0..<10 {
                let a = Double(i) / 10 * 2 * .pi + spin
                let d = r * (i % 2 == 0 ? 0.70 : 0.52)
                let q = p(c.x + CGFloat(cos(a)) * d, c.y + CGFloat(sin(a)) * d)
                dot(&ctx, q, r * 0.075, i % 3 == 0 ? Color.white : i % 3 == 1 ? Color(red: 1.0, green: 0.88, blue: 0.25) : Color(red: 0.35, green: 0.80, blue: 0.95))
            }
            dot(&ctx, c, r * 0.32, Color(red: 0.80, green: 0.54, blue: 0.27))
            dot(&ctx, c, r * 0.24, Color(white: 0.16))
        case "neonwheels":
            let pink = Color(red: 1.0, green: 0.25, blue: 0.85)
            dot(&ctx, c, r * 1.16, pink.opacity(0.25))
            dot(&ctx, c, r, Color(white: 0.08))
            dot(&ctx, c, r * 0.80, pink)
            dot(&ctx, c, r * 0.66, Color(white: 0.10))
            for i in 0..<6 {
                let a = Double(i) / 6 * 2 * .pi + spin
                fill(&ctx, [p(c.x + CGFloat(cos(a - 0.7)) * r * 0.16, c.y + CGFloat(sin(a - 0.7)) * r * 0.16), p(c.x + CGFloat(cos(a)) * r * 0.70, c.y + CGFloat(sin(a)) * r * 0.70), p(c.x + CGFloat(cos(a + 0.7)) * r * 0.16, c.y + CGFloat(sin(a + 0.7)) * r * 0.16)], pink)
            }
            dot(&ctx, c, r * 0.16, Color.white)
        default:
            let gold = Color(red: 0.98, green: 0.78, blue: 0.10)
            dot(&ctx, c, r * 0.76, gold)
            dot(&ctx, c, r * 0.64, Color(red: 0.42, green: 0.28, blue: 0.02))
            for i in 0..<5 {
                let a = Double(i) / 5 * 2 * .pi + spin - 1.57
                fill(&ctx, [p(c.x + CGFloat(cos(a - 0.9)) * r * 0.22, c.y + CGFloat(sin(a - 0.9)) * r * 0.22), p(c.x + CGFloat(cos(a - 0.18)) * r * 0.70, c.y + CGFloat(sin(a - 0.18)) * r * 0.70), p(c.x + CGFloat(cos(a + 0.18)) * r * 0.70, c.y + CGFloat(sin(a + 0.18)) * r * 0.70), p(c.x + CGFloat(cos(a + 0.9)) * r * 0.22, c.y + CGFloat(sin(a + 0.9)) * r * 0.22)], gold)
            }
            dot(&ctx, c, r * 0.24, gold)
            dot(&ctx, c, r * 0.11, Color(red: 1.0, green: 0.95, blue: 0.70))
        }
    }

    /// What the special wheels give the rocket: its flame, starting at x = 40, y = 75.
    private func trail(_ id: String, _ ctx: inout GraphicsContext, _ flicker: CGFloat) {
        switch id {
        case "donuts":
            fill(&ctx, [p(40, 64), p(12 - flicker * 10, 75), p(40, 86)], Color(red: 0.98, green: 0.47, blue: 0.68))
            fill(&ctx, [p(40, 69), p(25 - flicker * 6, 75), p(40, 81)], Color(red: 1.0, green: 0.85, blue: 0.92))
            for i in 0..<3 {
                let q = p(4 - CGFloat(i) * 17 - flicker * 3, 75 + (i % 2 == 0 ? -6 : 7))
                let d = 10 - CGFloat(i) * 2.2
                dot(&ctx, q, d, Color(red: 0.80, green: 0.54, blue: 0.27))
                dot(&ctx, q, d * 0.84, Color(red: 0.98, green: 0.47, blue: 0.68))
                dot(&ctx, p(q.x - d * 0.5, q.y - d * 0.3), 1.2, Color.white)
                dot(&ctx, p(q.x + d * 0.5, q.y - d * 0.3), 1.2, Color(red: 1.0, green: 0.88, blue: 0.25))
                dot(&ctx, p(q.x, q.y + d * 0.6), 1.2, Color(red: 0.35, green: 0.80, blue: 0.95))
                dot(&ctx, q, d * 0.3, Color(white: 0.16))
            }
        case "neonwheels":
            let pink = Color(red: 1.0, green: 0.25, blue: 0.85)
            fill(&ctx, [p(40, 57), p(-14 - flicker * 14, 75), p(40, 93)], pink.opacity(0.25))
            fill(&ctx, [p(40, 64), p(4 - flicker * 14, 75), p(40, 86)], pink)
            fill(&ctx, [p(40, 70), p(20 - flicker * 8, 75), p(40, 80)], Color.white)
            for i in 0..<2 {
                let x = -4 - CGFloat(i) * 14 - flicker * 6
                fill(&ctx, [p(x, 66), p(x - 9, 75), p(x, 84), p(x - 5, 84), p(x - 14, 75), p(x - 5, 66)], pink.opacity(i == 0 ? 0.9 : 0.55))
            }
        default:
            let gold = Color(red: 0.98, green: 0.78, blue: 0.10)
            fill(&ctx, [p(40, 62), p(0 - flicker * 14, 75), p(40, 88)], gold)
            fill(&ctx, [p(40, 68), p(18 - flicker * 8, 75), p(40, 82)], Color(red: 1.0, green: 0.96, blue: 0.72))
            for i in 0..<4 {
                let x = 8 - CGFloat(i) * 13 - flicker * 4
                let y = 75 + CGFloat(i % 2 == 0 ? -13 : 12)
                let d = 8 - CGFloat(i) * 1.2
                fill(&ctx, [p(x, y - d), p(x + d * 0.25, y - d * 0.25), p(x + d, y), p(x + d * 0.25, y + d * 0.25), p(x, y + d), p(x - d * 0.25, y + d * 0.25), p(x - d, y), p(x - d * 0.25, y - d * 0.25)], gold)
            }
        }
    }

    private var wheelSpots: [(x: CGFloat, r: CGFloat)] {
        switch style.kind {
        case .truck: return [(40, 18), (82, 18), (182, 18)]
        case .vespa: return [(64, 14), (164, 14)]
        case .old: return [(58, 18), (162, 18)]
        case .hatchback: return [(60, 22), (160, 22)]
        case .sports: return [(52, 21), (172, 21)]
        case .formula: return [(48, 26), (178, 22)]
        case .rocket: return []
        }
    }

    /// Every accessory gets to its place in its own way.
    private func arrive(_ id: String, _ at: CGFloat, _ context: GraphicsContext) {
        var ctx = context
        let left = 1 - at
        let soft = 1 - left * left * left
        switch Gear.named(id)?.place {
        case .roof:
            // The duck hops along the road, then jumps onto the roof.
            let road = 114 - spots.roof.y
            if at < 0.5 {
                let q = at * 2
                ctx.translateBy(x: -230 + 100 * q, y: road - abs(CGFloat(sin(Double(q) * 2 * .pi))) * 26)
            } else {
                let q = (at - 0.5) * 2
                ctx.translateBy(x: -130 * (1 - q), y: road * (1 - q) - 360 * q * (1 - q))
            }
        case .top, .door:
            // Falls from above and bounces once.
            let y: CGFloat = at < 0.6 ? -260 * (1 - (at / 0.6) * (at / 0.6)) : -110 * (at - 0.6) * (1 - at) / 0.16 * 0.4
            ctx.translateBy(x: 0, y: y)
        case .wing:
            // Slides in from behind, a little too far, and back.
            let over: CGFloat = CGFloat(sin(Double(at) * .pi)) * 10 * at
            ctx.translateBy(x: -260 * left * left * left + over, y: 0)
        case .tail:
            // Floats in on the wind.
            ctx.translateBy(x: -230 * (1 - soft), y: -110 * (1 - soft) + CGFloat(sin(Double(at) * 3 * .pi)) * 12 * left)
        case .under:
            // Flickers a few times before it stays on.
            let on = at > 0.85 || (at > 0.2 && sin(Double(at * at) * 60) > 0.1)
            guard on else { return }
            glow(&ctx)
        case .wheels:
            guard !wheelSpots.isEmpty else {
                ctx.opacity = Double(at)
                trail(id, &ctx, CGFloat(abs(sin(turn * 9))))
                return
            }
            // Roll along the road into place, the front one first.
            for (i, spot) in wheelSpots.reversed().enumerated() {
                let own = min(max((at - CGFloat(i) * 0.15) / 0.7, 0), 1)
                let away = 420 * (1 - own) * (1 - own)
                let c = CGPoint(x: spot.x - away, y: 115 - spot.r)
                dot(&ctx, c, spot.r, Color(white: 0.1))
                rims(id, &ctx, c, spot.r, rolled: -Double(away / spot.r))
            }
            return
        case nil: return
        }
        accessory(id, &ctx)
    }

    private func accessory(_ id: String, _ ctx: inout GraphicsContext) {
        let r = spots.roof, w = spots.wing, b = spots.tail, n = spots.neon
        let gold = Color(red: 0.98, green: 0.78, blue: 0.10)
        let red = Color(red: 0.90, green: 0.20, blue: 0.20)
        switch id {
        case "duck":
            let yellow = Color(red: 1.0, green: 0.86, blue: 0.16)
            let shade = Color(red: 0.93, green: 0.70, blue: 0.08)
            fill(&ctx, [p(r.x - 21, r.y - 20), p(r.x - 8, r.y - 13), p(r.x - 15, r.y - 6)], yellow)
            oval(&ctx, CGRect(x: r.x - 17, y: r.y - 18, width: 34, height: 19), yellow)
            oval(&ctx, CGRect(x: r.x - 11, y: r.y - 15, width: 17, height: 10), shade)
            dot(&ctx, p(r.x + 9, r.y - 25), 11, yellow)
            fill(&ctx, [p(r.x + 17, r.y - 29), p(r.x + 30, r.y - 24), p(r.x + 17, r.y - 19)], Color(red: 0.97, green: 0.48, blue: 0.10))
            dot(&ctx, p(r.x + 12, r.y - 28), 2.6, Color(white: 0.08))
            dot(&ctx, p(r.x + 13, r.y - 29), 0.9, Color.white)
        case "crown":
            // On the roof, or on the duck's head when both are on.
            let duck = gear.contains("duck")
            let k: CGFloat = duck ? 0.55 : 1
            let x = r.x + (duck ? 8 : 0)
            let y = r.y - (duck ? 34 : 0)
            fill(&ctx, [p(x - 20 * k, y), p(x - 24 * k, y - 25 * k), p(x - 11 * k, y - 14 * k), p(x, y - 32 * k), p(x + 11 * k, y - 14 * k), p(x + 24 * k, y - 25 * k), p(x + 20 * k, y)], gold)
            box(&ctx, CGRect(x: x - 20 * k, y: y - 8 * k, width: 40 * k, height: 8 * k), 1, Color(red: 0.86, green: 0.60, blue: 0.05))
            dot(&ctx, p(x - 24 * k, y - 26 * k), 3 * k, gold)
            dot(&ctx, p(x, y - 33 * k), 3.6 * k, red)
            dot(&ctx, p(x + 24 * k, y - 26 * k), 3 * k, gold)
            dot(&ctx, p(x - 11 * k, y - 4 * k), 2.4 * k, red)
            dot(&ctx, p(x, y - 4 * k), 2.4 * k, glass)
            dot(&ctx, p(x + 11 * k, y - 4 * k), 2.4 * k, red)
        case "spoiler":
            let blue = Color(red: 0.16, green: 0.42, blue: 0.95)
            fill(&ctx, [p(w.x - 11, w.y + 2), p(w.x - 16, w.y - 20), p(w.x - 11, w.y - 20), p(w.x - 5, w.y + 2)], Color(white: 0.45))
            fill(&ctx, [p(w.x + 7, w.y + 2), p(w.x + 2, w.y - 18), p(w.x + 7, w.y - 18), p(w.x + 13, w.y + 2)], Color(white: 0.45))
            // The side plate sweeps up towards the back, with a white stripe along it.
            fill(&ctx, [p(w.x - 38, w.y - 38), p(w.x - 28, w.y - 38), p(w.x + 22, w.y - 24), p(w.x + 24, w.y - 17), p(w.x - 30, w.y - 18)], blue)
            fill(&ctx, [p(w.x - 34.5, w.y - 30), p(w.x + 20, w.y - 21.5), p(w.x + 20, w.y - 19.5), p(w.x - 33, w.y - 26)], Color.white)
        case "balloons":
            for (dx, dy, color) in [(CGFloat(-26), CGFloat(-66), Color(red: 0.62, green: 0.35, blue: 0.90)), (20, -72, Color(red: 0.25, green: 0.75, blue: 0.45)), (-14, -90, red), (10, -98, gold), (-2, -72, Color(red: 0.20, green: 0.55, blue: 0.95))] {
                var string = Path()
                string.move(to: p(b.x + 2, b.y))
                string.addLine(to: p(b.x + dx, b.y + dy))
                ctx.stroke(string, with: .color(Color(white: 0.7)), lineWidth: 1.2)
                fill(&ctx, [p(b.x + dx - 3, b.y + dy + 15), p(b.x + dx, b.y + dy + 10), p(b.x + dx + 3, b.y + dy + 15)], color)
                oval(&ctx, CGRect(x: b.x + dx - 11, y: b.y + dy - 15, width: 22, height: 27), color)
                oval(&ctx, CGRect(x: b.x + dx - 6, y: b.y + dy - 10, width: 5, height: 8), Color.white.opacity(0.45))
            }
        case "goldplate":
            // A golden plate on the car's side, between the wheels.
            let plate = CGRect(x: n.midX - 25, y: n.minY - 20, width: 50, height: 16)
            ctx.fill(Path(plate.insetBy(dx: -2, dy: -2)), with: .color(Color(red: 0.45, green: 0.30, blue: 0.02)))
            ctx.fill(Path(plate), with: .linearGradient(Gradient(colors: [Color(red: 1.0, green: 0.93, blue: 0.55), Color(red: 0.93, green: 0.70, blue: 0.13), Color(red: 1.0, green: 0.88, blue: 0.42)]),
                                                        startPoint: plate.origin, endPoint: CGPoint(x: plate.maxX, y: plate.maxY)))
            ctx.fill(Path(CGRect(x: plate.minX, y: plate.minY, width: 7, height: plate.height)), with: .color(Theme.signBlue))
            ctx.draw(Text(verbatim: "099").font(.system(size: 14, weight: .heavy)).foregroundColor(Color(red: 0.25, green: 0.16, blue: 0.0)),
                     at: CGPoint(x: plate.midX + 3.5, y: plate.midY))
        case "flag":
            // A tall pole with a chequered flag blowing back.
            let top = p(b.x - 4, b.y - 82)
            var pole = Path()
            pole.move(to: p(b.x + 2, b.y))
            pole.addLine(to: top)
            ctx.stroke(pole, with: .color(Color(white: 0.55)), lineWidth: 3)
            dot(&ctx, top, 3, gold)
            let cell: CGFloat = 8
            func wave(_ column: Int) -> CGFloat { CGFloat(sin(Double(column) * 1.3)) * 3 }
            for column in 0..<4 {
                let x1 = top.x - CGFloat(column) * cell, x2 = x1 - cell
                let y1 = top.y + 3 + wave(column), y2 = top.y + 3 + wave(column + 1)
                for line in 0..<3 {
                    let a = CGFloat(line) * cell, c = a + cell
                    fill(&ctx, [p(x1, y1 + a), p(x2, y2 + a), p(x2, y2 + c), p(x1, y1 + c)],
                         (column + line) % 2 == 0 ? Color(white: 0.08) : Color.white)
                }
            }
        case "neon":
            let light = Color(red: 0.15, green: 0.85, blue: 1.0)
            box(&ctx, CGRect(x: n.minX - 5, y: n.minY - 4, width: n.width + 10, height: 13), 6, light.opacity(0.30))
            box(&ctx, CGRect(x: n.minX, y: n.minY, width: n.width, height: 5), 2.5, light)
            box(&ctx, CGRect(x: n.minX + 3, y: n.minY + 1.5, width: n.width - 6, height: 2), 1, Color.white)
        default: break
        }
    }
}

/// Opened from the car on the player's own page: the car as it looks now, every car of the garage, and
/// every accessory: tap an earned one to put it on or take it off; the rest are question marks.
struct GearWindow: View {
    let close: () -> Void
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage("carStyle") private var carStyle = "truck"

    var body: some View {
        let t = Wording(he: lang == "he")
        let earned = store.badgesEarned
        let mine = Gear.all.filter { earned.contains($0.badge) }
        let badges = Badges.all(for: store)
        let locked = Gear.all.filter { !earned.contains($0.badge) }
            .compactMap { item in badges.first { $0.id == item.badge } }
        let car = CarStyle.named(carStyle)
        return ZStack(alignment: .top) {
            Theme.panel.ignoresSafeArea()
            VStack(spacing: 14) {
                HStack {
                    Button(action: close) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(Theme.chalk)
                            .frame(width: 40, height: 40)
                            .glassBackground(in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(t("סגירה", "Close"))
                    Spacer()
                }
                .environment(\.layoutDirection, .leftToRight)
                .overlay {
                    Text(t("עיצוב הרכב", "Customize"))
                        .font(.title2.weight(.heavy))
                        .foregroundColor(Theme.chalk)
                }

                // The car as it looks now stays in view while the rest scrolls.
                SideCar(turn: 0, style: car, gear: store.gear)
                    .scaleEffect(0.8)
                    .frame(width: 176, height: 104)
                    .padding(.top, 46)
                    .padding(.bottom, 16)
                    .frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.plate.opacity(0.16)))

                ScrollView {
                    heading(t("הרכבים", "Cars"))
                    CarPicker().padding(2)
                    heading(t("האביזרים", "Accessories"))
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 3), spacing: 10) {
                        ForEach(mine) { item in
                            earnedCell(item, badges.first { $0.id == item.badge }, car, t)
                        }
                        // Not earned yet: what it is stays a surprise, only the badge that gives it is shown.
                        ForEach(locked) { badge in
                            lockedCell(badge, t)
                        }
                    }
                    .padding(2)  // room for the frame of a chosen one
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
        }
        .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(.headline)
            .foregroundColor(Theme.chalk)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 6)
    }

    private func earnedCell(_ item: Gear, _ badge: Badge?, _ car: CarStyle, _ t: Wording) -> some View {
        let on = store.gear.contains(item.id)
        return Button { store.toggle(item) } label: {
            VStack(spacing: 4) {
                SideCar(turn: 0, style: car, gear: [item.id])
                    .scaleEffect(0.32)
                    .frame(width: 70, height: 42)
                    .offset(y: 10)
                    .frame(maxWidth: .infinity, minHeight: 72)
                    .background(Theme.asphalt)
                    .clipped()
                    .overlay(Rectangle().stroke(on ? Theme.plate : Theme.line, lineWidth: on ? 3 : 1))
                // The badge that gave it, as on the ones still waiting.
                if let badge {
                    Text(t(badge.he, badge.en))
                        .font(.caption2.weight(.bold))
                        .foregroundColor(Theme.chalk)
                    Text(t(badge.heHow, badge.enHow))
                        .font(.caption2)
                        .foregroundColor(Theme.muted)
                }
            }
            .multilineTextAlignment(.center)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(t(item.he, item.en))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func lockedCell(_ badge: Badge, _ t: Wording) -> some View {
        VStack(spacing: 4) {
            Text("?")
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .foregroundColor(Theme.muted)
                .frame(maxWidth: .infinity, minHeight: 72)
                .background(Theme.asphalt)
                .overlay(Rectangle().stroke(Theme.line, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
            Text(t(badge.he, badge.en))
                .font(.caption2.weight(.bold))
                .foregroundColor(Theme.chalk)
            Text(t(badge.heHow, badge.enHow))
                .font(.caption2)
                .foregroundColor(Theme.muted)
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
    }
}

/// The garage: every car, the earned ones in colour and the rest locked.
/// Tap an earned car to put it on the opening screen; a newly earned car is chosen automatically.
struct CarPicker: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage("carStyle") private var carStyle = "truck"

    var body: some View {
        let current = CarStyle.named(carStyle).id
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
                    .overlay(Rectangle().stroke(current == style.id ? Theme.plate : Theme.line,
                                                lineWidth: current == style.id ? 3 : 1))
                    // Only locked cars get a label: what it takes to earn them.
                    Text(unlocked ? " "
                                  : style.finds >= 1000 ? (lang == "he" ? "סיבוב שלם" : "Full lap")
                                  : (lang == "he" ? "\(style.finds) מציאות" : "\(style.finds) finds"))
                        .font(.caption2)
                        .foregroundColor(Theme.muted)
                }
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Shown after the find that unlocks a car: the new car drives in and stops in the middle.
struct CarUnlockView: View {
    let car: CarStyle
    let done: () -> Void
    @AppStorage("lang") private var lang = "he"
    @State private var start = Date()
    @State private var leaving = false

    var body: some View {
        let t = Wording(he: lang == "he")
        return GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let elapsed = timeline.date.timeIntervalSince(start)
                // Drive in over 1.2 s, easing to a stop in the middle.
                let x = min(max(elapsed / 1.2, 0), 1)
                let arrive = 1 - pow(1 - x, 3)
                let carX: CGFloat = (geo.size.width / 2 + 150) * CGFloat(arrive) - 150
                let shown = min(max((elapsed - 1.0) / 0.4, 0), 1)
                ZStack {
                    Color.black.opacity(0.85)
                    ConfettiView(count: 90).allowsHitTesting(false).opacity(shown)
                    VStack(spacing: 14) {
                        Text(t("רכב חדש!", "New car!"))
                            .font(.system(size: 40, weight: .heavy, design: .rounded))
                            .foregroundColor(Theme.plate)
                            .opacity(shown)
                            .scaleEffect(0.7 + 0.3 * shown)
                        Rectangle().fill(Color.clear).frame(height: 150)
                        Text(t(car.he, car.en))
                            .font(.title.weight(.heavy))
                            .foregroundColor(.white)
                            .opacity(shown)
                        Text(t("מעכשיו הוא יופיע במסך הפתיחה", "It will now drive across the opening screen"))
                            .font(.subheadline)
                            .foregroundColor(Theme.muted)
                            .opacity(shown)
                    }
                    SideCar(turn: arrive * 2, style: car)
                        .scaleEffect(1.3)
                        .position(x: carX, y: geo.size.height / 2 + 8)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .ignoresSafeArea()
        .environment(\.layoutDirection, .leftToRight)
        .opacity(leaving ? 0 : 1)
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .onAppear {
            start = Date()
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { finish() }
        }
    }

    private func finish() {
        guard !leaving else { return }
        leaving = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { done() }
    }
}

/// An accessory won with a badge tries itself on the player's car, about a second; then the player says whether to keep it on.
struct GearUnlockView: View {
    let win: GearWin
    /// What the car already wears.
    let wearing: [String]
    /// true: put it on.
    let done: (Bool) -> Void
    @AppStorage("lang") private var lang = "he"
    @AppStorage("carStyle") private var carStyle = "truck"
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var start = Date()
    @State private var leaving = false
    @State private var landed = false
    /// The car has stopped moving: nothing more to draw.
    @State private var settled = false

    private static let wait = 0.25
    private static let travel = 0.9
    var body: some View {
        let t = Wording(he: lang == "he")
        let car = CarStyle.named(carStyle)
        let others = wearing.filter { Gear.named($0)?.place != win.gear.place }
        return GeometryReader { geo in
            ZStack {
                Color.black.opacity(0.85)
                if landed && !calm { ConfettiView(count: 70).allowsHitTesting(false) }
                TimelineView(.animation(paused: settled)) { timeline in
                    let elapsed = timeline.date.timeIntervalSince(start)
                    let at = calm ? 1 : min(max((elapsed - GearUnlockView.wait) / GearUnlockView.travel, 0), 1)
                    // The car sinks a little under what lands on it, and springs back.
                    let since = elapsed - GearUnlockView.wait - GearUnlockView.travel
                    let press = calm || since < 0 || since > 0.6 ? 0 : sin(since / 0.6 * 2 * .pi) * (0.6 - since) * 0.16
                    Group {
                        if at < 1 {
                            SideCar(turn: 0, style: car, gear: others, arriving: (win.gear.id, at))
                        } else {
                            SideCar(turn: 0, style: car, gear: others + [win.gear.id])
                        }
                    }
                    .scaleEffect(x: 1.35 * (1 + press * 0.5), y: 1.35 * (1 - press), anchor: .bottom)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2 + 30)
                }
                Text(t("הישג חדש: \(win.badge.he)", "New badge: \(win.badge.en)"))
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundColor(Theme.plate)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 28)
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.24)
                if landed {
                    VStack(spacing: 12) {
                        Text(t(win.gear.he, win.gear.en))
                            .font(.title3.weight(.heavy))
                            .foregroundColor(.white)
                        Button { finish(true) } label: {
                            Text(t("להרכיב על הרכב", "Put it on"))
                                .font(.headline)
                                .foregroundColor(Theme.ink)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Theme.plate)
                        }
                        Button { finish(false) } label: {
                            Text(t("לא עכשיו", "Not now"))
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .overlay(Rectangle().stroke(Color.white.opacity(0.4), lineWidth: 1.5))
                                .contentShape(Rectangle())
                        }
                    }
                    .buttonStyle(.plain)
                    .frame(width: min(300, geo.size.width - 60))
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.76)
                    .transition(.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .environment(\.layoutDirection, .leftToRight)
        .opacity(leaving ? 0 : 1)
        .allowsHitTesting(!leaving)
        .contentShape(Rectangle())
        .onTapGesture {}
        .task {
            // An open keyboard would cover the answers.
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            start = Date()
            if !calm { try? await Task.sleep(nanoseconds: UInt64((GearUnlockView.wait + GearUnlockView.travel) * 1_000_000_000)) }
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) { landed = true }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            try? await Task.sleep(nanoseconds: 900_000_000)
            settled = true
        }
    }

    private func finish(_ use: Bool) {
        guard !leaving else { return }
        withAnimation(.easeOut(duration: 0.2)) { leaving = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { done(use) }
    }
}

/// An accessory just won, and the badge that gave it.
struct GearWin: Identifiable {
    let gear: Gear
    let badge: Badge
    var id: String { gear.id }
}
