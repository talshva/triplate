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

    var body: some View {
        // The canvas is bigger than the 220 x 130 box, so a hat or a balloon isn't cut off.
        Canvas { ctx, _ in
            ctx.translateBy(x: 40, y: 60)
            if gear.contains("glow") { glow(&ctx) }
            draw(&ctx)
            for id in gear { accessory(id, &ctx) }
        }
        .frame(width: 300, height: 250)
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
            box(&ctx, CGRect(x: 18, y: 56, width: 4, height: 12), 1, Color(white: 0.12))
            box(&ctx, CGRect(x: 32, y: 56, width: 4, height: 12), 1, Color(white: 0.12))
            box(&ctx, CGRect(x: 8, y: 52, width: 36, height: 6), 2, Color(white: 0.12))
            box(&ctx, CGRect(x: 12, y: 66, width: 196, height: 34), 14, paint)
            box(&ctx, CGRect(x: 196, y: 74, width: 12, height: 9), 4, lamp)
            box(&ctx, CGRect(x: 12, y: 72, width: 8, height: 12), 3, tail)
            wheel(&ctx, x: 60, r: 22)
            wheel(&ctx, x: 160, r: 22)

        case .sports:
            let paint = Color(red: 0.98, green: 0.78, blue: 0.10)
            fill(&ctx, [p(4, 98), p(10, 82), p(70, 74), p(100, 54), p(150, 52), p(186, 72), p(214, 82), p(216, 98)], paint)
            fill(&ctx, [p(104, 58), p(118, 74), p(176, 74), p(150, 57)], glass)
            box(&ctx, CGRect(x: 6, y: 60, width: 26, height: 5), 2, Color(white: 0.12))
            box(&ctx, CGRect(x: 16, y: 64, width: 4, height: 16), 1, Color(white: 0.12))
            box(&ctx, CGRect(x: 30, y: 84, width: 170, height: 4), 2, Color(white: 0.12))
            box(&ctx, CGRect(x: 200, y: 84, width: 12, height: 6), 3, lamp)
            // Race number.
            dot(&ctx, p(146, 82), 9, Color.white)
            ctx.draw(Text("7").font(.system(size: 13, weight: .heavy)).foregroundColor(Theme.ink), at: p(146, 82))
            wheel(&ctx, x: 52, r: 21, rim: Color(white: 0.3))
            wheel(&ctx, x: 172, r: 21, rim: Color(white: 0.3))

        case .formula:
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

        case .rocket:
            // A rocket flying just above the road, with a flickering flame.
            let flicker = CGFloat(abs(sin(turn * 9)))
            let tailX: CGFloat = 40
            fill(&ctx, [p(tailX, 64), p(tailX - 30 - flicker * 14, 75), p(tailX, 86)], Color(red: 1, green: 0.5, blue: 0.1))
            fill(&ctx, [p(tailX, 69), p(tailX - 16 - flicker * 8, 75), p(tailX, 81)], Color(red: 1, green: 0.95, blue: 0.55))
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
    enum Place { case roof, front, tail, sky, under }

    let id: String
    let he: String
    let en: String
    let place: Place
    /// The badge that gives it.
    let badge: String

    static let all: [Gear] = [
        Gear(id: "duck", he: "ברווז גומי", en: "Rubber duck", place: .front, badge: "rare1"),
        Gear(id: "surf", he: "גלשן", en: "Surfboard", place: .roof, badge: "friends5"),
        Gear(id: "siren", he: "סירנה", en: "Siren", place: .roof, badge: "shared10"),
        Gear(id: "taxi", he: "שלט מונית", en: "Taxi sign", place: .roof, badge: "world8"),
        Gear(id: "crown", he: "כתר", en: "Crown", place: .roof, badge: "plat1"),
        Gear(id: "flames", he: "להבות", en: "Flames", place: .tail, badge: "streak7"),
        Gear(id: "flag", he: "דגל מרוץ", en: "Race flag", place: .tail, badge: "points10000"),
        Gear(id: "balloons", he: "בלונים", en: "Balloons", place: .tail, badge: "shared50"),
        Gear(id: "cloud", he: "ענן גשם", en: "Rain cloud", place: .sky, badge: "badluck"),
        Gear(id: "glow", he: "ניאון", en: "Neon glow", place: .under, badge: "night")
    ]

    static func named(_ id: String) -> Gear? { all.first { $0.id == id } }
    static func from(badge: String) -> Gear? { all.first { $0.badge == badge } }
}

