import SwiftUI

extension Badges {
    /// A short explanation for each badge, by its id.
    static let texts: [String: (he: String, en: String)] = [
        "finds": ("כל מספר שמצאתם בעצמכם נספר. מספרים שקיבלתם מחברים לא נכללים.",
            "Every number you found yourself counts. Numbers from friends don't."),
        "finds1000": ("סיבוב מלא: כל המספרים מ-000 עד 999.",
            "A full lap: every number from 000 to 999."),
        "rare1": ("לוחית עם דפוס מיוחד, רכב ותיק או רכב נדיר. לא חייבים שיהיה המספר שאתם מחפשים.",
            "A plate with a special pattern, a veteran car or a rare car. It doesn't have to be the number you're after."),
        "rare5": ("כל לוחית נדירה שנכנסה לאוסף נספרת.",
            "Every rare plate in your collection counts."),
        "rare25": ("כל לוחית נדירה שנכנסה לאוסף נספרת.",
            "Every rare plate in your collection counts."),
        "gold1": ("לוחיות הזהב נדירות מאוד. הטבלה המלאה נמצאת באוסף, תחת נדירות.",
            "Gold plates are very rare. The full table is in the Collection, under Rare."),
        "plat1": ("הנדירות שבנדירות: לפעמים פחות מ-50 רכבים בכל הארץ. הטבלה נמצאת באוסף, תחת נדירות.",
            "The rarest of all: sometimes fewer than 50 cars in the whole country. The table is in the Collection, under Rare."),
        "allBronze": ("לפחות לוחית אחת מכל סוג ארד.",
            "At least one plate of every bronze kind."),
        "allSilver": ("לפחות לוחית אחת מכל סוג כסף.",
            "At least one plate of every silver kind."),
        "allGold": ("לפחות לוחית אחת מכל סוג זהב.",
            "At least one plate of every gold kind."),
        "allPlat": ("לפחות לוחית אחת מכל סוג פלטינום.",
            "At least one plate of every platinum kind."),
        "friend1": ("מוסיפים חבר עם קוד, בלשונית הטבלה. הוא צריך לאשר.",
            "Add a friend with a code, in the Leaderboard tab. They have to accept."),
        "friends5": ("נספר המספר הגבוה ביותר של חברים שהיו לכם בו זמנית.",
            "Counts the most friends you have had at one time."),
        "friends15": ("נספר המספר הגבוה ביותר של חברים שהיו לכם בו זמנית.",
            "Counts the most friends you have had at one time."),
        "shared10": ("ראיתם מספר שחסר לחבר? שלחו לו. נספר רק אחרי שהחבר אישר.",
            "Saw a number a friend needs? Send it. It counts once they accept."),
        "shared50": ("נספר כל מספר ששלחתם והחבר אישר.",
            "Every number you sent and a friend accepted counts."),
        "shared100": ("נספר כל מספר ששלחתם והחבר אישר.",
            "Every number you sent and a friend accepted counts."),
        "streak7": ("מציאה אחת לפחות בכל יום. יום בלי מציאה מאפס את הרצף.",
            "At least one find every day. A day without one starts the streak over."),
        "streak30": ("מציאה אחת לפחות בכל יום. יום בלי מציאה מאפס את הרצף.",
            "At least one find every day. A day without one starts the streak over."),
        "day5": ("המד מראה את המציאות של היום, ומתאפס בחצות.",
            "The meter shows today's finds, and starts over at midnight."),
        "day10": ("המד מראה את המציאות של היום, ומתאפס בחצות.",
            "The meter shows today's finds, and starts over at midnight."),
        "hot3": ("שלוש מציאות בתוך 60 דקות, בכל שעה ביום.",
            "Three finds within 60 minutes, at any time of day."),
        "points": ("נקודות מגיעות ממציאות, מלוחיות נדירות וממספרים ששלחתם לחברים.",
            "Points come from finds, rare plates and numbers you sent to friends."),
        "towns3": ("צריך להפעיל את המפה, באוסף. הערים נשמרות רק בטלפון שלכם.",
            "Needs the map, in the Collection. The towns stay on your phone only."),
        "towns10": ("צריך להפעיל את המפה, באוסף. הערים נשמרות רק בטלפון שלכם.",
            "Needs the map, in the Collection. The towns stay on your phone only."),
        "towns25": ("צריך להפעיל את המפה, באוסף. הערים נשמרות רק בטלפון שלכם.",
            "Needs the map, in the Collection. The towns stay on your phone only."),
        "northsouth": ("צריך להפעיל את המפה, באוסף. סדר המציאות לא משנה.",
            "Needs the map, in the Collection. The order doesn't matter."),
        "badluck": ("מצאתם מספר, ואז ראיתם שוב ושוב את אותו מספר במקום את הבא. זה קורה.",
            "You found a number, then kept seeing the same one instead of the next. It happens."),
        "night": ("מציאה אחת בין חצות ל-5 בבוקר.",
            "One find between midnight and 5 in the morning."),
        "early": ("מציאה אחת בין 5 ל-7 בבוקר.",
            "One find between 5 and 7 in the morning."),
        "brand10": ("10 מציאות על רכבים של אותו יצרן. נספר היצרן שיש לכם ממנו הכי הרבה.",
            "10 finds on cars of one make. The make you have most of is counted."),
        "world8": ("המדינה היא זו שבה הרכב יוצר, לפי המאגר.",
            "The country is where the car was made, by the registry."),
        "colors10": ("הצבע נקבע לפי מה שרשום במאגר. גם גוונים שונים נספרים.",
            "The colour is the one in the registry. Different shades count too."),
        "hard10": ("מספרים שמד הקושי שלהם מלא. בדרך כלל כאלה שמעט רכבים נושאים.",
            "Numbers with a full difficulty meter: the ones few cars carry."),
        "hundred": ("מסיימים את 000 עד 099 ומגיעים ל-100. גם דילוגים מקדמים אתכם.",
            "Finish 000 to 099 and reach 100. Skips move you forward too."),
        "classic10": ("נספר מספר שראיתם כשלוש ספרות, כמו 12-015-67. מצאתם אותו כזוג, 15? צלמו אותו שוב בשלוש ספרות, מתי שתרצו.",
            "A number seen as three digits counts, like 12-015-67. Found it as a pair, 15? Capture it again as three digits, whenever you like."),
        "classic51": ("כמו הדרך הקלאסית, ליותר מחצי מהמאה.",
            "Like The classic way, for more than half the hundred."),
        "classic100": ("מצאתם מספר כזוג, כמו 15? צלמו אותו שוב כשלוש ספרות, כמו 12-015-67, והוא ייחשב כאן. אפשר להשלים מתי שרוצים, גם אחרי שעברתם את 100.",
            "Found a number as a pair, like 15? Capture it again as three digits, like 12-015-67, and it counts here. Any time, even after you've passed 100."),
        "gaps10": ("דילגתם על מספר ומצאתם אותו אחר כך? הוא נספר כאן.",
            "Skipped a number and found it later? It counts here."),
        "new": ("רכב ששנת הייצור שלו במאגר היא השנה הנוכחית.",
            "A car whose year in the registry is this year."),
        "agent": ("מוצאים את המספר 007.",
            "Find the number 007."),
        "jackpot": ("מוצאים את המספר 777.",
            "Find the number 777.")
    ]

