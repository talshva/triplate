import SwiftUI

import AuthenticationServices

struct LeaderboardView: View {
    @EnvironmentObject private var store: GameStore
    @ObservedObject private var online = Online.shared
    @ObservedObject private var friends = Friends.shared
    @AppStorage("carStyle") private var carStyle = "truck"
    @AppStorage("lang") private var lang = "he"
    @AppStorage("nickname") private var nickname = ""
    @State private var showProfile = false
    @State private var openPlayer: BoardRow?
    /// 0: the online leaderboard, 1: the player's own stats, 2: friends.
    @State private var section = 0

    var body: some View {
        let t = Wording(he: lang == "he")
        let reached = store.target == 0 ? (store.laps > 0 ? "999" : "—") : GameStore.label(store.target - 1)
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TopBar { TabTitle(text: t("טבלה", "Leaderboard")) }

                    Picker("", selection: $section) {
                        Text(t("טבלת השיאים", "Leaderboard")).tag(0)
                        Text(friends.requests.isEmpty ? t("חברים", "Friends") : t("חברים (\(friends.requests.count))", "Friends (\(friends.requests.count))")).tag(2)
                        Text(t("הנתונים שלי", "My stats")).tag(1)
                    }
                    .pickerStyle(.segmented)

                    if section == 0 {
                    if online.available {
                        onlineSection(t)
                    } else {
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
                    }
                    } else if section == 2 {
                        if online.signedIn { FriendsSection { openPlayer = $0 } } else { joinCard(t) }
                    } else {
                    // Your row; tap it for your personal page.
                    Button { showProfile = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "person.fill")
                            .font(.title3.weight(.heavy))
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

                    Text(t("המרוץ השבועי", "Weekly race"))
                        .font(.headline)
                        .foregroundColor(Theme.chalk)
                    HStack(spacing: 10) {
                        StatBox(value: "\(store.weekFinds)", caption: t("מציאות", "Finds"))
                        StatBox(value: "\(store.streak)", caption: t("ימים ברצף", "Day streak"))
                    }

                    PaceSection()
                    }
                }
                .padding(16)
            }
        }
        // The tab button always opens the leaderboard itself.
        .onReceive(NotificationCenter.default.publisher(for: .tabTapped)) { tap in
            if tap.object as? Int == 2 { section = 0 }
        }
        .sheet(isPresented: $showProfile) { ProfileView() }
        .sheet(item: $openPlayer) { PublicProfileView(row: $0) }
    }

    /// The live top 100, with a sign-in card first for players who haven't joined.
    @ViewBuilder
    private func onlineSection(_ t: Wording) -> some View {
        if !online.signedIn {
            joinCard(t)
        }
        if let problem = online.problem {
            Text(problem)
                .font(.caption)
                .foregroundColor(.red)
                .onTapGesture { online.problem = nil }
        }
        if !online.board.isEmpty {
            // Lazy: only the rows on screen are built, so a full board scrolls smoothly.
            LazyVStack(spacing: 8) {
                // Far down the board, your own row also opens the list.
                if let place = online.board.firstIndex(where: { $0.id == online.uid }), place >= 8 {
                    Button { showProfile = true } label: { boardRow("\(place + 1)", online.board[place], mine: true) }
                        .buttonStyle(.plain)
                        .padding(.bottom, 8)
                }
                ForEach(Array(online.board.enumerated()), id: \.element.id) { i, row in
                    if row.id == online.uid {
                        Button { showProfile = true } label: { boardRow("\(i + 1)", row, mine: true) }
                            .buttonStyle(.plain)
                    } else if !online.isHidden(player: row.id) {
                        // Profiles are open to players who joined the board themselves.
                        Button { openPlayer = row } label: { boardRow("\(i + 1)", row, mine: false) }
                            .buttonStyle(.plain)
                            .allowsHitTesting(online.signedIn)
                    }
                }
                // Joined, but below the 100 rows shown: your own row still closes the list.
                if let uid = online.uid, !online.board.contains(where: { $0.id == uid }) {
                    Button { showProfile = true } label: {
                        boardRow("100+", BoardRow(id: uid, nickname: nickname, car: carStyle, target: store.target,
                                                  laps: store.laps, tiers: RareTierCounts.online(store.cards)), mine: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func joinCard(_ t: Wording) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(t("הטבלה המקוונת", "The online board"), systemImage: "globe")
                .font(.headline)
                .foregroundColor(Theme.plate)
            Text(t("התחברו כדי להצטרף לטבלת השיאים המקוונת.", "Sign in to join the online leaderboard."))
                .font(.footnote)
                .foregroundColor(Theme.chalk)
                .fixedSize(horizontal: false, vertical: true)
            Text(t("הכינוי וההתקדמות שלכם יוצגו לכולם, ותמונות הלוחיות הנדירות לשחקנים מחוברים.",
                   "Your nickname and progress are shown to everyone, and your rare-plate photos to signed-in players."))
                .font(.caption)
                .foregroundColor(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            SignInWithAppleButton(.continue) { online.prepare($0) } onCompletion: { result in
                online.finish(result) { publishNow() }
            }
            .signInWithAppleButtonStyle(.white)
            .frame(height: 46)
            .disabled(online.busy)
        }
        .padding(12)
        .background(Theme.panel)
    }

    private func boardRow(_ place: String, _ row: BoardRow, mine: Bool) -> some View {
        let top3 = ["1", "2", "3"].contains(place)
        return HStack(spacing: 10) {
            Text(place)
                .font(.headline.weight(.heavy))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundColor(top3 ? Theme.ink : Theme.chalk)
                .frame(width: 34, height: 34)
                .background(top3 ? Theme.plate : Theme.line)
            VStack(alignment: .leading, spacing: 3) {
                Text(row.nickname)
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(Theme.chalk)
                    .lineLimit(1)
                RareTierCounts(cards: [], given: row.tierCounts)
            }
            Spacer()
            HStack(spacing: 4) {
                if row.laps > 0 {
                    Image(systemName: "medal.fill").foregroundColor(Theme.plate)
                    if row.laps > 1 {
                        Text("×\(row.laps)").font(.caption.weight(.heavy)).foregroundColor(Theme.plate)
                    }
                }
                Text(GameStore.label(min(row.target, 999)))
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(Theme.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Theme.plate)
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .padding(10)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(mine ? Theme.plate : .clear, lineWidth: 2))
    }

    private func publishNow() {
        online.publish(nickname: nickname, car: carStyle, store: store)
    }
}
