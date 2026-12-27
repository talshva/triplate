import AuthenticationServices
import SwiftUI

/// The very first screen: sign in, so progress is saved and a returning player carries on, or play without.
struct WelcomeView: View {
    @AppStorage("lang") private var lang = "he"
    @AppStorage("welcomeDone") private var welcomeDone = false
    @ObservedObject private var online = Online.shared
    @ObservedObject private var cloud = CloudSave.shared

    var body: some View {
        let t = Wording(he: lang == "he")
        return VStack(spacing: 20) {
            HStack {
                Spacer()
                LanguageButton()
            }
            Spacer()
            LogoPlate(size: 54)
            Text(t("ברוכים הבאים!", "Welcome!"))
                .font(.largeTitle.weight(.heavy))
                .foregroundColor(Theme.chalk)
            if online.signedIn {
                ProgressView()
                    .tint(Theme.plate)
                Text(t("בודק אם יש לכם משחק שמור…", "Looking for your saved game…"))
                    .foregroundColor(Theme.chalk)
            } else {
                Text(t("התחברו כדי לשמור את ההתקדמות, להמשיך בטלפון חדש ולהופיע בטבלת השיאים.",
                       "Sign in to save your progress, carry on with a new phone and join the leaderboard."))
                    .foregroundColor(Theme.chalk)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                SignInWithAppleButton(.continue) { online.prepare($0) } onCompletion: { result in
                    online.finish(result) {}
                }
                .modifier(AppleButtonLook())
                .frame(height: 50)
                .disabled(online.busy)
                Text(t("הכינוי וההתקדמות שלכם יוצגו לכולם, ותמונות הלוחיות הנדירות לשחקנים מחוברים.",
                       "Your nickname and progress are shown to everyone, and your rare-plate photos to signed-in players."))
                    .font(.caption)
                    .foregroundColor(Theme.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let problem = online.problem {
                    Text(problem)
                        .font(.caption)
                        .foregroundColor(.red)
                }
                Button(action: finish) {
                    Text(t("המשך בלי חשבון", "Continue without an account"))
                        .font(.headline)
                        .foregroundColor(Theme.accent)
                        .padding(.vertical, 10)
                }
                .disabled(online.busy)
            }
            Spacer()
            Spacer()
        }
        .padding(24)
        .onChange(of: cloud.ready) { ready in
            if ready { finish() }
        }
        .task(id: online.uid) {
            guard online.signedIn else { return }
            if cloud.ready { finish(); return }
            // No connection: don't hold the player here. The saved game still arrives later.
            try? await Task.sleep(nanoseconds: 12_000_000_000)
            if !Task.isCancelled, cloud.conflict == nil { finish() }
        }
    }

    private func finish() {
        withAnimation(.easeInOut(duration: 0.35)) { welcomeDone = true }
    }
}

/// After the welcome screen: the name shown on the leaderboard.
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
            Text(t("איך יקראו לכם בטבלה?", "Your name on the board?"))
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
            Text(t("אפשר לשנות אחר כך בפרופיל שלי.", "You can change it later in My profile."))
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

/// Short terms shown once, after the nickname. One clear button to agree.
struct TermsView: View {
    @AppStorage("lang") private var lang = "he"
    @AppStorage("termsAccepted") private var termsAccepted = false

    /// Each point's gist, so the box says what matters at a glance and the details are a scroll away.
    private static let titles: [String: (he: String, en: String)] = [
        "car.fill": ("לא משתמשים בזמן נהיגה", "Never while driving"),
        "camera.fill": ("לוחיות נדירות שלכם גלויות לשחקנים מחוברים", "Signed-in players see your rare plates"),
        "face.smiling": ("משחקים הוגן, ברחוב", "Play fair, on the street"),
        "hand.raised.fill": ("מכבדים אנשים ורכוש", "Respect people and property"),
        "doc.text": ("בלי התחייבות", "No guarantees")
    ]
    private static let order = ["car.fill", "hand.raised.fill", "camera.fill", "face.smiling", "doc.text"]

