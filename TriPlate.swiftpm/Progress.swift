import SwiftUI

// MARK: Badges

/// A milestone the player can earn.
struct Badge: Identifiable {
    let id: String
    let icon: String
    let he: String
    let en: String
    let heHow: String
    let enHow: String
    let earned: Bool
}

enum Badges {
    /// Find counts that earn a badge, with their names.
    static let findSteps: [(count: Int, icon: String, he: String, en: String)] = [
        (1, "flag.fill", "יוצאים לדרך", "On the road"),
        (5, "binoculars.fill", "צופה", "Spotter"),
        (10, "eye.fill", "עין חדה", "Sharp eye"),
        (25, "scope", "ציידת לוחיות", "Plate hunter"),
        (50, "magnifyingglass", "בלש", "Detective"),
        (100, "star.fill", "מאה ראשונה", "First hundred"),
        (250, "bolt.fill", "רבע דרך", "Quarter way"),
        (500, "medal.fill", "חצי דרך", "Halfway"),
        (750, "crown.fill", "ישורת אחרונה", "Home stretch"),
        (1000, "trophy.fill", "סיבוב שלם", "Full lap")
    ]

    static func all(for store: GameStore) -> [Badge] {
        let finds = store.totalFinds
        var list = findSteps.map { step in
            Badge(id: "finds\(step.count)", icon: step.icon, he: step.he, en: step.en,
                  heHow: "\(step.count) מציאות", enHow: "\(step.count) finds",
                  earned: step.count == 1000 ? store.laps > 0 : finds >= step.count)
        }
        let rares = store.cards.filter { $0.rareHe != nil }.count
        list.append(Badge(id: "rare1", icon: "sparkles", he: "נדירה ראשונה", en: "First rare",
                          heHow: "לוחית נדירה אחת", enHow: "One rare plate", earned: rares >= 1))
        list.append(Badge(id: "rare5", icon: "wand.and.stars", he: "אספן נדירות", en: "Rare collector",
                          heHow: "5 לוחיות נדירות", enHow: "5 rare plates", earned: rares >= 5))
        list.append(Badge(id: "streak7", icon: "flame.fill", he: "שבוע ברצף", en: "Week streak",
                          heHow: "מציאה כל יום, 7 ימים", enHow: "A find a day for 7 days", earned: store.bestStreak >= 7))
        return list
    }

    /// The find badge earned exactly at this number of finds, if any.
    static func step(at finds: Int) -> (he: String, en: String)? {
        findSteps.first { $0.count == finds && $0.count < 1000 }.map { ($0.he, $0.en) }
    }
}

struct BadgesView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let badges = Badges.all(for: store)
        let t = Wording(he: lang == "he")
        return VStack(alignment: .leading, spacing: 12) {
            Text(t("\(badges.filter { $0.earned }.count) מתוך \(badges.count) הישגים", "\(badges.filter { $0.earned }.count) of \(badges.count) badges"))
                .font(.subheadline)
                .foregroundColor(Theme.muted)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(badges) { badge in
                    VStack(spacing: 6) {
                        Image(systemName: badge.earned ? badge.icon : "lock.fill")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(badge.earned ? Theme.ink : Theme.muted)
                            .frame(width: 52, height: 52)
                            .background(badge.earned ? Theme.plate : Theme.panel)
                            .overlay(Rectangle().stroke(badge.earned ? Theme.ink : Theme.line, lineWidth: 2))
                        Text(lang == "he" ? badge.he : badge.en)
                            .font(.caption.weight(.bold))
                            .foregroundColor(badge.earned ? Theme.chalk : Theme.muted)
                            .multilineTextAlignment(.center)
                        Text(lang == "he" ? badge.heHow : badge.enHow)
                            .font(.caption2)
                            .foregroundColor(Theme.muted)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Theme.panel)
                    .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
                }
            }
        }
    }
}

// MARK: Wall of 1,000 numbers

struct WallView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        let skipped = Set(store.skipped)
        let target = store.target
        // Only numbers actually found in this lap are green (not ones jumped over while testing).
        let lapStart = store.cards.filter { $0.lap != nil }.map { $0.date }.max() ?? .distantPast
        let foundSet = Set(store.cards.filter { $0.date > lapStart }.compactMap { $0.number }.compactMap { Int($0) })
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                legend(Theme.go, t("נמצא", "Found"))
                legend(Theme.plate, t("המספר הבא", "Next"))
                legend(Theme.line, t("דילוג", "Skipped"))
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 10), spacing: 3) {
                ForEach(0..<1000, id: \.self) { n in
                    let isSkipped = skipped.contains(n)
                    let found = foundSet.contains(n) && !isSkipped
                    Text(GameStore.label(n))
                        .font(.system(size: 10, weight: found || n == target ? .heavy : .regular, design: .monospaced))
                        .foregroundColor(found || n == target ? Theme.ink : Theme.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(n == target ? Theme.plate : (found ? Theme.go : (isSkipped ? Theme.line : Theme.panel)))
                }
            }
            .environment(\.layoutDirection, .leftToRight)
        }
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            Rectangle().fill(color).frame(width: 12, height: 12)
            Text(text)
                .font(.caption)
                .foregroundColor(Theme.muted)
        }
    }
}

