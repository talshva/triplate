import SwiftUI
import UIKit

/// The main tab: the number to find, the camera, and a short note after each read.
struct CaptureView: View {
    @EnvironmentObject private var store: GameStore
    @EnvironmentObject private var drive: DriveMonitor
    @AppStorage("lang") private var lang = "he"
    @StateObject private var cam = CameraModel()
    @State private var pinchStart: CGFloat = 1
    @State private var note: String?
    @State private var noteGood = false
    @State private var confirmSkip = false
    /// A read whose plate was not in the registry, waiting for the player to confirm it.
    @State private var pending: PlateRead?
    @State private var factIndex = Int.random(in: 0..<PlateLogic.facts.count)

    private var t: Wording { Wording(he: lang == "he") }

    var body: some View {
        ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    TopBar { LogoTitle() }

                    VStack(spacing: 8) {
                        Text(store.laps > 0 ? t("המספר הבא למציאה · סיבוב \(store.laps + 1)", "Next number to find · lap \(store.laps + 1)")
                                            : t("המספר הבא למציאה", "Next number to find"))
                            .font(.headline)
                            .foregroundColor(Theme.muted)
                        NumberPlate(text: store.targetLabel, size: 60)
                            .id(store.targetLabel)
                            .transition(.asymmetric(insertion: .scale(scale: 1.4).combined(with: .opacity),
                                                    removal: .opacity))
                        ProgressView(value: Double(min(store.target, 1000)), total: 1000)
                            .tint(Theme.go)
                    }
                    .animation(.spring(response: 0.5, dampingFraction: 0.6), value: store.targetLabel)

                    cameraBox
                    // TEMP (testing): what the reader last saw. Remove before release.
                    Text(cam.lastText.isEmpty ? t("עדיין לא נקרא טקסט", "No text read yet") : cam.lastText)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(Theme.muted)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .environment(\.layoutDirection, .leftToRight)
                    zoomRow
                    factBox

                    HStack(spacing: 10) {
                        StatBox(value: "\(store.points)", caption: t("נקודות", "Points"))
                        StatBox(value: "\(store.streak)", caption: t("ימים ברצף", "Day streak"))
                        Button(action: { if store.skips > 0 { confirmSkip = true } }) {
                            StatBox(value: "\(store.skips)", caption: store.skips > 0 ? t("דילוג: הקישו", "Skip: tap") : t("דילוגים", "Skips"))
                                .overlay(Rectangle().stroke(store.skips > 0 ? Theme.go : .clear, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                    }
                    if store.target > 0, store.skips == 0 {
                        Text(t("ראיתם את \(GameStore.label(store.target - 1)) על \(min(store.lastSeen, 3)) מתוך 3 מכוניות שונות. שלוש נותנות דילוג.",
                               "Seen \(GameStore.label(store.target - 1)) on \(min(store.lastSeen, 3)) of 3 different cars. Three earn a skip."))
                            .font(.footnote)
                            .foregroundColor(Theme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Text(t("התמונה נקראת על הטלפון ולא נשמרת. מספר הלוחית המלא נשלח רק למאגר משרד התחבורה, לקבלת פרטי הרכב. הוא נשמר רק בלוחיות נדירות, באוסף שעל הטלפון.",
                           "The picture is read on the phone and is not saved. The full plate number is sent only to the Transport Ministry registry, for the car's details. It is kept only for rare plates, in the collection on this phone."))
                        .font(.footnote)
                        .foregroundColor(Theme.muted)
                }
                .padding(16)
            }
        }
        .onAppear {
            if drive.locked { return }
            cam.start()
            if store.celebration == nil { cam.resume() }
        }
        .onDisappear { cam.stop() }
        .onChange(of: drive.locked) { locked in
            if locked { cam.stop() } else { cam.start() }
        }
        .onChange(of: cam.found) { read in
            guard let read = read else { return }
            handle(read)
        }
        .onChange(of: store.celebration) { id in
            if id == nil { cam.resume() }
        }
        .confirmationDialog(t("לדלג על \(store.targetLabel)?", "Skip \(store.targetLabel)?"),
                            isPresented: $confirmSkip, titleVisibility: .visible) {
            Button(t("דלגו", "Skip it")) { store.useSkip() }
            Button(t("ביטול", "Cancel"), role: .cancel) {}
        }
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
                count(read, info: info, verified: true)
            case .notFound:
                withAnimation { note = nil; pending = read }
            default:
                show(t("אין חיבור למאגר. נסו שוב כשיש אינטרנט.", "Can't reach the registry. Try again when you're online."), good: false)
            }
        }
    }

    /// The player answered the "not in the registry" question.
    private func answerPending(_ yes: Bool) {
        guard let read = pending else { return }
        withAnimation { pending = nil }
        if yes {
            count(read, info: nil, verified: false)
        } else {
            cam.resume()
        }
    }

