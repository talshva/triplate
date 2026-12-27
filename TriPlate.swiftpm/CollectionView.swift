import SwiftUI

/// The album: numbers found in order, and a separate tab for rare plates with the points table.
struct CollectionView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @State private var section = 0
    @State private var showMap = false
    @State private var badge: Badge?
    @State private var garage = false
    @ObservedObject private var seen = RareSeen.shared

    var body: some View {
        let t = Wording(he: lang == "he")
        let finds = store.cards.filter { $0.number != nil }
        let rares = store.cards.filter { $0.rareHe != nil }
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    TopBar(map: { showMap = true }) { TabTitle(text: t("אוסף", "Collection")) }
                        .fullScreenCover(isPresented: $showMap) { PlacesScreen().environmentObject(store) }
                    Picker("", selection: $section) {
                        Text(t("כרטיסים", "Cards")).tag(0)
                        Text(t("קיר", "Wall")).tag(2)
                        Text(t("נדירות", "Rare")).tag(1)
                        Text(t("הישגים", "Badges")).tag(3)
                    }
                    .pickerStyle(.segmented)
                    .tourSpot(.albumTabs)
                    // A dot on "Rare", the third of the four equal parts, while a plate there is unread.
                    .overlay {
                        if rares.contains(where: seen.isNew) {
                            HStack(spacing: 0) {
                                ForEach(0..<4, id: \.self) { part in
                                    Color.clear.overlay(alignment: .topTrailing) {
                                        if part == 2 { NewDot().padding(5) }
                                    }
                                }
                            }
                            .allowsHitTesting(false)
                        }
                    }
                    // Opening the tab always starts at the cards.
                    .onAppear { section = 0; badge = nil }

                    if section == 0 {
                        Text(finds.isEmpty ? t("עוד אין כרטיסים. מצאו את 000 כדי להתחיל.", "No cards yet. Find 000 to begin.")
                                           : t(finds.count == 1 ? "כרטיס אחד" : "\(finds.count) כרטיסים", "\(finds.count) \(finds.count == 1 ? "card" : "cards")"))
                            .font(.subheadline)
                            .foregroundColor(Theme.muted)
                        cardsByNumber(finds, t)
                    } else if section == 1 {
                        RareShelf(cards: rares)
                    } else if section == 2 {
                        WallView()
                    } else {
                        BadgesView(open: $badge)
                    }
                }
                .padding(16)
            }
            // Drawn here and not as a system sheet: iOS sometimes ignored the sheet's height and filled the screen.
            if let badge {
                Color.black.opacity(0.6)
                    .ignoresSafeArea()
                    .onTapGesture { self.badge = nil }
                    .accessibilityHidden(true)
                BadgeDetail(badge: badge, close: { self.badge = nil }) {
                    self.badge = nil
                    garage = true
                }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 60)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.18), value: badge?.id)
        .sheet(isPresented: $garage) { GearWindow { garage = false } }
    }

    /// A place in the album: a found number, or a skipped one still waiting.
    private struct Slot: Identifiable {
        let number: Int
        let card: CarCard?
        var id: String { card?.id.uuidString ?? "skipped\(number)" }
    }

    /// Every number in its own place, highest first, so a skipped number found later joins its
    /// neighbours. Earlier laps follow under their own title.
    private func cardsByNumber(_ finds: [CarCard], _ t: Wording) -> some View {
        var laps: [[CarCard]] = [[]]
        for card in finds.reversed() {
            laps[laps.count - 1].append(card)
            if card.lap != nil { laps.append([]) }
        }
        let now = laps.count - 1
        return VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(laps.enumerated().reversed()), id: \.offset) { i, cards in
                let open = i == now ? store.skipped.map { Slot(number: $0, card: nil) } : []
                let slots = (cards.map { Slot(number: Int($0.number ?? "") ?? 0, card: $0) } + open).sorted { $0.number > $1.number }
                if now > 0 && !slots.isEmpty {
                    Text(t("סיבוב \(i + 1)", "Lap \(i + 1)"))
                        .font(.headline)
                        .foregroundColor(Theme.chalk)
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(slots) { slot in
                        if let card = slot.card { StickerCard(card: card, opensKind: true) } else { missing(slot.number, t) }
                    }
                }
            }
        }
    }

    private func missing(_ number: Int, _ t: Wording) -> some View {
        VStack(spacing: 10) {
            NumberPlate(text: GameStore.label(number), size: 28)
                .opacity(0.45)
            Text(t("דילגתם", "Skipped"))
                .font(.subheadline.weight(.bold))
                .foregroundColor(Theme.muted)
        }
        .frame(maxWidth: .infinity, minHeight: 130)
        .overlay(Rectangle().stroke(Theme.line, style: StrokeStyle(lineWidth: 2, dash: [8, 6])))
    }
}

