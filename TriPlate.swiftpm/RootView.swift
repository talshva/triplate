import SwiftUI

/// Opening animation, then nickname, then the guide (first time only), then the three tabs.
struct RootView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage("nickname") private var nickname = ""
    @AppStorage("introSeen") private var introSeen = false
    @State private var splashDone = false
    @State private var tab = 0

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            if !splashDone {
                SplashView {
                    withAnimation(.easeInOut(duration: 0.35)) { splashDone = true }
                }
                .transition(.opacity)
            } else if nickname.trimmingCharacters(in: .whitespaces).isEmpty {
                NicknameView()
                    .transition(.opacity)
            } else if !introSeen {
                IntroView {
                    withAnimation(.easeInOut(duration: 0.35)) { introSeen = true }
                }
                .transition(.opacity)
            } else {
                TabView(selection: $tab) {
                    CaptureView()
                        .tabItem { Label(t("צילום", "Capture"), systemImage: "camera.viewfinder") }
                        .tag(0)
                    CollectionView()
                        .tabItem { Label(t("אוסף", "Collection"), systemImage: "square.grid.2x2.fill") }
                        .tag(1)
                    LeaderboardView()
                        .tabItem { Label(t("טבלה", "Leaderboard"), systemImage: "trophy.fill") }
                        .tag(2)
                }
                .tint(Theme.plate)
                .overlay {
                    if let id = store.celebration, let card = store.card(id) {
                        CelebrationView(card: card) { store.celebration = nil }
                            .id(id)
                    }
                }
            }
        }
        .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        .preferredColorScheme(.dark)
    }
}