    private func count(_ read: PlateRead, info: CarInfo?, verified: Bool) {
        let wanted = store.targetLabel
        let outcome = store.process(read, verified: verified)
        factIndex = (factIndex + 1) % PlateLogic.facts.count
        if let cardID = outcome.cardID {
            // The celebration takes over; the camera resumes when it closes.
            if let info = info { store.attach(info, to: cardID) }
            return
        }
        var (text, good) = message(outcome, wanted: wanted, read: read)
        if let hint = PlateLogic.hint(for: read.digits) {
            text += "\n" + (lang == "he" ? hint.he : hint.en)
        }
        show(text, good: good)
    }

    private func show(_ text: String, good: Bool) {
        withAnimation { note = text; noteGood = good }
        if good {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            withAnimation { note = nil }
            if store.celebration == nil, pending == nil { cam.resume() }
        }
    }

    private func message(_ o: ScanOutcome, wanted: String, read: PlateRead) -> (String, Bool) {
        if o.alreadyUsed {
            return (t("המכונית הזו כבר נספרה. חפשו מכונית אחרת עם \(wanted).",
                      "This car already counted. Find another car with \(wanted)."), false)
        }
        if o.skipEarned {
            return (t("\(o.lastNumber ?? "") על 3 מכוניות שונות. קיבלתם דילוג!",
                      "\(o.lastNumber ?? "") on 3 different cars. You earned a skip!"), true)
        }
        if let last = o.lastNumber {
            return (t("שוב \(last): \(min(o.lastSeen, 3)) מתוך 3 לדילוג",
                      "\(last) again: \(min(o.lastSeen, 3)) of 3 towards a skip"), false)
        }
        if let rare = o.rarity {
            return o.rarePoints > 0
                ? (t("\(rare.he) · +\(rare.points) נק׳", "\(rare.en) · +\(rare.points) pts"), true)
                : (t("\(rare.he) · כבר קיבלתם עליה נקודות", "\(rare.en) · already scored"), false)
        }
        let seen = read.countingNumbers.joined(separator: " / ")
        return store.finished ? (t("נקרא: \(seen)", "Read: \(seen)"), false)
                              : (t("\(seen) · לא \(wanted)", "\(seen) · not \(wanted)"), false)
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
                            Text(t("אני נוסע/ת, לא נהג/ת", "I'm a passenger, not the driver"))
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
                    CameraPreview(session: cam.session)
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
                    if let read = pending {
                        VStack(spacing: 10) {
                            PlateView(read: read, size: 22)
                            Text(t("המספר לא נמצא במאגר הרכבים (אין בו רכבים מלפני 1996 ומשאיות). זה המספר הנכון?",
                                   "This number isn't in the vehicle registry (it has no cars from before 1996 or trucks). Is it right?"))
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                            HStack(spacing: 10) {
                                Button(action: { answerPending(true) }) {
                                    Text(t("כן, לספור", "Yes, count it"))
                                        .font(.headline)
                                        .foregroundColor(Theme.ink)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(Theme.plate)
                                }
                                Button(action: { answerPending(false) }) {
                                    Text(t("לא, לסרוק שוב", "No, scan again"))
                                        .font(.headline)
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .overlay(Rectangle().stroke(Color.white, lineWidth: 1.5))
                                }
                            }
                        }
                        .padding(14)
                        .background(Color.black.opacity(0.8))
                        .padding(10)
                    }
                    if let note = note {
                        Text(note)
                            .font(.headline)
                            .foregroundColor(noteGood ? Theme.ink : .white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(noteGood ? Theme.go : Color.black.opacity(0.75))
                            .frame(maxHeight: .infinity, alignment: .bottom)
                            .padding(10)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(Color.black)
            .clipped()
            .gesture(
                MagnificationGesture()
                    .onChanged { scale in cam.setZoom(pinchStart * scale) }
                    .onEnded { _ in pinchStart = cam.zoom }
            )
        }
        .aspectRatio(4.0 / 3.0, contentMode: .fit)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 2))
    }

    private var factBox: some View {
        let fact = PlateLogic.facts[factIndex % PlateLogic.facts.count]
        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lightbulb.fill")
                .foregroundColor(Theme.plate)
            VStack(alignment: .leading, spacing: 3) {
                Text(t("הידעתם?", "Did you know?"))
                    .font(.caption.weight(.heavy))
                    .foregroundColor(Theme.plate)
                Text(lang == "he" ? fact.he : fact.en)
                    .font(.subheadline)
                    .foregroundColor(Theme.chalk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
        .id(factIndex)
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.3), value: factIndex)
        .onTapGesture { factIndex = (factIndex + 1) % PlateLogic.facts.count }
    }

    private var zoomRow: some View {
        HStack(spacing: 12) {
            Text(t("זום", "Zoom"))
                .font(.subheadline.weight(.semibold))
                .foregroundColor(Theme.chalk)
            Slider(value: Binding(get: { cam.zoom },
                                  set: { value in cam.setZoom(value); pinchStart = value }),
                   in: 1...max(cam.maxZoom, 2))
                .tint(Theme.plate)
                .environment(\.layoutDirection, .leftToRight)
        }
    }
}
