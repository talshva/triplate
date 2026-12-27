import SwiftUI

/// The top of a profile, the same for your own page and for another player's:
/// car, name, number, medals and the main figures.
struct ProfileHeader: View {
    let car: String
    let gear: [String]
    let name: String
    let target: Int
    let laps: Int
    /// Missing when the player's app is too old to publish them.
    let points: Int?
    let finds: Int?
    let rares: Int
    let streak: Int?
    let badges: Int?
    /// Only on your own page: opens the garage.
    var customize: (() -> Void)? = nil
    @AppStorage("lang") private var lang = "he"

    var body: some View {
        let t = Wording(he: lang == "he")
        return VStack(spacing: 18) {
            // The car from the garage, with its accessories, is the player's picture.
            SideCar(turn: 0, style: CarStyle.named(car), gear: gear)
                .scaleEffect(0.75)
                .frame(width: 165, height: 98)
                .offset(y: 26)
                .frame(width: 230, height: 160)
                .background(Theme.panel)
                .clipped()
                .overlay(Rectangle().stroke(Theme.plate, lineWidth: 3))
                .contentShape(Rectangle())
                .onTapGesture { customize?() }

            if let customize {
                Button(action: customize) {
                    Label(t("עיצוב הרכב", "Customize"), systemImage: "paintbrush.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(Theme.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Theme.plate)
                }
                .buttonStyle(.plain)
                .padding(.top, -8)
            }

            if customize != nil {
                NameEditor(name: name)
            } else {
                ProfileName(name: name)
            }

            // Level: the number being hunted, with a medal for each full lap.
            HStack(spacing: 10) {
                NumberPlate(text: GameStore.label(min(target, 999)), size: 40)
                if laps > 0 {
                    VStack(spacing: 0) {
                        Image(systemName: "medal.fill")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundColor(Color(red: 0.95, green: 0.72, blue: 0.15))
                        if laps > 1 {
                            Text("×\(laps)").font(.caption.weight(.heavy)).foregroundColor(Theme.chalk)
                        }
                    }
                }
            }
            .environment(\.layoutDirection, .leftToRight)

            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    StatBox(value: figure(points), caption: t("נקודות", "Points"))
                    StatBox(value: figure(finds), caption: t("מציאות", "Finds"))
                }
                HStack(spacing: 10) {
                    StatBox(value: "\(rares)", caption: t("נדירות", "Rare"))
                    StatBox(value: figure(streak), caption: t("שיא ימים ברצף", "Best streak"))
                    StatBox(value: figure(badges), caption: t("הישגים", "Badges"))
                }
            }
        }
    }

    private func figure(_ value: Int?) -> String { value.map { $0.formatted() } ?? "—" }
}

private struct ProfileName: View {
    let name: String

