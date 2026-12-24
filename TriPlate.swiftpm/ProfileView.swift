import SwiftUI

/// The player's own page: car, number, points and the rare plates with their photos. Other players
/// see the same parts in PublicProfileView.
struct ProfileView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage("nickname") private var nickname = ""
    @AppStorage("carStyle") private var carStyle = "truck"
    @Environment(\.dismiss) private var dismiss
    @State private var open: CarCard?
    @State private var plates: [SharedRare] = []

    var body: some View {
        let t = Wording(he: lang == "he")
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

                    ProfileHeader(car: carStyle, gear: store.gear, name: nickname.isEmpty ? t("שחקן", "Player") : nickname,
                                  target: store.target, laps: store.laps, points: store.points, finds: store.totalFinds,
                                  rares: plates.count, streak: store.bestStreak, badges: store.badgesEarned.count)
                    RareTierWall(plates: plates) { open = $0.card }
                }
                .padding(16)
            }
        }
        .onAppear {
            plates = store.cards.filter { $0.rareHe != nil }.map { SharedRare(card: $0, photo: PlateCrops.image(for: $0.id)) }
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