// MARK: Pace and activity

struct PaceSection: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        let weeks = store.findsPerWeek(8)
        let top = max(weeks.max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 12) {
            Text(t("הקצב שלכם", "Your pace"))
                .font(.headline)
                .foregroundColor(Theme.chalk)
            if let pace = store.pacePerWeek, let finish = store.projectedFinish {
                Text(t("בערך \(paceText(pace)) מציאות בשבוע. בקצב הזה תגיעו ל-999 ב\(finish.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "he")))).",
                       "About \(paceText(pace)) finds a week. At this pace you'll reach 999 in \(finish.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "en"))))."))
                    .font(.subheadline)
                    .foregroundColor(Theme.chalk)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(t("אחרי 3 מציאות נראה כאן מתי תגיעו ל-999.", "After 3 finds, this shows when you'll reach 999."))
                    .font(.subheadline)
                    .foregroundColor(Theme.muted)
            }
            // Finds in each of the last 8 weeks, oldest on the left.
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(Array(weeks.enumerated()), id: \.offset) { index, count in
                    VStack(spacing: 3) {
                        Text("\(count)")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(count > 0 ? Theme.chalk : Theme.muted)
                        Rectangle()
                            .fill(index == weeks.count - 1 ? Theme.go : Theme.plate)
                            .frame(height: max(3, CGFloat(count) / CGFloat(top) * 70))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 92, alignment: .bottom)
            .environment(\.layoutDirection, .leftToRight)
            Text(t("מציאות ב-8 השבועות האחרונים (השבוע בירוק)", "Finds in the last 8 weeks (this week in green)"))
                .font(.caption)
                .foregroundColor(Theme.muted)
            HStack(spacing: 10) {
                StatBox(value: "\(store.totalFinds)", caption: t("סך המציאות", "Total finds"))
                StatBox(value: "\(store.bestDay)", caption: t("שיא ביום אחד", "Best day"))
                StatBox(value: "\(store.bestStreak)", caption: t("שיא ימים ברצף", "Best streak"))
            }
        }
        .padding(14)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }

    private func paceText(_ pace: Double) -> String {
        pace >= 10 ? String(Int(pace.rounded())) : String(format: "%.1f", pace)
    }
}

// MARK: Unlockable cars for the opening animation

struct CarStyle: Identifiable {
    let id: String
    let he: String
    let en: String
    /// Finds needed to unlock it.
    let finds: Int
    let body: Color
    let cabin: Color

    static let all: [CarStyle] = [
        CarStyle(id: "red", he: "אדומה", en: "Red", finds: 0,
                 body: Color(red: 0.90, green: 0.22, blue: 0.22), cabin: Color(red: 0.80, green: 0.16, blue: 0.18)),
        CarStyle(id: "blue", he: "כחולה", en: "Blue", finds: 10,
                 body: Color(red: 0.20, green: 0.45, blue: 0.85), cabin: Color(red: 0.15, green: 0.36, blue: 0.72)),
        CarStyle(id: "green", he: "ירוקה", en: "Green", finds: 25,
                 body: Color(red: 0.22, green: 0.66, blue: 0.40), cabin: Color(red: 0.16, green: 0.54, blue: 0.32)),
        CarStyle(id: "white", he: "לבנה", en: "White", finds: 50,
                 body: Color(white: 0.95), cabin: Color(white: 0.84)),
        CarStyle(id: "black", he: "שחורה", en: "Black", finds: 100,
                 body: Color(white: 0.16), cabin: Color(white: 0.10)),
        CarStyle(id: "purple", he: "סגולה", en: "Purple", finds: 250,
                 body: Color(red: 0.55, green: 0.32, blue: 0.80), cabin: Color(red: 0.45, green: 0.25, blue: 0.68)),
        CarStyle(id: "gold", he: "זהב", en: "Gold", finds: 500,
                 body: Color(red: 0.90, green: 0.72, blue: 0.20), cabin: Color(red: 0.78, green: 0.60, blue: 0.14))
    ]

    static func named(_ id: String) -> CarStyle {
        all.first { $0.id == id } ?? all[0]
    }
}

/// Lets the player pick the car that drives across the opening screen.
struct CarPicker: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage("carStyle") private var carStyle = "red"

    var body: some View {
        let finds = store.totalFinds
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(CarStyle.all) { style in
                let unlocked = finds >= style.finds
                Button(action: { if unlocked { carStyle = style.id } }) {
                    VStack(spacing: 4) {
                        ZStack {
                            Rectangle().fill(unlocked ? style.body : Theme.asphalt)
                            if !unlocked {
                                Image(systemName: "lock.fill").foregroundColor(Theme.muted)
                            }
                        }
                        .frame(height: 34)
                        .overlay(Rectangle().stroke(carStyle == style.id ? Theme.plate : Theme.line,
                                                    lineWidth: carStyle == style.id ? 3 : 1))
                        Text(unlocked ? (lang == "he" ? style.he : style.en)
                                      : (lang == "he" ? "\(style.finds) מציאות" : "\(style.finds) finds"))
                            .font(.caption2)
                            .foregroundColor(unlocked ? Theme.chalk : Theme.muted)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
}
