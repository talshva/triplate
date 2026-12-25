import SwiftUI
import UIKit
import AuthenticationServices

/// Header for a sheet: title and a close button.
private struct SheetHeader: View {
    let title: String
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .foregroundColor(Theme.chalk)
            Spacer()
            Button(lang == "he" ? "סגירה" : "Close") { dismiss() }
                .font(.headline)
                .foregroundColor(Theme.accent)
        }
    }
}

/// A titled box of text.
private struct InfoBox: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundColor(Theme.chalk)
            Text(text)
                .foregroundColor(Theme.chalk.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }
}

/// How the game is scored.
struct RulesView: View {
    @AppStorage("lang") private var lang = "he"
    @AppStorage("appearance") private var appearance = "system"

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    SheetHeader(title: t("חוקים וניקוד", "Rules and scoring"))
                    InfoBox(title: t("המטרה", "The goal"),
                            text: t("למצוא לוחיות לפי הסדר, מ-000 עד 999. רק צילום חי נחשב, לא תמונות מהגלריה.",
                                    "Find plates in order, from 000 to 999. Only the live camera counts, not photos from the gallery."))
                    InfoBox(title: t("אילו ספרות נספרות", "Which digits count"),
                            text: t("לוחית ישנה (12-345-67): שלוש הספרות האמצעיות.\nלוחית חדשה (123-45-678): שלוש הראשונות או שלוש האחרונות.",
                                    "Old plate (12-345-67): the middle three digits.\nNew plate (123-45-678): the first three or the last three."))
                    InfoBox(title: t("נקודות על מציאה", "Points for a find"),
                            text: t("לפי מד הקושי: קל מאוד 50, קל 80, בינוני 100, קשה 150, קשה מאוד 200.\nלוחית נדירה: בפעם הראשונה מכל סוג 50 עד 1,000 נקודות, לפי כמה היא נדירה. בפעם הבאה עשירית מזה.",
                                    "By the difficulty meter: very easy 50, easy 80, medium 100, hard 150, very hard 200.\nRare plate: the first of each kind 50 to 1,000 points, by how rare it is. Again later, a tenth of that."))
                    InfoBox(title: t("סיבוב שלם: \(GameStore.lapBonus.formatted()) נקודות", "Full lap: \(GameStore.lapBonus.formatted()) points"),
                            text: t("מצאתם את 999? מקבלים בונוס, מדליה ליד המספר, ומתחילים שוב מ-000.",
                                    "Found 999? You get a bonus, a medal by the number, and start again from 000."))
                    InfoBox(title: t("דילוג", "Skip"),
                            text: t("אפשר לדלג על מספר שאתם תקועים עליו. עד 3 מספרים שדילגתם עליהם יכולים להיות פתוחים בכל רגע. מצאתם אחד מהם? הוא נספר, משלים את החור בקיר, והדילוג חוזר אליכם.",
                                    "Stuck on a number? Skip it. Up to 3 skipped numbers can be open at a time. Find one of them and it counts, fills the gap in the wall, and the skip comes back."))
                    InfoBox(title: t("חברים", "Friends"),
                            text: t("מוסיפים חבר עם קוד, בלשונית הטבלה. כשאתם קוראים רכב עם מספר שחסר לחבר, אפשר לשלוח לו אותו. החבר מאשר ומקבל את המספר, ואתם מקבלים את הנקודות. כל רכב אפשר לשלוח לחבר אחד. גם רכב שכבר נספר אצלכם, אבל בלי נקודות נוספות.",
                                    "Add a friend with a code, in the Leaderboard tab. When you read a car with a number a friend needs, you can send it. They accept and get the number, and you get the points. Each car can go to one friend. A car that already counted for you can go too, but earns no more points."))
                    InfoBox(title: t("לוחיות נדירות", "Rare plates"),
                            text: t("לוחית עם דפוס מיוחד שווה בונוס, גם אם היא לא המספר שאתם מחפשים. הטבלה המלאה בלשונית אוסף.",
                                    "A plate with a special pattern earns a bonus, even if it isn't the number you're after. The full table is in the Collection tab."))
                    InfoBox(title: t("רכבים נדירים", "Rare cars"),
                            text: t("דגם שיש ממנו 500 או פחות בישראל נכנס לאוסף ושווה 50 נקודות בפעם הראשונה. 50 או פחות: 200 נקודות. הכמויות נספרות במאגר כל לילה.",
                                    "A model with 500 cars or fewer in Israel joins your collection and is worth 50 points the first time. 50 or fewer: 200 points. The numbers are counted in the registry every night."))
                    InfoBox(title: t("המרוץ השבועי", "Weekly race"),
                            text: t("כל שבוע מתחיל מאפס. מציאה אחת ביום שומרת על הרצף.",
                                    "Each week starts from zero. One find a day keeps your streak going."))
                }
                .padding(16)
            }
        }
        .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        .preferredColorScheme(appearanceScheme(appearance))
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: GameStore
    @EnvironmentObject private var drive: DriveMonitor
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @AppStorage("lang") private var lang = "he"
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("nickname") private var nickname = ""
    @AppStorage("introSeen") private var introSeen = false
    @AppStorage("welcomeDone") private var welcomeDone = false
    @State private var draft = ""
    @State private var confirmReset = false
    @State private var gearOpen = false
    @State private var aboutOpen = false
    @State private var showRules = false
    @State private var showFeedback = false
    @ObservedObject private var online = Online.shared
    @ObservedObject private var cloud = CloudSave.shared
    @State private var confirmSignOut = false
    @State private var deletingAccount = false
    @State private var testTarget = ""  // TEMP (testing)
    /// Hidden developer mode: open About and tap its text 7 times to show or hide the testing tools.
    @AppStorage("devMode") private var devMode = false
    @State private var aboutTaps = 0
    @AppStorage(SampleStore.labelKey) private var sampleLabel = "off"  // TEMP (testing)
    @State private var sampleZip: URL?  // TEMP (testing)
    @State private var sampleCounts = (real: 0, screen: 0)  // TEMP (testing)

    private func refreshSamples() {  // TEMP (testing)
        sampleCounts = (SampleStore.count("real"), SampleStore.count("screen"))
        sampleZip = nil
    }

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1"
    }

    var body: some View {
        let t = Wording(he: lang == "he")
        let reached = store.target == 0 ? "000" : GameStore.label(min(store.target - 1, 999))
        let shareText = t("אני משחק ב-TriPlate: מחפש לוחיות רישוי לפי הסדר מ-000 עד 999. הגעתי עד \(reached) עם \(store.points) נקודות.",
                          "I'm playing TriPlate: hunting licence plates in order from 000 to 999. I've reached \(reached) with \(store.points) points.")
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    SheetHeader(title: t("הגדרות", "Settings"))

                    displayGroup(t)

                    box {
                        HStack {
                            Text(t("המוסך שלכם", "Your garage"))
                                .font(.headline)
                                .foregroundColor(Theme.chalk)
                            Spacer()
                            Button { withAnimation(.easeInOut(duration: 0.2)) { gearOpen = true } } label: {
                                Label(t("עיצוב הרכב", "Customize"), systemImage: "paintbrush.fill")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundColor(Theme.ink)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Theme.plate)
                            }
                            .buttonStyle(.plain)
                        }
                        CarPicker()
                    }

                    group(t("כינוי", "Nickname")) {
                        HStack {
                            TextField(t("כינוי", "Nickname"), text: $draft)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .foregroundColor(Theme.chalk)
                                .padding(10)
                                .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
                            Button(t("שמירה", "Save")) {
                                let name = draft.trimmingCharacters(in: .whitespaces)
                                if !name.isEmpty { nickname = String(name.prefix(16)) }
                                draft = nickname
                            }
                            .font(.headline)
                            .foregroundColor(Theme.accent)
                            .disabled(draft.trimmingCharacters(in: .whitespaces) == nickname)
                        }
                    }

                    Button(action: {
                        introSeen = false
                        dismiss()
                    }) {
                        row(t("איך משחקים?", "How to play"), icon: "questionmark.circle")
                    }

                    rulesAndAbout(t, share: shareText)

                    if devMode {
                    group(t("בדיקה", "Testing")) {
                        DevLabSection { dismiss() }
                    }
                    // TEMP (testing): choose the next number. Remove before release.
                    group(t("בדיקה: המספר הבא", "Testing: next number")) {
                        HStack {
                            TextField("000–999", text: $testTarget)
                                .keyboardType(.numberPad)
                                .font(.system(size: 18, weight: .bold, design: .monospaced))
                                .foregroundColor(Theme.chalk)
                                .padding(10)
                                .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
                                .environment(\.layoutDirection, .leftToRight)
                            Button(t("קבעו", "Set")) {
                                if let n = Int(testTarget), (0...999).contains(n) {
                                    store.setTarget(n)
                                    testTarget = ""
                                }
                            }
                            .font(.headline)
                            .foregroundColor(Theme.accent)
                            .disabled(Int(testTarget).map { !(0...999).contains($0) } ?? true)
                        }
                        Text(t("עכשיו: \(store.targetLabel)", "Now: \(store.targetLabel)"))
                            .font(.caption)
                            .foregroundColor(Theme.muted)
                        Toggle(t("הדמיית נסיעה ברכב", "Pretend to be in a moving car"), isOn: $drive.simulate)
                            .foregroundColor(Theme.chalk)
                            .tint(Theme.plate)
                    }

                    // TEMP (testing): collect labelled pictures to train a real-vs-screen model.
                    group(t("בדיקה: איסוף דוגמאות", "Testing: collect samples")) {
                        Picker("", selection: $sampleLabel) {
                            Text(t("כבוי", "Off")).tag("off")
                            Text(t("לוחית אמיתית", "Real plate")).tag("real")
                            Text(t("מסך", "Screen")).tag("screen")
                        }
                        .pickerStyle(.segmented)
                        Text(t("כשזה דלוק, כל לוחית שנקראת נשמרת כתמונה קטנה בטלפון בלבד, עם התווית שבחרתם. זכרו להחליף תווית כשעוברים בין רחוב למסך.",
                               "While on, every plate that is read is saved as a small picture on this phone only, with the label you chose. Remember to switch the label when moving between street and screen."))
                            .font(.caption)
                            .foregroundColor(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(t("נאספו: \(sampleCounts.real) אמיתיות · \(sampleCounts.screen) מסך",
                               "Collected: \(sampleCounts.real) real · \(sampleCounts.screen) screen"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(Theme.chalk)
                        HStack {
                            if let url = sampleZip {
                                ShareLink(item: url) { Text(t("שליחה (AirDrop למק)", "Send (AirDrop to Mac)")) }
                            } else {
                                Button(t("הכנת קובץ לשליחה", "Prepare file to send")) { sampleZip = SampleStore.zip() }
                                    .disabled(sampleCounts.real + sampleCounts.screen == 0)
                            }
                            Spacer()
                            Button(t("מחיקת הדוגמאות", "Delete samples"), role: .destructive) {
                                SampleStore.deleteAll()
                                sampleZip = nil
                                refreshSamples()
                            }
                            .disabled(sampleCounts.real + sampleCounts.screen == 0)
                        }
                        .font(.headline)
                        .foregroundColor(Theme.accent)
                    }
                    .onAppear(perform: refreshSamples)
                    }

                    if !online.hidden.isEmpty {
                        Button { online.unhideAll() } label: {
                            row(t("הצגת שחקנים ולוחיות שהסתרתי", "Show hidden players and plates"), icon: "eye")
                        }
                    }
                    if online.signedIn {
                        accountSection(t)
                    } else if online.available {
                        Button {
                            welcomeDone = false
                            dismiss()
                        } label: {
                            row(t("התחברות", "Sign in"), icon: "person.crop.circle")
                        }
                    }

                    Button(action: { confirmReset = true }) {
                        row(t("מחיקת ההתקדמות", "Clear progress"), icon: "trash", tint: .red)
                    }
                }
                .padding(16)
            }
        }
        .overlay {
            if gearOpen {
                GearWindow { withAnimation(.easeInOut(duration: 0.2)) { gearOpen = false } }
                    .transition(.opacity)
            }
        }
        // While the window is open, pulling down doesn't close settings behind it.
        .interactiveDismissDisabled(gearOpen)
        .onAppear { draft = nickname }
        .confirmationDialog(t("למחוק את כל ההתקדמות, הנקודות והאוסף?", "Delete all progress, points and the collection?"),
                            isPresented: $confirmReset, titleVisibility: .visible) {
            Button(t("מחקו הכול", "Delete everything"), role: .destructive) { store.reset() }
            Button(t("ביטול", "Cancel"), role: .cancel) {}
        } message: {
            if online.signedIn {
                Text(t("גם הגיבוי בחשבון יימחק.", "The backup in your account is deleted too."))
            }
        }
        .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        .preferredColorScheme(appearanceScheme(appearance))
    }

    private func backupText(_ t: Wording) -> String {
        guard let date = cloud.lastBackup else {
            return t("ההתקדמות תישמר בחשבון כשיהיה חיבור לאינטרנט.", "Your progress will be saved to your account when you're online.")
        }
        let when = date.formatted(.dateTime.day().month(.wide).hour().minute().locale(Locale(identifier: t("he_IL", "en_GB"))))
        return t("ההתקדמות נשמרת בחשבון. בטלפון חדש מתחברים וממשיכים מאותו מקום.\nגיבוי אחרון: \(when)",
                 "Your progress is saved to your account. On a new phone, sign in and carry on from the same place.\nLast backup: \(when)")
    }

    /// The online board's account: sign out, or delete it for good.
    @ViewBuilder
    private func accountSection(_ t: Wording) -> some View {
        group(t("גיבוי בחשבון", "Account backup")) {
            Text(backupText(t))
                .font(.subheadline)
                .foregroundColor(Theme.chalk.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
            if let problem = cloud.problem {
                Text(problem)
                    .font(.caption)
                    .foregroundColor(.red)
            }
        }
        Button { confirmSignOut = true } label: {
            row(t("התנתקות מהחשבון", "Sign out"), icon: "rectangle.portrait.and.arrow.right")
        }
        .disabled(online.busy)
        .confirmationDialog(t("להתנתק מהחשבון?", "Sign out?"), isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button(t("התנתקות", "Sign out")) {
                online.signOut()
                deletingAccount = false
                // Back to the first screen, where signing in again is one tap.
                welcomeDone = false
                dismiss()
            }
            Button(t("ביטול", "Cancel"), role: .cancel) {}
        } message: {
            Text(t("השורה שלכם תישאר בטבלה ולא תתעדכן עד שתתחברו שוב. ההתקדמות נשארת בטלפון.",
                   "Your row stays on the leaderboard and won't update until you sign in again. Your progress stays on the phone."))
        }

        Button { deletingAccount.toggle() } label: {
            row(t("מחיקת החשבון", "Delete account"), icon: "person.crop.circle.badge.xmark", tint: .red)
        }
        .disabled(online.busy)
        if deletingAccount {
            group(t("למחוק את החשבון?", "Delete the account?")) {
                Text(t("השורה שלכם בטבלה, הגיבוי והחשבון יימחקו לצמיתות. ההתקדמות נשארת בטלפון. כדי למחוק, אשרו עם אפל.",
                       "Your leaderboard row, your backup and the account are deleted for good. Your progress stays on the phone. To delete, confirm with Apple."))
                    .font(.subheadline)
                    .foregroundColor(Theme.chalk)
                    .fixedSize(horizontal: false, vertical: true)
                SignInWithAppleButton(.continue) { online.prepare($0) } onCompletion: { result in
                    online.deleteAccount(result) { deletingAccount = false }
                }
                .modifier(AppleButtonLook())
                .frame(height: 46)
                .disabled(online.busy)
                Button(t("ביטול", "Cancel")) { deletingAccount = false }
                    .font(.headline)
                    .foregroundColor(Theme.muted)
            }
        }
        if let problem = online.problem {
            Text(problem)
                .font(.caption)
                .foregroundColor(.red)
        }
    }

    @ViewBuilder
    private func rulesAndAbout(_ t: Wording, share: String) -> some View {
        Button { showRules = true } label: {
            row(t("חוקים", "Rules"), icon: "list.number")
        }
        .sheet(isPresented: $showRules) { RulesView() }

        ShareLink(item: share) {
            row(t("שיתוף", "Share"), icon: "square.and.arrow.up")
        }

        Button { withAnimation(.easeInOut(duration: 0.2)) { aboutOpen.toggle() } } label: {
            row(t("אודות", "About"), icon: "info.circle", chevron: aboutOpen ? "chevron.up" : "chevron.down")
        }
        if aboutOpen {
        box {
            Text(t("TriPlate \(version)\nמשחק ציד לוחיות רישוי מ-000 עד 999.\n\nהתמונות נקראות על הטלפון. בלוחיות נדירות נשמרת על הטלפון תמונה קטנה של הלוחית. מספר הלוחית המלא נשלח למאגר הרכב הפתוח של משרד התחבורה (data.gov.il) כדי לקבל יצרן, דגם, שנה וצבע. הוא נשמר רק בלוחיות נדירות, באוסף שלכם. המאגר לא כולל פרטי בעלים.\n\nאם הפעלתם את המפה, המקום של כל מציאה נשמר בטלפון הזה בלבד. מיקום מקורב נשלח לאפל כדי לקבל את שם העיר.\n\nאם התחברתם, ההתקדמות והאוסף שלכם נשמרים גם בחשבון, כגיבוי פרטי. הכינוי, הרכב מהמוסך, המספר, המספרים שדילגתם עליהם, המדליות, הנקודות וכמות המציאות, ההישגים והלוחיות הנדירות גלויים לכולם. הלוחיות הנדירות שלכם, עם תמונה קטנה ופרטי הרכב, מוצגות לשחקנים מחוברים, בלי מיקום ובלי תאריך. חבר ששלחתם לו מספר רואה גם את היצרן, הדגם, השנה והצבע של הרכב. משוב ששלחתם, עם התמונה אם צירפתם, נשמר עם הכינוי ופרטי הטלפון, ורק המפתח רואה אותו.",
                   "TriPlate \(version)\nA licence plate hunt from 000 to 999.\n\nPictures are read on the phone. For rare plates, a small photo of the plate is kept on the phone. The full plate number is sent to the Transport Ministry's open vehicle registry (data.gov.il) to get the make, model, year and colour. It is kept only for rare plates, in your collection. The registry has no owner details.\n\nIf you turned the map on, the place of each find is kept on this phone only. An approximate location is sent to Apple to get the town's name.\n\nIf you signed in, your progress and collection are also saved to your account as a private backup. Your nickname, garage car, number, skipped numbers, medals, points and counts of finds, badges and rare plates are visible to everyone. When you send a friend a number, they also see the car's make, model, year and colour. Your rare plates, with a small photo and the car's details, are shown to signed-in players, with no location or date. Feedback you send, with an image if you attach one, is kept with your nickname and phone details, and only the developer sees it."))
                .font(.subheadline)
                .foregroundColor(Theme.chalk.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            // The testing tools exist only in TriPlate Dev: the real app writes to the real board.
            #if DEBUG
            aboutTaps += 1
            if aboutTaps >= 7 {
                aboutTaps = 0
                devMode.toggle()
                if !devMode {
                    // Leaving developer mode: nothing keeps collecting or pretending.
                    sampleLabel = "off"
                    drive.simulate = false
                }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
            #endif
        }
        }

        Button { showFeedback = true } label: {
            row(t("משוב", "Feedback"), icon: "bubble.left.and.bubble.right")
        }
        .sheet(isPresented: $showFeedback) { FeedbackView() }
    }

    /// Language, and light or dark. Until one of the two is tapped, the app follows the phone.
    private func displayGroup(_ t: Wording) -> some View {
        let dark = appearance == "system" ? scheme == .dark : appearance == "dark"
        return HStack(spacing: 8) {
            Text(t("שפה", "Language"))
                .font(.subheadline.weight(.semibold))
                .foregroundColor(Theme.chalk)
            Picker(t("שפה", "Language"), selection: $lang) {
                Text("עברית").tag("he")
                Text("English").tag("en")
            }
            .pickerStyle(.segmented)
            .frame(width: 140)
            Spacer(minLength: 8)
            skyButton("☀️", on: !dark, name: t("מצב בהיר", "Light mode")) { appearance = "light" }
            skyButton("🌙", on: dark, name: t("מצב כהה", "Dark mode")) { appearance = "dark" }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }

    private func skyButton(_ emoji: String, on: Bool, name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(emoji)
                .font(.system(size: 18))
                .opacity(on ? 1 : 0.45)
                .frame(width: 40, height: 34)
                .background(on ? Theme.plate.opacity(0.2) : Theme.asphalt)
                .overlay(Rectangle().stroke(on ? Theme.plate : Theme.line, lineWidth: on ? 2 : 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        box {
            Text(title)
                .font(.headline)
                .foregroundColor(Theme.chalk)
            content()
        }
    }

    private func box<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }

    private func row(_ title: String, icon: String, tint: Color? = nil, chevron: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 26)
            Text(title)
                .font(.headline)
            Spacer()
            if let chevron {
                Image(systemName: chevron)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Theme.muted)
            }
        }
        .foregroundColor(tint ?? Theme.chalk)
        .padding(14)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }
}
