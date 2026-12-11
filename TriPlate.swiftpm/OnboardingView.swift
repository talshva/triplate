import SwiftUI

/// First screen after the opening: the name shown on the leaderboard.
struct NicknameView: View {
    @AppStorage("lang") private var lang = "he"
    @AppStorage("nickname") private var nickname = ""
    @State private var draft = ""
    @FocusState private var focused: Bool

    private var trimmed: String { draft.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        let t = Wording(he: lang == "he")
        return VStack(spacing: 22) {
            HStack {
                Spacer()
                LanguageButton()
            }
            Spacer()
            LogoPlate(size: 54)
            Text(t("איך יקראו לכם בטבלה?", "What should the leaderboard call you?"))
                .font(.title2.weight(.heavy))
                .foregroundColor(Theme.chalk)
                .multilineTextAlignment(.center)
            TextField(t("כינוי", "Nickname"), text: $draft)
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focused)
                .foregroundColor(Theme.chalk)
                .padding(14)
                .background(Theme.panel)
                .overlay(Rectangle().stroke(Theme.plate, lineWidth: 2))
                .onChange(of: draft) { value in
                    if value.count > 16 { draft = String(value.prefix(16)) }
                }
                .onSubmit(save)
            Text(t("אפשר לשנות אחר כך בלשונית הטבלה.", "You can change it later in the Leaderboard tab."))
                .font(.footnote)
                .foregroundColor(Theme.muted)
            Button(action: save) {
                Text(t("המשך", "Continue"))
                    .font(.headline)
                    .foregroundColor(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(trimmed.isEmpty ? Theme.line : Theme.plate)
            }
            .disabled(trimmed.isEmpty)
            Spacer()
            Spacer()
        }
        .padding(24)
        .onAppear { focused = true }
    }

    private func save() {
        guard !trimmed.isEmpty else { return }
        withAnimation(.easeInOut(duration: 0.35)) { nickname = trimmed }
    }
}

/// The first-time walkthrough. It sits over the real tabs; Next moves to the
/// following tab (Collection, then Leaderboard) and the last step starts the game.
struct CoachOverlay: View {
    let step: Int
    let next: () -> Void
    let skip: () -> Void
    @AppStorage("lang") private var lang = "he"

    private struct Step {
        let he: (title: String, text: String)
        let en: (title: String, text: String)
    }

    private let steps: [Step] = [
        Step(he: ("צילום", "מצאו לוחיות לפי הסדר: 000, 001, 002… עד 999.\nאלה הספרות שאנחנו מצלמים:"),
             en: ("Capture", "Find plates in order: 000, 001, 002… up to 999.\nThese are the digits we capture:")),
        Step(he: ("אוסף", "כל מציאה הופכת לכרטיס רכב. לוחיות נדירות שוות בונוס."),
             en: ("Collection", "Every find becomes a car card. Rare plates earn a bonus.")),
        Step(he: ("טבלה", "הנקודות שלכם מול שאר השחקנים, והמרוץ השבועי."),
             en: ("Leaderboard", "Your points against other players, and the weekly race."))
    ]

    /// An old and a new plate with the counting digits highlighted.
    private func examplePlates(_ t: Wording) -> some View {
        VStack(spacing: 12) {
            VStack(spacing: 4) {
                PlateView(read: PlateRead(digits: "1234567"), size: 26, highlight: true)
                Text(t("בלוחית ישנה: 3 האמצעיות", "Old plate: the middle 3"))
                    .font(.caption.weight(.semibold))
                    .foregroundColor(Theme.muted)
            }
            VStack(spacing: 4) {
                PlateView(read: PlateRead(digits: "12345601"), size: 26, highlight: true)
                Text(t("בלוחית חדשה: 3 הראשונות או 3 האחרונות", "New plate: the first 3 or the last 3"))
                    .font(.caption.weight(.semibold))
                    .foregroundColor(Theme.muted)
            }
        }
    }

    var body: some View {
        let t = Wording(he: lang == "he")
        let current = steps[min(step, steps.count - 1)]
        let content = lang == "he" ? current.he : current.en
        let last = step >= steps.count - 1
        return VStack(spacing: 0) {
            ZStack(alignment: .bottom) {
                Color.black.opacity(0.72)
                    .ignoresSafeArea(edges: .top)
                VStack(spacing: 14) {
                    HStack {
                        Text("\(step + 1)/\(steps.count)")
                            .font(.caption.weight(.bold))
                            .foregroundColor(Theme.muted)
                        Spacer()
                        if !last {
                            Button(t("דלגו", "Skip"), action: skip)
                                .font(.headline)
                                .foregroundColor(Theme.muted)
                        }
                    }
                    Text(content.title)
                        .font(.title.weight(.heavy))
                        .foregroundColor(Theme.chalk)
                    Text(content.text)
                        .foregroundColor(Theme.chalk)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if step == 0 {
                        examplePlates(t)
                    }
                    Button(action: next) {
                        Text(last ? t("יאללה, מתחילים", "Let's go") : t("הבא", "Next"))
                            .font(.headline)
                            .foregroundColor(Theme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Theme.plate)
                    }
                }
                .padding(18)
                .background(Theme.panel)
                .overlay(Rectangle().stroke(Theme.plate, lineWidth: 2))
                .padding(16)
            }
            .contentShape(Rectangle())
            .onTapGesture {}
            // The tab bar stays visible so the player sees each tab light up.
            Color.clear
                .frame(height: 49)
        }
    }
}
