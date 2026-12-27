import CoreLocation
import MapKit
import SwiftUI

/// Where a find was made.
struct Place: Codable, Equatable {
    var lat: Double
    var lon: Double
    /// The town's Hebrew name, for the city badges.
    var city: String?
}

/// The player's private map. Places are kept in a file on this phone only: they are not part of the
/// saved game, so they never reach the account, the board or friends. The location is read once,
/// at the moment of a find, and never in the background.
final class Places: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = Places()

    /// By card id.
    @Published private(set) var all: [String: Place] = [:]
    @Published private(set) var status = CLAuthorizationStatus.notDetermined

    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    /// Finds waiting for the phone's answer.
    private var waiting: [UUID] = []

    static var file: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("places.json")
    }

    override private init() {
        super.init()
        status = manager.authorizationStatus
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        if let data = try? Data(contentsOf: Places.file),
           let saved = try? JSONDecoder().decode([String: Place].self, from: data) {
            all = saved
        }
    }

    /// Reads the map again after its file was put back.
    func reload() {
        waiting = []
        all = (try? Data(contentsOf: Places.file)).flatMap { try? JSONDecoder().decode([String: Place].self, from: $0) } ?? [:]
    }

    var allowed: Bool { status == .authorizedWhenInUse || status == .authorizedAlways }

    func place(of card: CarCard) -> Place? { all[card.id.uuidString] }

    /// iOS shows its question only once; after that the answer is changed in the phone's settings.
    func ask() { manager.requestWhenInUseAuthorization() }

    /// Remembers where this card was found, if the player turned the map on.
    func note(_ card: UUID) {
        guard allowed else { return }
        waiting.append(card)
        manager.requestLocation()
    }

    func deleteAll() {
        waiting = []
        all = [:]
        save()
    }

    /// Names the towns still missing, one at a time. Runs after a find and when the map opens.
    func nameTowns() {
        guard !geocoder.isGeocoding, let (id, place) = all.first(where: { $0.value.city == nil }) else { return }
        // About a kilometre is enough for the town, so Apple isn't sent the exact spot.
        let near = CLLocation(latitude: (place.lat * 100).rounded() / 100, longitude: (place.lon * 100).rounded() / 100)
        geocoder.reverseGeocodeLocation(near, preferredLocale: Locale(identifier: "he_IL")) { [weak self] found, error in
            DispatchQueue.main.async {
                guard let self, error == nil, self.all[id] != nil else { return }
                // An empty name means open country: don't ask again.
                self.all[id]?.city = found?.first?.locality ?? ""
                self.save()
                self.nameTowns()
            }
        }
    }

    private func save() {
        if all.isEmpty {
            try? FileManager.default.removeItem(at: Places.file)
        } else if let data = try? JSONEncoder().encode(all) {
            try? data.write(to: Places.file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }

    // MARK: CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        status = manager.authorizationStatus
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let here = locations.last, here.horizontalAccuracy >= 0, !waiting.isEmpty else { return }
        for id in waiting {
            all[id.uuidString] = Place(lat: here.coordinate.latitude, lon: here.coordinate.longitude)
        }
        waiting = []
        save()
        nameTowns()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // No location this time: the find still counts, it just isn't on the map.
        waiting = []
    }

    #if DEBUG
    /// Test lab: puts every card that has no place somewhere in Israel.
    func labScatter(_ cards: [CarCard]) {
        let towns = [(32.08, 34.78), (31.78, 35.21), (32.79, 34.99), (31.25, 34.79), (29.56, 34.95), (32.32, 34.86),
                     (32.70, 35.30), (31.80, 34.65), (32.92, 35.07), (31.96, 34.80), (33.21, 35.57), (31.67, 34.57)]
        for card in cards where all[card.id.uuidString] == nil {
            guard let town = towns.randomElement() else { continue }
            all[card.id.uuidString] = Place(lat: town.0 + Double.random(in: -0.008...0.008),
                                            lon: town.1 + Double.random(in: -0.008...0.008))
        }
        save()
        nameTowns()
    }
    #endif
}