/// The Rare tab: one pile per kind of rare plate, with how many of it were found.
/// Kinds not found yet are faded, so the shelf is also a checklist. Tap a pile for its cards.
/// The album's tiers, by the points the first plate of a kind is worth.
enum RareTier: Int, CaseIterable {
    case legendary, veryRare, rare, uncommon, common, other
    static func of(_ kind: RareKind?) -> RareTier {
        guard let kind else { return .other }
        switch kind.award {
        case 1_000...: return .legendary
        case 500...: return .veryRare
        case 200...: return .rare
        case 1...: return .uncommon
        default: return .common
        }
    }
    var icon: String { ["crown.fill", "diamond.fill", "star.fill", "circle.fill", "circle", "circle"][rawValue] }
    var he: String { ["פלטינום", "זהב", "כסף", "ארד", "נפוץ", "אחר"][rawValue] }
    var en: String { ["Platinum", "Gold", "Silver", "Bronze", "Common", "Other"][rawValue] }
    var pointsHe: String { ["1,000 נק׳", "500 נק׳", "200 נק׳", "50 נק׳", "", ""][rawValue] }
    var pointsEn: String { ["1,000 pts", "500 pts", "200 pts", "50 pts", "", ""][rawValue] }
}

/// Which rare cards the player has already looked at. The rest get a green dot.
final class RareSeen: ObservableObject {
    static let shared = RareSeen()
    private static let key = "rareSeen"

    @Published private(set) var ids: Set<String>

    private init() { ids = Set(UserDefaults.standard.stringArray(forKey: RareSeen.key) ?? []) }

    /// Cards from before the dots existed don't count as new.
    func start(with cards: [CarCard]) {
        if UserDefaults.standard.stringArray(forKey: RareSeen.key) == nil { read(cards) }
    }

    func isNew(_ card: CarCard) -> Bool { card.rareHe != nil && !ids.contains(card.id.uuidString) }

    func read(_ cards: [CarCard]) {
        ids.formUnion(cards.filter { $0.rareHe != nil }.map { $0.id.uuidString })
        UserDefaults.standard.set(Array(ids), forKey: RareSeen.key)
    }

    func reset() {
        ids = []
        UserDefaults.standard.set([String](), forKey: RareSeen.key)
    }
}

/// The small green dot of something new.
struct NewDot: View {
    var body: some View {
        Circle()
            .fill(Theme.go)
            .frame(width: 9, height: 9)
            .accessibilityHidden(true)
    }
}

struct RareShelf: View {
    let cards: [CarCard]
    @ObservedObject private var seen = RareSeen.shared
    @AppStorage("lang") private var lang = "he"
    @State private var open: Pile?

    struct Pile: Identifiable {
        let id: String
        let kind: RareKind?
        let he: String
        let en: String
        let cards: [CarCard]
    }

    /// A card goes into every kind its plate matches; points were given for its best match only.
    static func byKind(_ cards: [CarCard]) -> [String: [CarCard]] {
        var byKind: [String: [CarCard]] = [:]
        for card in cards {
            var names = card.plate.map { PlateLogic.matchingKinds(of: $0).map { PlateLogic.kinds[$0] }.filter { $0.points >= 20 || $0.he == "רכב ותיק" }.map { $0.he } } ?? []
            if PlateLogic.isVeteran(year: card.year, at: card.date), !names.contains("רכב ותיק") { names.append("רכב ותיק") }
            names += PlateLogic.rareCarKinds(RemoteStats.rareCar(make: card.make, model: card.model)).map { $0.he }
            // Also a rare car whose model has become common since: it keeps its place.
            if let name = card.rareHe, names.isEmpty || (PlateLogic.isCarKind(name) && !names.contains(name)) { names.append(name) }
            for name in names { byKind[name, default: []].append(card) }
        }
        return byKind
    }

