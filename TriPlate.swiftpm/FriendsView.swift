import SwiftUI

/// The Friends part of the leaderboard tab: the player's code, adding by code, and the list.
struct FriendsSection: View {
    let open: (BoardRow) -> Void
    @EnvironmentObject private var store: GameStore
    @ObservedObject private var friends = Friends.shared
    @AppStorage("lang") private var lang = "he"
    @State private var typed = ""
    @State private var copied = false
    @State private var answer: Friends.Line?
    @State private var removing: Friend?
    @State private var search = ""
    @State private var adding = false

    var body: some View {
        let t = Wording(he: lang == "he")
        return VStack(alignment: .leading, spacing: 14) {
            if !friends.requests.isEmpty {
                box {
                    Text(t("בקשות חברות", "Friend requests"))
                        .font(.headline)
                        .foregroundColor(Theme.chalk)
                    ForEach(friends.requests) { player in request(player, t) }
                }
            }
            // With a few friends already, the list comes first and adding folds into one button.
            if friends.list.count >= 4 {
                Button { withAnimation(.easeInOut(duration: 0.2)) { adding.toggle() } } label: {
                    HStack {
                        Label(t("הוספת חבר והקוד שלי", "Add a friend, and my code"), systemImage: "person.badge.plus")
                        Spacer()
                        Image(systemName: adding ? "chevron.up" : "chevron.down")
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(Theme.accent)
                    .padding(12)
                    .background(Theme.panel)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if adding || friends.list.count < 4 { addSection(t) }

            if friends.list.isEmpty {
                Text(t("עוד אין חברים. שלחו למישהו את הקוד שלכם.", "No friends yet. Send someone your code."))
                    .font(.footnote)
                    .foregroundColor(Theme.muted)
            }
            if friends.list.count > 8 {
                TextField(t("חיפוש חבר", "Find a friend"), text: $search)
                    .autocorrectionDisabled()
                    .foregroundColor(Theme.chalk)
                    .padding(10)
                    .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
            }
            LazyVStack(spacing: 8) {
                ForEach(friends.list.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }) { friend in row(friend, t) }
            }
        }
        .confirmationDialog(t("להסיר את \(removing?.name ?? "")?", "Remove \(removing?.name ?? "")?"),
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible, presenting: removing) { friend in
            Button(t("הסרה", "Remove"), role: .destructive) { friends.remove(friend) }
            Button(t("ביטול", "Cancel"), role: .cancel) {}
        } message: { _ in
            Text(t("לא תופיעו יותר זה אצל זה, ורק אתם תוכלו להוסיף שוב.",
                   "You'll disappear from each other's lists, and only you can add them again."))
        }
    }

    private func add() {
        let code = typed
        Task { @MainActor in
            let result = await friends.add(code)
            answer = result
            if result.good { typed = "" }
        }
    }

    @ViewBuilder
    private func addSection(_ t: Wording) -> some View {
        Text(t("כשהמצלמה קוראת רכב עם מספר שחסר לחבר, אפשר לשלוח לו אותו. החבר מקבל את המספר, ואתם את הנקודות.",
               "When the camera reads a car with a number a friend needs, you can send it. They get the number, you get the points."))
            .font(.subheadline)
            .foregroundColor(Theme.chalk.opacity(0.85))
            .fixedSize(horizontal: false, vertical: true)

        box {
            Text(t("הקוד שלי", "My code"))
                .font(.headline)
                .foregroundColor(Theme.chalk)
            HStack {
                Button {
                    UIPasteboard.general.string = friends.code
                    copied = true
                } label: {
                    HStack(spacing: 8) {
                        Text(friends.code ?? "······")
                            .font(.system(size: 28, weight: .heavy, design: .monospaced))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 16, weight: .bold))
                    }
                    .foregroundColor(Theme.accent)
                    .environment(\.layoutDirection, .leftToRight)
                }
                .buttonStyle(.plain)
                .disabled(friends.code == nil)
                .accessibilityLabel(t("העתקת הקוד", "Copy the code"))
                Spacer()
                if let code = friends.code {
                    ShareLink(item: Friends.inviteText(code, t)) {
                        Label(t("הזמנה", "Invite"), systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .foregroundColor(Theme.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Theme.plate)
                    }
                }
            }
        }

        box {
            Text(t("הוספת חבר", "Add a friend"))
                .font(.headline)
                .foregroundColor(Theme.chalk)
            HStack {
                TextField(t("קוד של חבר", "Friend's code"), text: $typed)
                    .font(.system(size: 18, weight: .bold, design: .monospaced))
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .foregroundColor(Theme.chalk)
                    .padding(10)
                    .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
                    .onSubmit(add)
                Button(t("הוספה", "Add"), action: add)
                    .font(.headline)
                    .foregroundColor(Theme.accent)
                    .disabled(typed.isEmpty || friends.adding)
            }
            if let answer {
                Text(t(answer.he, answer.en))
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(answer.good ? Theme.go : Theme.chalk)
            }
        }
    }

    private func request(_ player: BoardRow, _ t: Wording) -> some View {
        HStack(spacing: 12) {
            // The name opens their page, to see who is asking.
            Button { open(player) } label: {
                Text(player.nickname)
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(Theme.chalk)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button(t("אישור", "Accept")) {
                Task { @MainActor in
                    let result = await friends.acceptRequest(player.id)
                    if !result.good { answer = result }
                }
            }
            .font(.subheadline.weight(.bold))
            .foregroundColor(Theme.accent)
            Button(t("סרב", "Decline")) { friends.ignoreRequest(player.id) }
                .font(.subheadline)
                .foregroundColor(Theme.muted)
        }
    }

    private func row(_ friend: Friend, _ t: Wording) -> some View {
        let waiting = store.outbox.filter { $0.to == friend.id }.map { GameStore.label($0.number) }
        let skipped = (friend.row?.open ?? []).sorted().map(GameStore.label).joined(separator: ", ")
        return HStack(spacing: 10) {
            Button { if let row = friend.row { open(row) } } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(friend.name)
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(Theme.chalk)
                            .lineLimit(1)
                        if !skipped.isEmpty {
                            // The digits keep their left-to-right order inside the Hebrew line.
                            Text(t("דולגו: \u{2066}\(skipped)\u{2069}", "Skipped: \(skipped)"))
                                .font(.caption)
                                .foregroundColor(Theme.muted)
                        }
                        if !waiting.isEmpty {
                            Text(t("ממתין לאישור: \u{2066}\(waiting.joined(separator: ", "))\u{2069}",
                                   "Waiting for an answer: \(waiting.joined(separator: ", "))"))
                                .font(.caption)
                                .foregroundColor(Theme.go)
                        }
                    }
                    Spacer()
                    if let row = friend.row {
                        NumberPlate(text: GameStore.label(min(row.target, 999)), size: 20)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button { removing = friend } label: {
                Image(systemName: "person.badge.minus")
                    .foregroundColor(Theme.muted)
                    .padding(6)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(t("הסרה", "Remove"))
        }
        .padding(10)
        .background(Theme.panel)
    }

    private func box<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Theme.panel)
            .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
    }
}

/// A car just read that friends could use.
struct NumberOffer: Equatable, Identifiable {
    let read: PlateRead
    let car: CarInfo
    let friends: [Friend]
    let numbers: [Int]
    /// The car already counted for this player: sending it earns no points.
    var used = false
    /// Friends who already got this number from another car and haven't answered yet.
    var waiting: [Friend] = []
    func waitingLine(_ t: Wording) -> String? {
        guard !waiting.isEmpty else { return nil }
        let names = waiting.prefix(3).map(\.name).joined(separator: ", ")
        return t("כבר שלחתם ל\(names.afterPrefix), ומחכים לאישור.", "Already sent to \(names), waiting for an answer.")
    }
    var id: String { read.digits }

