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

/// The first-time walkthrough. It sits over the real tabs and asks the player
/// to tap each tab in turn: Collection, then Leaderboard, then back to Capture.
struct CoachOverlay: View {
    let step: Int
    let skip: () -> Void
    @AppStorage("lang") private var lang = "he"
    @State private var bounce = false

    private struct Step {
        let he: (title: String, text: String, next: String)
        let en: (title: String, text: String, next: String)
        let icon: String
    }

    private let steps: [Step] = [
        Step(he: ("צילום", "כאן מחפשים. המספר הבא מופיע על הלוחית הגדולה: כוונו את המצלמה ללוחית והאפליקציה תקרא אותה.\n\nבלוחית ישנה (12-345-67) נספרות שלוש הספרות האמצעיות. בלוחית חדשה (123-45-678) שלוש הראשונות או שלוש האחרונות.", "אוסף"),
             en: ("Capture", "This is where you hunt. The next number is on the big plate: point the camera at a plate and the app reads it.\n\nOn an old plate (12-345-67) the middle three digits count. On a new plate (123-45-678), the first three or the last three.", "Collection"),
             icon: "square.grid.2x2.fill"),
        Step(he: ("אוסף", "כל מספר שמצאתם הופך לכרטיס עם פרטי הרכב. לוחיות נדירות, כמו 77-777-77, נכנסות ללשונית משלהן ושוות נקודות בונוס.", "טבלה"),
             en: ("Collection", "Every number you find becomes a card with the car's details. Rare plates, like 77-777-77, get their own tab and earn bonus points.", "Leaderboard"),
             icon: "trophy.fill"),
        Step(he: ("טבלה", "כאן רואים את הנקודות שלכם מול שאר השחקנים, ואת המרוץ השבועי.", "צילום"),
             en: ("Leaderboard", "See your points against other players, and the weekly race.", "Capture"),
             icon: "camera.viewfinder")
    ]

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
                        Button(t("דלגו", "Skip"), action: skip)
                            .font(.headline)
                            .foregroundColor(Theme.muted)
                    }
                    Text(content.title)
                        .font(.title.weight(.heavy))
                        .foregroundColor(Theme.chalk)
                    Text(content.text)
                        .foregroundColor(Theme.chalk)
                        .multilineTextAlignment(.center)
                    HStack(spacing: 6) {
                        Text(last ? t("כדי להתחיל, הקישו על", "To start, tap") : t("עכשיו הקישו על", "Now tap"))
                        Image(systemName: current.icon)
                        Text(content.next)
                            .fontWeight(.heavy)
                        Text(t("למטה", "below"))
                    }
                    .font(.headline)
                    .foregroundColor(Theme.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Theme.plate)
                    Image(systemName: "arrow.down")
                        .font(.system(size: 30, weight: .heavy))
                        .foregroundColor(Theme.plate)
                        .offset(y: bounce ? 8 : -2)
                }
                .padding(18)
                .background(Theme.panel)
                .overlay(Rectangle().stroke(Theme.plate, lineWidth: 2))
                .padding(16)
            }
            .contentShape(Rectangle())
            .onTapGesture {}
            // Leaves the tab bar free to tap.
            Color.clear
                .frame(height: 49)
                .allowsHitTesting(false)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) { bounce = true }
        }
    }
}
