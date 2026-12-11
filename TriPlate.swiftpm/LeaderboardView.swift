import SwiftUI

struct LeaderboardView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage("nickname") private var nickname = ""
    @State private var editing = false
    @State private var draft = ""
    @State private var confirmReset = false

    var body: some View {
        let t = Wording(he: lang == "he")
        let reached = store.finished ? "999" : (store.target == 0 ? "—" : GameStore.label(store.target - 1))
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(t("טבלה", "Leaderboard"))
                        .font(.system(size: 26, weight: .heavy, design: .rounded))
                        .foregroundColor(Theme.chalk)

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
                            Text(t("הגעתם עד \(reached)", "Reached \(reached)"))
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

                    Text(t("הטבלה העולמית עוד לא מחוברת. בינתיים מופיעים כאן רק אתם, והתוצאות נשמרות על הטלפון.",
                           "The global board is not connected yet. For now only you appear here, and results are kept on this phone."))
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

                    if editing {
                        HStack {
                            TextField(t("כינוי", "Nickname"), text: $draft)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .foregroundColor(Theme.chalk)
                                .padding(10)
                                .background(Theme.panel)
                                .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
                            Button(t("שמירה", "Save")) {
                                let name = draft.trimmingCharacters(in: .whitespaces)
                                if !name.isEmpty { nickname = String(name.prefix(16)) }
                                editing = false
                            }
                            .foregroundColor(Theme.plate)
                        }
                    } else {
                        Button(t("שינוי כינוי", "Change nickname")) {
                            draft = nickname
                            editing = true
                        }
                        .foregroundColor(Theme.plate)
                    }

                    Button(role: .destructive, action: { confirmReset = true }) {
                        Text(t("איפוס ההתקדמות", "Reset progress"))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
                    }
                    .padding(.top, 20)
                }
                .padding(16)
            }
        }
        .confirmationDialog(t("למחוק את כל ההתקדמות, הנקודות והאוסף?", "Delete all progress, points and the collection?"),
                            isPresented: $confirmReset, titleVisibility: .visible) {
            Button(t("מחקו הכול", "Delete everything"), role: .destructive) { store.reset() }
            Button(t("ביטול", "Cancel"), role: .cancel) {}
        }
    }
}