    static func == (a: NumberOffer, b: NumberOffer) -> Bool { a.read.digits == b.read.digits && a.friends == b.friends }
}

/// Takes the place of the facts box while there is something to send. The camera keeps working.
/// One friend gets a direct button; with more, the button opens the list to choose from.
struct OfferBox: View {
    let offer: NumberOffer
    let send: (Friend, Int) -> Void
    let choose: () -> Void
    let close: () -> Void
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        let count = offer.friends.count
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(count == 1 ? t("אחד החברים שלכם מחפש את המספר הזה!", "One of your friends is after this number!")
                                : t("\(count) חברים מחפשים את המספר הזה!", "\(count) friends are after this number!"))
                    .font(.subheadline.weight(.heavy))
                    .foregroundColor(Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer()
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.bold))
                        .foregroundColor(Theme.muted)
                        .padding(4)
                }
                .buttonStyle(.plain)
            }
            if count == 1, let friend = offer.friends.first, let number = offer.numbers.first {
                Button { send(friend, number) } label: {
                    label(t("שליחת \(GameStore.label(number)) ל\(friend.name.afterPrefix)", "Send \(GameStore.label(number)) to \(friend.name)"))
                }
                .buttonStyle(.plain)
            } else {
                Button(action: choose) { label(t("בחירת חבר", "Choose a friend")) }
                    .buttonStyle(.plain)
            }
            if let line = offer.waitingLine(t) {
                Text(line)
                    .font(.caption)
                    .foregroundColor(Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            if offer.used {
                Text(t("הרכב כבר נספר אצלכם, אז השליחה היא בלי נקודות.", "This car already counted for you, so sending it earns no points."))
                    .font(.caption)
                    .foregroundColor(Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .top)
        .background(Theme.panel, ignoresSafeAreaEdges: [])
        .overlay(Rectangle().stroke(Theme.plate, lineWidth: 2))
    }

    private func label(_ text: String) -> some View {
        Label(text, systemImage: "paperplane.fill")
            .font(.headline)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(Theme.plate)
    }
}

/// Which friend gets the number: everyone who needs this car.
struct OfferPicker: View {
    let offer: NumberOffer
    let send: (Friend, Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(t("למי לשלוח?", "Who gets it?"))
                            .font(.title2.weight(.heavy))
                            .foregroundColor(Theme.chalk)
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.headline).foregroundColor(Theme.muted)
                        }
                    }
                    Text(t("ניתן לבחור רק חבר אחד", "You can choose only one friend"))
                        .font(.footnote)
                        .foregroundColor(Theme.muted)
                    if let line = offer.waitingLine(t) {
                        Text(line)
                            .font(.footnote)
                            .foregroundColor(Theme.muted)
                    }
                    ForEach(Array(offer.friends.enumerated()), id: \.element.id) { i, friend in
                        Button {
                            send(friend, offer.numbers[i])
                            dismiss()
                        } label: {
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(friend.name)
                                        .font(.headline)
                                        .foregroundColor(Theme.chalk)
                                        .lineLimit(1)
                                    // The plate shows what they're hunting; a skipped number is said in words.
                                    if offer.numbers[i] == friend.row?.target {
                                        Text(t("המספר הבא", "Next number"))
                                            .font(.caption)
                                            .foregroundColor(Theme.muted)
                                    } else {
                                        Text(t("המספר \(GameStore.label(offer.numbers[i])) חסר כדילוג", "Needs \(GameStore.label(offer.numbers[i])) to fill a skip"))
                                            .font(.caption.weight(.semibold))
                                            .foregroundColor(Theme.friend)
                                    }
                                }
                                Spacer()
                                NumberPlate(text: GameStore.label(min(friend.row?.target ?? offer.numbers[i], 999)), size: 20)
                                    .environment(\.layoutDirection, .leftToRight)
                                Image(systemName: "paperplane.fill")
                                    .foregroundColor(Theme.accent)
                            }
                            .padding(12)
                            .background(Theme.panel)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
        }
        .presentationDetents([.medium, .large])
        .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
    }
}