    var body: some View {
        Text(name)
            .font(.system(size: 30, weight: .heavy, design: .rounded))
            .foregroundColor(Theme.chalk)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

/// Your own name, with a pencil: a tap turns it into a field, right there.
private struct NameEditor: View {
    let name: String
    @AppStorage("nickname") private var nickname = ""
    @AppStorage("lang") private var lang = "he"
    @State private var editing = false
    @State private var draft = ""
    @FocusState private var focused: Bool

    private var trimmed: String { draft.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        let t = Wording(he: lang == "he")
        if editing {
            VStack(spacing: 10) {
                TextField(t("כינוי", "Nickname"), text: $draft)
                    .font(.title3.weight(.bold))
                    .multilineTextAlignment(.center)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($focused)
                    .foregroundColor(Theme.chalk)
                    .padding(12)
                    .background(Theme.panel)
                    .overlay(Rectangle().stroke(Theme.plate, lineWidth: 2))
                    .onChange(of: draft) { value in
                        if value.count > 16 { draft = String(value.prefix(16)) }
                    }
                    .onSubmit(save)
                HStack(spacing: 10) {
                    Button(action: save) {
                        Text(t("שמירה", "Save"))
                            .font(.headline)
                            .foregroundColor(Theme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(trimmed.isEmpty ? Theme.line : Theme.plate)
                    }
                    .disabled(trimmed.isEmpty)
                    Button { editing = false } label: {
                        Text(t("ביטול", "Cancel"))
                            .font(.headline)
                            .foregroundColor(Theme.chalk)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .overlay(Rectangle().stroke(Theme.line, lineWidth: 1.5))
                            .contentShape(Rectangle())
                    }
                }
                .buttonStyle(.plain)
            }
            .onAppear { focused = true }
        } else {
            Button {
                draft = nickname
                editing = true
            } label: {
                HStack(spacing: 10) {
                    ProfileName(name: name)
                    Image(systemName: "pencil")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(Theme.accent)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(t("החלפת כינוי", "Change the nickname"))
        }
    }

    private func save() {
        guard !trimmed.isEmpty else { return }
        nickname = trimmed
        editing = false
    }
}

/// The rare plates of a profile, one tier at a time: the four symbols choose the tier, and under
/// them the real photos of the plates, grouped by kind as in the album.
struct RareTierWall: View {
    let plates: [SharedRare]
    let open: (SharedRare) -> Void
    @AppStorage("lang") private var lang = "he"
    @State private var chosen: RareTier?

    private static let tiers: [RareTier] = [.legendary, .veryRare, .rare, .uncommon]

    private static func tier(of plate: SharedRare) -> RareTier {
        let tier = RareTier.of(PlateLogic.kinds.first { $0.he == plate.card.rareHe })
        return tiers.contains(tier) ? tier : .uncommon
    }

    var body: some View {
        let t = Wording(he: lang == "he")
        let byTier = Dictionary(grouping: plates, by: RareTierWall.tier)
        // Starts on the best tier that has something in it.
        let tier = chosen ?? RareTierWall.tiers.first { byTier[$0] != nil } ?? .uncommon
        let groups = Dictionary(grouping: byTier[tier] ?? []) { $0.card.rareHe ?? "" }
            .map { (he: $0.key, plates: $0.value.sorted { $0.card.points > $1.card.points }) }
            .sorted { rank($0.he) > rank($1.he) }
        return VStack(alignment: .leading, spacing: 14) {
            Text(t("לוחיות נדירות", "Rare plates"))
                .font(.headline)
                .foregroundColor(Theme.chalk)
            HStack(spacing: 8) {
                ForEach(RareTierWall.tiers, id: \.rawValue) { item in
                    let on = item == tier
                    Button { withAnimation(.easeInOut(duration: 0.15)) { chosen = item } } label: {
                        VStack(spacing: 4) {
                            HStack(spacing: 4) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 13, weight: .bold))
                                Text(verbatim: String(byTier[item]?.count ?? 0))
                                    .font(.headline.weight(.heavy))
                                    .monospacedDigit()
                            }
                            Text(t(item.he, item.en))
                                .font(.caption2.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .foregroundColor(on ? Theme.ink : Theme.chalk)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(on ? Theme.plate : Theme.panel)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            if groups.isEmpty {
                Text(t("עוד אין כאן לוחיות.", "Nothing here yet."))
                    .font(.footnote)
                    .foregroundColor(Theme.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            }
            ForEach(groups, id: \.he) { group in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Text(t(group.he, group.plates.first?.card.rareEn ?? group.he))
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(Theme.chalk)
                        if group.plates.count > 1 {
                            Text(verbatim: "×\(group.plates.count)")
                                .font(.caption.weight(.heavy))
                                .foregroundColor(Theme.accent)
                        }
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(group.plates) { plate in
                            Button { open(plate) } label: { tile(plate) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func rank(_ kind: String) -> Int { PlateLogic.kinds.first { $0.he == kind }?.points ?? 0 }

    /// The photo of the plate itself; a drawn plate only when there is no photo.
    private func tile(_ plate: SharedRare) -> some View {
        Color.clear
            .aspectRatio(2.1, contentMode: .fit)
            .overlay {
                if let photo = plate.photo {
                    Image(uiImage: photo).resizable().scaledToFill()
                } else {
                    PlateView(read: PlateRead(digits: plate.card.plate ?? ""), size: 13, boxes: false)
                }
            }
            .background(Theme.panel)
            .clipped()
            .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
            .contentShape(Rectangle())
    }
}

/// Where another player stands with this one, and the button that fits.
struct FriendButton: View {
    let player: String
    @ObservedObject private var friends = Friends.shared
    @AppStorage("lang") private var lang = "he"
    @State private var answer: Friends.Line?
    @State private var busy = false

    var body: some View {
        let t = Wording(he: lang == "he")
        return VStack(spacing: 6) {
            switch friends.relation(to: player) {
            case .me:
                EmptyView()
            case .friend:
                HStack(spacing: 8) {
                    label(t("חברים", "Friends"), "checkmark", filled: false)
                    Button { askToRemove(t) } label: {
                        label(t("הסרת חברות", "Remove friend"), "person.badge.minus", filled: false)
                    }
                    .buttonStyle(.plain)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            case .asked:
                label(t("הבקשה נשלחה", "Request sent"), "clock", filled: false)
            case .asking:
                Button { run { await friends.acceptRequest(player) } } label: {
                    label(t("אישור בקשת החברות", "Accept friend request"), "person.badge.plus", filled: true)
                }
                .buttonStyle(.plain)
            case .none:
                Button { run { await friends.ask(player) } } label: {
                    label(t("שליחת בקשת חברות", "Send friend request"), "person.badge.plus", filled: true)
                }
                .buttonStyle(.plain)
            }
            if let answer, !answer.good {
                Text(t(answer.he, answer.en))
                    .font(.footnote)
                    .foregroundColor(Theme.muted)
            }
        }
        .disabled(busy)
    }

    private func askToRemove(_ t: Wording) {
        Asking.shared.question = Question(
            place: .player, destructive: true, title: t("להסיר את החברות?", "Remove this friend?"),
            text: t("לא תופיעו יותר זה אצל זה, ורק אתם תוכלו להוסיף שוב.", "You'll disappear from each other's lists, and only you can add them again."),
            yes: t("הסרה", "Remove"), no: t("ביטול", "Cancel")) {
            if let friend = friends.list.first(where: { $0.id == player }) { friends.remove(friend) }
        }
    }

    private func run(_ action: @escaping @MainActor () async -> Friends.Line) {
        busy = true
        Task { @MainActor in
            answer = await action()
            busy = false
        }
    }

    private func label(_ text: String, _ icon: String, filled: Bool) -> some View {
        Label(text, systemImage: icon)
            .font(.headline)
            .foregroundColor(filled ? Theme.ink : Theme.muted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(filled ? Theme.plate : Theme.panel)
    }
}

/// Test lab: pretend players, to see long lists as they will look one day.
enum LabCrowd {
    private static let names = ["נועם", "tav", "דנה כהן", "Maximilian_1987", "אבי", "שירה מהצפון", "Yossi", "רוני", "מלך הכביש 2000",
                                "גיל", "Shvartzberg", "מאיה", "עומר", "Plate Hunter", "יעל", "איתי הנהג"]

    static func players(_ count: Int) -> [BoardRow] {
        (0..<count).map { i in
            let name = names[i % names.count] + (i >= names.count ? " \(i / names.count + 1)" : "")
            // Spread like a real board: a few far ahead, many near the start.
            let target = i < 4 ? 900 - i * 180 : max(3, 420 / (i - 2) + (i * 7) % 11)
            return BoardRow(id: "lab\(i)", nickname: name, car: CarStyle.all[i % CarStyle.all.count].id, target: target,
                            laps: i == 0 ? 12 : i < 3 ? 1 : 0,
                            tiers: ["legendary": i < 2 ? 1 : 0, "veryRare": i < 8 ? 2 : 0, "rare": 40 / (i + 1), "uncommon": 120 / (i + 1)],
                            open: i % 2 == 0 ? [1, 7, 12] : [], points: target * 95, finds: target, streak: 30 / (i + 1) + 1,
                            badges: 40 / (i + 2), gear: i % 3 == 0 ? ["crown", "flames"] : i % 3 == 1 ? ["duck"] : [])
        }
    }

    /// Every rare kind once, with its example plate and no photo.
    static var rares: [SharedRare] {
        PlateLogic.kinds.filter { $0.award > 0 }.map { kind in
            var card = CarCard()
            card.rareHe = kind.he
            card.rareEn = kind.en
            card.plate = kind.example
            card.points = kind.award
            card.make = "בדיקה"
            return SharedRare(card: card, photo: nil)
        }
    }
}