    static func about(_ badge: Badge) -> (he: String, en: String)? {
        if let own = texts[badge.id] { return own }
        return texts[badge.group == .points ? "points" : badge.group == .finds ? "finds" : ""]
    }

    /// What a badge counts, by the start of its id: many and one, in Hebrew and in English.
    private static let units: [(id: String, he: String, heOne: String, en: String, enOne: String)] = [
        ("finds", "מציאות", "מציאה אחת", "finds", "find"),
        ("streak", "ימים", "יום אחד", "days", "day"),
        ("day", "מציאות היום", "מציאה אחת היום", "finds today", "find today"),
        ("friends", "חברים", "חבר אחד", "friends", "friend"),
        ("rare", "נדירות", "נדירה אחת", "rare plates", "rare plate"),
        ("all", "סוגים", "סוג אחד", "kinds", "kind"),
        ("points", "נקודות", "נקודה אחת", "points", "point"),
        ("towns", "ערים", "עיר אחת", "towns", "town"),
        ("northsouth", "מציאות", "מציאה אחת", "finds", "find"),
        ("badluck", "רכבים", "רכב אחד", "cars", "car"),
        ("brand", "רכבים", "רכב אחד", "cars", "car"),
        ("world", "מדינות", "מדינה אחת", "countries", "country"),
        ("colors", "צבעים", "צבע אחד", "colours", "colour")
    ]

    /// "3 more days".
    static func left(_ badge: Badge, _ t: Wording) -> String {
        let missing = max(badge.goal - badge.now, 0)
        let unit = units.first { badge.id.hasPrefix($0.id) } ?? ("", "מספרים", "מספר אחד", "numbers", "number")
        return missing == 1 ? t("עוד \(unit.heOne)", "1 more \(unit.enOne)")
                            : t("עוד \(missing.formatted()) \(unit.he)", "\(missing.formatted()) more \(unit.en)")
    }