extension SideCar {
    /// Where things sit on each car: on the roof, on the bonnet, and at the tail.
    private var spots: (roof: CGPoint, front: CGPoint, tail: CGPoint) {
        switch style.kind {
        case .truck: return (CGPoint(x: 72, y: 20), CGPoint(x: 168, y: 40), CGPoint(x: 14, y: 84))
        case .vespa: return (CGPoint(x: 74, y: 54), CGPoint(x: 155, y: 34), CGPoint(x: 30, y: 82))
        case .old: return (CGPoint(x: 111, y: 42), CGPoint(x: 186, y: 70), CGPoint(x: 9, y: 84))
        case .hatchback: return (CGPoint(x: 108, y: 38), CGPoint(x: 191, y: 67), CGPoint(x: 13, y: 84))
        case .sports: return (CGPoint(x: 126, y: 53), CGPoint(x: 190, y: 74), CGPoint(x: 6, y: 90))
        case .formula: return (CGPoint(x: 112, y: 58), CGPoint(x: 172, y: 78), CGPoint(x: 26, y: 88))
        case .rocket: return (CGPoint(x: 110, y: 58), CGPoint(x: 158, y: 58), CGPoint(x: 42, y: 75))
        }
    }

    private func oval(_ ctx: inout GraphicsContext, _ rect: CGRect, _ color: Color) {
        ctx.fill(Path(ellipseIn: rect), with: .color(color))
    }

    /// Light on the road; drawn before the car.
    private func glow(_ ctx: inout GraphicsContext) {
        oval(&ctx, CGRect(x: 0, y: 98, width: 220, height: 30), Color(red: 0.20, green: 0.90, blue: 1.0).opacity(0.22))
        oval(&ctx, CGRect(x: 16, y: 104, width: 188, height: 18), Color(red: 0.20, green: 0.90, blue: 1.0).opacity(0.55))
    }

    private func accessory(_ id: String, _ ctx: inout GraphicsContext) {
        let r = spots.roof, f = spots.front, b = spots.tail
        let gold = Color(red: 0.98, green: 0.78, blue: 0.10)
        let red = Color(red: 0.90, green: 0.20, blue: 0.20)
        switch id {
        case "crown":
            fill(&ctx, [p(r.x - 17, r.y), p(r.x - 19, r.y - 19), p(r.x - 9, r.y - 10), p(r.x, r.y - 24), p(r.x + 9, r.y - 10), p(r.x + 19, r.y - 19), p(r.x + 17, r.y)], gold)
            dot(&ctx, p(r.x - 9, r.y - 5), 2.5, red)
            dot(&ctx, p(r.x, r.y - 5), 2.5, glass)
            dot(&ctx, p(r.x + 9, r.y - 5), 2.5, red)
        case "surf":
            box(&ctx, CGRect(x: r.x - 18, y: r.y - 6, width: 4, height: 7), 1, Color(white: 0.15))
            box(&ctx, CGRect(x: r.x + 14, y: r.y - 6, width: 4, height: 7), 1, Color(white: 0.15))
            oval(&ctx, CGRect(x: r.x - 48, y: r.y - 15, width: 96, height: 11), Color(red: 0.98, green: 0.95, blue: 0.85))
            box(&ctx, CGRect(x: r.x - 40, y: r.y - 11, width: 80, height: 3), 1, Color(red: 0.10, green: 0.65, blue: 0.75))
        case "siren":
            oval(&ctx, CGRect(x: r.x - 22, y: r.y - 24, width: 44, height: 28), Color(red: 0.30, green: 0.55, blue: 1.0).opacity(0.25))
            box(&ctx, CGRect(x: r.x - 13, y: r.y - 15, width: 13, height: 13), 4, red)
            box(&ctx, CGRect(x: r.x, y: r.y - 15, width: 13, height: 13), 4, Color(red: 0.20, green: 0.45, blue: 1.0))
            box(&ctx, CGRect(x: r.x - 17, y: r.y - 4, width: 34, height: 5), 1, Color(white: 0.2))
        case "taxi":
            box(&ctx, CGRect(x: r.x - 20, y: r.y - 17, width: 40, height: 17), 3, gold)
            for i in 0..<4 {
                box(&ctx, CGRect(x: r.x - 16 + CGFloat(i) * 8, y: r.y - 13 + (i % 2 == 0 ? 0 : 5), width: 8, height: 5), 0, Color(white: 0.1))
            }
        case "duck":
            oval(&ctx, CGRect(x: f.x - 12, y: f.y - 13, width: 23, height: 14), Color(red: 1.0, green: 0.85, blue: 0.15))
            dot(&ctx, p(f.x + 6, f.y - 17), 7, Color(red: 1.0, green: 0.85, blue: 0.15))
            fill(&ctx, [p(f.x + 11, f.y - 20), p(f.x + 20, f.y - 16), p(f.x + 11, f.y - 13)], Color(red: 0.95, green: 0.50, blue: 0.10))
            dot(&ctx, p(f.x + 8, f.y - 19), 1.5, Color(white: 0.1))
        case "flames":
            let flicker = CGFloat(abs(sin(turn * 9)))
            fill(&ctx, [p(b.x, b.y - 8), p(b.x - 32 - flicker * 6, b.y), p(b.x, b.y + 8)], Color(red: 1.0, green: 0.45, blue: 0.10))
            fill(&ctx, [p(b.x, b.y - 4), p(b.x - 18 - flicker * 5, b.y), p(b.x, b.y + 4)], Color(red: 1.0, green: 0.92, blue: 0.45))
        case "flag":
            box(&ctx, CGRect(x: b.x + 4, y: b.y - 78, width: 3, height: 74), 1, Color(white: 0.6))
            box(&ctx, CGRect(x: b.x - 32, y: b.y - 78, width: 36, height: 24), 0, Color(white: 0.96))
            for row in 0..<4 {
                for column in 0..<6 where (row + column) % 2 == 0 {
                    box(&ctx, CGRect(x: b.x - 32 + CGFloat(column) * 6, y: b.y - 78 + CGFloat(row) * 6, width: 6, height: 6), 0, Color(white: 0.1))
                }
            }
        case "balloons":
            for (dx, dy, color) in [(CGFloat(-16), CGFloat(-74), red), (6, -88, gold), (22, -72, Color(red: 0.20, green: 0.55, blue: 0.95))] {
                var string = Path()
                string.move(to: p(b.x + 6, b.y - 8))
                string.addLine(to: p(b.x + dx, b.y + dy))
                ctx.stroke(string, with: .color(Color(white: 0.7)), lineWidth: 1.2)
                oval(&ctx, CGRect(x: b.x + dx - 11, y: b.y + dy - 14, width: 22, height: 26), color)
            }
        case "cloud":
            let y = r.y - 52
            for i in 0..<4 {
                box(&ctx, CGRect(x: r.x - 20 + CGFloat(i) * 13, y: y + 17 + CGFloat(i % 2) * 5, width: 2.5, height: 8), 1, Color(red: 0.35, green: 0.65, blue: 1.0))
            }
            oval(&ctx, CGRect(x: r.x - 32, y: y - 4, width: 36, height: 20), Color(white: 0.62))
            oval(&ctx, CGRect(x: r.x - 16, y: y - 14, width: 34, height: 30), Color(white: 0.70))
            oval(&ctx, CGRect(x: r.x + 2, y: y - 4, width: 34, height: 20), Color(white: 0.62))
        default: break
        }
    }
}

