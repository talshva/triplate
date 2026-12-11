import SwiftUI

enum Theme {
    static let asphalt = Color(red: 0.13, green: 0.14, blue: 0.17)
    static let panel = Color(red: 0.19, green: 0.21, blue: 0.25)
    static let line = Color(red: 0.33, green: 0.36, blue: 0.42)
    static let plate = Color(red: 0.98, green: 0.79, blue: 0.02)
    static let signBlue = Color(red: 0.11, green: 0.30, blue: 0.64)
    static let go = Color(red: 0.25, green: 0.78, blue: 0.47)
    static let ink = Color(red: 0.07, green: 0.07, blue: 0.08)
    static let chalk = Color(red: 0.95, green: 0.94, blue: 0.90)
    static let muted = Color(red: 0.68, green: 0.70, blue: 0.75)
}

struct ContentView: View {
    @StateObject private var cam = CameraModel()
    @AppStorage("lang") private var lang = "he"
    @State private var car: CarState = .idle
    @State private var history: [PlateRead] = []
    @State private var pinchStart: CGFloat = 1

    private var he: Bool { lang == "he" }
    private func t(_ hebrew: String, _ english: String) -> String { he ? hebrew : english }

    var body: some View {
        ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    cameraBox
                    zoomRow
                    if let read = cam.found {
                        resultCard(read)
                    } else {
                        statusLine
                    }
                    historyList
                    Text(t("התמונה נקראת על הטלפון ולא נשמרת. רק מספר הרכב נשלח למאגר משרד התחבורה כדי לקבל את פרטי הרכב.",
                           "The picture is read on the phone and is not saved. Only the plate number is sent to the Transport Ministry registry to get the car's details."))
                        .font(.footnote)
                        .foregroundColor(Theme.muted)
                }
                .padding(16)
            }
        }
        .environment(\.layoutDirection, he ? .rightToLeft : .leftToRight)
        .preferredColorScheme(.dark)
        .onAppear { cam.start() }
        .onChange(of: cam.found) { read in
            guard let read = read else { return }
            history.insert(read, at: 0)
            car = .loading
            Task {
                let state = await Registry.lookup(read.digits)
                if cam.found?.id == read.id { car = state }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("TriPlate")
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .foregroundColor(Theme.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(Theme.plate)
                .overlay(Rectangle().stroke(Theme.ink, lineWidth: 2).padding(2))
                .environment(\.layoutDirection, .leftToRight)
            Text(t("בדיקת קורא לוחיות", "Plate reader test"))
                .font(.subheadline)
                .foregroundColor(Theme.muted)
            Spacer()
            Button(he ? "EN" : "עב") { lang = he ? "en" : "he" }
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(Theme.chalk)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .overlay(Rectangle().stroke(Theme.line, lineWidth: 1.5))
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

    private var statusLine: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(t("כוונו את הלוחית לתוך המסגרת הצהובה.", "Aim the plate inside the yellow frame."))
                .font(.headline)
                .foregroundColor(Theme.chalk)
            Text(t("נקראו \(cam.framesRead) תמונות", "\(cam.framesRead) frames read")
                 + (cam.lastText.isEmpty ? "" : "  ·  " + cam.lastText))
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(Theme.muted)
                .environment(\.layoutDirection, .leftToRight)
        }
    }

    private func resultCard(_ read: PlateRead) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            PlateView(read: read, size: 40)
                .frame(maxWidth: .infinity)
            HStack(spacing: 8) {
                Text(t("נספר במשחק:", "Counts in the game:"))
                    .foregroundColor(Theme.muted)
                ForEach(Array(read.countingNumbers.enumerated()), id: \.offset) { _, number in
                    Text(number)
                        .font(.system(size: 20, weight: .heavy, design: .monospaced))
                        .foregroundColor(Theme.ink)
                        .padding(.horizontal, 8)
                        .background(Theme.go)
                }
            }
            if let rare = read.rarity {
                Text(t("נדיר: \(rare.he) · \(rare.points) נק׳", "Rare: \(rare.en) · \(rare.points) pts"))
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(Theme.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.plate)
            }
            carRows
            Button(action: {
                car = .idle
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
        .overlay(Rectangle().stroke(Theme.go, lineWidth: 2))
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

    @ViewBuilder
    private var historyList: some View {
        if !history.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(t("נקראו בבדיקה הזו", "Read in this session"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(Theme.muted)
                ForEach(history.prefix(12)) { read in
                    HStack {
                        PlateView(read: read, size: 18)
                        Spacer()
                        Text(read.countingNumbers.joined(separator: " · "))
                            .font(.system(size: 16, weight: .bold, design: .monospaced))
                            .foregroundColor(Theme.go)
                    }
                }
            }
        }
    }
}

/// An Israeli plate: blue band, yellow field, black digits. The groups that count for the game are boxed.
struct PlateView: View {
    let read: PlateRead
    let size: CGFloat

    var body: some View {
        let band = size * 0.62
        return HStack(spacing: size * 0.08) {
            ForEach(Array(read.groups.enumerated()), id: \.offset) { index, group in
                if index > 0 {
                    Text("-")
                        .font(.system(size: size * 0.8, weight: .heavy, design: .rounded))
                        .foregroundColor(Theme.ink)
                }
                Text(group)
                    .font(.system(size: size, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(Theme.ink)
                    .padding(.horizontal, size * 0.08)
                    .overlay(
                        Rectangle()
                            .stroke(Theme.ink, lineWidth: max(1.5, size * 0.06))
                            .opacity(read.countingFlags[index] ? 1 : 0)
                    )
            }
        }
        .padding(.leading, band + size * 0.3)
        .padding(.trailing, size * 0.3)
        .padding(.vertical, size * 0.14)
        .background(Theme.plate)
        .overlay(alignment: .leading) {
            ZStack {
                Theme.signBlue
                Text("IL")
                    .font(.system(size: size * 0.3, weight: .bold))
                    .foregroundColor(.white)
            }
            .frame(width: band)
        }
        .overlay(Rectangle().stroke(Theme.ink, lineWidth: max(1.5, size * 0.07)))
        .fixedSize()
        .environment(\.layoutDirection, .leftToRight)
    }
}
