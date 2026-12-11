import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        return TabView {
            HomeView()
                .tabItem { Label(t("המסע", "Hunt"), systemImage: "scope") }
            AlbumView()
                .tabItem { Label(t("אלבום", "Album"), systemImage: "square.grid.2x2.fill") }
            RankView()
                .tabItem { Label(t("דירוג", "Ranking"), systemImage: "trophy.fill") }
        }
        .tint(Theme.plate)
        .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        .preferredColorScheme(.dark)
    }
}

/// A small boxed figure with a caption, used on the home and ranking screens.
struct StatBox: View {
    let value: String
    let caption: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 24, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(Theme.chalk)
            Text(caption)
                .font(.caption)
                .foregroundColor(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }
}

struct HomeView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @State private var scanning = false
    @State private var confirmSkip = false

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    HStack {
                        LogoPlate(size: 22)
                        Text("TriPlate")
                            .font(.system(size: 24, weight: .heavy, design: .rounded))
                            .foregroundColor(Theme.chalk)
                            .environment(\.layoutDirection, .leftToRight)
                        Spacer()
                        Button(lang == "he" ? "EN" : "עב") { lang = lang == "he" ? "en" : "he" }
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Theme.chalk)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .overlay(Rectangle().stroke(Theme.line, lineWidth: 1.5))
                    }

                    VStack(spacing: 12) {
                        Text(store.finished ? t("סיימתם את המסע!", "You finished the hunt!")
                                            : t("היעד הבא", "Next target"))
                            .font(.headline)
                            .foregroundColor(Theme.muted)
                        NumberPlate(text: store.targetLabel, size: 84)
                        ProgressView(value: Double(min(store.target, 1000)), total: 1000)
                            .tint(Theme.go)
                        Text(t("\(min(store.target, 1000)) מתוך 1000", "\(min(store.target, 1000)) of 1000"))
                            .font(.subheadline)
                            .foregroundColor(Theme.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(18)
                    .background(Theme.panel)
                    .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))

                    Button(action: { scanning = true }) {
                        Label(t("סרקו לוחית", "Scan a plate"), systemImage: "camera.fill")
                            .font(.title3.weight(.bold))
                            .foregroundColor(Theme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Theme.plate)
                    }

                    HStack(spacing: 10) {
                        StatBox(value: "\(store.points)", caption: t("נקודות", "Points"))
                        StatBox(value: "\(store.weekFinds)", caption: t("מציאות השבוע", "Finds this week"))
                        StatBox(value: "\(store.streak)", caption: t("ימים ברצף", "Day streak"))
                    }

                    skipBox(t)
                }
                .padding(16)
            }
        }
        .fullScreenCover(isPresented: $scanning) {
            ScanView()
                .environmentObject(store)
        }
        .confirmationDialog(t("לדלג על \(store.targetLabel)?", "Skip \(store.targetLabel)?"),
                            isPresented: $confirmSkip, titleVisibility: .visible) {
            Button(t("דלגו", "Skip it")) { store.useSkip() }
            Button(t("ביטול", "Cancel"), role: .cancel) {}
        }
    }

    @ViewBuilder
    private func skipBox(_ t: Wording) -> some View {
        if !store.finished {
            VStack(alignment: .leading, spacing: 10) {
                Text(t("דילוג", "Skip"))
                    .font(.headline)
                    .foregroundColor(Theme.chalk)
                if store.skips > 0 {
                    Text(t("יש לכם דילוג. אפשר להשתמש בו עכשיו או לשמור אותו.",
                           "You have a skip. Use it now or keep it."))
                        .font(.subheadline)
                        .foregroundColor(Theme.muted)
                    Button(action: { confirmSkip = true }) {
                        Text(t("דלגו על \(store.targetLabel)", "Skip \(store.targetLabel)"))
                            .font(.headline)
                            .foregroundColor(Theme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Theme.go)
                    }
                } else if store.target == 0 {
                    Text(t("אחרי המציאה הראשונה: עוד שתי מכוניות אחרות עם אותו מספר נותנות דילוג.",
                           "After your first find: two more different cars with that same number earn a skip."))
                        .font(.subheadline)
                        .foregroundColor(Theme.muted)
                } else {
                    let last = GameStore.label(store.target - 1)
                    Text(t("ראיתם את \(last) על \(store.lastSeen) מתוך 3 מכוניות שונות. שלוש נותנות דילוג.",
                           "You have seen \(last) on \(store.lastSeen) of 3 different cars. Three earn a skip."))
                        .font(.subheadline)
                        .foregroundColor(Theme.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Theme.panel)
            .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
        }
    }
}

struct AlbumView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(t("אלבום המכוניות", "Car album"))
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundColor(Theme.chalk)
                    if store.cards.isEmpty {
                        Text(t("כל מציאה וכל לוחית נדירה מוסיפות כאן מדבקה.",
                               "Every find and every rare plate adds a sticker here."))
                            .foregroundColor(Theme.muted)
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                              spacing: 12) {
                        ForEach(store.cards) { card in
                            cardView(card, t)
                        }
                    }
                }
                .padding(16)
            }
        }
    }

    private func cardView(_ card: CarCard, _ t: Wording) -> some View {
        let rare = lang == "he" ? card.rareHe : card.rareEn
        return VStack(spacing: 8) {
            if let number = card.number {
                NumberPlate(text: number, size: 30)
            } else {
                Image(systemName: "star.fill")
                    .font(.system(size: 28))
                    .foregroundColor(Theme.plate)
            }
            Text(card.make.isEmpty ? t("רכב לא מזוהה", "Unknown car") : card.make)
                .font(.subheadline.weight(.bold))
                .foregroundColor(Theme.ink)
                .multilineTextAlignment(.center)
            if !card.model.isEmpty {
                Text(card.model)
                    .font(.caption)
                    .foregroundColor(Theme.ink.opacity(0.75))
                    .multilineTextAlignment(.center)
            }
            let details = [card.year.map { String($0) } ?? "", card.color].filter { !$0.isEmpty }
            if !details.isEmpty {
                Text(details.joined(separator: " · "))
                    .font(.caption)
                    .foregroundColor(Theme.ink.opacity(0.75))
            }
            if let rare = rare {
                Text(rare)
                    .font(.caption.weight(.bold))
                    .foregroundColor(Theme.chalk)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Theme.signBlue)
            }
            Text(t("+\(card.points) נק׳", "+\(card.points) pts"))
                .font(.caption.weight(.semibold))
                .foregroundColor(Theme.ink.opacity(0.75))
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(Theme.chalk)
        .overlay(Rectangle().stroke(Theme.ink, lineWidth: 2))
    }
}

