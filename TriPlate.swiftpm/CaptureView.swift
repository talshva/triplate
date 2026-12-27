import Combine
import SwiftUI
import UIKit

/// The main tab: the number to find, the camera, and a short note after each read.
struct CaptureView: View {
    @EnvironmentObject private var store: GameStore
    @EnvironmentObject private var drive: DriveMonitor
    @AppStorage("lang") private var lang = "he"
    @AppStorage("devMode") private var devMode = false
    /// Test lab: a plate typed by hand, read as if the camera saw it.
    @State private var fakePlate = ""
    @StateObject private var cam = CameraModel()
    @State private var pinchStart: CGFloat = 1
    @State private var note: String?
    @State private var noteGood = false
    /// The registry's details for the car just read, shown in their own box at the top of the camera.
    @State private var carNote: CarInfo?
    @State private var flash = false
    /// The target plate is turned over, showing the open skipped numbers.
    @State private var plateFlipped = false
    /// The plate is turning over by itself after the first skip.
    @State private var backDemo = false
    /// The plate has once turned over by itself, to show that it has a back.
    @AppStorage("plateFlipShown") private var plateFlipShown = false
    @State private var noteToken = 0
    /// A car just read that friends need, offered below the camera.
    @State private var offer: NumberOffer?
    /// The same offer, while the player picks which friend gets it.
    @State private var choosing: NumberOffer?
    /// Where the player last tapped to focus, shown briefly as a square.
    @State private var focusMark: CGPoint?
    @State private var factIndex = 0
    @State private var factForward = true
    @State private var factShownAt = Date()
    private let factTick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var t: Wording { Wording(he: lang == "he") }

    /// Up to 099 the number also counts as a pair: 015 or 15.
    private var easy: Bool { store.target < 100 && !store.finished }
    /// The medal keeps clear of the small plate, which in English is on the right.
    private var medalLeft: Bool { easy && lang != "he" }