    /// One kind with its cards, for a tap on a card's blue line.
    static func pile(of name: String, in cards: [CarCard]) -> Pile {
        let kind = PlateLogic.kinds.first { $0.he == name }
        let own = byKind(cards.filter { $0.rareHe != nil })[name] ?? []
        return Pile(id: name, kind: kind, he: name, en: kind?.en ?? own.first?.rareEn ?? name, cards: own)
    }

    private var piles: [Pile] {
        let byKind = RareShelf.byKind(cards)
        var out = PlateLogic.kinds.filter { $0.points >= 20 || $0.he == "רכב ותיק" }.map { kind in
            Pile(id: kind.he, kind: kind, he: kind.he, en: kind.en, cards: byKind[kind.he] ?? [])
        }
        // Cards from kinds that no longer exist keep a pile of their own.
        let known = Set(out.map { $0.id })
        for (name, group) in byKind where !known.contains(name) && !name.isEmpty {
            out.append(Pile(id: name, kind: nil, he: name, en: group.first?.rareEn ?? name, cards: group))
        }
        // Found kinds first, rarest first within each group.
        return out.sorted { a, b in
            if a.cards.isEmpty != b.cards.isEmpty { return !a.cards.isEmpty }
            return (a.kind?.points ?? 0) > (b.kind?.points ?? 0)
        }
    }

    /// Every tier starts closed.
    @State private var expanded: Set<Int> = []

    var body: some View {
        let t = Wording(he: lang == "he")
        let all = piles
        let found = all.filter { !$0.cards.isEmpty }.count
        let tiers = RareTier.allCases.map { tier in (tier, all.filter { RareTier.of($0.kind) == tier }) }.filter { !$0.1.isEmpty }
        return VStack(alignment: .leading, spacing: 12) {
            Text(t("נאספו \(found) מתוך \(all.count) סוגים · \(cards.count) לוחיות", "\(found) of \(all.count) kinds collected · \(cards.count) \(cards.count == 1 ? "plate" : "plates")"))
                .font(.subheadline)
                .foregroundColor(Theme.muted)
            ForEach(tiers, id: \.0.rawValue) { entry in
                let tier = entry.0
                let group = entry.1
                let isOpen = expanded.contains(tier.rawValue)
                let hasNew = group.contains { $0.cards.contains(where: seen.isNew) }
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        if isOpen { _ = expanded.remove(tier.rawValue) } else { _ = expanded.insert(tier.rawValue) }
                    }
                } label: {
                    HStack {
                        Text(t(tier.he, tier.en))
                            .font(.headline)
                            .foregroundColor(tier == .legendary ? Theme.accent : Theme.chalk)
                        if hasNew { NewDot() }
                        Text(t(tier.pointsHe, tier.pointsEn))
                            .font(.caption)
                            .foregroundColor(Theme.muted)
                        Spacer()
                        Text("\(group.filter { !$0.cards.isEmpty }.count)/\(group.count)")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(Theme.muted)
                        Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.bold))
                            .foregroundColor(Theme.muted)
                    }
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(hasNew ? t("לוחית חדשה", "New plate") : "")
                if isOpen {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 18) {
                        ForEach(group) { pile in
                            // Opening the pile is what counts as seeing its new plates.
                            Button { open = pile; seen.read(pile.cards) } label: {
                                RarePile(pile: pile, isNew: pile.cards.contains(where: seen.isNew))
                            }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .sheet(item: $open) { pile in
            RarePileDetail(pile: pile)
                .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        }
    }
}

/// The blue rare line of a card, as a button to its kind: the rule, the odds and every plate found.
struct KindLink: View {
    let name: String
    let title: String
    let large: Bool
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @State private var open: RareShelf.Pile?

