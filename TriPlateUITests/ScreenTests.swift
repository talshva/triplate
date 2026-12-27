import XCTest

/// Goes through the app like a player, on the simulator, and keeps a picture of every screen.
final class ScreenTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = true
    }

    private func open(_ mode: String = "playing", lang: String = "en") {
        app = XCUIApplication()
        app.launchEnvironment = ["TRIPLATE_TEST": mode, "TRIPLATE_LANG": lang]
        app.launch()
    }

    private func shot(_ name: String) {
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

    /// Answers iOS's own questions (camera, motion, location) if they are up.
    @discardableResult
    private func answerSystem(wait: TimeInterval = 1) -> Bool {
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for name in ["Allow While Using App", "Allow", "OK"] {
            let button = system.alerts.buttons[name]
            if button.waitForExistence(timeout: name == "Allow While Using App" ? wait : 0.3) { button.tap(); return true }
        }
        return false
    }

    private func reachTheGame() {
        let capture = app.staticTexts["Next number"]
        for _ in 0..<12 where !capture.waitForExistence(timeout: 2) {
            if app.buttons["Continue"].exists { app.buttons["Continue"].tap() }
            answerSystem()
        }
        XCTAssertTrue(capture.exists, "the game didn't open")
    }

    @discardableResult
    private func press(_ name: String, _ message: String = "") -> Bool {
        let all = app.buttons.matching(identifier: name)
        guard all.firstMatch.waitForExistence(timeout: 6) else { XCTFail("no button \(name) \(message)"); return false }
        // A window over another one: the button on top is the one a finger would reach.
        let button = all.allElementsBoundByIndex.last { $0.isHittable } ?? all.firstMatch
        for _ in 0..<6 where !button.isHittable { app.swipeUp() }
        button.tap()
        return true
    }

    private func read(_ plate: String, button: String = "Read") {
        let field = app.textFields.firstMatch
        guard field.waitForExistence(timeout: 5) else { return XCTFail("no test field") }
        field.tap()
        field.typeText(plate)
        press(button)
    }

    func test1_FirstOpening() {
        open("fresh")
        shot("01 opening")
        XCTAssertTrue(app.buttons["Continue without an account"].waitForExistence(timeout: 20), "no welcome screen")
        shot("02 welcome")
        press("Continue without an account")
        let name = app.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap(); name.typeText("Tester")
        shot("03 nickname")
        // A new simulator covers the keyboard with a tip that has a Continue button of its own.
        for _ in 0..<3 where name.exists { press("Continue"); sleep(1) }
        sleep(1); shot("04 terms")
        let agree = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'agree'")).firstMatch
        XCTAssertTrue(agree.waitForExistence(timeout: 5)); agree.tap()
        sleep(1); shot("05 permissions")
        for _ in 0..<8 where !app.buttons["Next"].exists {
            if app.buttons["Continue"].exists { app.buttons["Continue"].tap() }
            answerSystem(wait: 2)
        }
        sleep(1); shot("06 guide 0")
        sleep(4)  // the easy start slides in by itself
        sleep(1); shot("06 guide 1"); press("Next")
        sleep(1); shot("06 guide 2"); press("Next")
        // The tour: the page as it is, then dark, then the arrows; a tap anywhere goes on.
        usleep(400_000); shot("08 tour, before the dark")
        XCTAssertTrue(app.buttons["Skip the tour"].waitForExistence(timeout: 5), "no tour")
        for step in 1...7 {
            let on = step < 7 ? "Next" : "Let's play"
            XCTAssertTrue(app.buttons[on].waitForExistence(timeout: 8), "step \(step) has no arrow")
            shot("08 tour \(step)")
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).tap()
            if step == 1 { usleep(200_000); shot("08 tour, the album's button") }
        }
        sleep(1)
        XCTAssertFalse(app.buttons["Skip the tour"].exists, "the tour didn't end")
        XCTAssertTrue(app.staticTexts["Next number"].waitForExistence(timeout: 5))
        shot("07 game")
    }

    func test2_EveryScreen() {
        open(); reachTheGame(); shot("10 capture")

        read("12-000-67"); sleep(2); shot("11 find card")
        app.tap(); sleep(1)
        read("28-252-32"); sleep(2); shot("12 rare card, on and off")
        app.tap(); press("Put it on"); sleep(1)  // the duck joins the car
        read("45-990-12"); sleep(1); shot("13 not the number")
        let skip = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Skip'")).firstMatch
        skip.tap(); sleep(1); shot("14 skip, asked")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap(); sleep(1)
        XCTAssertFalse(app.buttons["Skip it"].exists, "a tap outside didn't cancel")
        skip.tap()
        press("Skip it"); sleep(2); shot("14 after a skip")
        sleep(3)

        press("Collection"); sleep(1); shot("20 cards")
        for name in ["Wall", "Rare", "Badges"] { press(name); sleep(1); shot("21 \(name)") }
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Spotter'")).firstMatch.tap(); sleep(1); shot("24 badge explained")
        press("Close"); sleep(1)
        app.swipeDown(); app.swipeDown()
        press("Map"); sleep(1); shot("22 map, why")
        if app.buttons["Continue"].exists { press("Continue"); answerSystem(wait: 4) }
        sleep(2); shot("23 map")
        press("Close"); sleep(1)

        press("Leaderboard"); sleep(3); shot("30 board")
        press("Friends"); sleep(1); shot("31 friends")
        press("My profile"); sleep(1); shot("32 my profile")
        press("Customize"); sleep(1); shot("41 customize")
        press("Close"); sleep(1)
        app.swipeUp(); sleep(1); shot("33 my profile, lower")
        app.swipeDown(); app.swipeDown()

        press("Settings"); sleep(1); shot("40 settings")
        press("Light mode"); sleep(1); shot("42 light")
        press("Dark mode")
        press("Rules"); sleep(1); shot("43 rules"); press("Close"); sleep(1)
        press("About"); sleep(1); shot("44 about")
        press("Feedback"); sleep(1); shot("45 feedback"); press("Close")
    }

    /// A Ferrari: the card, the pile it lands in, and the list of rare cars.
    func test5_RareCar() {
        for (lang, next, rare, tier, pile) in [("en", "Next number", "Rare", "Bronze", "Rare car"), ("he", "המספר הבא", "נדירות", "ארד", "רכב נדיר")] {
            open("rare", lang: lang)
            for _ in 0..<12 where !app.staticTexts[next].waitForExistence(timeout: 2) {
                for name in ["Continue", "המשך"] where app.buttons[name].exists { app.buttons[name].tap() }
                answerSystem()
            }
            let field = app.textFields.firstMatch
            guard field.waitForExistence(timeout: 5) else { return XCTFail("no test field") }
            field.tap(); field.typeText("45-182-36")
            press(lang == "he" ? "קריאה" : "Read"); sleep(2); shot("60 rare car \(lang)")
            // The card leaves by itself after four seconds.
            let won = app.staticTexts[lang == "he" ? "הישג חדש: נדירה ראשונה" : "New badge: First rare"]
            XCTAssertTrue(won.waitForExistence(timeout: 12), "the duck didn't come"); sleep(2); shot("63 duck \(lang)")
            press(lang == "he" ? "לא עכשיו" : "Not now"); sleep(1)
            press(lang == "he" ? "אוסף" : "Collection"); press(rare); sleep(1)
            app.buttons.matching(NSPredicate(format: "label CONTAINS %@", tier)).firstMatch.tap(); sleep(1); shot("61 rare tier \(lang)")
            app.buttons.matching(NSPredicate(format: "label CONTAINS %@", pile)).firstMatch.tap(); sleep(1)
            app.swipeUp(); sleep(1); shot("62 rare cars list \(lang)")
        }
    }

    /// Two gifts waiting when the app opens: taking the first brings the second at once.
    func test6_Gift() {
        open("gift", lang: "he")
        let accept = app.buttons["קבלה"]
        for _ in 0..<15 where !accept.waitForExistence(timeout: 2) {
            if app.buttons["המשך"].exists { app.buttons["המשך"].tap() }
            answerSystem()
        }
        XCTAssertTrue(accept.exists, "the gift didn't open")
        sleep(1); shot("70 gift")
        accept.tap(); usleep(700_000); shot("71 the second gift, right away")
        XCTAssertTrue(accept.waitForExistence(timeout: 4), "the second gift didn't follow")
        sleep(1); accept.tap(); sleep(1); shot("72 the last gift's card")
        sleep(6)
        XCTAssertFalse(accept.exists, "a gift is still asked about")
        XCTAssertTrue(app.staticTexts["002"].firstMatch.exists, "the hunt didn't move on")
        shot("73 after the gifts")
    }

    /// Every accessory joins the car, one after the other.
    func test7_Gear() {
        open("gear", lang: "he")
        let title = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'הישג חדש'")).firstMatch
        for _ in 0..<15 where !title.waitForExistence(timeout: 1) {
            if app.buttons["המשך"].exists { app.buttons["המשך"].tap() }
            answerSystem(wait: 0.3)
        }
        XCTAssertTrue(title.exists, "no accessory came")
        // One after another: the first is put on, the rest are not.
        for i in 10..<40 where title.exists {
            shot("80 gear \(i)")
            let answer = app.buttons[i == 10 ? "להרכיב על הרכב" : "לא עכשיו"]
            if answer.waitForExistence(timeout: 4) { answer.tap() }
            usleep(600_000)
        }
        XCTAssertTrue(app.staticTexts["המספר הבא"].waitForExistence(timeout: 10))
    }

    /// Without internet a find counts at once, and the card says that the details are on their way.
    func test9_Offline() {
        open("offline", lang: "he")
        for _ in 0..<12 where !app.staticTexts["המספר הבא"].waitForExistence(timeout: 2) {
            if app.buttons["המשך"].exists { app.buttons["המשך"].tap() }
            answerSystem()
        }
        read("12-000-67", button: "קריאה"); sleep(2); shot("95 offline find")
        XCTAssertTrue(app.staticTexts["הפרטים יגיעו כשיהיה חיבור"].exists, "the find didn't count")
        sleep(5)
        read("12-001-67", button: "קריאה"); sleep(8); shot("96 offline, the next one")
        press("אוסף"); sleep(1); shot("97 offline cards")
        XCTAssertFalse(app.staticTexts["כרטיס אחד"].exists)
    }

    /// From 099 to 100: found in the middle pair, on a yellow car; then the step up and its accessory.
    func test8_Hundred() {
        open("hundred", lang: "he")
        for _ in 0..<12 where !app.staticTexts["המספר הבא"].waitForExistence(timeout: 2) {
            if app.buttons["המשך"].exists { app.buttons["המשך"].tap() }
            answerSystem()
        }
        shot("64 hunting 099")
        let field = app.textFields.firstMatch
        guard field.waitForExistence(timeout: 5) else { return XCTFail("no test field") }
        field.tap(); field.typeText("123-99-801")
        press("קריאה"); sleep(1); shot("65 found in the middle, yellow")
        let on = app.buttons["קדימה, ל-100"]
        XCTAssertTrue(on.waitForExistence(timeout: 15), "the hundred screen didn't come")
        shot("66 hundred"); sleep(2); shot("67 hundred, pair gone")
        on.tap()
        // The car was a veteran, so the duck comes first.
        press("לא עכשיו", "the duck didn't ask")
        XCTAssertTrue(app.staticTexts["הישג חדש: המאה הראשונה"].waitForExistence(timeout: 25), "no flag")
        sleep(2); shot("68 flag"); press("להרכיב על הרכב"); sleep(2); shot("69 hunting 100")
    }

    func test3_Hebrew() {
        open(lang: "he")
        for _ in 0..<12 where !app.staticTexts["המספר הבא"].waitForExistence(timeout: 2) {
            if app.buttons["המשך"].exists { app.buttons["המשך"].tap() }
            answerSystem()
        }
        shot("50 capture he")
        read("123-00-801", button: "קריאה"); sleep(6)
        for name in ["אוסף", "טבלה"] {
            press(name); sleep(2); shot("51 \(name)")
            if name == "אוסף" {
                press("הישגים"); sleep(1); shot("55 badges he")
                app.buttons.matching(NSPredicate(format: "label CONTAINS 'הדרך הקלאסית' OR label CONTAINS 'צופה'")).firstMatch.tap()
                sleep(1); shot("56 badge explained he"); press("סגירה"); sleep(1)
                app.swipeDown(); app.swipeDown()
            }
        }
        press("הפרופיל שלי"); sleep(1); shot("52 profile he")
        press("עיצוב הרכב"); sleep(1); shot("54 customize he")
        press("סגירה"); sleep(1)
        press("הגדרות"); sleep(1); shot("53 settings he")
        // The guide in Hebrew: swipes to the right go forward, first inside the panel and then the page.
        press("איך משחקים?"); sleep(1); shot("57 guide he")
        // The easy start slides in by itself after three seconds; then back and forth by hand.
        sleep(4); app.swipeLeft(); sleep(1); app.swipeRight(); sleep(1); shot("57 guide he, easy start")
        XCTAssertTrue(app.staticTexts["אפשר למצוא גם 15 במקום 015"].isHittable, "the easy start isn't on the screen")
        app.swipeRight(); sleep(1); shot("57 guide he, album")
        XCTAssertTrue(app.staticTexts["כל מציאה נכנסת לאוסף"].isHittable, "the second page isn't on the screen")
        press("הבא"); sleep(1)
        for step in 1...4 {
            XCTAssertTrue(app.buttons["הבא"].waitForExistence(timeout: 8), "step \(step) has no arrow")
            shot("58 tour he \(step)"); press("הבא")
        }
        XCTAssertTrue(app.buttons["הקודם"].waitForExistence(timeout: 8)); press("הקודם")
        XCTAssertTrue(app.staticTexts["המפה שלכם"].waitForExistence(timeout: 5), "back didn't go back")
        sleep(1); shot("58 tour he 5")
        // Many quick taps never get stuck.
        let middle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72))
        for _ in 0..<4 where !app.buttons["בואו נשחק"].exists { middle.tap() }
        sleep(1); shot("58 tour he, friends")
        press("בואו נשחק"); sleep(1)
        XCTAssertTrue(app.staticTexts["המספר הבא"].exists)
    }

    /// Random taps and swipes. The app must stay alive, whatever is pressed.
    func test4_Monkey() {
        open(); reachTheGame()
        var state: UInt64 = 2026
        func random(_ range: ClosedRange<Double>) -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return range.lowerBound + Double(state >> 40) / Double(1 << 24) * (range.upperBound - range.lowerBound)
        }
        for step in 1...350 {
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: random(0.03...0.97), dy: random(0.06...0.97)))
            switch Int(random(0...10)) {
            case 0...7: from.tap()
            case 8: from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: random(0.1...0.9), dy: random(0.15...0.9))))
            default: ["Collection", "Leaderboard", "Capture", "Close"].forEach { if app.buttons[$0].firstMatch.isHittable && random(0...1) > 0.6 { app.buttons[$0].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() } }
            }
            if app.state == .notRunning { shot("90 crashed at \(step)"); return XCTFail("the app closed at step \(step)") }
            if app.state != .runningForeground { app.activate() }
            if step % 50 == 0 { answerSystem(wait: 0.3); shot("90 monkey \(step)") }
        }
        XCTAssertNotEqual(app.state, .notRunning)
    }
}
