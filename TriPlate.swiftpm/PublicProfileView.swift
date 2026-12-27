import SwiftUI

/// Another player's page, opened from the leaderboard: the same page as your own, plus a
/// friend request. Anything here can be reported, which also hides it on this phone.
struct PublicProfileView: View {
    let row: BoardRow
    @ObservedObject private var online = Online.shared
    @AppStorage("lang") private var lang = "he"
    @Environment(\.dismiss) private var dismiss
    @State private var rares: [SharedRare] = []
    @State private var loading = true
    @State private var failed = false
    @State private var open: SharedRare?

    private var visible: [SharedRare] { rares.filter { !online.isHidden(player: row.id, card: $0.id.uuidString) } }

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    HStack {
                        Button {
                            Asking.shared.question = Question(
                                place: .player, destructive: true, title: t("לדווח על \(row.nickname)?", "Report \(row.nickname)?"),
                                text: t("השחקן לא יופיע אצלכם יותר, ואנחנו נבדוק את הדיווח.", "You won't see this player any more, and we'll look into the report."),
                                yes: t("דיווח והסתרה", "Report and hide"), no: t("ביטול", "Cancel")) {
                                online.report(player: row.id, card: nil)
                                dismiss()
                            }
                        } label: {
                            Label(t("דיווח", "Report"), systemImage: "flag")
                                .font(.footnote.weight(.semibold))
                                .foregroundColor(Theme.muted)
                        }
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.headline).foregroundColor(Theme.chalk)
                        }
                    }

                    ProfileHeader(car: row.car, gear: row.gear, name: row.nickname, target: row.target, laps: row.laps,
                                  points: row.points, finds: row.finds,
                                  rares: loading || failed ? row.tierCounts.values.reduce(0, +) : visible.count,
                                  streak: row.streak, badges: row.badges)
                    FriendButton(player: row.id)
                    if loading {
                        ProgressView().tint(Theme.plate).frame(maxWidth: .infinity)
                    } else if failed {
                        Button(t("הטעינה נכשלה. ניסיון נוסף", "Couldn't load. Try again")) { Task { await load() } }
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(Theme.accent)
                    } else {
                        RareTierWall(plates: visible) { open = $0 }
                    }
                }
                .padding(16)
            }
        }
        .task { await load() }
        .overlay { QuestionView(place: .player) }
        .sheet(item: $open) { rare in
            ZStack {
                Theme.asphalt.ignoresSafeArea()
                VStack(spacing: 16) {
                    StickerCard(card: rare.card, large: true, shared: true, sharedPhoto: rare.photo)
                    Button {
                        online.report(player: row.id, card: rare.id.uuidString)
                        open = nil
                    } label: {
                        Label(t("דיווח על הלוחית והסתרה", "Report and hide this plate"), systemImage: "flag")
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(Theme.muted)
                    }
                }
                .padding(30)
            }
            .presentationDetents([.medium, .large])
            .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        }
        .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
    }

    private func load() async {
        loading = true
        failed = false
        do { rares = try await online.rares(of: row.id) } catch { failed = true }
        loading = false
    }
}
