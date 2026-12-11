import SwiftUI

struct ScanView: View {
    @EnvironmentObject private var store: GameStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lang") private var lang = "he"
    @StateObject private var cam = CameraModel()
    @State private var car: CarState = .idle
    @State private var outcome: ScanOutcome?
    @State private var pinchStart: CGFloat = 1

    private var t: Wording { Wording(he: lang == "he") }

    var body: some View {
        ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text(store.finished ? t("סריקה חופשית", "Free scan") : t("מחפשים את", "Looking for"))
                            .font(.headline)
                            .foregroundColor(Theme.muted)
                        if !store.finished {
                            NumberPlate(text: store.targetLabel, size: 26)
                        }
                        Spacer()
                        Button(action: { dismiss() }) {
                            Text(t("סגירה", "Close"))
                                .font(.headline)
                                .foregroundColor(Theme.chalk)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .overlay(Rectangle().stroke(Theme.line, lineWidth: 1.5))
                        }
                    }
                    cameraBox
                    zoomRow
                    if let read = cam.found, let outcome = outcome {
                        resultCard(read, outcome)
                    } else {
                        Text(t("כוונו את הלוחית לתוך המסגרת הצהובה.", "Aim the plate inside the yellow frame."))
                            .font(.headline)
                            .foregroundColor(Theme.chalk)
                    }
                    Text(t("התמונה נקראת על הטלפון ולא נשמרת. מספר הלוחית המלא לא נשמר. רק הוא נשלח למאגר משרד התחבורה כדי לקבל את פרטי הרכב.",
                           "The picture is read on the phone and is not saved. The full plate number is not kept. It is only sent to the Transport Ministry registry to get the car's details."))
                        .font(.footnote)
                        .foregroundColor(Theme.muted)
                }
                .padding(16)
            }
        }
        .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        .preferredColorScheme(.dark)
        .onAppear { cam.start() }
        .onDisappear { cam.stop() }
        .onChange(of: cam.found) { read in
            guard let read = read else { return }
            let result = store.process(read)
            outcome = result
            car = .loading
            Task { @MainActor in
                let state = await Registry.lookup(read.digits)
                if case .found(let info) = state, let cardID = result.cardID {
                    store.attach(info, to: cardID)
                }
                if cam.found?.id == read.id { car = state }
            }
        }
    }

    private var cameraBox: some View {
        GeometryReader { geo in
            ZStack {
                if cam.denied {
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

    private func headline(_ o: ScanOutcome) -> String {
        if let number = o.foundNumber {
            return o.finished ? t("מצאתם את \(number). סיימתם את המסע!", "You found \(number). The hunt is complete!")
                              : t("מצאתם את \(number)! היעד הבא: \(store.targetLabel)", "You found \(number)! Next target: \(store.targetLabel)")
        }
        if o.alreadyUsed {
            return t("המכונית הזו כבר נספרה לכם. חפשו מכונית אחרת.", "This car already counted for you. Find a different one.")
        }
        if o.skipEarned {
            return t("ראיתם את \(o.lastNumber ?? "") על 3 מכוניות שונות. קיבלתם דילוג!",
                     "You saw \(o.lastNumber ?? "") on 3 different cars. You earned a skip!")
        }
        if let last = o.lastNumber {
            return t("שוב \(last): \(min(o.lastSeen, 3)) מתוך 3 מכוניות שונות לדילוג.",
                     "\(last) again: \(min(o.lastSeen, 3)) of 3 different cars towards a skip.")
        }
        if store.finished {
            return t("הלוחית נקראה.", "Plate read.")
        }
        return t("זה לא \(store.targetLabel). ממשיכים לחפש.", "Not \(store.targetLabel). Keep looking.")
    }

    private func resultCard(_ read: PlateRead, _ o: ScanOutcome) -> some View {
        let good = o.foundNumber != nil || o.skipEarned
        return VStack(alignment: .leading, spacing: 14) {
            PlateView(read: read, size: 38)
                .frame(maxWidth: .infinity)
            Text(headline(o))
                .font(.title3.weight(.bold))
                .foregroundColor(good ? Theme.go : Theme.chalk)
            if o.foundNumber != nil {
                Text(t("+\(GameStore.findPoints) נק׳", "+\(GameStore.findPoints) pts"))
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(Theme.go)
            }
            if let rare = o.rarity {
                Text(o.rarePoints > 0
                     ? t("נדיר: \(rare.he) · +\(rare.points) נק׳", "Rare: \(rare.en) · +\(rare.points) pts")
                     : t("נדיר: \(rare.he) · כבר קיבלתם עליה נקודות", "Rare: \(rare.en) · already scored"))
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(Theme.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.plate)
            }
            carRows
            Button(action: {
                car = .idle
                outcome = nil
                cam.resume()
            }) {
                Text(t("סרקו עוד לוחית", "Scan another plate"))
                    .font(.headline)
                    .foregroundColor(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Theme.plate)
            }
        }
        .padding(14)
        .background(Theme.panel)
        .overlay(Rectangle().stroke(good ? Theme.go : Theme.line, lineWidth: 2))
    }

    @ViewBuilder
    private var carRows: some View {
        switch car {
        case .idle:
            EmptyView()
        case .loading:
            Text(t("בודק במאגר משרד התחבורה…", "Checking the Transport Ministry registry…"))
                .foregroundColor(Theme.muted)
        case .notFound:
            Text(t("המספר לא נמצא במאגר הרכבים הפרטיים. ייתכן שהקריאה שגויה.",
                   "This number is not in the private vehicle registry. The reading may be wrong."))
                .foregroundColor(Theme.plate)
        case .failed:
            Text(t("לא הצלחנו להגיע למאגר. בדקו את החיבור לאינטרנט.",
                   "Could not reach the registry. Check the internet connection."))
                .foregroundColor(Theme.muted)
        case .found(let info):
            VStack(alignment: .leading, spacing: 4) {
                infoRow(t("יצרן", "Make"), info.make)
                infoRow(t("דגם", "Model"), info.model)
                infoRow(t("שנה", "Year"), info.year.map { String($0) } ?? "")
                infoRow(t("צבע", "Colour"), info.color)
            }
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundColor(Theme.muted)
            Spacer()
            Text(value.isEmpty ? "—" : value)
                .fontWeight(.semibold)
                .foregroundColor(Theme.chalk)
        }
    }
}
