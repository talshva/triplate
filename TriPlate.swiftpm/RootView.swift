import StoreKit
import SwiftUI

/// Opening animation, then sign-in (or not), nickname, terms, permissions, then the guide and the tour of the tabs (first time only), then the three tabs.
struct RootView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage("nickname") private var nickname = ""
    @AppStorage("welcomeDone") private var welcomeDone = false
    @AppStorage("introSeen") private var introSeen = false
    @AppStorage("termsAccepted") private var termsAccepted = false
    @State private var splashDone = false
    @State private var permissionsDone = !PermissionsView.needed
    @AppStorage("appearance") private var appearance = "system"
    @State private var tab = 0
    /// The tour of the tabs, while it runs.
    @State private var tourStep: Int?
    @State private var tourDark = false
    @State private var tourReady = false
    /// The opening screen always shows the best car unlocked so far.
    @AppStorage("carStyle") private var carStyle = "truck"
    /// A car just unlocked, shown with its own animation after the find card.
    @State private var newCar: CarStyle?
    @ObservedObject private var lab = DevLab.shared
    @Environment(\.requestReview) private var requestReview
    @AppStorage("ratingAsked") private var ratingAsked = false
    @ObservedObject private var online = Online.shared

    var body: some View {
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            if !splashDone {
                SplashView {
                    withAnimation(.easeInOut(duration: 0.35)) { splashDone = true }
                }
                .transition(.opacity)
            } else if !welcomeDone && online.available && (nickname.isEmpty || !online.signedIn) {
                WelcomeView()
                    .transition(.opacity)
            } else if nickname.trimmingCharacters(in: .whitespaces).isEmpty {
                NicknameView()
                    .transition(.opacity)
            } else if !termsAccepted {
                TermsView()
                    .transition(.opacity)
            } else if !permissionsDone {
                PermissionsView { withAnimation(.easeInOut(duration: 0.35)) { permissionsDone = true } }
                    .transition(.opacity)
            } else {
                TabView(selection: $tab) {
                    CaptureView()
                        .tabBarSpace()
                        .toolbar(.hidden, for: .tabBar)
                        .tag(0)
                    CollectionView()
                        .tabBarSpace()
                        .toolbar(.hidden, for: .tabBar)
                        .tag(1)
                    LeaderboardView()
                        .tabBarSpace()
                        .toolbar(.hidden, for: .tabBar)
                        .tag(2)
                }
                .tint(Theme.plate)
                .overlay {
                    if let tourStep, tourDark { TourShade(step: tourStep).transition(.opacity) }
                }
                .overlay(alignment: .bottom) {
                    GlassTabBar(tab: $tab, ringed: tourStep != nil && tourDark)
                }
                .overlay {
                    if let tourStep {
                        TourCard(step: tourStep, dark: tourDark, ready: tourReady, next: nextStep, back: previousStep, end: finishCoach)
                            .task(id: tourStep) { await playStep() }
                            .transition(.opacity)
                    } else if !introSeen {
                        IntroSheet(done: startTour)
                            .transition(.opacity)
                    }
                }
                .overlay {
                    if let id = store.celebration, let card = store.card(id) {
                        CelebrationView(card: card) {
                            store.celebration = nil
                            // A find that unlocks a car (or the full lap, for the rocket) gets the garage moment.
                            let car = card.lap != nil ? CarStyle.all.last
                                : (card.number != nil && card.from == nil ? CarStyle.unlocked(at: store.totalFinds) : nil)
                            if let car {
                                carStyle = car.id
                                withAnimation(.easeInOut(duration: 0.3)) { newCar = car }
                            } else {
                                askForRating()
                            }
                        }
                        .id(id)
                    }
                }
                .overlay {
                    if let car = newCar {
                        CarUnlockView(car: car) {
                            withAnimation(.easeInOut(duration: 0.3)) { newCar = nil }
                            askForRating()
                        }
                        .transition(.opacity)
                    }
                }
            }
        }
        .modifier(FriendHooks(store: store, playing: splashDone && termsAccepted && permissionsDone && introSeen && !nickname.isEmpty,
                              busy: newCar != nil))
        .modifier(CloudHooks(store: store, publish: publishOnline))
        .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        .preferredColorScheme(appearanceScheme(appearance))
        .onChange(of: lab.replaySplash) { replay in
            // Test lab: play the opening screen again.
            guard replay else { return }
            lab.replaySplash = false
            splashDone = false
        }
        .onChange(of: lab.showCar?.id) { _ in
            guard let car = lab.showCar else { return }
            lab.showCar = nil
            withAnimation(.easeInOut(duration: 0.3)) { newCar = car }
        }
        .onAppear {
            // Keep the player's choice, unless it isn't earned (or no longer exists): then the newest earned car.
            if !CarStyle.named(carStyle).unlocked(finds: store.totalFinds, laps: store.laps) || CarStyle.named(carStyle).id != carStyle {
                carStyle = (CarStyle.all.last { $0.unlocked(finds: store.totalFinds, laps: store.laps) } ?? CarStyle.all[0]).id
            }
        }
        // Keep the online board row up to date (only when the player joined it).
        .onChange(of: store.edits) { _ in publishOnline() }
        .onChange(of: nickname) { _ in publishOnline() }
        .onChange(of: carStyle) { _ in publishOnline() }
        .onChange(of: introSeen) { seen in
            // "Help" in settings starts the walkthrough again.
            if !seen {
                tab = 0
                tourStep = nil
            }
        }
    }

    /// Once, after 009 was found (the hunt is at 010) and its animations are over: Apple's own rating window.
    /// Apple allows no home-made one, and shows nothing in TestFlight, so there it isn't counted as asked.
    private func askForRating() {
        guard !ratingAsked, store.target >= 10 || store.laps > 0 else { return }
        // Never over another moment: then it waits for the next find.
        guard !store.hundredDue, store.newGear.isEmpty else { return }
        #if !DEBUG
        guard Bundle.main.appStoreReceiptURL?.lastPathComponent != "sandboxReceipt" else { return }
        #endif
        ratingAsked = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            requestReview()
        }
    }

    /// The guide's pages are over: the game shows as it is, and the tour starts on it.
    private func startTour() {
        tab = 0
        tourDark = false
        tourReady = false
        withAnimation(.easeInOut(duration: 0.3)) { tourStep = 0 }
    }

    /// Each step: a moment to see the page, then the dark and the words, then the arrow.
    private func playStep() async {
        guard tourStep != nil else { return }
        if !tourDark {
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.45)) { tourDark = true }
        }
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        guard !Task.isCancelled else { return }
        withAnimation(.easeInOut(duration: 0.25)) { tourReady = true }
    }

    private func nextStep() {
        guard let step = tourStep, tourReady else { return }
        if step < Tour.steps.count - 1 { go(to: step + 1) } else { finishCoach() }
    }

    private func previousStep() {
        guard let step = tourStep, tourReady, step > 0 else { return }
        go(to: step - 1)
    }

    private func go(to step: Int) {
        let page = Tour.steps[step].tab
        tourReady = false
        if page == tab {
            withAnimation(.easeInOut(duration: 0.35)) { tourStep = step }
        } else {
            // Another tab: lights on first.
            withAnimation(.easeInOut(duration: 0.25)) { tourDark = false }
            tourStep = step
            tab = page
        }
    }

    private func publishOnline() {
        guard termsAccepted else { return }
        Online.shared.publish(nickname: nickname, car: carStyle, store: store)
        Online.shared.syncRares(store.cards)
    }

    private func finishCoach() {
        tab = 0
        withAnimation(.easeInOut(duration: 0.3)) {
            introSeen = true
            tourStep = nil
            tourDark = false
        }
    }
}
