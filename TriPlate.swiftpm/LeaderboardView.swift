import SwiftUI

struct LeaderboardView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage("nickname") private var nickname = ""

    var body: some View {
        let t = Wording(he: lang == "he")
        let reached = store.target == 0 ? (store.laps > 0 ? "999" : "—") : GameStore.label(store.target - 1)
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TopBar { TabTitle(text: t("טבלה", "Leaderboard")) }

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
                        }
                        Spacer()
                        Text("\(store.points)")
                            .font(.title3.weight(.heavy))
                            .monospacedDigit()
                            .foregroundColor(Theme.plate)
                    }
                    .padding(12)
                    .background(Theme.panel)
                    .overlay(Rectangle().stroke(Theme.plate, lineWidth: 2))

                    Text(t("טבלת השחקנים עוד לא מחוברת. בינתיים מופיעים כאן רק אתם, והתוצאות נשמרות על הטלפון.",
                           "The players' board is not connected yet. For now only you appear here, and results are kept on this phone."))
                        .font(.footnote)
                        .foregroundColor(Theme.muted)

                    Text(t("המרוץ השבועי", "Weekly race"))
                        .font(.headline)
                        .foregroundColor(Theme.chalk)
                    HStack(spacing: 10) {
                        StatBox(value: "\(store.weekFinds)", caption: t("מציאות", "Finds"))
                        StatBox(value: "\(store.weekPoints)", caption: t("נקודות", "Points"))
                        StatBox(value: "\(store.streak)", caption: t("ימים ברצף", "Day streak"))
                    }

                    PaceSection()
                }
                .padding(16)
            }
        }
    }
}
