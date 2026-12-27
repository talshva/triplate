import SwiftUI

// Liquid Glass look: the real glass on iOS 26, a frosted material before it.

extension View {
    @ViewBuilder
    func glassBackground<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(Color.white.opacity(0.18), lineWidth: 0.8))
        }
    }

    /// Room for the floating tab bar at the bottom of each tab.
    func tabBarSpace() -> some View {
        safeAreaInset(edge: .bottom) { Color.clear.frame(height: 74) }
    }
}

/// Floating glass tab bar: Collection and Leaderboard at the sides, a big yellow camera button
/// in the middle that opens Capture.
extension Notification.Name {
    /// A side tab was tapped, even the one already open. The object is its index.
    static let tabTapped = Notification.Name("tabTapped")
}

struct GlassTabBar: View {
    @Binding var tab: Int
    /// The tour is on: a ring around the open tab.
    var ringed = false
    @ObservedObject private var friends = Friends.shared
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            HStack(spacing: 0) {
                side(1, t("אוסף", "Collection"), "square.grid.2x2")
                Spacer(minLength: 96)
                side(2, t("טבלה", "Leaderboard"), "trophy")
            }
            .padding(.horizontal, 30)
            .frame(height: 64)
            .glassBackground(in: Capsule())
            .shadow(color: .black.opacity(0.18), radius: 14, y: 6)

            // On the capture screen the button goes quiet (glass, grey camera), so nobody thinks
            // it takes the picture: the camera reads plates by itself. Elsewhere it's the yellow way back.
            let here = tab == 0
            Button { withAnimation(.easeInOut(duration: 0.2)) { tab = 0 } } label: {
                Image(systemName: "camera.fill")
                    .font(.system(size: here ? 24 : 28, weight: .bold))
                    .foregroundColor(here ? Theme.muted : Theme.ink)
                    .frame(width: here ? 64 : 76, height: here ? 64 : 76)
                    .background(Circle().fill(here ? Color.clear : Theme.plate))
                    .glassBackground(in: Circle())
                    .overlay(Circle().stroke(Color.white.opacity(here ? 0.2 : 0.55), lineWidth: here ? 1 : 3))
                    .shadow(color: here ? .clear : Theme.plate.opacity(0.45), radius: 12, y: 4)
            }
            .disabled(here)
            .overlay { if ringed && here { Circle().stroke(Theme.plate, lineWidth: 3).padding(-5) } }
            .buttonStyle(.plain)
            .offset(y: here ? -4 : -12)
            .accessibilityLabel(t("צילום", "Capture"))
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 6)
    }

    private func side(_ index: Int, _ title: String, _ icon: String) -> some View {
        let on = tab == index
        return Button { withAnimation(.easeInOut(duration: 0.2)) { tab = index }; NotificationCenter.default.post(name: .tabTapped, object: index) } label: {
            VStack(spacing: 3) {
                Image(systemName: on ? icon + ".fill" : icon)
                    .font(.system(size: 21, weight: .semibold))
                    // A friend request is waiting under the leaderboard tab.
                    .overlay(alignment: .topTrailing) {
                        if index == 2 && !friends.requests.isEmpty {
                            Circle().fill(Color.red).frame(width: 9, height: 9).offset(x: 5, y: -3)
                        }
                    }
                Text(title)
                    .font(.caption2.weight(on ? .bold : .medium))
                Circle()
                    .fill(on ? Theme.plate : .clear)
                    .frame(width: 5, height: 5)
            }
            .foregroundColor(on ? Theme.chalk : Theme.muted)
            .frame(minWidth: 70)
            .contentShape(Rectangle())
            .overlay { if ringed && on { Capsule().stroke(Theme.plate, lineWidth: 3).padding(.horizontal, -6).padding(.vertical, -4) } }
        }
        .buttonStyle(.plain)
    }
}

