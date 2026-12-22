import SwiftUI

/// The player's personal page: car, level (current number and lap medals), points, stats and the
/// wall of rare plates with their photos. For now it shows the player's own data; once the online
/// board exists, the same page is what other players see.
struct ProfileView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage("nickname") private var nickname = ""
    @AppStorage("carStyle") private var carStyle = "truck"
    @Environment(\.dismiss) private var dismiss
    @State private var open: CarCard?

    var body: some View {
        let t = Wording(he: lang == "he")
        let rares = store.cards.filter { $0.rareHe != nil }.sorted { $0.points > $1.points }
        let badges = Badges.all(for: store).filter(\.earned).count
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    HStack {
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.headline).foregroundColor(Theme.chalk)
                        }
                    }

                    // The car from the garage is the player's picture.
                    ZStack {
                        Rectangle().fill(Theme.panel)
                        SideCar(turn: 0, style: CarStyle.named(carStyle))
                            .scaleEffect(0.75)
                            .frame(width: 165, height: 98)
                    }
                    .frame(width: 190, height: 110)
                    .overlay(Rectangle().stroke(Theme.plate, lineWidth: 3))

                    Text(nickname.isEmpty ? t("שחקן", "Player") : nickname)
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundColor(Theme.chalk)

                    // Level: the number being hunted, with a medal for each full lap.
                    HStack(spacing: 10) {
                        NumberPlate(text: store.targetLabel, size: 40)
                        if store.laps > 0 {
                            VStack(spacing: 0) {
                                Image(systemName: "medal.fill")
                                    .font(.system(size: 26, weight: .bold))
                                    .foregroundColor(Color(red: 0.95, green: 0.72, blue: 0.15))
                                if store.laps > 1 {
                                    Text("×\(store.laps)").font(.caption.weight(.heavy)).foregroundColor(Theme.chalk)
                                }
                            }
                        }
                    }
                    .environment(\.layoutDirection, .leftToRight)

                    HStack(spacing: 10) {
                        StatBox(value: store.points.formatted(), caption: t("נקודות", "Points"))
                        StatBox(value: "\(store.totalFinds)", caption: t("מציאות", "Finds"))
                    }
                    HStack(spacing: 10) {
                        StatBox(value: "\(rares.count)", caption: t("נדירות", "Rare"))
                        StatBox(value: "\(store.bestStreak)", caption: t("שיא ימים ברצף", "Best streak"))
                        StatBox(value: "\(badges)", caption: t("הישגים", "Badges"))
                    }
                    RareTierCounts(cards: store.cards)
                        .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 10) {
                        Text(t("קיר הלוחיות הנדירות", "Rare plate wall"))
                            .font(.headline)
                            .foregroundColor(Theme.chalk)
                        if rares.isEmpty {
                            Text(t("עוד אין לוחיות נדירות. הן יופיעו כאן עם התמונה שצילמתם.",
                                   "No rare plates yet. They'll show here with the photo you took."))
                                .font(.footnote)
                                .foregroundColor(Theme.muted)
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                                ForEach(rares) { card in
                                    Button { open = card } label: { StickerCard(card: card) }
                                        .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)
            }
        }
        .sheet(item: $open) { card in
            ZStack {
                Theme.asphalt.ignoresSafeArea()
                StickerCard(card: card, large: true).padding(30)
            }
            .presentationDetents([.medium, .large])
            .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        }
        // A sheet doesn't take the app's direction by itself.
        .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
    }
}