    var body: some View {
        Button {
            let pile = RareShelf.pile(of: name, in: store.cards)
            RareSeen.shared.read(pile.cards)
            open = pile
        } label: {
            HStack(spacing: 5) {
                Text(title)
                Image(systemName: "chevron.forward").font(.system(size: large ? 12 : 9, weight: .heavy))
            }
            .font((large ? Font.subheadline : Font.caption).weight(.bold))
            .foregroundColor(Theme.chalk)
            .padding(.horizontal, 8)
            .padding(.vertical, large ? 5 : 4)
            .background(Theme.signBlue)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(item: $open) { pile in
            RarePileDetail(pile: pile)
                .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        }
    }
}

/// A pile of cards of one kind, or an empty outline for a kind not found yet.
private struct RarePile: View {
    let pile: RareShelf.Pile
    let isNew: Bool
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        let found = !pile.cards.isEmpty
        let plate = pile.cards.first?.plate ?? pile.kind?.example ?? "0000000"
        return VStack(spacing: 8) {
            ZStack {
                // Cards underneath, slightly turned, show how big the pile is.
                ForEach(0..<min(max(pile.cards.count - 1, 0), 3), id: \.self) { i in
                    Rectangle()
                        .fill(Theme.paper)
                        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
                        .rotationEffect(.degrees(Double(i + 1) * (i % 2 == 0 ? 4 : -4)))
                        .offset(x: CGFloat(i + 1) * 2, y: CGFloat(i + 1) * -2)
                }
                Rectangle()
                    .fill(found ? Theme.paper : Theme.panel)
                    .overlay(Rectangle().stroke(found ? Theme.plate : Theme.line,
                                                style: StrokeStyle(lineWidth: found ? 2 : 1, dash: found ? [] : [5, 4])))
                    .overlay(
                        PlateView(read: PlateRead(digits: plate), size: 11, boxes: false)
                            .opacity(found ? 1 : 0.25)
                            .padding(8)
                    )
                if !found {
                    Image(systemName: "lock.fill")
                        .foregroundColor(Theme.muted)
                        .offset(y: 26)
                }
            }
            .frame(height: 92)
            .overlay(alignment: .topLeading) {
                if isNew { NewDot().padding(7) }
            }
            .overlay(alignment: .topTrailing) {
                if pile.cards.count > 1 {
                    Text("×\(pile.cards.count)")
                        .font(.caption.weight(.heavy))
                        .foregroundColor(.black)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Theme.plate, in: Capsule())
                        .offset(x: 6, y: -8)
                }
            }
            Text(lang == "he" ? pile.he : pile.en)
                .font(.subheadline.weight(.bold))
                .foregroundColor(found ? Theme.chalk : Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let kind = pile.kind {
                Text(kind.award > 0 ? t("\(kind.award.formatted()) נק׳", "\(kind.award.formatted()) pts") : t("קלף", "Card"))
                    .font(.caption.weight(.semibold))
                    .foregroundColor(found ? Theme.accent : Theme.muted)
            }
        }
    }
}

/// One kind: its rule and odds, and every card of it found so far.
private struct RarePileDetail: View {
    let pile: RareShelf.Pile
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text(lang == "he" ? pile.he : pile.en)
                            .font(.title2.weight(.heavy))
                            .foregroundColor(Theme.chalk)
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.headline).foregroundColor(Theme.muted)
                        }
                    }
                    if let kind = pile.kind {
                        Text(lang == "he" ? kind.heRule : kind.enRule)
                            .font(.subheadline)
                            .foregroundColor(Theme.chalk.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                        HStack {
                            PlateView(read: PlateRead(digits: kind.example), size: 16, boxes: false)
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(kind.award > 0 ? t("\(kind.award.formatted()) נק׳", "\(kind.award.formatted()) pts") : t("קלף", "Card"))
                                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                                    .foregroundColor(Theme.accent)
                                Text(t("\(kind.count.formatted()) בארץ · 1 מכל \(kind.oneIn.formatted())",
                                       "\(kind.count.formatted()) in Israel · 1 in \(kind.oneIn.formatted())"))
                                    .font(.caption)
                                    .foregroundColor(Theme.muted)
                            }
                        }
                        .padding(12)
                        .background(Theme.panel)
                        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
                    }
                    if pile.cards.isEmpty {
                        Text(t("עוד לא מצאתם לוחית כזו.", "You haven't found one of these yet."))
                            .font(.subheadline)
                            .foregroundColor(Theme.muted)
                    } else {
                        Text(t("מצאתם \(pile.cards.count)", "You found \(pile.cards.count)"))
                            .font(.headline)
                            .foregroundColor(Theme.chalk)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            ForEach(pile.cards) { card in StickerCard(card: card) }
                        }
                    }
                    if PlateLogic.isCarKind(pile.kind?.he) { RareCarList(veryRare: pile.kind?.he == "רכב נדיר מאוד", cards: pile.cards) }
                }
                .padding(16)
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Every make and model that counts as a rare car, with how many there are in Israel today.
private struct RareCarList: View {
    let veryRare: Bool
    let cards: [CarCard]
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        let groups = (RemoteStats.current?.rareCars?.groups ?? [])
            .filter { ($0.count <= 50) == veryRare }
            .sorted { $0.count < $1.count }
        let found = Set(cards.compactMap { RemoteStats.rareCar(make: $0.make, model: $0.model)?.he })
        return VStack(alignment: .leading, spacing: 0) {
            Text(t("כמה יש בישראל", "How many in Israel"))
                .font(.headline)
                .foregroundColor(Theme.chalk)
                .padding(.bottom, 6)
            ForEach(groups, id: \.he) { group in
                HStack(spacing: 8) {
                    Image(systemName: found.contains(group.he) ? "checkmark.circle.fill" : "circle")
                        .foregroundColor(found.contains(group.he) ? Theme.go : Theme.muted)
                    Text(t(group.he, group.en))
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(Theme.chalk)
                    Spacer()
                    Text(verbatim: String(group.count))
                        .font(.subheadline.weight(.heavy))
                        .monospacedDigit()
                        .foregroundColor(Theme.accent)
                }
                .padding(.vertical, 7)
                Divider().background(Theme.line)
            }
        }
    }
}

