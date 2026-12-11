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
                        Text(t("התקדמות · \(finds.count)", "Progress · \(finds.count)")).tag(0)
                        Text(t("נדירות · \(rares.count)", "Rare · \(rares.count)")).tag(1)
                    }
                    .pickerStyle(.segmented)

                    if section == 0 {
                        if finds.isEmpty {
                            Text(t("עוד אין כרטיסים. מצאו את 000 כדי להתחיל.", "No cards yet. Find 000 to begin."))
                                .foregroundColor(Theme.muted)
                        }
                        grid(finds)
                    } else {
                        if rares.isEmpty {
                            Text(t("עוד לא תפסתם לוחית נדירה. הנה מה ששווה לחפש:", "No rare plates yet. Here's what to look for:"))
                                .foregroundColor(Theme.muted)
                        }
                        grid(rares)
                        RareTable()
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
            Text(t("כל לוחית מקבלת רק את ההתאמה הטובה ביותר שלה, פעם אחת לכל רכב. הסיכויים הם ללוחית ישנה.",
                   "Each plate scores only its best match, once per car. Odds are for old plates."))
                .font(.footnote)
                .foregroundColor(Theme.muted)
                .padding(.bottom, 10)
            ForEach(Array(PlateLogic.kinds.enumerated()), id: \.offset) { _, kind in
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(lang == "he" ? kind.he : kind.en)
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(Theme.chalk)
                        Text("\(kind.example)   \(kind.odds)")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    Spacer()
                    Text("\(kind.points)")
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(kind.points >= 1000 ? Theme.plate : Theme.chalk)
                }
                .padding(.vertical, 8)
                Divider().background(Theme.line)
            }
        }
        .padding(14)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }
}
