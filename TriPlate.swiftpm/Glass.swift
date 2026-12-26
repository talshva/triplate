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
        }
        .buttonStyle(.plain)
    }
}

/// First-time intro: a sheet over the blurred app with four swipeable pages,
/// an illustration panel, a bold title, a line of text and page dots.
struct IntroSheet: View {
    let done: () -> Void
    @AppStorage("lang") private var lang = "he"
    @State private var page = 0
    @State private var shown: Set<Int> = []
    @ObservedObject private var friends = Friends.shared

    var body: some View {
        let t = Wording(he: lang == "he")
        let pages: [(title: String, text: String)] = [
            (t("מוצאים לוחיות לפי הסדר", "Find plates in order"),
             t("000, 001, 002… עד 999. אלה הספרות שנספרות.", "000, 001, 002… up to 999. These are the digits that count.")),
            (t("כל מציאה נכנסת לאוסף", "Every find goes in the album"),
             t("לוחיות נדירות, רכבים ותיקים ומספרים קשים שווים יותר.", "Rare plates, veteran cars and hard numbers are worth more.")),
            (t("הכל בהישג יד", "Everything at hand"),
             t("הכפתור הצהוב פותח את המצלמה. האוסף והטבלה בצדדים.", "The yellow button opens the camera. The album and the board are at the sides.")),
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

                TabView(selection: $page) {
                    ForEach(0..<pages.count, id: \.self) { i in
                        VStack(alignment: .leading, spacing: 14) {
                            illustration(i, t)
                                .frame(maxWidth: .infinity)
                                .frame(height: 230)
                                .background(
                                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                                        .fill(Theme.plate.opacity(0.16))
                                )
                                .overlay(decor.clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)))
                            Text(pages[i].title)
                                .font(.system(size: 26, weight: .heavy))
                                .foregroundColor(Theme.chalk)
                            Text(pages[i].text)
                                .font(.body)
                                .foregroundColor(Theme.chalk.opacity(0.85))
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .tag(i)
                        .onAppear { withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.15)) { _ = shown.insert(i) } }
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: 400)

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
                    if page < pages.count - 1 { withAnimation { page += 1 } } else { done() }
                } label: {
                    Text(page < pages.count - 1 ? t("הבא", "Next") : t("יאללה, מתחילים", "Let's go"))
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
            VStack(spacing: 12) {
                VStack(spacing: 4) {
                    PlateView(read: PlateRead(digits: "1234567"), size: 24, highlight: true)
                    Text(t("לוחית ישנה: 3 האמצעיות", "Old plate: the middle 3"))
                        .font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
                }
                .offset(y: on ? 0 : 30).opacity(on ? 1 : 0)
                VStack(spacing: 4) {
                    PlateView(read: PlateRead(digits: "12345601"), size: 24, highlight: true)
                    Text(t("לוחית חדשה: 3 הראשונות או האחרונות", "New plate: the first or last 3"))
                        .font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
                }
                .offset(y: on ? 0 : 50).opacity(on ? 1 : 0)
                VStack(spacing: 4) {
                    PlateView(read: PlateRead(digits: "12307801"), size: 24, boxes: false, pair: 1)
                    Text(t("עד 099 גם 2 האמצעיות: 07 הוא 007", "Up to 099 also the middle 2: 07 is 007"))
                        .font(.caption.weight(.semibold)).foregroundColor(Theme.muted)
                }
                .offset(y: on ? 0 : 70).opacity(on ? 1 : 0)
            }
        case 1:
            ZStack {
                PlateView(read: PlateRead(digits: "1234321"), size: 26, boxes: false)
                    .scaleEffect(on ? 1 : 0.7).opacity(on ? 1 : 0)
                chip(t("פלינדרום", "Palindrome"), "sparkles").offset(x: on ? -90 : -40, y: on ? -70 : -30).opacity(on ? 1 : 0)
                chip(t("רכב ותיק", "Veteran car"), "car.side").offset(x: on ? 95 : 40, y: on ? -55 : -20).opacity(on ? 1 : 0)
                chip(t("רצף מלא", "Full straight"), "star.fill").offset(x: on ? 80 : 30, y: on ? 70 : 30).opacity(on ? 1 : 0)
                chip("+200", "plus.circle.fill").offset(x: on ? -85 : -30, y: on ? 65 : 25).opacity(on ? 1 : 0)
            }
        case 3:
            // Two players and a number on its way between them.
            ZStack {
                HStack {
                    friendCar("hatchback", ["duck"], t("אתם", "You"))
                    Spacer()
                    friendCar("vespa", [], t("חבר", "Friend"))
                }
                .padding(.horizontal, 14)
                .offset(y: 34)
                NumberPlate(text: "345", size: 26)
                    .rotationEffect(.degrees(on ? -6 : 0))
                    .offset(x: on ? 40 : -90, y: on ? -56 : -20)
                    .opacity(on ? 1 : 0)
                chip("+50", "plus.circle.fill")
                    .offset(x: on ? -92 : -60, y: on ? -44 : -10)
                    .opacity(on ? 1 : 0)
            }
            .environment(\.layoutDirection, .leftToRight)
        default:
            ZStack {
                Capsule().fill(Theme.panel)
                    .frame(width: 250, height: 56)
                    .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
                HStack {
                    Image(systemName: "square.grid.2x2").font(.title3)
                    Spacer()
                    Image(systemName: "trophy").font(.title3)
                }
                .foregroundColor(Theme.muted)
                .frame(width: 190)
                Image(systemName: "camera.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(Theme.ink)
                    .frame(width: 66, height: 66)
                    .background(Circle().fill(Theme.plate))
                    .overlay(Circle().stroke(Color.white.opacity(0.6), lineWidth: 3))
                    .offset(y: -10)
                    .scaleEffect(on ? 1.08 : 0.8)
            }
            .offset(y: on ? 30 : 70)
            .opacity(on ? 1 : 0)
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
