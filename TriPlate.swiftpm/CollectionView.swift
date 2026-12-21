import SwiftUI

/// The album: numbers found in order, and a separate tab for rare plates with the points table.
struct CollectionView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @State private var section = 0

    var body: some View {
        let t = Wording(he: lang == "he")
        let finds = store.cards.filter { $0.number != nil }
        let rares = store.cards.filter { $0.rareHe != nil }
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    TopBar { TabTitle(text: t("אוסף", "Collection")) }
                    Picker("", selection: $section) {
                        Text(t("כרטיסים", "Cards")).tag(0)
                        Text(t("נדירות", "Rare")).tag(1)
                        Text(t("קיר", "Wall")).tag(2)
                        Text(t("הישגים", "Badges")).tag(3)
                    }
                    .pickerStyle(.segmented)

                    if section == 0 {
                        Text(finds.isEmpty ? t("עוד אין כרטיסים. מצאו את 000 כדי להתחיל.", "No cards yet. Find 000 to begin.")
                                           : t("\(finds.count) כרטיסים", "\(finds.count) cards"))
                            .font(.subheadline)
                            .foregroundColor(Theme.muted)
                        grid(finds)
                    } else if section == 1 {
                        RareShelf(cards: rares)
                    } else if section == 2 {
                        WallView()
                    } else {
                        BadgesView()
                    }
                }
                .padding(16)
            }
        }
    }

    private func grid(_ cards: [CarCard]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(cards) { card in
                StickerCard(card: card)
            }
        }
    }
}

/// The Rare tab: one pile per kind of rare plate, with how many of it were found.
/// Kinds not found yet are faded, so the shelf is also a checklist. Tap a pile for its cards.
struct RareShelf: View {
    let cards: [CarCard]
    @AppStorage("lang") private var lang = "he"
    @State private var open: Pile?

    struct Pile: Identifiable {
        let id: String
        let kind: RareKind?
        let he: String
        let en: String
        let cards: [CarCard]
    }

    private var piles: [Pile] {
        // A card goes into every pile its plate matches; points were given for its best match only.
        var byKind: [String: [CarCard]] = [:]
        for card in cards {
            var names = card.plate.map { PlateLogic.matchingKinds(of: $0).map { PlateLogic.kinds[$0] }.filter { $0.points >= 20 || $0.he == "רכב ותיק" }.map { $0.he } } ?? []
            if PlateLogic.isVeteran(year: card.year, at: card.date), !names.contains("רכב ותיק") { names.append("רכב ותיק") }
            if names.isEmpty, let name = card.rareHe { names = [name] }
            for name in names { byKind[name, default: []].append(card) }
        }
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

    var body: some View {
        let t = Wording(he: lang == "he")
        let all = piles
        let found = all.filter { !$0.cards.isEmpty }.count
        return VStack(alignment: .leading, spacing: 12) {
            Text(t("נאספו \(found) מתוך \(all.count) סוגים · \(cards.count) לוחיות", "\(found) of \(all.count) kinds collected · \(cards.count) plates"))
                .font(.subheadline)
                .foregroundColor(Theme.muted)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 18) {
                ForEach(all) { pile in
                    Button { open = pile } label: { RarePile(pile: pile) }
                        .buttonStyle(.plain)
                }
            }
        }
        .sheet(item: $open) { pile in RarePileDetail(pile: pile) }
    }
}

/// A pile of cards of one kind, or an empty outline for a kind not found yet.
private struct RarePile: View {
    let pile: RareShelf.Pile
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
                    .foregroundColor(found ? Theme.plate : Theme.muted)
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
                                    .foregroundColor(Theme.plate)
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
                }
                .padding(16)
            }
        }
        .presentationDetents([.medium, .large])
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
            Text(t("הסיכויים נספרו מכל הרכבים הרשומים בארץ. הנקודות לפי הסיכוי: בערך נקודה אחת על כל 10 רכבים שצריך לראות עד שמוצאים. כל רכב מקבל רק את ההתאמה הטובה ביותר שלו, פעם אחת.",
                   "Odds are counted from every registered vehicle in Israel. Points follow the odds: about 1 point for every 10 cars you'd have to see to find one. Each car scores only its best match, once."))
                .font(.footnote)
                .foregroundColor(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 10)
            ForEach(Array(PlateLogic.kinds.enumerated()), id: \.offset) { _, kind in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(lang == "he" ? kind.he : kind.en)
                            .font(.headline)
                            .foregroundColor(Theme.chalk)
                        Spacer()
                        Text(kind.award > 0 ? t("\(kind.award.formatted()) נק׳", "\(kind.award.formatted()) pts") : t("קלף", "Card"))
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundColor(kind.award >= 500 ? Theme.plate : Theme.chalk)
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