// MARK: The map screen

/// The first time: why the location is needed, and then iOS asks. After that, the map.
struct PlacesScreen: View {
    @EnvironmentObject private var store: GameStore
    @ObservedObject private var places = Places.shared
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lang") private var lang = "he"
    @State private var opened: OpenedCards?

    /// The cards behind a tapped pin; several when they were found in the same spot.
    private struct OpenedCards: Identifiable {
        let id = UUID()
        let cards: [CarCard]
    }

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            if places.status == .notDetermined {
                PlacesIntro()
            } else {
                mapPage(t)
            }
        }
        .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        .onAppear { places.nameTowns() }
    }

    private func mapPage(_ t: Wording) -> some View {
        let pins = store.cards.compactMap { card in places.place(of: card).map { PlatePin(card: card, place: $0) } }
        let towns = Set(store.cards.compactMap { places.place(of: $0)?.city }.filter { !$0.isEmpty }).count
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(t("המפה שלי", "My map"))
                        .font(.system(size: 26, weight: .heavy, design: .rounded))
                        .foregroundColor(Theme.chalk)
                    Text(t("\(pins.count) מציאות · \(towns) ערים", "\(pins.count) finds · \(towns) towns"))
                        .font(.subheadline)
                        .foregroundColor(Theme.muted)
                }
                Spacer()
                Button(t("סגירה", "Close")) { dismiss() }
                    .font(.headline)
                    .foregroundColor(Theme.accent)
            }
            .padding(16)
            PlateMap(pins: pins, showsPlayer: places.allowed) { opened = OpenedCards(cards: $0) }
                .ignoresSafeArea(edges: .bottom)
                .overlay(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 0) {
                        // Down here, far from Close, so it isn't pressed by mistake.
                        if !pins.isEmpty {
                            Button {
                                Asking.shared.question = Question(
                                    place: .map, destructive: true, title: t("למחוק את כל המקומות מהמפה?", "Delete every place on the map?"),
                                    text: t("הכרטיסים והנקודות נשארים.", "Your cards and points stay."),
                                    yes: t("מחיקה", "Delete"), no: t("ביטול", "Cancel")) { places.deleteAll() }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundColor(Theme.chalk)
                                    .frame(width: 44, height: 44)
                                    .background(Theme.panel)
                                    .overlay(Rectangle().stroke(Theme.line, lineWidth: 1.5))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(t("מחיקת המפה", "Delete the map"))
                            .padding(.leading, 16)
                            .padding(.bottom, places.allowed ? 30 : 0)
                        }
                        notice(empty: pins.isEmpty, t)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
        }
        .sheet(item: $opened) { spot in
            ZStack {
                Theme.asphalt.ignoresSafeArea()
                ScrollView {
                    LazyVStack(spacing: 16) {
                        ForEach(spot.cards) { StickerCard(card: $0, large: true) }
                    }
                    .padding(30)
                }
            }
            .presentationDetents([.medium, .large])
            .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        }
        .overlay { QuestionView(place: .map) }
    }

    @ViewBuilder
    private func notice(empty: Bool, _ t: Wording) -> some View {
        if !places.allowed {
            VStack(spacing: 8) {
                Text(t("המיקום כבוי, אז מציאות חדשות לא נכנסות למפה.", "Location is off, so new finds aren't added to the map."))
                    .foregroundColor(Theme.chalk)
                    .multilineTextAlignment(.center)
                Button(t("פתיחת הגדרות הטלפון", "Open the phone's settings")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .font(.headline)
                .foregroundColor(Theme.accent)
            }
            .modifier(NoticeBox())
        } else if empty {
            Text(t("המציאה הבאה שלכם תופיע כאן.", "Your next find will show up here."))
                .foregroundColor(Theme.chalk)
                .modifier(NoticeBox())
        }
    }

    private struct NoticeBox: ViewModifier {
        func body(content: Content) -> some View {
            content
                .font(.subheadline)
                .padding(14)
                .frame(maxWidth: .infinity)
                .background(Theme.panel)
                .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
                .padding(16)
                .padding(.bottom, 14)
        }
    }
}

