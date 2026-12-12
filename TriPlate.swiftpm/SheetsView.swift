import SwiftUI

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
                    InfoBox(title: t("מציאה: 5 עד 245 נקודות", "A find: 5 to 245 points"),
                            text: t("מספר שמופיע על פחות רכבים שווה יותר. 601 נמצא על 76,391 רכבים ושווה 5 נקודות, 056 רק על 1,948 ושווה 245. מספר רגיל שווה בערך 90. כל רכב מקדם אתכם פעם אחת בכל סיבוב.",
                                    "A number that's on fewer cars is worth more. 601 is on 76,391 cars and worth 5 points; 056 is on only 1,948 and worth 245. A typical number is worth about 90. Each car can move you forward once per lap."))
                    InfoBox(title: t("סיבוב שלם: \(GameStore.lapBonus.formatted()) נקודות", "Full lap: \(GameStore.lapBonus.formatted()) points"),
                            text: t("מצאתם את 999? זה סיבוב שלם: מקבלים בונוס ענק, והמסע מתחיל שוב מ-000. סיבוב הוא אלף מציאות של עבודה, ולכן הוא שווה יותר מכל לוחית נדירה.",
                                    "Found 999? That's a full lap: a huge bonus, and the hunt starts again from 000. A lap is a thousand finds of hard work, so it is worth more than any rare plate."))
                    InfoBox(title: t("דילוג", "Skip"),
                            text: t("ראיתם את המספר האחרון שמצאתם על 3 מכוניות שונות? קיבלתם דילוג. אפשר להשתמש בו מיד או לשמור אותו. מחזיקים דילוג אחד בכל פעם.",
                                    "Seen the last number you found on 3 different cars? You earn a skip. Use it now or keep it. You hold one skip at a time."))
                    InfoBox(title: t("לוחיות נדירות", "Rare plates"),
                            text: t("לוחית עם דפוס מיוחד שווה נקודות בונוס, גם אם היא לא המספר שאתם מחפשים. כל רכב מקבל רק את ההתאמה הטובה ביותר, פעם אחת.",
                                    "A plate with a special pattern earns bonus points, even when it isn't the number you're after. Each car scores only its best match, once."))
                    RareTable()
                    InfoBox(title: t("המרוץ השבועי", "Weekly race"),
                            text: t("המציאות והנקודות מתאפסות בכל שבוע לטבלה השבועית. ימים ברצף נספרים כשיש לפחות מציאה אחת ביום.",
                                    "Finds and points start fresh each week for the weekly table. A day counts toward your streak when you make at least one find."))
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

                    group(t("הרכב במסך הפתיחה", "Car on the opening screen")) {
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
                        row(t("עזרה: הצגת ההדרכה מחדש", "Help: show the walkthrough again"), icon: "questionmark.circle")
                    }

                    group(t("אודות", "About")) {
                        Text(t("TriPlate \(version)\nמשחק ציד לוחיות רישוי מ-000 עד 999.\n\nהתמונות נקראות על הטלפון ולא נשמרות ולא נשלחות. מספר הלוחית המלא נשלח רק למאגר הרכב הפתוח של משרד התחבורה (data.gov.il) כדי לקבל יצרן, דגם, שנה וצבע. הוא נשמר רק בלוחיות נדירות, באוסף שעל הטלפון, ולא נשלח לשום מקום אחר. המאגר לא כולל פרטי בעלים.",
                               "TriPlate \(version)\nA licence plate hunt from 000 to 999.\n\nPictures are read on the phone and are never saved or sent. The full plate number is sent only to the Transport Ministry's open vehicle registry (data.gov.il) to get the make, model, year and colour. It is kept only for rare plates, in the collection on this phone, and is sent nowhere else. The registry has no owner details."))
                            .font(.subheadline)
                            .foregroundColor(Theme.chalk.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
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
