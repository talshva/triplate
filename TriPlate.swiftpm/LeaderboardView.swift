import SwiftUI

import AuthenticationServices

struct LeaderboardView: View {
    @EnvironmentObject private var store: GameStore
    @ObservedObject private var online = Online.shared
    @ObservedObject private var friends = Friends.shared
    @AppStorage("carStyle") private var carStyle = "truck"
    @AppStorage("lang") private var lang = "he"
    @AppStorage("nickname") private var nickname = ""
    @State private var openPlayer: BoardRow?
    /// 0: the online leaderboard, 1: the player's own page, 2: friends.
    @State private var section = 0
    /// The row whose medals were tapped: its text is showing.
    @State private var medal: String?

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TopBar { TabTitle(text: t("טבלה", "Leaderboard")) }

                    Picker("", selection: $section) {
                        Text(t("טבלת השיאים", "Leaderboard")).tag(0)
                        Text(t("הפרופיל שלי", "My profile")).tag(1)
                        Text(friends.requests.isEmpty ? t("חברים", "Friends") : t("חברים (\(friends.requests.count))", "Friends (\(friends.requests.count))")).tag(2)
                    }
                    .pickerStyle(.segmented)
                    // The same red dot as on the tab, on "Friends", the last of the three equal parts.
                    .overlay {
                        if !friends.requests.isEmpty {
                            HStack(spacing: 0) {
                                ForEach(0..<3, id: \.self) { part in
                                    Color.clear.overlay(alignment: .topTrailing) {
                                        if part == 2 { Circle().fill(Color.red).frame(width: 9, height: 9).padding(5) }
                                    }
                                }
                            }
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                        }
                    }
                    .tourSpot(.boardTabs)

                    if section == 0 {
                    if online.available {
                        onlineSection(t)
                    } else {
                    // The online board is opt-in; this explains what joining will take.
                    VStack(alignment: .leading, spacing: 8) {
                        Label(t("הטבלה המקוונת · בקרוב", "The online board · coming soon"), systemImage: "globe")
                            .font(.headline)
                            .foregroundColor(Theme.accent)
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
                        if online.signedIn { FriendsSection { openPlayer = $0 } } else { joinCard(t, friends: true) }
                    } else {
                    MyProfileSection()
                    }
                }
                .padding(16)
            }
        }
        // The tab button always opens the leaderboard itself.
        .onReceive(NotificationCenter.default.publisher(for: .tabTapped)) { tap in
            if tap.object as? Int == 2 { section = 0 }
        }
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
                    boardRow("\(place + 1)", online.board[place], mine: true)
                        .onTapGesture { section = 1 }
                        .padding(.bottom, 8)
                } else if let uid = online.uid, !online.board.contains(where: { $0.id == uid }) {
                    // Just joined, or below the 100 rows shown: your row opens the list, or it would never be found.
                    let ahead = online.board.filter { ($0.laps, $0.target, $0.points ?? 0) > (store.laps, store.target, store.points) }.count
                    boardRow(ahead >= 99 ? "100+" : "\(ahead + 1)",
                             BoardRow(id: uid, nickname: nickname, car: carStyle, target: store.target,
                                      laps: store.laps, tiers: RareTierCounts.online(store.cards), open: store.skipped,
                                      points: store.points), mine: true)
                        .onTapGesture { section = 1 }
                        .padding(.bottom, 8)
                }
                ForEach(Array(online.board.enumerated()), id: \.element.id) { i, row in
                    if row.id == online.uid {
                        boardRow("\(i + 1)", row, mine: true)
                            .onTapGesture { section = 1 }
                    } else if !online.isHidden(player: row.id) {
                        // Profiles are open to players who joined the board themselves.
                        boardRow("\(i + 1)", row, mine: false)
                            .onTapGesture { if online.signedIn { openPlayer = row } }
                    }
                }
            }
        }
    }

    private func joinCard(_ t: Wording, friends: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(friends ? t("משחקים עם חברים", "Play with friends") : t("הטבלה המקוונת", "The online board"), systemImage: friends ? "person.2.fill" : "globe")
                .font(.headline)
                .foregroundColor(Theme.accent)
            Text(friends ? t("התחברו כדי להוסיף חברים, לראות אילו מספרים חסרים להם ולשלוח להם אותם.",
                             "Sign in to add friends, see which numbers they need and send them.")
                         : t("התחברו כדי להצטרף לטבלת השיאים המקוונת.", "Sign in to join the online leaderboard."))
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
            .modifier(AppleButtonLook())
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
                // The medals sit by the name, where there is room: opened, a long name gives way and the row keeps its width.
                HStack(spacing: 8) {
                    Text(row.nickname)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(Theme.chalk)
                        .lineLimit(1)
                    LapMedals(laps: row.laps, shown: medal == row.id) {
                        withAnimation(.easeInOut(duration: 0.15)) { medal = medal == row.id ? nil : row.id }
                    }
                }
                // One height for every row: with a medal, with its words, or with neither.
                .frame(height: 22)
                RareTierCounts(cards: [], given: row.tierCounts)
            }
            Spacer(minLength: 0)
            SkipPlate(skipped: row.open) {
                VStack(spacing: 3) {
                    Text(GameStore.label(min(row.target, 999)))
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(Theme.ink)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Theme.plate)
                    // Decides the order between players at the same number.
                    if let points = row.points {
                        Text(lang == "he" ? "\(points.formatted()) נק׳" : "\(points.formatted()) pts")
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .foregroundColor(Theme.muted)
                    }
                }
                .fixedSize()
            }
        }
        .padding(10)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(mine ? Theme.plate : .clear, lineWidth: 2))
        .contentShape(Rectangle())
        .accessibilityAddTraits(.isButton)
    }

    private func publishNow() {
        online.publish(nickname: nickname, car: carStyle, store: store)
    }
}

/// Medals for full laps. A tap says what they mean.
private struct LapMedals: View {
    let laps: Int
    let shown: Bool
    let tap: (() -> Void)?
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        if laps > 0 {
            HStack(spacing: 2) {
                if shown {
                    Text(laps == 1 ? t("סיבוב מלא", "Full lap") : t("\(laps) סיבובים מלאים", "\(laps) full laps"))
                        .font(.caption.weight(.bold))
                } else {
                    Image(systemName: "medal.fill")
                    if laps > 1 { Text(verbatim: "×\(laps)").font(.caption.weight(.heavy)) }
                }
            }
            .lineLimit(1)
            .fixedSize()
            .foregroundColor(Theme.accent)
            // A finger needs more room than the line has.
            .padding(8)
            .contentShape(Rectangle())
            .modifier(OptionalTap(action: tap))
            .padding(-8)
        }
    }
}

/// Only takes taps when there is something to do, so a row's own tap still works.
private struct OptionalTap: ViewModifier {
    let action: (() -> Void)?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let action { content.onTapGesture(perform: action) } else { content }
    }
}