    /// The three closest to done, of those already begun.
    static func nearest(_ badges: [Badge]) -> [Badge] {
        func part(_ badge: Badge) -> Double { Double(badge.now) / Double(badge.goal) }
        let begun = badges.filter { !$0.earned && $0.goal > 1 && $0.now > 0 }
        return Array(begun.sorted { part($0) != part($1) ? part($0) > part($1) : $0.goal < $1.goal }.prefix(3))
    }
}

/// How far along a badge is: boxes for a small goal, one bar for a big one.
struct BadgeMeter: View {
    let now: Int
    let goal: Int
    var height: CGFloat = 7

    var body: some View {
        Group {
            if goal <= 10 {
                HStack(spacing: 2) {
                    ForEach(0..<goal, id: \.self) { i in
                        Rectangle().fill(i < now ? Theme.go : Theme.line)
                    }
                }
            } else {
                GeometryReader { geo in
                    let share = CGFloat(min(now, goal)) / CGFloat(goal)
                    HStack(spacing: 0) {
                        Rectangle().fill(Theme.go).frame(width: now > 0 ? max(geo.size.width * share, 3) : 0)
                        Rectangle().fill(Theme.line)
                    }
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// A tapped badge: what it is, how to get it and how far along it is.
struct BadgeDetail: View {
    let badge: Badge
    let close: () -> Void
    /// Opens the car's window, where the accessory is.
    let customize: () -> Void
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        let about = Badges.about(badge)
        return VStack(spacing: 14) {
            Image(systemName: badge.icon)
                .font(.system(size: 30, weight: .bold))
                .foregroundColor(badge.earned ? Theme.ink : Theme.muted)
                .frame(width: 68, height: 68)
                .background(badge.earned ? Theme.plate : Theme.asphalt)
                .overlay(Rectangle().stroke(badge.earned ? Theme.ink : Theme.line, lineWidth: 2))
            Text(t(badge.he, badge.en))
                .font(.title2.weight(.heavy))
                .foregroundColor(Theme.chalk)
            VStack(spacing: 6) {
                Text(t(badge.heHow, badge.enHow))
                    .font(.headline)
                    .foregroundColor(Theme.chalk)
                if let about {
                    Text(t(about.he, about.en))
                        .font(.subheadline)
                        .foregroundColor(Theme.muted)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            if badge.earned {
                Label(t("הושג", "Earned"), systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .foregroundColor(Theme.go)
            } else if badge.goal > 1 {
                VStack(spacing: 6) {
                    BadgeMeter(now: badge.now, goal: badge.goal, height: 10)
                    HStack {
                        Text("\(badge.now.formatted())/\(badge.goal.formatted())")
                            .monospacedDigit()
                            .environment(\.layoutDirection, .leftToRight)
                        Spacer()
                        Text(Badges.left(badge, t))
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(Theme.chalk)
                }
            }
            if badge.id == "classic100", !badge.earned, let missing = missing(t) {
                Text(missing)
                    .font(.footnote)
                    .foregroundColor(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let gear = Gear.from(badge: badge.id) {
                if badge.earned {
                    Button(action: customize) {
                        HStack(spacing: 6) {
                            Image(systemName: "gift.fill")
                            Text(t(gear.he, gear.en)).underline()
                            Image(systemName: "chevron.forward").font(.caption.weight(.bold))
                        }
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(Theme.go)
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Label(t("נותן אביזר לרכב", "Gives a car accessory"), systemImage: "gift.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(Theme.accent)
                }
            }
            Button { close() } label: {
                Text(t("סגירה", "Close"))
                    .font(.headline)
                    .foregroundColor(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Theme.plate)
            }
            .buttonStyle(.plain)
        }
        .multilineTextAlignment(.center)
        .padding(20)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 2))
    }

    /// Which numbers behind the player are still to be seen as three digits, up to twelve of them.
    private func missing(_ t: Wording) -> String? {
        let all = store.classicMissing
        guard !all.isEmpty else { return nil }
        let some = "\u{2066}" + all.prefix(12).map { GameStore.label($0) }.joined(separator: ", ") + "\u{2069}"
        let more = all.count - 12
        return t("חסרים בשלוש ספרות: \(some)", "Missing as three digits: \(some)") + (more > 0 ? t(" ועוד \(more)", " and \(more) more") : "")
    }
}
