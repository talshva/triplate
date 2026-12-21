import SwiftUI
import UIKit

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
                .foregroundColor(Theme.plate)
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
                            text: t("מתחילים עם \(GameStore.startingSkips) דילוגים, וכל אחד מהם מדלג על המספר שאתם מחפשים. נתקעתם ואתם רואים שוב ושוב את המספר הקודם? 3 מכוניות שונות איתו מוסיפות לכם דילוג. אפשר גם לקנות דילוג בנקודות (כפתור ה-+). אפשר להשאיר עד 3 מספרים פתוחים בכל רגע; כדי לדלג שוב משלימים אחד מהם. מצאתם אחר כך מספר שדילגתם עליו? הוא נספר ומשלים את החור בקיר.",
                                    "You start with \(GameStore.startingSkips) skips; each one skips the number you're hunting. Stuck, and you keep seeing the previous number? 3 different cars with it add a skip. You can also buy a skip with points (the + button). Up to 3 skipped numbers can be open at a time; complete one to skip again. Find a skipped number later and it still counts, filling the gap in the wall."))
                    InfoBox(title: t("לוחיות נדירות", "Rare plates"),
                            text: t("לוחית עם דפוס מיוחד שווה בונוס, גם אם היא לא המספר שאתם מחפשים. הטבלה המלאה בלשונית אוסף.",
                                    "A plate with a special pattern earns a bonus, even if it isn't the number you're after. The full table is in the Collection tab."))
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
    @AppStorage("lang") private var lang = "he"
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("nickname") private var nickname = ""
    @AppStorage("introSeen") private var introSeen = false
    @State private var draft = ""
    @State private var confirmReset = false
    @State private var testTarget = ""  // TEMP (testing)
    /// Hidden developer mode: tap the About box 7 times to show or hide the testing tools.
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

                    group(t("מראה", "Appearance")) {
                        Picker("", selection: $appearance) {
                            Text(t("כמו בטלפון", "System")).tag("system")
                            Text(t("כהה", "Dark")).tag("dark")
                            Text(t("בהיר", "Light")).tag("light")
                        }
                        .pickerStyle(.segmented)
                    }

                    group(t("המוסך שלכם", "Your garage")) {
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
                            .foregroundColor(Theme.plate)
                            .disabled(draft.trimmingCharacters(in: .whitespaces) == nickname)
                        }
                    }

                    ShareLink(item: shareText) {
                        row(t("שיתוף", "Share"), icon: "square.and.arrow.up")
                    }

                    Button(action: {
                        introSeen = false
                        dismiss()
                    }) {
                        row(t("איך משחקים?", "How to play"), icon: "questionmark.circle")
                    }

                    group(t("אודות", "About")) {
                        Text(t("TriPlate \(version)\nמשחק ציד לוחיות רישוי מ-000 עד 999.\n\nהתמונות נקראות על הטלפון ולא נשמרות ולא נשלחות. מספר הלוחית המלא נשלח רק למאגר הרכב הפתוח של משרד התחבורה (data.gov.il) כדי לקבל יצרן, דגם, שנה וצבע. הוא נשמר רק בלוחיות נדירות, באוסף שעל הטלפון, ולא נשלח לשום מקום אחר. המאגר לא כולל פרטי בעלים.",
                               "TriPlate \(version)\nA licence plate hunt from 000 to 999.\n\nPictures are read on the phone and are never saved or sent. The full plate number is sent only to the Transport Ministry's open vehicle registry (data.gov.il) to get the make, model, year and colour. It is kept only for rare plates, in the collection on this phone, and is sent nowhere else. The registry has no owner details."))
                            .font(.subheadline)
                            .foregroundColor(Theme.chalk.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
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
                    }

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
                            .foregroundColor(Theme.plate)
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
                        .foregroundColor(Theme.plate)
                    }
                    .onAppear(perform: refreshSamples)
                    }

                    row(t("יציאה מהחשבון · בקרוב", "Log out · coming soon"), icon: "rectangle.portrait.and.arrow.right")
                        .opacity(0.45)

                    Button(action: { confirmReset = true }) {
                        row(t("מחיקת ההתקדמות", "Clear progress"), icon: "trash", tint: .red)
                    }
                }
                .padding(16)
            }
        }
        .onAppear { draft = nickname }
        .confirmationDialog(t("למחוק את כל ההתקדמות, הנקודות והאוסף?", "Delete all progress, points and the collection?"),
                            isPresented: $confirmReset, titleVisibility: .visible) {
            Button(t("מחקו הכול", "Delete everything"), role: .destructive) { store.reset() }
            Button(t("ביטול", "Cancel"), role: .cancel) {}
        }
        .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        .preferredColorScheme(appearanceScheme(appearance))
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .foregroundColor(Theme.chalk)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }

    private func row(_ title: String, icon: String, tint: Color? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 26)
            Text(title)
                .font(.headline)
            Spacer()
        }
        .foregroundColor(tint ?? Theme.chalk)
        .padding(14)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }
}
