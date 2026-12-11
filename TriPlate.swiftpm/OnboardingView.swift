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

/// The first-time guide to the three tabs, with a skip button.
struct IntroView: View {
    let done: () -> Void
    @AppStorage("lang") private var lang = "he"
    @State private var page = 0

    private struct Page {
        let icon: String
        let he: (String, String)
        let en: (String, String)
    }

    private let pages: [Page] = [
        Page(icon: "camera.viewfinder",
             he: ("צילום", "מצאו לוחיות לפי הסדר, מ-000 עד 999. כוונו את המצלמה והאפליקציה תקרא את הלוחית.\n\nבלוחית ישנה (12-345-67) נספרות שלוש הספרות האמצעיות. בלוחית חדשה (123-45-678) שלוש הראשונות או שלוש האחרונות.\n\nראיתם את המספר האחרון שלכם על 3 מכוניות שונות? קיבלתם דילוג."),
             en: ("Capture", "Find plates in order, from 000 to 999. Point the camera and the app reads the plate.\n\nOn an old plate (12-345-67) the middle three digits count. On a new plate (123-45-678), the first three or the last three.\n\nSeen your last number on 3 different cars? You earn a skip.")),
        Page(icon: "square.grid.2x2.fill",
             he: ("אוסף", "כל מספר שמצאתם הופך לכרטיס עם פרטי הרכב: יצרן, דגם, שנה וצבע.\n\nלוחיות נדירות, כמו 77-777-77 או 12-345-67, נכנסות ללשונית משלהן ושוות נקודות בונוס."),
             en: ("Collection", "Every number you find becomes a card with the car's details: make, model, year and colour.\n\nRare plates, like 77-777-77 or 12-345-67, get their own tab and are worth bonus points.")),
        Page(icon: "trophy.fill",
             he: ("טבלה", "צברו נקודות ממציאות ומלוחיות נדירות, והתחרו בכל העולם ובמרוץ השבועי.\n\nהתמונות לא נשמרות ולא נשלחות. מספר הלוחית המלא לא נשמר."),
             en: ("Leaderboard", "Earn points from finds and rare plates, and compete worldwide and in the weekly race.\n\nPictures are not saved or sent. The full plate number is not kept."))
    ]

    var body: some View {
        let t = Wording(he: lang == "he")
        let last = page == pages.count - 1
        return VStack(spacing: 18) {
            HStack {
                LanguageButton()
                Spacer()
                Button(t("דלגו", "Skip"), action: done)
                    .font(.headline)
                    .foregroundColor(Theme.muted)
            }
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    let content = lang == "he" ? pages[i].he : pages[i].en
                    VStack(spacing: 20) {
                        Image(systemName: pages[i].icon)
                            .font(.system(size: 64, weight: .bold))
                            .foregroundColor(Theme.ink)
                            .frame(width: 128, height: 128)
                            .background(Theme.plate)
                            .overlay(Rectangle().stroke(Theme.ink, lineWidth: 4).padding(4))
                        Text(content.0)
                            .font(.largeTitle.weight(.heavy))
                            .foregroundColor(Theme.chalk)
                        Text(content.1)
                            .font(.body)
                            .foregroundColor(Theme.chalk.opacity(0.9))
                            .multilineTextAlignment(.center)
                        Spacer()
                    }
                    .padding(.top, 20)
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            Button(action: {
                if last { done() } else { withAnimation { page += 1 } }
            }) {
                Text(last ? t("יאללה, מתחילים", "Let's go") : t("הבא", "Next"))
                    .font(.headline)
                    .foregroundColor(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Theme.plate)
            }
        }
        .padding(24)
    }
}