/// The rare-plate points table.
struct RareTable: View {
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        return VStack(alignment: .leading, spacing: 0) {
            Text(t("טבלת הנדירות", "Rare plate table"))
                .font(.headline)
                .foregroundColor(Theme.chalk)
                .padding(.bottom, 4)
            Text(t("הסיכויים נספרו מכל הרכבים הרשומים בארץ. הלוחית הראשונה מכל סוג שווה לפי הדרגה: פלטינום 1,000, זהב 500, כסף 200, ארד 50. בפעם הבאה עשירית מזה. כל רכב מקבל רק את ההתאמה הנדירה ביותר שלו, פעם אחת.",
                   "Odds are counted from every registered vehicle in Israel. The first plate of each kind is worth its tier: platinum 1,000, gold 500, silver 200, bronze 50. Again later, a tenth of that. Each car scores only its rarest match, once."))
                .font(.footnote)
                .foregroundColor(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 10)
            ForEach(Array(PlateLogic.kinds.sorted { $0.oneIn > $1.oneIn }.enumerated()), id: \.offset) { i, kind in
                let sorted = PlateLogic.kinds.sorted { $0.oneIn > $1.oneIn }
                if i == 0 || RareTier.of(sorted[i - 1]) != RareTier.of(kind) {
                    Text(t(RareTier.of(kind).he, RareTier.of(kind).en))
                        .font(.title3.weight(.heavy))
                        .foregroundColor(RareTier.of(kind) == .legendary ? Theme.accent : Theme.chalk)
                        .padding(.top, i == 0 ? 0 : 14)
                        .padding(.bottom, 6)
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(lang == "he" ? kind.he : kind.en)
                            .font(.headline)
                            .foregroundColor(Theme.chalk)
                        Spacer()
                        Text(kind.award > 0 ? t("\(kind.award.formatted()) נק׳", "\(kind.award.formatted()) pts") : t("קלף", "Card"))
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundColor(kind.award >= 500 ? Theme.accent : Theme.chalk)
                    }
                    Text(lang == "he" ? kind.heRule : kind.enRule)
                        .font(.subheadline)
                        .foregroundColor(Theme.chalk.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        PlateView(read: PlateRead(digits: kind.example), size: 16, boxes: false)
                        Spacer()
                        Text(t("\(kind.count.formatted()) בארץ · 1 מכל \(kind.oneIn.formatted())",
                               "\(kind.count.formatted()) in Israel · 1 in \(kind.oneIn.formatted())"))
                            .font(.caption.weight(.semibold))
                            .foregroundColor(Theme.muted)
                    }
                }
                .padding(.vertical, 10)
                Divider().background(Theme.line)
            }
        }
        .padding(14)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }
}
