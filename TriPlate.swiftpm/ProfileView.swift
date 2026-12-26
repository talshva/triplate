import SwiftUI

/// The player's own page, a section of the leaderboard tab. The car, figures and rare plates are the
/// parts other players see too (PublicProfileView); the activity is only here.
struct MyProfileSection: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage("nickname") private var nickname = ""
    @AppStorage("carStyle") private var carStyle = "truck"
    @State private var open: CarCard?
    @State private var plates: [SharedRare] = []
    @State private var garage = false

    var body: some View {
        let t = Wording(he: lang == "he")
        return VStack(spacing: 18) {
            ProfileHeader(car: carStyle, gear: store.gear, name: nickname.isEmpty ? t("שחקן", "Player") : nickname,
                          target: store.target, laps: store.laps, points: store.points, finds: store.totalFinds,
                          rares: plates.count, streak: store.bestStreak, badges: store.badgesEarned.count, customize: { garage = true })
            ActivitySection()
            RareTierWall(plates: plates) { open = $0.card }
        }
        .frame(maxWidth: .infinity)
        .onAppear(perform: loadPlates)
        .onChange(of: store.cards.count) { _ in loadPlates() }
        .sheet(isPresented: $garage) { GearWindow { garage = false } }
        .sheet(item: $open) { card in
            ZStack {
                Theme.asphalt.ignoresSafeArea()
                StickerCard(card: card, large: true).padding(30)
            }
            .presentationDetents([.medium, .large])
            // A sheet doesn't take the app's direction by itself.
            .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        }
    }

    private func loadPlates() {
        plates = store.cards.filter { $0.rareHe != nil }.map { SharedRare(card: $0, photo: PlateCrops.image(for: $0.id)) }
    }
}