    var body: some View {
        ZStack {
            Theme.asphalt.ignoresSafeArea()
            // Everything fits on one screen: the camera takes whatever height is left.
            VStack(spacing: 10) {
                    TopBar { LogoTitle() }

                    VStack(spacing: 6) {
                        Text(plateTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(Theme.muted)
                        HStack(spacing: 9) {
                            TargetPlate(text: store.targetLabel, size: 50, skipped: store.skipped, flipped: plateFlipped)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    guard !store.skipped.isEmpty else { return }
                                    plateFlipShown = true
                                    backDemo = false
                                    flipPlate(!plateFlipped)
                                }
                                // A small medal beside the plate for each full lap (000 to 999) completed.
                                .overlay(alignment: medalLeft ? .leading : .trailing) {
                                    if store.laps > 0 {
                                        VStack(spacing: 0) {
                                            Image(systemName: "medal.fill")
                                                .font(.system(size: 28, weight: .bold))
                                                .foregroundColor(Color(red: 0.95, green: 0.72, blue: 0.15))
                                            if store.laps > 1 {
                                                Text("×\(store.laps)")
                                                    .font(.caption.weight(.heavy))
                                                    .foregroundColor(Theme.chalk)
                                            }
                                        }
                                        .offset(x: medalLeft ? -46 : 46)
                                    }
                                }
                                // Left to right, so "trailing" is always the plate's right-hand side.
                                .environment(\.layoutDirection, .leftToRight)
                            if easy {
                                // The easy start: a pair of digits counts too.
                                Text(t("או", "or"))
                                    .font(.footnote.weight(.semibold))
                                    .foregroundColor(Theme.muted)
                                NumberPlate(text: String(store.targetLabel.suffix(2)), size: 25)
                            }
                        }
                        Text(t("קיימות במאגר \(NumberStats.carsWith(store.target).formatted()) לוחיות עם המספר הזה · 1:\(NumberStats.oneIn(store.target).formatted())",
                               "\(NumberStats.carsWith(store.target).formatted()) plates have this number · 1:\(NumberStats.oneIn(store.target).formatted())"))
                            .font(.caption2)
                            .foregroundColor(Theme.muted)
                        if !store.finished {
                            HStack(spacing: 10) {
                                difficultyMeter(t)
                                // Skip window: up to 3 skipped numbers open at once; finding one frees its place.
                                Button { if store.holesFull { show(t("השלימו מספר שדילגתם עליו כדי לדלג שוב", "Complete a number you skipped to skip again"), good: false) } else { askToSkip() } } label: {
                                    Label(t("דילוג · \(store.skips)", "Skip · \(store.skips)"), systemImage: "forward.end.fill")
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .foregroundColor(store.holesFull ? Theme.muted : Theme.ink)
                                        .background(store.holesFull ? Theme.line : Theme.plate)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        ProgressView(value: Double(min(store.target, 1000)), total: 1000)
                            .tint(Theme.go)
                    }
                    .animation(.spring(response: 0.5, dampingFraction: 0.6), value: store.targetLabel)
                    .tourSpot(.number)

                    cameraBox
                    // TEMP (testing): what the reader last saw, in developer mode only.
                    if devMode {
                        Text(cam.lastText.isEmpty ? t("עדיין לא נקרא טקסט", "No text read yet") : cam.lastText)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(Theme.muted)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .environment(\.layoutDirection, .leftToRight)
                        HStack {
                            TextField(t("קריאה מדומה: 12-345-67", "Fake read: 12-345-67"), text: $fakePlate)
                                .keyboardType(.numbersAndPunctuation)
                                .font(.system(size: 15, weight: .bold, design: .monospaced))
                                .foregroundColor(Theme.chalk)
                                .padding(8)
                                .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
                            Button(t("קריאה", "Read")) {
                                // The same check as camera text, so a typed plate must look like a real one.
                                if let digits = PlateLogic.digits(from: fakePlate) {
                                    cam.inject(PlateRead(digits: digits))
                                    fakePlate = ""
                                } else {
                                    show(t("זו לא נראית כמו לוחית", "That doesn't look like a plate"), good: false)
                                }
                            }
                            .font(.headline)
                            .foregroundColor(Theme.accent)
                            .disabled(fakePlate.isEmpty)
                        }
                        .environment(\.layoutDirection, .leftToRight)
                    }
                    HStack(spacing: 8) {
                        miniStat(store.points.formatted(), "star.fill", t("נקודות", "Points"))
                        miniStat(store.streak.formatted(), "flame.fill", t("ימים ברצף", "Day streak"))
                    }
                    if let offer {
                        OfferBox(offer: offer, send: { sendNumber(offer, to: $0, $1) },
                                 choose: { choosing = offer }) { self.offer = nil }
                    } else {
                        factBox
                    }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 8)
        }
        .onAppear {
            if drive.locked { return }
            cam.start()
            if store.celebration == nil { cam.resume() }
        }
        .onDisappear {
            cam.stop()
            if cam.still != nil { cam.resume(); note = nil; carNote = nil }
            plateFlipped = false
            backDemo = false
        }
        .sheet(item: $choosing) { offer in
            OfferPicker(offer: offer) { sendNumber(offer, to: $0, $1) }
        }
        // The camera rests while a friend is being chosen.
        .onChange(of: choosing == nil) { closed in
            if closed { if !drive.locked { cam.start() } } else { cam.stop() }
        }
        .task(id: "\(offer?.read.digits ?? "") \(store.celebration == nil) \(choosing == nil)") {
            // The offer waits for the celebration to end, then for 15 seconds.
            guard offer != nil, store.celebration == nil, choosing == nil else { return }
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            if !Task.isCancelled { offer = nil }
        }
        .task(id: "\(backDemo) \(plateFlipped)") { await turnPlate() }
        // A new number to hunt, or nothing skipped any more: back to the front.
        .onChange(of: store.target) { _ in flipPlate(false) }
        .onChange(of: store.skipped.isEmpty) { empty in
            if empty { flipPlate(false) }
        }
        .onChange(of: drive.locked) { locked in
            if locked { cam.stop() } else { cam.start() }
        }
        .onReceive(NotificationCenter.default.publisher(for: CatchUp.checked)) { note in
            if let plate = note.object as? CatchUp.Checked { offerToFriends(plate.read, plate.info) }
        }
        .onChange(of: cam.found) { read in
            guard let read = read else { return }
            handle(read)
        }
        // The camera button: freezes the picture and reads it; pressed again, back to the live camera.
        .onReceive(NotificationCenter.default.publisher(for: .shutter)) { _ in shutter() }
        .onChange(of: cam.still) { still in Shutter.shared.frozen = still != nil }
        .onChange(of: cam.stillFailed) { _ in
            show(t("לא הצלחנו לקרוא לוחית בתמונה. נסו שוב, קרוב יותר.", "Couldn't read a plate in this picture. Try again, a bit closer."), good: false)
        }
        .onChange(of: store.celebration) { id in
            if id == nil { cam.resume() }
        }
    }

    /// Our own question and not a system alert: its text follows the language, and a tap outside it cancels.
    private func askToSkip() {
        Asking.shared.question = Question(
            title: t("לדלג על \(store.targetLabel)?", "Skip \(store.targetLabel)?"),
            text: t("אפשר להשאיר עד 3 מספרים פתוחים. מוצאים אחד מהם, והדילוג חוזר.",
                    "Up to 3 skipped numbers can stay open. Find one of them and the skip comes back."),
            yes: t("דלגו", "Skip it"), no: t("ממשיכים לחפש", "Keep searching")) {
            let skipped = store.targetLabel
            store.useSkip()
            show(t("דילגתם על \(skipped). עכשיו מחפשים \(store.targetLabel).",
                   "Skipped \(skipped). Now looking for \(store.targetLabel)."), good: true)
            showPlateBackOnce()
        }
    }

    private func shutter() {
        guard !drive.locked, !cam.denied, store.celebration == nil, choosing == nil else { return }
        if cam.still != nil {
            noteToken += 1
            withAnimation { note = nil; carNote = nil }
            cam.resume()
        } else {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            cam.freeze()
        }
    }

    private func flipPlate(_ over: Bool) {
        withAnimation(.easeInOut(duration: 0.6)) { plateFlipped = over }
    }

    /// After the first skip the plate turns over by itself, with a line saying what is there,
    /// so the player learns it has a back.
    private func showPlateBackOnce() {
        guard !plateFlipShown else { return }
        plateFlipShown = true
        backDemo = true
    }

    /// Runs whenever the plate turns or the first-skip demo is asked for. The back never stays up:
    /// the number being hunted is what the player needs to see.
    private func turnPlate() async {
        if backDemo && !plateFlipped {
            try? await Task.sleep(nanoseconds: 1_200_000_000)  // let the new number settle first
            guard !Task.isCancelled else { return }
            if store.skipped.isEmpty { backDemo = false } else { flipPlate(true) }
        } else if plateFlipped {
            try? await Task.sleep(nanoseconds: backDemo ? 2_000_000_000 : 5_000_000_000)
            guard !Task.isCancelled else { return }
            backDemo = false
            flipPlate(false)
        }
    }

    /// The line above the target plate, for the side that is showing.
    private var plateTitle: String {
        if !plateFlipped { return t("המספר הבא", "Next number") }
        return backDemo ? t("המספרים שדילגתם עליהם בגב הלוחית", "Skipped numbers are on the back")
                        : t("דילגתם על", "Skipped")
    }

    /// Every read is checked in the registry first. A real car is there; a misread
    /// or a made-up plate usually isn't.
    private func handle(_ read: PlateRead) {
        withAnimation { note = t("בודק במאגר…", "Checking the registry…"); noteGood = false }
        Task { @MainActor in
            let state = await Registry.lookup(read.digits)
            guard cam.found?.id == read.id else { return }
            switch state {
            case .found(let info):
                withAnimation { note = nil }
                count(read, info: info)
                CatchUp.shared.run()  // the registry answers again
            case .listed:
                // No internet, but a real car: it counts now, and its details come later.
                withAnimation { note = nil }
                count(read, info: nil)
                CatchUp.shared.run(after: 4)
            case .notFound:
                // Real vehicles are sometimes missing from the public data, so don't accuse anyone.
                show(t("הלוחית לא נמצאה במאגר הממשלתי, אז היא לא נספרת. אם זה רכב אמיתי, ייתכן שהוא עוד לא עודכן שם.",
                       "This plate isn't in the government registry, so it doesn't count. If it's a real vehicle, it may not be there yet."),
                     good: false, seconds: 4)
            default:
                store.keep(read, numbers: store.needed(from: read))
                show(t("אין חיבור, והלוחית לא ברשימה שבטלפון. שמרנו אותה, ונבדוק כשיהיה אינטרנט.",
                       "No connection, and this plate isn't on the phone's list. It's saved, and will be checked when you're online."), good: false, seconds: 3.5)
            }
        }
    }

    private func count(_ read: PlateRead, info: CarInfo?) {
        let wanted = store.targetLabel
        let outcome = store.process(read, year: info?.year, info: info)
        // A car that just counted here may help a friend too; the offer waits for the celebration to end.
        if outcome.foundNumber != nil || info == nil { offer = nil }
        if let info { offerToFriends(read, info) }
        // Rare cards keep a photo of the plate.
        if let id = outcome.cardID, store.card(id)?.rareHe != nil, let crop = cam.foundCrop {
            PlateCrops.save(crop, for: id)
        }
        if let cardID = outcome.cardID {
            Places.shared.note(cardID)
            // The celebration takes over; the camera resumes when it closes.
            if let info = info { store.attach(info, to: cardID) } else { store.wait(for: cardID) }
            return
        }
        // Without internet nobody knows yet if this is a rare or a veteran car.
        if info == nil, !outcome.alreadyUsed { store.keep(read, numbers: []) }
        var (text, good) = message(outcome, wanted: wanted, read: read)
        if let number = outcome.classic {
            // Already behind the player, and now seen as three digits.
            text = t("\(number) בשלוש ספרות! \(store.classicNumbers.count) מתוך 100 בדרך למאה הקלאסית",
                     "\(number) as three digits! \(store.classicNumbers.count) of 100 for The classic hundred")
            good = true
        }
        if let hint = PlateLogic.hint(for: read.digits) {
            text += "\n" + (lang == "he" ? hint.he : hint.en)
        }
        // A friend needs this number, but this car can't be sent: say why.
        let blocked = offer?.read.digits == read.digits ? nil : Friends.shared.whyNot(read)
        if let blocked { text += "\n" + t(blocked.he, blocked.en) }
        show(text, good: good, seconds: blocked != nil ? 5 : (info == nil ? 2.5 : 3.5), car: info)
    }

    /// Any car may be just what a friend is missing, once.
    private func offerToFriends(_ read: PlateRead, _ car: CarInfo) {
        guard store.canSend(read) else { return }
        let matches = Friends.shared.wanting(read.allNumbers)
        // An older offer stays up while other cars go by.
        guard !matches.isEmpty else { return }
        withAnimation { offer = NumberOffer(read: read, car: car, friends: matches.map(\.friend), numbers: matches.map(\.number), used: store.alreadyCounted(read),
                                            waiting: Friends.shared.alreadySent(read.allNumbers)) }
    }

    private func sendNumber(_ offer: NumberOffer, to friend: Friend, _ number: Int) {
        Friends.shared.send(number, from: offer.read, car: offer.car, to: friend)
        withAnimation { self.offer = nil }
        let label = GameStore.label(number)
        show(offer.used ? t("\(label) נשלח ל\(friend.name.afterPrefix).", "Sent \(label) to \(friend.name).")
                        : t("\(label) נשלח ל\(friend.name.afterPrefix). הנקודות יגיעו אחרי האישור.",
                            "Sent \(label) to \(friend.name). The points come once it's accepted."), good: true, seconds: 3.5)
    }

    /// Shows a note on the camera and goes straight back to scanning; the note fades by itself.
    private func show(_ text: String, good: Bool, seconds: Double = 2.5, car: CarInfo? = nil) {
        noteToken += 1
        let token = noteToken
        withAnimation { note = text; noteGood = good; carNote = car }
        if good {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        // A frozen picture stays under its answer, and goes when the note does.
        if store.celebration == nil, cam.still == nil { cam.resume() }
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
            guard token == noteToken else { return }
            withAnimation { note = nil; carNote = nil }
            if cam.still != nil, store.celebration == nil { cam.resume() }
        }
    }

    /// A small card with the registry's details: make and model, then year and colour.
    private func carBox(_ car: CarInfo) -> some View {
        let make = MakeName.display(car.make, model: car.model)
        let second = [car.year.map(String.init) ?? "", car.color].filter { !$0.isEmpty }.joined(separator: " · ")
        return HStack(spacing: 8) {
            VStack(alignment: .trailing, spacing: 2) {
                Text([make, car.model].filter { !$0.isEmpty }.joined(separator: " "))
                    .font(.subheadline.weight(.heavy))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !second.isEmpty {
                    Text(second)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(Theme.ink.opacity(0.7))
                        .lineLimit(1)
                }
                if let few = RemoteStats.rareCar(make: car.make, model: car.model) {
                    Text(lang == "he" ? few.heLine : few.enLine)
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            Image(systemName: "car.fill")
                .font(.system(size: 18, weight: .bold))
        }
        .foregroundColor(Theme.ink)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Theme.chalk)
        .overlay(Rectangle().stroke(Theme.ink, lineWidth: 2))
        .frame(maxWidth: 240, alignment: .trailing)
    }

    private func message(_ o: ScanOutcome, wanted: String, read: PlateRead) -> (String, Bool) {
        if o.alreadyUsed {
            return (t("המכונית הזו כבר נספרה. חפשו מכונית אחרת עם \(wanted).",
                      "This car already counted. Find another car with \(wanted)."), false)
        }
        if let last = o.lastNumber {
            return o.lastSeen == 2
                ? (t("ברצינות? שוב \(last)!", "Seriously? \(last) again!"), false)
                : (t("עוד \(last)... מחפשים \(wanted)", "Another \(last)... still looking for \(wanted)"), false)
        }
        if let rare = o.rarity {
            if o.rarePoints > 0 {
                return (t("\(rare.he)\n\(o.rarePoints.plus) נק׳", "\(rare.en)\n+\(o.rarePoints) pts"), true)
            }
            return rare.award(first: true) == 0
                ? (t(rare.he, rare.en), true)
                : (t("\(rare.he) · כבר קיבלתם עליה נקודות", "\(rare.en) · already scored"), false)
        }
        return store.finished ? (t("הלוחית נקראה", "Plate read"), false)
                              : (t("זה לא המספר שלכם", "Not your number"), false)
    }

    private var cameraBox: some View {
        GeometryReader { geo in
            ZStack {
                if drive.locked {
                    VStack(spacing: 12) {
                        Image(systemName: "car.fill")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundColor(Theme.plate)
                        Text(t("נראה שאתם בנסיעה. המצלמה כבויה כדי שלא תצלמו בזמן נהיגה.",
                               "Looks like you're in a moving car. The camera is off so nobody scans while driving."))
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                        Button(action: { drive.passenger = true }) {
                            Text(t("אני לא הנהג/ת", "I'm not the driver"))
                                .font(.headline)
                                .foregroundColor(Theme.ink)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(Theme.plate)
                        }
                    }
                    .padding(16)
                } else if cam.denied {
                    Text(t("אין גישה למצלמה. אפשרו אותה בהגדרות > TriPlate.",
                           "No camera access. Allow it in Settings > TriPlate."))
                        .multilineTextAlignment(.center)
                        .foregroundColor(Theme.chalk)
                        .padding()
                } else {
                    CameraPreview(session: cam.session) { point, devicePoint in
                        cam.focus(at: devicePoint)
                        withAnimation(.easeOut(duration: 0.15)) { focusMark = point }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                            if focusMark == point { withAnimation { focusMark = nil } }
                        }
                    }
                    if let still = cam.still {
                        Image(uiImage: still)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                            .allowsHitTesting(false)
                            .transition(.asymmetric(insertion: .identity, removal: .opacity))
                    }
                    if let mark = focusMark {
                        Rectangle()
                            .stroke(Theme.plate, lineWidth: 2)
                            .frame(width: 70, height: 70)
                            .position(mark)
                            .allowsHitTesting(false)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    // The guide box matches the band of the picture that is searched.
                    Rectangle()
                        .stroke(cam.found == nil ? Theme.plate : Theme.go,
                                style: StrokeStyle(lineWidth: 3, dash: cam.found == nil ? [10, 6] : []))
                        .frame(width: geo.size.width * 0.92, height: geo.size.height * 0.66)
                    Text(String(format: "%.1f×", cam.zoom))
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundColor(Theme.chalk)
                        .padding(6)
                        .background(Color.black.opacity(0.55))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(8)
                        .environment(\.layoutDirection, .leftToRight)
                    // Notes sit at the top: the zoom bar covers the bottom.
                    VStack(spacing: 6) {
                        HStack {
                            Spacer(minLength: 60)  // the zoom figure is on the left
                            if let car = carNote { carBox(car) }
                        }
                        .frame(minHeight: 34)
                        .environment(\.layoutDirection, .leftToRight)
                        if let note = note ?? (cam.still != nil ? t("קוראים את התמונה…", "Reading the picture…") : nil) {
                            Text(note)
                                .font(.headline)
                                .foregroundColor(noteGood && self.note != nil ? Theme.ink : .white)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(noteGood && self.note != nil ? Theme.go : Color.black.opacity(0.75))
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(10)
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(Color.black)
            .clipped()
            // A blink of light, as a camera does.
            .overlay { Color.white.opacity(flash ? 0.7 : 0).allowsHitTesting(false) }
            .onChange(of: cam.still != nil) { frozen in
                guard frozen else { return }
                flash = true
                withAnimation(.easeOut(duration: 0.35)) { flash = false }
            }
            .gesture(
                MagnificationGesture()
                    .onChanged { scale in cam.setZoom(pinchStart * scale) }
                    .onEnded { _ in pinchStart = cam.zoom }
            )
        }
        .frame(maxWidth: .infinity, minHeight: 200, maxHeight: .infinity)
        .overlay(alignment: .bottom) {
            if !drive.locked && !cam.denied && cam.still == nil {
                zoomRow
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.black.opacity(0.45)))
                    .padding(8)
            }
        }
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 2))
    }

    /// One line, half the screen wide, so the points have room to grow to millions.
    private func miniStat(_ value: String, _ icon: String, _ caption: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(Theme.plate)
            Text(value)
                .font(.subheadline.weight(.heavy))
                .monospacedDigit()
                .foregroundColor(Theme.chalk)
                .minimumScaleFactor(0.7)
            Text(caption)
                .font(.caption)
                .foregroundColor(Theme.muted)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .background(Theme.panel, ignoresSafeAreaEdges: [])
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }

    /// How hard the number is to find, from how many registered vehicles carry it:
    /// five steps by its place among all 1,000 numbers (rarest first).
    private func difficultyMeter(_ t: Wording) -> some View {
        let level = NumberStats.difficulty(store.target)  // 1 easiest ... 5 hardest
        let words = [("קל מאוד", "Very easy"), ("קל", "Easy"), ("בינוני", "Medium"), ("קשה", "Hard"), ("קשה מאוד", "Very hard")]
        let colors: [Color] = [Theme.go, Theme.go, Theme.plate, .orange, .red]
        return HStack(spacing: 6) {
            Text(t("קושי:", "Difficulty:"))
                .font(.caption.weight(.semibold))
                .foregroundColor(Theme.muted)
            HStack(spacing: 3) {
                ForEach(1...5, id: \.self) { i in
                    Rectangle()
                        .fill(i <= level ? colors[level - 1] : Theme.line)
                        .frame(width: 14, height: 6)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            Text(t(words[level - 1].0, words[level - 1].1))
                .font(.caption.weight(.semibold))
                .foregroundColor(colors[level - 1])
        }
    }

    /// Facts about the number being hunted, shown before the general ones.
    private var numberFacts: [(he: String, en: String)] {
        guard !store.finished else { return [] }
        let n = store.target
        let label = store.targetLabel
        var out: [(he: String, en: String)] = []
        if let brand = NumberStats.topBrand(n) {
            out.append(("רוב הרכבים עם המספר \(label) הם מתוצרת \(brand.he).",
                        "Most cars with the number \(label) are made by \(brand.en)."))
        }
        // 1 = the rarest of the 1,000 numbers.
        let rank = NumberStats.rarityRank(n)
        if rank <= 500 {
            out.append(("\(label) הוא המספר ה-\(rank) בנדירותו מתוך 1,000. בהצלחה!",
                        "\(label) is number \(rank) of 1,000 for rarity. Good luck!"))
        } else {
            out.append(("\(label) נפוץ יותר מ-\(rank - 1) מתוך 1,000 המספרים. אמור להופיע מהר.",
                        "\(label) is more common than \(rank - 1) of the 1,000 numbers. It should turn up soon."))
        }
        return out
    }

    private var factBox: some View {
        // The first fact is about the number being hunted; then the general facts in turn.
        let facts = numberFacts + PlateLogic.facts
        let fact = facts[((factIndex % facts.count) + facts.count) % facts.count]
        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lightbulb.fill")
                .foregroundColor(Theme.accent)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 14) {
                    Text(t("הידעתם?", "Did you know?"))
                        .font(.caption.weight(.heavy))
                        .foregroundColor(Theme.accent)
                    Spacer()
                    // A hint that there is more on both sides; they turn with the language.
                    Image(systemName: "chevron.backward")
                    Image(systemName: "chevron.forward")
                }
                .font(.caption2.weight(.bold))
                .foregroundColor(Theme.muted)
                Text(lang == "he" ? fact.he : fact.en)
                    .font(.footnote)
                    .foregroundColor(Theme.chalk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        // Room for the longest facts, so the camera doesn't change size when the fact does.
        .frame(minHeight: 88, alignment: .top)
        // A color background runs on under the tab bar by default; keep it inside the box.
        .background(Theme.panel, ignoresSafeAreaEdges: [])
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
        .id(factIndex)
        .transition(factForward ? .asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading))
                                : .asymmetric(insertion: .move(edge: .leading), removal: .move(edge: .trailing)))
        // A tap on the far half goes on, on the near half goes back.
        .overlay {
            HStack(spacing: 0) {
                Color.clear.contentShape(Rectangle()).onTapGesture { moveFact(-1) }
                Color.clear.contentShape(Rectangle()).onTapGesture { moveFact(1) }
            }
        }
        .clipped()
        // Like turning a page: in Hebrew the next one comes from the left.
        .simultaneousGesture(DragGesture(minimumDistance: 18).onEnded { drag in
            guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
            moveFact((drag.translation.width < 0) == (lang != "he") ? 1 : -1)
        })
        // A new fact every 10 seconds; moving by hand restarts the wait.
        .onReceive(factTick) { now in
            if now.timeIntervalSince(factShownAt) >= 10 { moveFact(1) }
        }
        // A new number to hunt starts again from its own facts.
        .onChange(of: store.target) { _ in
            factIndex = 0
            factShownAt = Date()
        }
    }

    private func moveFact(_ step: Int) {
        factForward = step > 0
        withAnimation(.easeInOut(duration: 0.25)) { factIndex += step }
        factShownAt = Date()
    }

    private var zoomRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "plus.magnifyingglass")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)
            Slider(value: Binding(get: { cam.zoom },
                                  set: { value in cam.setZoom(value); pinchStart = value }),
                   in: 1...max(cam.maxZoom, 2))
                .tint(Theme.plate)
                .environment(\.layoutDirection, .leftToRight)
            if cam.hasTorch {
                Button(action: { cam.setTorch(!cam.torchOn) }) {
                    Image(systemName: cam.torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(cam.torchOn ? Theme.ink : Theme.chalk)
                        .frame(width: 40, height: 34)
                        .background(cam.torchOn ? Theme.plate : Color.clear)
                        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1.5))
                }
                .accessibilityLabel(t("פנס", "Torch"))
            }
        }
    }
}
