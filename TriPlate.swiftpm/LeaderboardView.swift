import SwiftUI

struct LeaderboardView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage("nickname") private var nickname = ""
    @State private var showProfile = false

    var body: some View {
        let t = Wording(he: lang == "he")
        let reached = store.target == 0 ? (store.laps > 0 ? "999" : "—") : GameStore.label(store.target - 1)
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TopBar { TabTitle(text: t("טבלה", "Leaderboard")) }

                    // Your row; tap it for your personal page.
                    Button { showProfile = true } label: {
                    HStack(spacing: 12) {
                        Text("1")
                            .font(.title2.weight(.heavy))
                            .foregroundColor(Theme.ink)
                            .frame(width: 40, height: 40)
                            .background(Theme.plate)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(nickname)
                                .font(.headline)
                                .foregroundColor(Theme.chalk)
                            Text(store.laps > 0 ? t("\(store.laps) סיבובים · הגעתם עד \(reached)", "\(store.laps) laps · reached \(reached)")
                                                : t("הגעתם עד \(reached)", "Reached \(reached)"))
                                .font(.caption)
                                .foregroundColor(Theme.muted)
                            RareTierCounts(cards: store.cards)
                                .padding(.top, 2)
                        }
                        Spacer()
                        // The rank is the hunt itself: laps first, then the number being hunted.
                        HStack(spacing: 6) {
                            if store.laps > 0 {
                                HStack(spacing: 2) {
                                    Image(systemName: "medal.fill")
                                        .foregroundColor(Theme.plate)
                                    if store.laps > 1 {
                                        Text("×\(store.laps)")
                                            .font(.caption.weight(.heavy))
                                            .foregroundColor(Theme.plate)
                                    }
                                }
                            }
                            Text(store.finished ? "999" : store.targetLabel)
                                .font(.system(size: 22, weight: .heavy, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(Theme.ink)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 3)
                                .background(Theme.plate)
                        }
                        .environment(\.layoutDirection, .leftToRight)
                    }
                    .padding(12)
                    .background(Theme.panel)
                    .overlay(Rectangle().stroke(Theme.plate, lineWidth: 2))
                    }
                    .buttonStyle(.plain)

                    // The online board is opt-in; this explains what joining will take.
                    VStack(alignment: .leading, spacing: 8) {
                        Label(t("הטבלה המקוונת · בקרוב", "The online board · coming soon"), systemImage: "globe")
                            .font(.headline)
                            .foregroundColor(Theme.plate)
                        Text(t("המשחק עובד גם בלי טבלה. מי שירצה להתחרות מול שחקנים אחרים יתחבר עם אפל או גוגל ויאשר את התקנון. שיתוף מיקום יהיה לגמרי לבחירתכם.",
                               "The game works without the board. To compete with other players you'll sign in with Apple or Google and accept the terms. Sharing your location will be entirely your choice."))
                            .font(.footnote)
                            .foregroundColor(Theme.chalk)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(t("המיקום בטבלה נקבע לפי המדליות ולפי המספר שאתם מחפשים. יופיעו בה גם הכינוי, הרכב מהמוסך והלוחיות הנדירות עם התמונה שלהן, כדי שכולם יראו שהן אמיתיות. הנקודות הן שלכם לבזבז.",
                               "Your place on the board is set by your medals and the number you're hunting. It also shows your nickname, your car and your rare plates with their photos, so everyone can see they're real. Points are yours to spend."))
                            .font(.footnote)
                            .foregroundColor(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .background(Theme.panel)

                    Text(t("המרוץ השבועי", "Weekly race"))
                        .font(.headline)
                        .foregroundColor(Theme.chalk)
                    HStack(spacing: 10) {
                        StatBox(value: "\(store.weekFinds)", caption: t("מציאות", "Finds"))
                        StatBox(value: "\(store.streak)", caption: t("ימים ברצף", "Day streak"))
                    }

                    PaceSection()
                }
                .padding(16)
            }
        }
        .sheet(isPresented: $showProfile) { ProfileView() }
    }
}
