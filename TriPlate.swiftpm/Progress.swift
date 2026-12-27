import SwiftUI

// MARK: Badges

/// A milestone the player can earn.
struct Badge: Identifiable {
    enum Group: Int, CaseIterable { case finds, rare, friends, habit, points, special }

    let id: String
    let group: Group
    let icon: String
    let he: String
    let en: String
    let heHow: String
    let enHow: String
    /// How far the player got, for badges that count something.
    let now: Int
    let goal: Int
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
        (100, "star.fill", "מאה מציאות", "A hundred finds"),
        (250, "bolt.fill", "רבע דרך", "Quarter way"),
        (500, "medal.fill", "חצי דרך", "Halfway"),
        (750, "crown.fill", "ישורת אחרונה", "Home stretch"),
        (1000, "trophy.fill", "סיבוב שלם", "Full lap")
    ]

    static func title(_ group: Badge.Group) -> (he: String, en: String) {
        switch group {
        case .finds: return ("ציד", "Hunting")
        case .rare: return ("נדירות", "Rare plates")
        case .friends: return ("חברים", "Friends")
        case .habit: return ("התמדה", "Dedication")
        case .points: return ("נקודות", "Points")
        case .special: return ("מיוחדים", "Special")
        }
    }

    static func all(for store: GameStore) -> [Badge] {
        let known = store.badgesEarned
        var list: [Badge] = []
        func add(_ id: String, _ group: Badge.Group, _ icon: String, _ he: String, _ en: String,
                 _ heHow: String, _ enHow: String, _ now: Int, _ goal: Int, done: Bool = false) {
            list.append(Badge(id: id, group: group, icon: icon, he: he, en: en, heHow: heHow, enHow: enHow,
                              now: min(now, goal), goal: goal, earned: now >= goal || done || known.contains(id)))
        }

        // Only what the player found alone: numbers from friends don't count.
        let finds = store.cards.filter { $0.number != nil && $0.from == nil }
        for step in findSteps {
            add("finds\(step.count)", .finds, step.icon, step.he, step.en, step.count == 1 ? "מציאה אחת" : "\(step.count) מציאות", step.count == 1 ? "1 find" : "\(step.count) finds",
                step.count == 1000 && store.laps > 0 ? 1000 : min(finds.count, step.count == 1000 ? 999 : finds.count), step.count)
        }

        // Rare plates: how many, and whole tiers of the album.
        let rares = store.cards.filter { $0.rareHe != nil }
        add("rare1", .rare, "sparkles", "נדירה ראשונה", "First rare", "לוחית נדירה אחת", "One rare plate", rares.count, 1)
        add("rare5", .rare, "wand.and.stars", "אספן נדירות", "Rare collector", "5 לוחיות נדירות", "5 rare plates", rares.count, 5)
        add("rare25", .rare, "shippingbox.fill", "מוזיאון", "Museum", "25 לוחיות נדירות", "25 rare plates", rares.count, 25)
        let counts = RareTierCounts.counts(rares)
        add("gold1", .rare, "diamond.fill", "זהב ראשון", "First gold", "לוחית זהב אחת", "One gold plate", counts[.veryRare] ?? 0, 1)
        add("plat1", .rare, "crown.fill", "פלטינום ראשון", "First platinum", "לוחית פלטינום אחת", "One platinum plate", counts[.legendary] ?? 0, 1)
        let found = Set(RareShelf.byKind(rares).keys)
        for (tier, id) in [(RareTier.uncommon, "allBronze"), (.rare, "allSilver"), (.veryRare, "allGold"), (.legendary, "allPlat")] {
            let kinds = PlateLogic.kinds.filter { RareTier.of($0) == tier && ($0.points >= 20 || $0.he == "רכב ותיק") }.map(\.he)
            add(id, .rare, tier.icon, "כל ה\(tier.he)", "All \(tier.en.lowercased())", "כל \(kinds.count) סוגי ה\(tier.he)",
                "All \(kinds.count) \(tier.en.lowercased()) kinds", kinds.filter(found.contains).count, max(kinds.count, 1))
        }

        add("friend1", .friends, "person.2.fill", "לא לבד", "Not alone", "חבר אחד", "One friend", store.mostFriends, 1)
        add("friends5", .friends, "person.3.fill", "חבורה", "The gang", "5 חברים", "5 friends", store.mostFriends, 5)
        add("friends15", .friends, "car.2.fill", "שיירה", "Convoy", "15 חברים", "15 friends", store.mostFriends, 15)
        add("shared10", .friends, "gift.fill", "יד רחבה", "Generous", "10 מספרים לחברים", "10 numbers to friends", store.sharedCount, 10)
        add("shared50", .friends, "paperplane.fill", "דוור", "Postman", "50 מספרים לחברים", "50 numbers to friends", store.sharedCount, 50)
        add("shared100", .friends, "heart.fill", "חבר אמת", "True friend", "100 מספרים לחברים", "100 numbers to friends", store.sharedCount, 100)

        add("streak7", .habit, "flame.fill", "שבוע ברצף", "Week streak", "מציאה כל יום, 7 ימים", "A find a day for 7 days", store.streak, 7, done: store.bestStreak >= 7)
        add("streak30", .habit, "calendar", "חודש ברצף", "Month streak", "מציאה כל יום, 30 יום", "A find a day for 30 days", store.streak, 30, done: store.bestStreak >= 30)
        add("day5", .habit, "hare.fill", "יום טוב", "Good day", "5 מציאות ביום", "5 finds in a day", store.todayFinds, 5, done: store.bestDay >= 5)
        add("day10", .habit, "bolt.fill", "יום מטורף", "Crazy day", "10 מציאות ביום", "10 finds in a day", store.todayFinds, 10, done: store.bestDay >= 10)
        let dates = finds.map(\.date).sorted()
        let hot = dates.indices.contains { $0 >= 2 && dates[$0].timeIntervalSince(dates[$0 - 2]) <= 3_600 }
        add("hot3", .habit, "timer", "על הגל", "On a roll", "3 מציאות בשעה", "3 finds in an hour", hot ? 1 : 0, 1)

        for (points, icon, he, en) in [(1_000, "star.circle.fill", "אלף ראשון", "First thousand"), (10_000, "banknote.fill", "חיסכון", "Savings"),
                                       (50_000, "briefcase.fill", "עשיר", "Wealthy"), (100_000, "building.columns.fill", "הבנק", "The bank")] {
            add("points\(points)", .points, icon, he, en, "\(points.formatted()) נקודות", "\(points.formatted()) points", store.points, points)
        }

        let calendar = Calendar.current
        let hours = finds.map { calendar.component(.hour, from: $0.date) }
        let cars = finds.filter { !$0.make.isEmpty }.map { MakeName.parts($0.make, model: $0.model) }
        let sameBrand = Dictionary(grouping: cars, by: { $0.brand }).values.map { $0.count }.max() ?? 0
        let numbers = Set(finds.compactMap { $0.number.flatMap { Int($0) } })
        // A pair is never a hard find, whatever the settings say now.
        let hard = Set(finds.filter { $0.pair != true }.compactMap { $0.number.flatMap { Int($0) } })
        let year = calendar.component(.year, from: Date())
        // From the private map: only the badge itself is ever counted on the board, never the towns.
        let spots = store.cards.filter { $0.from == nil }.compactMap { Places.shared.place(of: $0) }
        let towns = Set(spots.compactMap(\.city).filter { !$0.isEmpty }).count
        add("towns3", .special, "map.fill", "יוצאים מהשכונה", "Out of the neighbourhood", "מציאות ב-3 ערים, עם המפה", "Finds in 3 towns, with the map", towns, 3)
        add("towns10", .special, "signpost.right.fill", "מטיילים", "Travellers", "מציאות ב-10 ערים, עם המפה", "Finds in 10 towns, with the map", towns, 10)
        add("towns25", .special, "suitcase.fill", "מכירים את הארץ", "Know the land", "מציאות ב-25 ערים, עם המפה", "Finds in 25 towns, with the map", towns, 25)
        let ends = (spots.contains { $0.lat > 32.8 } ? 1 : 0) + (spots.contains { $0.lat < 31.3 } ? 1 : 0)
        add("northsouth", .special, "arrow.up.arrow.down", "מצפון לדרום", "North to south", "מציאה מחיפה וצפונה, ומציאה מבאר שבע ודרומה",
            "A find from Haifa north, and one from Beersheba south", ends, 2)
        add("badluck", .special, "cloud.rain.fill", "חוסר מזל", "Bad luck", "5 רכבים עם אותו מספר, לפני שמצאתם את הבא",
            "5 cars with the same number before finding the next", store.hadBadLuck ? 5 : store.lastSeen, 5)
        add("night", .special, "moon.stars.fill", "ינשוף", "Night owl", "מציאה בין חצות ל-5", "A find between midnight and 5", hours.contains { $0 < 5 } ? 1 : 0, 1)
        add("early", .special, "sunrise.fill", "ציפור מוקדמת", "Early bird", "מציאה בין 5 ל-7", "A find between 5 and 7", hours.contains { (5..<7).contains($0) } ? 1 : 0, 1)
        add("brand10", .special, "heart.circle.fill", "נאמן למותג", "Brand loyal", "10 רכבים מאותו יצרן", "10 cars of one make", sameBrand, 10)
        add("world8", .special, "globe", "מסביב לעולם", "Around the world", "רכבים מ-8 מדינות", "Cars from 8 countries", Set(cars.compactMap { $0.country }).count, 8)
        add("colors10", .special, "paintpalette.fill", "קשת בענן", "Rainbow", "10 צבעי רכב", "10 car colours", Set(finds.map(\.color).filter { !$0.isEmpty }).count, 10)
        add("hard10", .special, "mountain.2.fill", "אגוז קשה", "Tough nut", "10 מספרים קשים מאוד", "10 very hard numbers", hard.filter { NumberStats.difficulty($0) == 5 }.count, 10)
        add("hundred", .special, "flag.checkered", "המאה הראשונה", "First hundred", "הגעה ל-100", "Reach 100", store.laps > 0 ? 100 : store.target, 100)
        let classic = store.classicNumbers.count
        add("classic10", .special, "3.circle.fill", "הדרך הקלאסית", "The classic way", "10 מספרים עד 099 בשלוש ספרות", "10 numbers up to 099 as three digits", classic, 10)
        add("classic51", .special, "building.columns.fill", "שומרי המסורת", "Keeper of tradition", "יותר מחצי מהמספרים עד 099 בשלוש ספרות", "More than half of the numbers up to 099 as three digits", classic, 51)
        add("classic100", .special, "3.square.fill", "המאה הקלאסית", "The classic hundred", "כל 100 המספרים עד 099 בשלוש ספרות", "All 100 numbers up to 099 as three digits", classic, 100)
        add("gaps10", .special, "puzzlepiece.fill", "סוגר פינות", "No loose ends", "השלמת 10 מספרים שדילגתם עליהם", "Fill in 10 skipped numbers", finds.filter { $0.recovered == true }.count, 10)
        add("new", .special, "key.fill", "חדש מהניילון", "Fresh off the lot", "רכב משנת הייצור הנוכחית", "A car made this year", finds.contains { ($0.year ?? 0) >= year } ? 1 : 0, 1)
        add("agent", .special, "eyeglasses", "הסוכן", "The agent", "מציאת 007", "Find 007", numbers.contains(7) ? 1 : 0, 1)
        add("jackpot", .special, "dollarsign.circle.fill", "שבע שבע שבע", "Lucky sevens", "מציאת 777", "Find 777", numbers.contains(777) ? 1 : 0, 1)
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
    /// The badge whose explanation is open.
    @Binding var open: Badge?

    var body: some View {
        let badges = Badges.all(for: store)
        let t = Wording(he: lang == "he")
        return VStack(alignment: .leading, spacing: 12) {
            Text(t("\(badges.filter { $0.earned }.count) מתוך \(badges.count) הישגים · אביזרים שהרווחתם נמצאים ב״עיצוב הרכב״, בפרופיל שלי. לחצו על הישג להסבר.",
                   "\(badges.filter { $0.earned }.count) of \(badges.count) badges · accessories you earn are under Customize, in My profile. Tap a badge for more."))
                .font(.subheadline)
                .foregroundColor(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            nearest(badges, t)
            ForEach(Badge.Group.allCases, id: \.rawValue) { group in
                let title = Badges.title(group)
                let own = badges.filter { $0.group == group }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(t(title.he, title.en))
                        .font(.headline)
                        .foregroundColor(Theme.chalk)
                    Text(verbatim: "\(own.filter { $0.earned }.count)/\(own.count)")
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundColor(own.allSatisfy { $0.earned } ? Theme.go : Theme.muted)
                        .environment(\.layoutDirection, .leftToRight)
                }
                .padding(.top, 6)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 3), spacing: 10) {
                    ForEach(own) { badge in
                        Button { open = badge } label: { cell(badge, t) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    /// The three badges closest to done, with what is missing.
    @ViewBuilder
    private func nearest(_ badges: [Badge], _ t: Wording) -> some View {
        let close = Badges.nearest(badges)
        if !close.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(t("כמעט שם", "Almost there"))
                    .font(.headline)
                    .foregroundColor(Theme.chalk)
                ForEach(close) { badge in
                    Button { open = badge } label: {
                        HStack(spacing: 10) {
                            Image(systemName: badge.icon)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(Theme.muted)
                                .frame(width: 36, height: 36)
                                .background(Theme.asphalt)
                                .overlay(Rectangle().stroke(Theme.line, lineWidth: 2))
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(t(badge.he, badge.en))
                                        .font(.subheadline.weight(.bold))
                                        .foregroundColor(Theme.chalk)
                                    Spacer(minLength: 6)
                                    Text(Badges.left(badge, t))
                                        .font(.caption)
                                        .foregroundColor(Theme.muted)
                                }
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                BadgeMeter(now: badge.now, goal: badge.goal)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel)
            .overlay(Rectangle().stroke(Theme.plate, lineWidth: 2))
        }
    }

    private func cell(_ badge: Badge, _ t: Wording) -> some View {
        VStack(spacing: 6) {
            Image(systemName: badge.icon)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(badge.earned ? Theme.ink : Theme.muted)
                .frame(width: 50, height: 50)
                .background(badge.earned ? Theme.plate : Theme.asphalt)
                .overlay(Rectangle().stroke(badge.earned ? Theme.ink : Theme.line, lineWidth: 2))
            Text(t(badge.he, badge.en))
                .font(.caption.weight(.bold))
                .foregroundColor(badge.earned ? Theme.chalk : Theme.muted)
                .multilineTextAlignment(.center)
            Text(t(badge.heHow, badge.enHow))
                .font(.caption2)
                .foregroundColor(Theme.muted)
                .multilineTextAlignment(.center)
            if !badge.earned && badge.goal > 1 {
                BadgeMeter(now: badge.now, goal: badge.goal)
                    .padding(.horizontal, 4)
                Text("\(badge.now.formatted())/\(badge.goal.formatted())")
                    .font(.caption2.weight(.bold))
                    .monospacedDigit()
                    .foregroundColor(Theme.chalk)
                    .environment(\.layoutDirection, .leftToRight)
            }
            if let gear = Gear.from(badge: badge.id) {
                // Which accessory it is stays a surprise until it is earned.
                Label(badge.earned ? t(gear.he, gear.en) : t("אביזר לרכב", "Car accessory"), systemImage: "gift.fill")
                    .font(.caption2.weight(.bold))
                    .foregroundColor(badge.earned ? Theme.go : Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .top)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }
}

// MARK: Wall of 1,000 numbers

struct WallView: View {
    @EnvironmentObject private var store: GameStore
    /// The card of a tapped number.
    @State private var open: CarCard?
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        let skipped = Set(store.skipped)
        let target = store.target
        // Only numbers actually found in this lap are green (not ones jumped over while testing).
        let lapStart = store.cards.filter { $0.lap != nil }.map { $0.date }.max() ?? .distantPast
        let byNumber = Dictionary(store.cards.filter { $0.date > lapStart }.compactMap { card in card.number.flatMap { Int($0) }.map { ($0, card) } },
                                  uniquingKeysWith: { first, _ in first })
        let received = Set(store.cards.filter { $0.date > lapStart && $0.from != nil }.compactMap { $0.number }.compactMap { Int($0) })
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                legend(Theme.go, t("נמצא", "Found"))
                if !received.isEmpty { legend(Theme.friend, t("מחברים", "From friends")) }
                legend(Theme.plate, t("המספר הבא", "Next"))
                legend(Theme.line, t("דילוג", "Skipped"))
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 10), spacing: 3) {
                ForEach(0..<1000, id: \.self) { n in
                    let isSkipped = skipped.contains(n)
                    let card = isSkipped ? nil : byNumber[n]
                    let found = card != nil
                    Text(GameStore.label(n))
                        .font(.system(size: 10, weight: found || n == target ? .heavy : .regular, design: .monospaced))
                        .foregroundColor(found || n == target ? Theme.ink : Theme.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(n == target ? Theme.plate : (found ? (received.contains(n) ? Theme.friend : Theme.go) : (isSkipped ? Theme.line : Theme.panel)))
                        .onTapGesture { if let card { open = card } }
                }
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .sheet(item: $open) { card in
            ZStack {
                Theme.asphalt.ignoresSafeArea()
                StickerCard(card: card, large: true, opensKind: true)
                    .padding(30)
            }
            .presentationDetents([.medium, .large])
            .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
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

// MARK: Activity

/// The player's activity: finds per week, this week, the current run of days and the best day.
struct ActivitySection: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        // Up to 8 weeks, without the empty ones from before the player started.
        let all = store.findsPerWeek(8)
        let weeks = Array(all.suffix(max(4, all.drop { $0 == 0 }.count)))
        let top = max(weeks.max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 12) {
            Text(t("הפעילות שלי", "My activity"))
                .font(.headline)
                .foregroundColor(Theme.chalk)
            HStack(spacing: 10) {
                StatBox(value: "\(store.weekFinds)", caption: t("מציאות השבוע", "This week"))
                StatBox(value: "\(store.streak)", caption: t("ימים ברצף", "Day streak"))
                StatBox(value: "\(store.bestDay)", caption: t("שיא ביום אחד", "Best day"))
            }
            // Oldest on the left.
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
            Text(t("מציאות בכל שבוע (השבוע בירוק)", "Finds per week (this week in green)"))
                .font(.caption)
                .foregroundColor(Theme.muted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }
}

