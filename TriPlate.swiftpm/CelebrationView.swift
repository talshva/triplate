import SwiftUI
import UIKit

/// Shown over everything when a number is found or a rare plate is caught:
/// confetti, the card, and then the card shrinks into the Collection tab.
struct CelebrationView: View {
    let card: CarCard
    let done: () -> Void
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @State private var showCard = false
    @State private var genie = false
    @State private var fade = false

    var body: some View {
        let t = Wording(he: lang == "he")
        let rareTitle = PlateLogic.isCarKind(card.rareHe) ? t("רכב נדיר!", "Rare car!") : t("לוחית נדירה!", "Rare plate!")
        let title = card.lap != nil ? t("סיבוב שלם! 000 עד 999", "Full lap! 000 to 999")
            : card.recovered == true ? t("השלמתם את \(card.number ?? "")!", "You filled in \(card.number ?? "")!")
            : card.from != nil ? t("קיבלתם את \(card.number ?? "")!", "You received \(card.number ?? "")!")
            : (card.number.map { t("מצאתם את \($0)!", "You found \($0)!") } ?? rareTitle)
        return GeometryReader { geo in
            ZStack {
                Color.black.opacity(fade ? 0 : 0.8)
                // A gift had its confetti when it was opened.
                if !genie, card.from == nil || card.lap != nil {
                    ConfettiView(count: card.lap != nil ? 260 : 110)
                        .allowsHitTesting(false)
                }
                VStack(spacing: 18) {
                    Text(title)
                        .font(.system(size: 36, weight: .heavy, design: .rounded))
                        .foregroundColor(card.recovered == true ? Theme.go : Theme.plate)
                        .scaleEffect(showCard ? 1 : 0.4)
                        .opacity(genie ? 0 : 1)
                    if card.recovered == true {
                        // A different touch for a skipped number found later.
                        Label(t("מספר שדילגתם עליו · החור בקיר נסגר", "A number you skipped · the gap is filled"), systemImage: "checkmark.seal.fill")
                            .font(.headline)
                            .foregroundColor(Theme.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Theme.go)
                            .opacity(genie ? 0 : 1)
                    }
                    StickerCard(card: card, large: true)
                        .frame(width: min(270, geo.size.width - 60))
                        .rotationEffect(.degrees(showCard && !genie ? -3 : 0))
                        .scaleEffect(x: genie ? 0.05 : (showCard ? 1 : 0.2),
                                     y: genie ? 0.02 : (showCard ? 1 : 0.2),
                                     anchor: .bottom)
                        .offset(y: genie ? geo.size.height * 0.55 : 0)
                        .opacity(showCard ? (genie ? 0.3 : 1) : 0)
                    if card.number != nil, card.from == nil, let badge = Badges.step(at: store.totalFinds) {
                        Label(t("הישג חדש: \(badge.he)", "New badge: \(badge.en)"), systemImage: "rosette")
                            .font(.headline)
                            .foregroundColor(Theme.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Theme.go)
                            .opacity(showCard && !genie ? 1 : 0)
                    }
                    Text(card.lap != nil ? t("+\(GameStore.lapBonus.formatted()) נק׳ · מתחילים שוב מ-000", "+\(GameStore.lapBonus.formatted()) pts · starting again from 000")
                                         : t("נכנס לאוסף…", "Adding to your collection…"))
                        .font(.subheadline)
                        .foregroundColor(Theme.muted)
                        .opacity(showCard && !genie ? 1 : 0)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { collect() }
        .onAppear {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.spring(response: 0.55, dampingFraction: 0.6).delay(0.25)) { showCard = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + (card.lap != nil ? 6 : 3.2)) { collect() }
        }
    }

    /// The card is pulled down into the Collection tab, then the overlay closes.
    private func collect() {
        guard showCard, !genie else { return }
        withAnimation(.easeIn(duration: 0.6)) { genie = true }
        withAnimation(.easeOut(duration: 0.3).delay(0.45)) { fade = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            done()
        }
    }
}

/// Falling confetti, drawn frame by frame.
struct ConfettiView: View {
    private struct Piece {
        let x: CGFloat
        let delay: Double
        let speed: CGFloat
        let spin: Double
        let drift: CGFloat
        let color: Color
        let width: CGFloat
        let height: CGFloat
    }

    @State private var start = Date()
    @State private var pieces: [Piece]

    init(count: Int = 110) {
        _pieces = State(initialValue: ConfettiView.makePieces(count))
    }

    private static func makePieces(_ count: Int) -> [Piece] {
        (0..<count).map { _ in
        Piece(x: .random(in: 0...1),
              delay: .random(in: 0...0.8),
              speed: .random(in: 240...520),
              spin: .random(in: 2...9),
              drift: .random(in: -50...50),
              color: [Theme.plate, Theme.go, Theme.signBlue, Theme.chalk, Color.red].randomElement() ?? Theme.plate,
              width: .random(in: 6...11),
              height: .random(in: 10...18))
        }
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let elapsed = timeline.date.timeIntervalSince(start)
                for piece in pieces {
                    let life = elapsed - piece.delay
                    guard life > 0 else { continue }
                    let y = -20 + CGFloat(life) * piece.speed
                    if y > size.height + 20 { continue }
                    let x = piece.x * size.width + CGFloat(sin(life * 3)) * piece.drift
                    var c = context
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(life * piece.spin))
                    c.fill(Path(CGRect(x: -piece.width / 2, y: -piece.height / 2, width: piece.width, height: piece.height)),
                           with: .color(piece.color))
                }
            }
        }
    }
}