/// A number a friend sent: a wrapped box drops in, shakes and opens, the number jumps out, and the
/// player takes it or passes. The answer appears only once the box is open, so a tap meant for the
/// screen underneath can't answer by mistake.
private struct GiftView: View {
    let gift: Gift
    @ObservedObject private var friends = Friends.shared
    @Environment(\.accessibilityReduceMotion) private var calm
    @AppStorage("lang") private var lang = "he"
    @State private var landed = false
    @State private var shake = false
    @State private var open = false

    var body: some View {
        let t = Wording(he: lang == "he")
        let name = friends.name(of: gift)
        let car = [MakeName.display(gift.make, model: gift.model), gift.model, gift.year.map(String.init) ?? ""]
            .filter { !$0.isEmpty }.joined(separator: " ")
        return ZStack {
            Color.black.opacity(0.85).ignoresSafeArea()
            if open && !calm { ConfettiView(count: 130).ignoresSafeArea().allowsHitTesting(false) }
            VStack(spacing: 14) {
                Text(name.isEmpty ? t("קיבלתם מתנה!", "You got a gift!") : t("מתנה מ\(name.afterPrefix)!", "A gift from \(name)!"))
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .foregroundColor(Theme.plate)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
                    .opacity(landed ? 1 : 0)
                ZStack(alignment: .bottom) {
                    NumberPlate(text: GameStore.label(gift.number), size: 58)
                        .scaleEffect(open ? 1 : 0.2)
                        .rotationEffect(.degrees(open ? -3 : 20))
                        .offset(y: open ? -128 : -20)
                        .opacity(open ? 1 : 0)
                    GiftBox(open: open)
                        .rotationEffect(.degrees(shake ? 5 : (landed && !open ? -5 : 0)), anchor: .bottom)
                }
                .frame(height: 230, alignment: .bottom)
                .offset(y: landed ? 0 : -700)
                VStack(spacing: 14) {
                    if !car.isEmpty {
                        Text(car).font(.headline).foregroundColor(.white).multilineTextAlignment(.center)
                    }
                    Text(t("המספר ייחשב לכם. הנקודות הולכות למי שמצא.", "The number counts for you. The points go to the finder."))
                        .font(.footnote)
                        .foregroundColor(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                    Button { friends.accept(gift) } label: {
                        Text(t("קבלה", "Accept"))
                            .font(.headline)
                            .foregroundColor(Theme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Theme.plate)
                    }
                    Button { friends.decline(gift) } label: {
                        Text(t("התעלמות", "Ignore"))
                            .font(.headline)
                            .foregroundColor(.white.opacity(0.8))
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                }
                .buttonStyle(.plain)
                .opacity(open ? 1 : 0)
                .allowsHitTesting(open)
                .accessibilityHidden(!open)
            }
            .padding(28)
        }
        .contentShape(Rectangle())
        .onTapGesture { if landed { unwrap() } }
        .task {
            if calm { landed = true; open = true; return }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6)) { landed = true }
            try? await Task.sleep(nanoseconds: 750_000_000)
            guard !Task.isCancelled, !open else { return }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            withAnimation(.easeInOut(duration: 0.1).repeatCount(7, autoreverses: true)) { shake = true }
            try? await Task.sleep(nanoseconds: 800_000_000)
            if !Task.isCancelled { unwrap() }
        }
    }