/// First-time intro: a sheet over the blurred app with three swipeable pages, before the tour of the tabs,
/// an illustration panel, a bold title, a line of text and page dots.
struct IntroSheet: View {
    let done: () -> Void
    @AppStorage("lang") private var lang = "he"
    @State private var page = 0
    @State private var shown: Set<Int> = []
    @ObservedObject private var friends = Friends.shared
    /// The first page's panel has two parts: how plates count, then the easy start.
    @State private var easySlide = 0
    @State private var easySeen = false
    /// How far the finger has pulled, in points; back to nothing when it lifts.
    @GestureState(resetTransaction: Transaction(animation: .easeOut(duration: 0.3))) private var pull: CGFloat = 0

    /// Inside the first page a swipe moves the panel first, and only then the page.
    private func pullsPanel(_ forward: Bool) -> Bool { page == 0 && easySlide == (forward ? 0 : 1) }

    private func swipe(_ pages: Int) -> some Gesture {
        DragGesture(minimumDistance: 10)
            .updating($pull) { drag, pull, _ in
                guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                let forward = (drag.translation.width > 0) == (lang == "he")
                let end = !pullsPanel(forward) && (forward ? page == pages - 1 : page == 0)
                pull = drag.translation.width / (end ? 4 : 1)
            }
            .onEnded { drag in
                let x = drag.translation.width
                guard abs(x) > abs(drag.translation.height), max(abs(x), abs(drag.predictedEndTranslation.width) / 2) > 50 else { return }
                let forward = (x > 0) == (lang == "he")
                if pullsPanel(forward) { slideEasy(forward ? 1 : 0) }
                else { withAnimation(.easeOut(duration: 0.3)) { page = min(max(page + (forward ? 1 : -1), 0), pages - 1) } }
            }
    }

    private func slideEasy(_ to: Int) {
        easySeen = true
        withAnimation(.easeOut(duration: 0.3)) { easySlide = to }
    }