    private var points: [(icon: String, he: String, en: String)] {
        [
            ("face.smiling", "המשחק נועד להנאה בלבד. הכיף הוא למצוא את הלוחיות בעצמכם, ברחוב.\nצילום מסך, תמונות של אחרים או תמונות שנוצרו בבינה מלאכותית לא יעזרו לכם לנצח, רק יקלקלו את המשחק לכולם.\nרמאות מאומתת בטבלה המקוונת מאפסת את הנקודות.",
             "The game is just for fun. The fun is finding the plates yourself, on the street.\nScreenshots, other people's photos or AI-generated images won't help you win; they only spoil the game for everyone.\nConfirmed cheating on the online board resets your points."),
            ("camera.fill", "התמונות נקראות על הטלפון. מספר הלוחית נשלח למאגר הרכב הפתוח של משרד התחבורה, כדי להציג את פרטי הרכב (בלי פרטי בעלים). המספר המלא נשמר באלבום שלכם, ובלוחיות נדירות גם תמונה קטנה של הלוחית. אם תצטרפו לטבלה המקוונת, ההתקדמות והאוסף יישמרו גם בחשבון שלכם כגיבוי פרטי, והלוחיות הנדירות והתמונות שלהן יוצגו גם לשחקנים מחוברים, בלי מיקום ובלי תאריך. המפה האישית היא לבחירתכם: המקומות נשמרים בטלפון בלבד, ומיקום מקורב נשלח לאפל כדי לקבל את שם העיר.",
             "Pictures are read on the phone. The plate number is sent to the Transport Ministry's open vehicle registry, to show the car's details (no owner details). The full number is kept in your album, and for rare plates a small photo of the plate too. If you join the online board, your progress and collection are also saved to your account as a private backup, and your rare plates and their photos are shown to signed-in players, with no location or date. Your personal map is optional: places are kept on the phone only, and an approximate location is sent to Apple to get the town's name."),
            ("car.fill", "אסור להשתמש באפליקציה בזמן נהיגה. לחיצה על \"אני לא הנהג/ת\" היא אישור שלכם שאינכם נוהגים, והאחריות על השימוש בזמן נסיעה היא שלכם בלבד.",
             "Never use the app while driving. Tapping \"I'm not the driver\" is your confirmation that you are not driving, and you alone are responsible for using it in a moving car."),
            ("hand.raised.fill", "צלמו רק לוחיות שרואים ממקום ציבורי. בלי להטריד אנשים ובלי להיכנס לשטח פרטי.",
             "Only scan plates you can see from a public place. Don't bother people or enter private property."),
            ("doc.text", "האפליקציה ניתנת כמו שהיא, בלי התחייבות. הכללים והניקוד יכולים להשתנות.",
             "The app is provided as is, with no guarantees. Rules and points may change.")
        ]
    }

    var body: some View {
        let t = Wording(he: lang == "he")
        return VStack(spacing: 16) {
            HStack {
                Spacer()
                LanguageButton()
            }
            Text(t("לפני שמתחילים", "Before we start"))
                .font(.largeTitle.weight(.heavy))
                .foregroundColor(Theme.chalk)
            Spacer(minLength: 0)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(TermsView.order, id: \.self) { icon in
                        if let point = points.first(where: { $0.icon == icon }), let title = TermsView.titles[icon] {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: icon)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(Theme.accent)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(t(title.he, title.en))
                                        .font(.subheadline.weight(.bold))
                                        .foregroundColor(Theme.chalk)
                                    Text(t(point.he, point.en))
                                        .font(.footnote)
                                        .foregroundColor(Theme.chalk.opacity(0.75))
                                }
                                .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 14)
            }
            .frame(maxHeight: 300)
            .background(Theme.panel)
            // The text fades at the edge: there is more below.
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [Theme.panel.opacity(0), Theme.panel], startPoint: .top, endPoint: .bottom)
                    .frame(height: 34)
                    .allowsHitTesting(false)
            }
            .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
            Spacer(minLength: 0)
            Button(action: { withAnimation(.easeInOut(duration: 0.35)) { termsAccepted = true } }) {
                Text(t("מסכים/ה, יאללה!", "I agree, let's go!"))
                    .font(.title3.weight(.bold))
                    .foregroundColor(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Theme.plate)
            }
            Text(t("בלחיצה אתם מאשרים את התנאים האלה.", "By tapping you accept these terms."))
                .font(.caption)
                .foregroundColor(Theme.muted)
        }
        .padding(24)
    }
}
