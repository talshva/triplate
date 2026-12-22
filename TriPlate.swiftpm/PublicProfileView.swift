import SwiftUI

/// Another player's page, opened from the leaderboard: car, number, medals and the wall of rare
/// plates with their photos. Anything here can be reported, which also hides it on this phone.
struct PublicProfileView: View {
    let row: BoardRow
    @ObservedObject private var online = Online.shared
    @AppStorage("lang") private var lang = "he"
    @Environment(\.dismiss) private var dismiss
    @State private var rares: [SharedRare] = []
    @State private var loading = true
    @State private var failed = false
    @State private var open: SharedRare?
    @State private var confirmPlayer = false

    private var visible: [SharedRare] { rares.filter { !online.isHidden(player: row.id, card: $0.id.uuidString) } }

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    HStack {
                        Button { confirmPlayer = true } label: {
                            Label(t("דיווח", "Report"), systemImage: "flag")
                                .font(.footnote.weight(.semibold))
                                .foregroundColor(Theme.muted)
                        }
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.headline).foregroundColor(Theme.chalk)
                        }
                    }

                    ZStack {
                        Rectangle().fill(Theme.panel)
                        SideCar(turn: 0, style: CarStyle.named(row.car))
                            .scaleEffect(0.75)
                            .frame(width: 165, height: 98)
                    }
                    .frame(width: 190, height: 110)
                    .overlay(Rectangle().stroke(Theme.plate, lineWidth: 3))

                    Text(row.nickname)
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundColor(Theme.chalk)

                    HStack(spacing: 10) {
                        NumberPlate(text: GameStore.label(min(row.target, 999)), size: 40)
                        if row.laps > 0 {
                            VStack(spacing: 0) {
                                Image(systemName: "medal.fill")
                                    .font(.system(size: 26, weight: .bold))
                                    .foregroundColor(Color(red: 0.95, green: 0.72, blue: 0.15))
                                if row.laps > 1 {
                                    Text("×\(row.laps)").font(.caption.weight(.heavy)).foregroundColor(Theme.chalk)
                                }
                            }
                        }
                    }
                    .environment(\.layoutDirection, .leftToRight)

                    RareTierCounts(cards: [], given: row.tierCounts)
                    if row.received > 0 {
                        Text(t("\(row.received) מספרים מחברים", "\(row.received) numbers from friends"))
                            .font(.caption)
                            .foregroundColor(Theme.muted)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text(t("קיר הלוחיות הנדירות", "Rare plate wall"))
                            .font(.headline)
                            .foregroundColor(Theme.chalk)
                        if loading {
                            ProgressView().tint(Theme.plate).frame(maxWidth: .infinity)
                        } else if failed {
                            Button(t("הטעינה נכשלה. ניסיון נוסף", "Couldn't load. Try again")) { Task { await load() } }
                                .font(.footnote.weight(.semibold))
                                .foregroundColor(Theme.plate)
                        } else if visible.isEmpty {
                            Text(t("עוד אין לוחיות נדירות.", "No rare plates yet."))
                                .font(.footnote)
                                .foregroundColor(Theme.muted)
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                                ForEach(visible) { rare in
                                    Button { open = rare } label: {
                                        StickerCard(card: rare.card, shared: true, sharedPhoto: rare.photo)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)
            }
        }
        .task { await load() }
        .confirmationDialog(t("לדווח על \(row.nickname)?", "Report \(row.nickname)?"),
                            isPresented: $confirmPlayer, titleVisibility: .visible) {
            Button(t("דיווח והסתרה", "Report and hide"), role: .destructive) {
                online.report(player: row.id, card: nil)
                dismiss()
            }
            Button(t("ביטול", "Cancel"), role: .cancel) {}
        } message: {
            Text(t("השחקן לא יופיע אצלכם יותר, ואנחנו נבדוק את הדיווח.",
                   "You won't see this player any more, and we'll look into the report."))
        }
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