/// Why the map needs the location. One button, which always leads to iOS's own question.
private struct PlacesIntro: View {
    @ObservedObject private var places = Places.shared
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lang") private var lang = "he"
    @State private var asked = false

    var body: some View {
        let t = Wording(he: lang == "he")
        return VStack(spacing: 20) {
            Spacer(minLength: 0)
            picture
            Text(t("המפה שלכם", "Your map"))
                .font(.largeTitle.weight(.heavy))
                .foregroundColor(Theme.chalk)
            VStack(alignment: .leading, spacing: 18) {
                item("mappin.and.ellipse", t("כל מציאה במקום שלה", "Every find in its place"),
                     t("ברגע שמוצאים לוחית, המיקום נשמר והיא מופיעה על המפה.", "When you find a plate, the location is saved and it shows on the map."))
                item("building.2.fill", t("הישגים לפי ערים", "Town badges"),
                     t("ככל שתמצאו ביותר ערים, תפתחו יותר הישגים.", "The more towns you find plates in, the more badges you open."))
                item("lock.fill", t("רק אתם רואים", "Only you can see it"),
                     t("המפה נשמרת בטלפון הזה בלבד. כדי לדעת את שם העיר, מיקום מקורב נשלח לאפל.", "The map is kept on this phone only. To get the town's name, an approximate location is sent to Apple."))
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel)
            .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
            Spacer(minLength: 0)
            Button {
                // A second tap means iOS didn't answer: never leave the player stuck here.
                if asked { dismiss() }
                asked = true
                places.ask()
            } label: {
                Text(t("המשך", "Continue"))
                    .font(.title3.weight(.bold))
                    .foregroundColor(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Theme.plate)
            }
        }
        .padding(24)
    }

    /// A small drawn map with three finds on it.
    private var picture: some View {
        ZStack {
            Theme.go.opacity(0.22)
            Path { road in
                road.move(to: CGPoint(x: -10, y: 120))
                road.addCurve(to: CGPoint(x: 320, y: 30), control1: CGPoint(x: 110, y: 130), control2: CGPoint(x: 170, y: 10))
                road.move(to: CGPoint(x: 90, y: -10))
                road.addLine(to: CGPoint(x: 210, y: 170))
            }
            .stroke(Theme.panel, lineWidth: 14)
            NumberPlate(text: "000", size: 20).position(x: 62, y: 96)
            NumberPlate(text: "001", size: 20).position(x: 150, y: 48)
            NumberPlate(text: "002", size: 20).position(x: 236, y: 104)
        }
        .frame(width: 300, height: 150)
        .clipped()
        .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func item(_ icon: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(Theme.accent)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundColor(Theme.chalk)
        }
    }
}

// MARK: The map itself

final class PlatePin: NSObject, MKAnnotation {
    let card: CarCard
    let coordinate: CLLocationCoordinate2D

    init(card: CarCard, place: Place) {
        self.card = card
        coordinate = CLLocationCoordinate2D(latitude: place.lat, longitude: place.lon)
    }
}