    private func unwrap() {
        guard !open else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { shake = false; open = true }
    }
}

/// The wrapped box. The lid falls to its side when it opens.
private struct GiftBox: View {
    let open: Bool

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Rectangle().fill(Theme.signBlue)
                Rectangle().fill(Theme.plate).frame(width: 24)
                Rectangle().stroke(Theme.ink, lineWidth: 3)
            }
            .frame(width: 154, height: 32)
            .overlay(alignment: .top) {
                HStack(spacing: -4) {
                    loop.rotationEffect(.degrees(24))
                    loop.rotationEffect(.degrees(-24))
                }
                .offset(y: -23)
            }
            // It lands leaning on the box, clear of the number above.
            .rotationEffect(.degrees(open ? 75 : 0))
            .scaleEffect(open ? 0.8 : 1)
            .offset(x: open ? 99 : 0, y: open ? 45 : 0)
            .zIndex(1)
            ZStack {
                Rectangle().fill(Theme.signBlue)
                Rectangle().fill(Theme.plate).frame(width: 24)
                Rectangle().stroke(Theme.ink, lineWidth: 3)
            }
            .frame(width: 138, height: 92)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private var loop: some View {
        Ellipse()
            .fill(Theme.plate)
            .overlay(Ellipse().stroke(Theme.ink, lineWidth: 3))
            .frame(width: 42, height: 24)
    }
}

/// An invite link was opened: add this player?
private struct InviteView: View {
    let invite: Friends.Invite
    @ObservedObject private var friends = Friends.shared
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        let name = invite.name.isEmpty ? invite.code : invite.name
        return ZStack {
            Color.black.opacity(0.8).ignoresSafeArea()
            VStack(spacing: 14) {
                Text(t("להוסיף את \(name) לחברים?", "Add \(name) as a friend?"))
                    .font(.title2.weight(.heavy))
                    .foregroundColor(Theme.chalk)
                    .multilineTextAlignment(.center)
                Text(t("תראו אילו מספרים חסרים אחד לשני, ותוכלו לשלוח אותם.", "You'll see which numbers each other needs, and can send them."))
                    .font(.footnote)
                    .foregroundColor(Theme.muted)
                    .multilineTextAlignment(.center)
                Button { friends.answerInvite(true) } label: {
                    Text(t("הוספה", "Add"))
                        .font(.headline)
                        .foregroundColor(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.plate)
                }
                Button(t("לא עכשיו", "Not now")) { friends.answerInvite(false) }
                    .font(.headline)
                    .foregroundColor(Theme.muted)
            }
            .padding(20)
            .background(Theme.panel)
            .overlay(Rectangle().stroke(Theme.plate, lineWidth: 2))
            .padding(28)
        }
    }
}

