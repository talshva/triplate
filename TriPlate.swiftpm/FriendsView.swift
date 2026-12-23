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

    var body: some View {
        let t = Wording(he: lang == "he")
        return VStack(alignment: .leading, spacing: 14) {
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
                        .foregroundColor(Theme.plate)
                        .environment(\.layoutDirection, .leftToRight)
                    }
                    .buttonStyle(.plain)
                    .disabled(friends.code == nil)
                    .accessibilityLabel(t("העתקת הקוד", "Copy the code"))
                    Spacer()
                    if let code = friends.code {
                        ShareLink(item: t("בואו נצוד לוחיות ביחד ב-TriPlate! לחצו כדי להוסיף אותי:\n\(Friends.inviteLink(code))",
                                          "Let's hunt plates together in TriPlate! Tap to add me:\n\(Friends.inviteLink(code))")) {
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
                        .foregroundColor(Theme.plate)
                        .disabled(typed.isEmpty || friends.adding)
                }
                if let answer {
                    Text(t(answer.he, answer.en))
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(answer.good ? Theme.go : Theme.chalk)
                }
            }

            if friends.list.isEmpty {
                Text(t("עוד אין חברים. שלחו למישהו את הקוד שלכם.", "No friends yet. Send someone your code."))
                    .font(.footnote)
                    .foregroundColor(Theme.muted)
            }
            ForEach(friends.list) { friend in row(friend, t) }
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
struct NumberOffer: Equatable {
    let read: PlateRead
    let car: CarInfo
    let friends: [Friend]
    let numbers: [Int]

    static func == (a: NumberOffer, b: NumberOffer) -> Bool { a.read.digits == b.read.digits && a.friends == b.friends }
}

/// Takes the place of the facts box while there is something to send. The camera keeps working.
struct OfferBox: View {
    let offer: NumberOffer
    let send: (Friend, Int) -> Void
    let close: () -> Void
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(t("יש חבר שצריך את הרכב הזה", "A friend needs this car"))
                    .font(.subheadline.weight(.heavy))
                    .foregroundColor(Theme.plate)
                Spacer()
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.bold))
                        .foregroundColor(Theme.muted)
                        .padding(4)
                }
                .buttonStyle(.plain)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(offer.friends.enumerated()), id: \.element.id) { i, friend in
                        Button { send(friend, offer.numbers[i]) } label: {
                            Label(t("\(GameStore.label(offer.numbers[i])) ל\(friend.name.afterPrefix)", "\(GameStore.label(offer.numbers[i])) to \(friend.name)"),
                                  systemImage: "paperplane.fill")
                                .font(.headline)
                                .foregroundColor(Theme.ink)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Theme.plate)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .top)
        .background(Theme.panel, ignoresSafeAreaEdges: [])
        .overlay(Rectangle().stroke(Theme.plate, lineWidth: 2))
    }
}

/// A number a friend sent, waiting for an answer.
private struct GiftView: View {
    let gift: Gift
    @ObservedObject private var friends = Friends.shared
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        let car = [MakeName.display(gift.make, model: gift.model), gift.model, gift.year.map(String.init) ?? ""]
            .filter { !$0.isEmpty }.joined(separator: " ")
        return ZStack {
            Color.black.opacity(0.8).ignoresSafeArea()
            VStack(spacing: 14) {
                Text(t("מספר מ\(friends.name(of: gift).afterPrefix)", "A number from \(friends.name(of: gift))"))
                    .font(.title2.weight(.heavy))
                    .foregroundColor(Theme.chalk)
                    .multilineTextAlignment(.center)
                NumberPlate(text: GameStore.label(gift.number), size: 50)
                    .environment(\.layoutDirection, .leftToRight)
                if !car.isEmpty {
                    Text(car).font(.subheadline.weight(.semibold)).foregroundColor(Theme.chalk)
                }
                Text(t("המספר ייחשב לכם. הנקודות הולכות למי שמצא.", "The number counts for you. The points go to the finder."))
                    .font(.footnote)
                    .foregroundColor(Theme.muted)
                    .multilineTextAlignment(.center)
                Button { friends.accept(gift) } label: {
                    Text(t("קבלה", "Accept"))
                        .font(.headline)
                        .foregroundColor(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.plate)
                }
                Button(t("לא תודה", "No thanks")) { friends.decline(gift) }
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
    @ObservedObject private var friends = Friends.shared
    @ObservedObject private var cloud = CloudSave.shared
    @ObservedObject private var online = Online.shared
    @AppStorage("lang") private var lang = "he"

    init(store: GameStore, playing: Bool) {
        self.store = store
        self.playing = playing
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                if playing, let invite = friends.invite {
                    InviteView(invite: invite).transition(.opacity)
                } else if playing, store.celebration == nil, let gift = friends.inbox.first {
                    GiftView(gift: gift).id(gift.id).transition(.opacity)
                }
            }
            .overlay(alignment: .bottom) {
                // Waits for the opening screen to finish.
                if playing, let news = friends.news {
                    Text(lang == "he" ? news.he : news.en)
                        .font(.headline)
                        .foregroundColor(Theme.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(news.good ? Theme.go : Theme.plate)
                        .padding(.bottom, 100)  // above the tab bar, clear of the buttons at the top
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: friends.news)
            .task(id: "\(playing) \(friends.news?.he ?? "")") {
                guard playing, friends.news != nil else { return }
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                if !Task.isCancelled { friends.news = nil }
            }
            .onOpenURL { friends.open($0) }
            .onAppear { follow(cloud.ready) }
            .onChange(of: cloud.ready) { ready in follow(ready) }
            .onChange(of: store.edits) { _ in friends.recheck() }
    }

    private func follow(_ ready: Bool) {
        if ready { friends.start(store, uid: online.uid) } else { friends.stop() }
    }
}