    var body: some View {
        let t = Wording(he: lang == "he")
        let pages: [(title: String, text: String)] = [
            (t("מוצאים לוחיות לפי הסדר", "Find plates in order"),
             t("000, 001, 002… עד 999. אלה הספרות שנספרות.", "000, 001, 002… up to 999. These are the digits that count.")),
            (t("כל מציאה נכנסת לאוסף", "Every find goes in the album"),
             t("לוחיות נדירות, רכבים ותיקים ומספרים קשים שווים יותר.", "Rare plates, veteran cars and hard numbers are worth more.")),
            (t("ביחד מוצאים מהר יותר", "Faster together"),
             t("הוסיפו חברים: כשאתם רואים מספר שחסר להם, שולחים להם אותו ומקבלים את הנקודות. והם יעזרו לכם באותה דרך.",
               "Add friends: when you spot a number they need, send it and get the points. They'll help you the same way."))
        ]
        return ZStack(alignment: .bottom) {
            Color.black.opacity(0.35)
                .background(.ultraThinMaterial)
                .ignoresSafeArea()
                .onTapGesture {}
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Button(action: done) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(Theme.chalk)
                            .frame(width: 40, height: 40)
                            .glassBackground(in: Circle())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                .environment(\.layoutDirection, .leftToRight)
                .overlay {
                    Text(t("איך משחקים?", "How to play"))
                        .font(.title2.weight(.heavy))
                        .foregroundColor(Theme.chalk)
                        .opacity(page == 0 ? 1 : 0)
                        .animation(.easeInOut(duration: 0.2), value: page)
                        .accessibilityHidden(page != 0)
                }
                .padding(.bottom, 12)

                // Our own pages and not a TabView: its swipe took over the panel's.
                SlideRow(index: page, count: pages.count, pull: pullsPanel((pull > 0) == (lang == "he")) ? 0 : pull) { i in
                    VStack(alignment: .leading, spacing: 14) {
                        illustration(i, t)
                            .frame(maxWidth: .infinity)
                            .frame(height: 230)
                            .background(
                                RoundedRectangle(cornerRadius: 26, style: .continuous)
                                    .fill(Theme.plate.opacity(0.16))
                            )
                            .overlay(decor)
                            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        Text(pages[i].title)
                            .font(.system(size: 26, weight: .heavy))
                            .foregroundColor(Theme.chalk)
                        Text(pages[i].text)
                            .font(.body)
                            .foregroundColor(Theme.chalk.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
                .gesture(swipe(pages.count))
                // The finger's left and right, never mirrored.
                .environment(\.layoutDirection, .leftToRight)
                .frame(height: 400)
                .onAppear { show(page) }
                .onChange(of: page) { show($0) }

                HStack(spacing: 8) {
                    ForEach(0..<pages.count, id: \.self) { i in
                        Circle()
                            .fill(i == page ? Theme.chalk : Theme.muted.opacity(0.35))
                            .frame(width: 9, height: 9)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 4)

                Button {
                    // Whoever hurries sees the easy start first.
                    if page == 0 && !easySeen { slideEasy(1) }
                    else if page < pages.count - 1 { withAnimation(.easeOut(duration: 0.3)) { page += 1 } }
                    else { done() }
                } label: {
                    Text(page < pages.count - 1 ? t("הבא", "Next") : t("בוא נשחק", "Let's play"))
                        .font(.headline)
                        .foregroundColor(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Capsule().fill(Theme.plate))
                }
                .buttonStyle(.plain)
                .padding(.top, 16)

                // Only for players who signed in: an invite needs their code.
                if page == pages.count - 1, let code = friends.code {
                    ShareLink(item: Friends.inviteText(code, t)) {
                        Label(t("הזמנת חבר", "Invite a friend"), systemImage: "person.badge.plus")
                            .font(.headline)
                            .foregroundColor(Theme.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .padding(.top, 4)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 30)
            .frame(maxWidth: .infinity)
            .background(
                UnevenRoundedCorners(radius: 34)
                    .fill(Theme.panel)
                    .ignoresSafeArea(edges: .bottom)
            )
            .transition(.move(edge: .bottom))
        }
        .task(id: page) {
            guard page == 0, !easySeen else { return }
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if !Task.isCancelled, page == 0, !easySeen { slideEasy(1) }
        }
    }

    private func show(_ page: Int) {
        withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.15)) { _ = shown.insert(page) }
    }

    /// Soft plate-yellow shapes in the corners, like road markings.
    private var decor: some View {
        GeometryReader { g in
            ZStack {
                Rectangle().fill(Theme.plate.opacity(0.22))
                    .frame(width: 60, height: 60).rotationEffect(.degrees(45))
                    .position(x: 0, y: g.size.height)
                Rectangle().fill(Theme.plate.opacity(0.22))
                    .frame(width: 60, height: 60).rotationEffect(.degrees(45))
                    .position(x: g.size.width, y: g.size.height)
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func illustration(_ i: Int, _ t: Wording) -> some View {
        let on = shown.contains(i)
        switch i {
        case 0:
            EasyStartPanel(slide: easySlide, on: on, pull: pullsPanel((pull > 0) == (lang == "he")) ? pull : 0)
        case 1:
            ZStack {
                PlateView(read: PlateRead(digits: "1234321"), size: 26, boxes: false)
                    .scaleEffect(on ? 1 : 0.7).opacity(on ? 1 : 0)
                chip(t("פלינדרום", "Palindrome"), "sparkles").offset(x: on ? -90 : -40, y: on ? -70 : -30).opacity(on ? 1 : 0)
                chip(t("רכב ותיק", "Veteran car"), "car.side").offset(x: on ? 95 : 40, y: on ? -55 : -20).opacity(on ? 1 : 0)
                chip(t("רצף מלא", "Full straight"), "star.fill").offset(x: on ? 80 : 30, y: on ? 70 : 30).opacity(on ? 1 : 0)
                chip("+200", "plus.circle.fill").offset(x: on ? -85 : -30, y: on ? 65 : 25).opacity(on ? 1 : 0)
            }
        default:
            FriendHandoff(playing: page == i)
        }
    }

    private func chip(_ text: String, _ icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).foregroundColor(Theme.accent)
            Text(text).font(.footnote.weight(.bold)).foregroundColor(Theme.chalk)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Capsule().fill(Theme.panel))
        .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
    }
}

/// Rounded top corners only (iOS 16 has no UnevenRoundedRectangle).
struct UnevenRoundedCorners: Shape {
    let radius: CGFloat
    func path(in rect: CGRect) -> Path {
        Path(UIBezierPath(roundedRect: rect, byRoundingCorners: [.topLeft, .topRight],
                          cornerRadii: CGSize(width: radius, height: radius)).cgPath)
    }
}


/// Rare plates found, per album tier: a small row for the leaderboard and the profile.
struct RareTierCounts: View {
    let cards: [CarCard]
    /// Counts given directly (another player's row on the online board).
    var given: [RareTier: Int]? = nil
    @AppStorage("lang") private var lang = "he"

    static func counts(_ cards: [CarCard]) -> [RareTier: Int] {
        var out: [RareTier: Int] = [:]
        for card in cards {
            guard let he = card.rareHe else { continue }
            let tier = RareTier.of(PlateLogic.kinds.first { $0.he == he })
            if tier != .common && tier != .other { out[tier, default: 0] += 1 }
        }
        return out
    }

    var body: some View {
        let t = Wording(he: lang == "he")
        let counts = given ?? RareTierCounts.counts(cards)
        let tiers = [RareTier.legendary, .veryRare, .rare, .uncommon].map { ($0, $0.icon) }
        return HStack(spacing: 6) {
            ForEach(tiers, id: \.0.rawValue) { entry in
                HStack(spacing: 4) {
                    Image(systemName: entry.1)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(entry.0 == .legendary ? Theme.accent : Theme.muted)
                    // Three digits would push the number off a narrow row.
                    Text(verbatim: (counts[entry.0] ?? 0) > 99 ? "99+" : String(counts[entry.0] ?? 0))
                        .font(.caption.weight(.heavy))
                        .monospacedDigit()
                        .fixedSize()
                        .foregroundColor((counts[entry.0] ?? 0) > 0 ? Theme.chalk : Theme.muted)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(Capsule().fill(Theme.asphalt.opacity(0.6)))
                .accessibilityLabel(t("\(t(entry.0.he, entry.0.en)): \(counts[entry.0] ?? 0)", "\(entry.0.en): \(counts[entry.0] ?? 0)"))
            }
        }
    }
}

/// The guide's friends page: a number rises from your car, travels to your friend's, and only then your points pop up.
/// Plays again and again while the page is open.
private struct FriendHandoff: View {
    let playing: Bool
    @AppStorage("lang") private var lang = "he"
    @State private var up = false
    @State private var way: CGFloat = 0
    @State private var landed = false
    @State private var paid = false

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            HStack {
                friendCar("hatchback", ["duck"], t("אתם", "You"))
                    .scaleEffect(paid ? 1.06 : 1, anchor: .bottom)
                Spacer()
                friendCar("vespa", [], t("חבר", "Friend"))
                    .scaleEffect(landed ? 1.06 : 1, anchor: .bottom)
            }
            .padding(.horizontal, 14)
            .offset(y: 34)
            NumberPlate(text: "345", size: 24)
                .scaleEffect(up ? 1 : 0.2)
                .modifier(Arc(way: way))
                .opacity(up ? 1 : 0)
            HStack(spacing: 6) {
                Image(systemName: "plus.circle.fill").foregroundColor(Theme.accent)
                Text(verbatim: "+50").font(.headline.weight(.heavy)).foregroundColor(Theme.chalk)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Capsule().fill(Theme.panel))
            .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
            .scaleEffect(paid ? 1 : 0.2)
            .offset(x: -94, y: paid ? -42 : 0)
            .opacity(paid ? 1 : 0)
        }
        .environment(\.layoutDirection, .leftToRight)
        .task(id: playing) { await play() }
    }

    private func play() async {
        reset()
        guard playing else { return }
        func pause(_ seconds: Double) async -> Bool {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            return !Task.isCancelled
        }
        guard await pause(0.6) else { return }
        while !Task.isCancelled {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.65)) { up = true }
            guard await pause(1.0) else { return }
            withAnimation(.easeInOut(duration: 1.8)) { way = 1 }
            guard await pause(1.8) else { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { landed = true }
            guard await pause(0.6) else { return }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { paid = true }
            guard await pause(3) else { return }
            withAnimation(.easeOut(duration: 0.4)) { up = false; landed = false; paid = false }
            guard await pause(0.9) else { return }
            reset()
        }
    }

    private func reset() {
        up = false; way = 0; landed = false; paid = false
    }

    /// From above your car to above your friend's, over the middle.
    private struct Arc: ViewModifier, Animatable {
        var way: CGFloat
        var animatableData: CGFloat {
            get { way }
            set { way = newValue }
        }

        func body(content: Content) -> some View {
            content.offset(x: -94 + 188 * way, y: -30 - 180 * way * (1 - way))
        }
    }

    private func friendCar(_ car: String, _ gear: [String], _ name: String) -> some View {
        VStack(spacing: 4) {
            SideCar(turn: 0, style: CarStyle.named(car), gear: gear)
                .scaleEffect(0.55)
                .frame(width: 124, height: 74)
            Text(name)
                .font(.caption.weight(.bold))
                .foregroundColor(Theme.chalk)
        }
    }

}

/// Pages side by side, one in view. The places are fixed left to right (Hebrew starts at the right end),
/// so nothing depends on how the system mirrors an offset; each page still reads in its own direction.
private struct SlideRow<Page: View>: View {
    let index: Int
    let count: Int
    let pull: CGFloat
    @ViewBuilder let page: (Int) -> Page
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let he = lang == "he"
        return GeometryReader { geo in
            HStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { place in
                    let i = he ? count - 1 - place : place
                    page(i)
                        .environment(\.layoutDirection, he ? .rightToLeft : .leftToRight)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .accessibilityHidden(i != index)
                }
            }
            .frame(width: geo.size.width, alignment: .leading)
            .offset(x: -CGFloat(he ? count - 1 - index : index) * geo.size.width + pull)
        }
        .clipped()
        .environment(\.layoutDirection, .leftToRight)
    }
}

/// The guide's first panel: which digits count, and beside it the easy start. Slides once by itself
/// after three seconds, or by a swipe; the rest of the page stays still.
private struct EasyStartPanel: View {
    let slide: Int
    let on: Bool
    let pull: CGFloat
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        return SlideRow(index: slide, count: 2, pull: pull) { i in
            Group {
                if i == 0 {
                    VStack(spacing: 16) {
                        example("1234567", t("לוחית ישנה: 3 האמצעיות", "Old plate: the middle 3"))
                            .offset(y: on ? 0 : 30).opacity(on ? 1 : 0)
                        example("12345601", t("לוחית חדשה: 3 הראשונות או האחרונות", "New plate: the first or last 3"))
                            .offset(y: on ? 0 : 50).opacity(on ? 1 : 0)
                    }
                } else {
                    VStack(spacing: 10) {
                        VStack(spacing: 2) {
                            Text(t("להתחלה קלה, עד 099", "For an easy start, up to 099"))
                                .font(.headline)
                                .foregroundColor(Theme.chalk)
                            Text(t("אפשר למצוא גם 15 במקום 015", "you can find 15 instead of 015"))
                                .font(.subheadline)
                                .foregroundColor(Theme.chalk.opacity(0.85))
                        }
                        PlateView(read: PlateRead(digits: "1548237"), size: 26, highlight: true, number: "015")
                        PlateView(read: PlateRead(digits: "12315801"), size: 26, highlight: true, number: "015")
                    }
                }
            }
            .padding(.bottom, 8)
        }
        .overlay(alignment: .bottom) {
            HStack(spacing: 5) {
                ForEach(0..<2, id: \.self) { i in
                    Capsule()
                        .fill(i == slide ? Theme.plate : Theme.muted.opacity(0.35))
                        .frame(width: i == slide ? 16 : 6, height: 6)
                }
            }
            .padding(.bottom, 10)
        }
    }

    private func example(_ digits: String, _ words: String) -> some View {
        VStack(spacing: 5) {
            PlateView(read: PlateRead(digits: digits), size: 28, highlight: true)
            Text(words)
                .font(.caption.weight(.semibold))
                .foregroundColor(Theme.muted)
        }
    }
}