/// Shows numbers from friends over the tabs, and a short line when a friend accepts one.
struct FriendHooks: ViewModifier {
    @ObservedObject var store: GameStore
    let playing: Bool
    /// Another animation is on the screen.
    let busy: Bool
    @ObservedObject private var friends = Friends.shared
    @ObservedObject private var cloud = CloudSave.shared
    @ObservedObject private var online = Online.shared
    @ObservedObject private var places = Places.shared
    @AppStorage("lang") private var lang = "he"

    init(store: GameStore, playing: Bool, busy: Bool) {
        self.busy = busy
        self.store = store
        self.playing = playing
    }

    /// A find, a gift or another moment fills the screen: the short line waits until it's over.
    private var covered: Bool {
        busy || store.celebration != nil || friends.invite != nil || !friends.inbox.isEmpty || store.hundredDue || !store.newGear.isEmpty
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                if playing, let invite = friends.invite {
                    InviteView(invite: invite).transition(.opacity)
                } else if playing, store.celebration == nil, let gift = friends.inbox.first {
                    GiftView(gift: gift).id(gift.id).transition(.opacity)
                } else if playing, !busy, store.celebration == nil, store.hundredDue {
                    HundredView { withAnimation(.easeOut(duration: 0.25)) { store.hundredSeen() } }
                        .transition(.opacity)
                } else if playing, !busy, store.celebration == nil, let win = store.newGear.first {
                    GearUnlockView(win: win, wearing: store.gear) { use in
                        if use { store.wear(win.gear) }
                        if store.newGear.first?.id == win.id { store.newGear.removeFirst() }
                    }
                    .id(win.id)
                    .transition(.identity)  // it fades by itself
                }
            }
            .overlay(alignment: .bottom) {
                // Waits for the opening screen to finish. The animation is only on this line: on the whole page it also
                // held on to the moment that had just ended, unseen, and that swallowed every tap.
                let news = playing && !covered ? friends.news : nil
                ZStack(alignment: .bottom) {
                    if let news {
                        Text(lang == "he" ? news.he : news.en)
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .foregroundColor(Theme.ink)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(news.good ? Theme.go : Theme.plate)
                            .padding(.bottom, 100)  // above the tab bar, clear of the buttons at the top
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(.easeInOut(duration: 0.3), value: news)
                .allowsHitTesting(false)
            }
            .task(id: "\(playing) \(covered) \(friends.news?.he ?? "")") {
                guard playing, !covered, friends.news != nil else { return }
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                if !Task.isCancelled { friends.news = nil }
            }
            .onOpenURL { friends.open($0) }
            .onAppear { follow(cloud.ready) }
            .onChange(of: cloud.ready) { ready in follow(ready) }
            .onChange(of: store.edits) { _ in
                friends.recheck()
                announceBadges()
            }
            // A town's name arrives a moment after the find.
            .onChange(of: places.all) { _ in announceBadges() }
            .onAppear { announceBadges() }
            #if DEBUG
            .onAppear {
                // Automatic tests: a gift that was waiting when the app opened.
                guard ProcessInfo.processInfo.environment["TRIPLATE_TEST"] == "gift" else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 6) { friends.testGifts(store) }
            }
            .onAppear {
                guard ProcessInfo.processInfo.environment["TRIPLATE_TEST"] == "gear" else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 6) { store.labGear() }
            }
            .onAppear {
                if ProcessInfo.processInfo.environment["TRIPLATE_TEST"] == "hundred" { store.setTarget(99) }
            }
            #endif
    }

    /// New badges, in one line. The hunting ones already show with the find itself.
    private func announceBadges() {
        let new = store.collectBadges()
        // A badge with an accessory gets a moment of its own; the others are told in a line.
        let wins = new.compactMap { badge in Gear.from(badge: badge.id).map { GearWin(gear: $0, badge: badge) } }
        store.win(wins)
        let told = new.filter { badge in badge.group != .finds && !wins.contains { $0.badge.id == badge.id } }
        guard let first = told.first else { return }
        friends.news = told.count == 1
            ? Friends.Line(he: "הישג חדש: \(first.he)", en: "New badge: \(first.en)", good: true)
            : Friends.Line(he: "\(told.count) הישגים חדשים", en: "\(told.count) new badges", good: true)
    }

    private func follow(_ ready: Bool) {
        if ready { friends.start(store, uid: online.uid) } else { friends.stop() }
    }
}