/// Apple's map with a small number plate for each find. Finds close together join into one
/// yellow pin with their count; tapping it zooms in.
private struct PlateMap: UIViewRepresentable {
    let pins: [PlatePin]
    let showsPlayer: Bool
    let open: ([CarCard]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(open: open) }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.pointOfInterestFilter = .excludingAll
        map.register(MKAnnotationView.self, forAnnotationViewWithReuseIdentifier: "plate")
        map.register(MKMarkerAnnotationView.self, forAnnotationViewWithReuseIdentifier: "group")
        // All of Israel until there is something to show.
        map.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 31.5, longitude: 35.0),
                                        span: MKCoordinateSpan(latitudeDelta: 4.2, longitudeDelta: 2.0))
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.open = open
        map.showsUserLocation = showsPlayer
        let ids = Set(pins.map { $0.card.id })
        guard ids != context.coordinator.shown else { return }
        let first = context.coordinator.shown.isEmpty
        context.coordinator.shown = ids
        map.removeAnnotations(map.annotations.filter { $0 is PlatePin })
        map.addAnnotations(pins)
        if first, let area = PlateMap.area(of: pins.map(\.coordinate)) { map.setRegion(area, animated: false) }
    }

    /// A region that holds all the points with some room around, and never closer than a few streets.
    static func area(of points: [CLLocationCoordinate2D]) -> MKCoordinateRegion? {
        guard let north = points.map(\.latitude).max(), let south = points.map(\.latitude).min(),
              let east = points.map(\.longitude).max(), let west = points.map(\.longitude).min() else { return nil }
        return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: (north + south) / 2, longitude: (east + west) / 2),
                                  span: MKCoordinateSpan(latitudeDelta: max((north - south) * 1.4, 0.01),
                                                         longitudeDelta: max((east - west) * 1.4, 0.01)))
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var open: ([CarCard]) -> Void
        var shown: Set<UUID> = []
        private var images: [String: UIImage] = [:]

        init(open: @escaping ([CarCard]) -> Void) { self.open = open }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if let group = annotation as? MKClusterAnnotation {
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: "group", for: group)
                if let marker = view as? MKMarkerAnnotationView {
                    marker.markerTintColor = UIColor(Theme.plate)
                    marker.glyphTintColor = UIColor(Theme.ink)
                    marker.glyphText = "\(group.memberAnnotations.count)"
                    marker.titleVisibility = .hidden
                    marker.subtitleVisibility = .hidden
                    marker.displayPriority = .required
                }
                return view
            }
            guard let pin = annotation as? PlatePin else { return nil }
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: "plate", for: pin)
            view.image = plate(pin.card.number ?? "★")
            view.clusteringIdentifier = "plate"
            view.collisionMode = .rectangle
            view.displayPriority = .required
            view.canShowCallout = false
            view.isAccessibilityElement = true
            view.accessibilityLabel = pin.card.number ?? pin.card.rareHe
            return view
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            guard let annotation = view.annotation, !(annotation is MKUserLocation) else { return }
            mapView.deselectAnnotation(annotation, animated: false)
            if let pin = annotation as? PlatePin {
                open([pin.card])
            } else if let group = annotation as? MKClusterAnnotation {
                let pins = group.memberAnnotations.compactMap { $0 as? PlatePin }
                guard let area = PlateMap.area(of: pins.map(\.coordinate)) else { return }
                // Already this close: zooming won't part them, so show the cards.
                if mapView.region.span.latitudeDelta <= area.span.latitudeDelta * 1.6 {
                    open(pins.map(\.card).sorted { $0.date > $1.date })
                } else {
                    mapView.setRegion(area, animated: true)
                }
            }
        }

        /// A little yellow plate with the number.
        private func plate(_ text: String) -> UIImage {
            if let done = images[text] { return done }
            let size = CGSize(width: 52, height: 24)
            let image = UIGraphicsImageRenderer(size: size).image { ctx in
                let ink = UIColor(Theme.ink)
                UIColor(Theme.plate).setFill()
                ctx.fill(CGRect(origin: .zero, size: size))
                UIColor(Theme.signBlue).setFill()
                ctx.fill(CGRect(x: 0, y: 0, width: 9, height: size.height))
                let label = NSAttributedString(string: text, attributes: [
                    .font: UIFont.systemFont(ofSize: 16, weight: .heavy), .foregroundColor: ink])
                let box = label.size()
                label.draw(at: CGPoint(x: 9 + (size.width - 9 - box.width) / 2, y: (size.height - box.height) / 2))
                ink.setStroke()
                let edge = UIBezierPath(rect: CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1))
                edge.lineWidth = 2
                edge.stroke()
            }
            images[text] = image
            return image
        }
    }
}