/// The accessories under the garage: earned ones can be put on and taken off, the rest say what gives them.
struct GearPicker: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage("carStyle") private var carStyle = "truck"

    var body: some View {
        let t = Wording(he: lang == "he")
        let earned = store.badgesEarned
        let badges = Badges.all(for: store)
        return VStack(alignment: .leading, spacing: 8) {
            Text(t("אביזרים", "Accessories"))
                .font(.subheadline.weight(.bold))
                .foregroundColor(Theme.chalk)
                .padding(.top, 6)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 3), spacing: 10) {
                ForEach(Gear.all) { item in
                    let open = earned.contains(item.badge)
                    let on = store.gear.contains(item.id)
                    Button { if open { store.toggle(item) } } label: {
                        VStack(spacing: 4) {
                            SideCar(turn: 0, style: CarStyle.named(carStyle), gear: [item.id])
                                .scaleEffect(0.32)
                                .frame(width: 70, height: 42)
                                .offset(y: 10)
                                .opacity(open ? 1 : 0.3)
                                .saturation(open ? 1 : 0)
                                .frame(maxWidth: .infinity, minHeight: 72)
                                .background(Theme.asphalt)
                                .clipped()
                                .overlay(Rectangle().stroke(on ? Theme.plate : Theme.line, lineWidth: on ? 3 : 1))
                            Text(t(item.he, item.en))
                                .font(.caption2.weight(.bold))
                                .foregroundColor(open ? Theme.chalk : Theme.muted)
                            if !open, let badge = badges.first(where: { $0.id == item.badge }) {
                                Text(t(badge.heHow, badge.enHow))
                                    .font(.caption2)
                                    .foregroundColor(Theme.muted)
                                    .multilineTextAlignment(.center)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// The garage in settings: every car, the earned ones in colour and the rest locked.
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
                let carX = -150 + (geo.size.width / 2 + 150) * arrive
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
