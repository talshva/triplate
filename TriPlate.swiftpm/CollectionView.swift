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
                        Text(rares.isEmpty ? t("עוד לא תפסתם לוחית נדירה. הנה מה ששווה לחפש:", "No rare plates yet. Here's what to look for:")
                                           : t("\(rares.count) לוחיות נדירות", "\(rares.count) rare plates"))
                            .font(.subheadline)
                            .foregroundColor(Theme.muted)
                        grid(rares)
                        RareTable()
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

/// The rare-plate points table, shown in the Rare tab and in the rules.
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
                        Text(t("\(kind.points.formatted()) נק׳", "\(kind.points.formatted()) pts"))
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundColor(kind.points >= 5_000 ? Theme.plate : Theme.chalk)
                    }
                    Text(lang == "he" ? kind.heRule : kind.enRule)
                        .font(.subheadline)
                        .foregroundColor(Theme.chalk.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        PlateView(read: PlateRead(digits: kind.example), size: 16, boxes: false)
                        Spacer()
                        Text(t("1 מכל \(kind.oneIn.formatted())", "1 in \(kind.oneIn.formatted())"))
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