struct RankView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage("nickname") private var nickname = ""
    @State private var confirmReset = false

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(t("דירוג", "Ranking"))
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundColor(Theme.chalk)

                    VStack(alignment: .leading, spacing: 8) {
                        Text(t("כינוי", "Nickname"))
                            .font(.subheadline)
                            .foregroundColor(Theme.muted)
                        TextField(t("איך יקראו לכם בטבלה?", "Your name on the board"), text: $nickname)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .foregroundColor(Theme.chalk)
                            .padding(10)
                            .background(Theme.panel)
                            .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
                    }

                    Text(t("סך הכול", "All time"))
                        .font(.headline)
                        .foregroundColor(Theme.chalk)
                    HStack(spacing: 10) {
                        StatBox(value: store.finished ? "999" : (store.target == 0 ? "—" : GameStore.label(store.target - 1)),
                                caption: t("הגעתם עד", "Reached"))
                        StatBox(value: "\(store.points)", caption: t("נקודות", "Points"))
                        StatBox(value: "\(store.cards.count)", caption: t("מדבקות", "Stickers"))
                    }

                    Text(t("המרוץ השבועי", "Weekly race"))
                        .font(.headline)
                        .foregroundColor(Theme.chalk)
                    HStack(spacing: 10) {
                        StatBox(value: "\(store.weekFinds)", caption: t("מציאות", "Finds"))
                        StatBox(value: "\(store.weekPoints)", caption: t("נקודות", "Points"))
                        StatBox(value: "\(store.streak)", caption: t("ימים ברצף", "Day streak"))
                    }

                    Text(t("הטבלה העולמית עוד לא מחוברת. בינתיים רואים כאן רק את התוצאות שלכם, והן נשמרות על הטלפון.",
                           "The global board is not connected yet. For now this shows only your own results, kept on this phone."))
                        .font(.footnote)
                        .foregroundColor(Theme.muted)

                    Button(role: .destructive, action: { confirmReset = true }) {
                        Text(t("איפוס ההתקדמות", "Reset progress"))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
                    }
                }
                .padding(16)
            }
        }
        .confirmationDialog(t("למחוק את כל ההתקדמות, הנקודות והאלבום?", "Delete all progress, points and the album?"),
                            isPresented: $confirmReset, titleVisibility: .visible) {
            Button(t("מחקו הכול", "Delete everything"), role: .destructive) { store.reset() }
            Button(t("ביטול", "Cancel"), role: .cancel) {}
        }
    }
}
