import SwiftUI
#if canImport(FirebaseAuth)
import FirebaseCore
@preconcurrency import FirebaseFirestore
#endif

/// A friend and what they are hunting, taken from their row on the board.
struct Friend: Identifiable, Equatable {
    let id: String
    let pair: String
    var row: BoardRow?

    var name: String { row?.nickname ?? "…" }
    /// The numbers this friend can use right now: the target and the open skipped numbers.
    var needs: [Int] { row.map { ($0.target <= 999 ? [$0.target] : []) + $0.open } ?? [] }
}

/// A number found by one player for another. The receiver accepts it; only then the sender is paid.
struct Gift: Identifiable, Equatable {
    let id: String
    let from: String
    let to: String
    let number: Int
    let make: String
    let model: String
    let color: String
    let year: Int?
    let status: String

    var car: CarInfo { CarInfo(make: make, model: model, color: color, year: year) }
}

/// Friends and the numbers they send each other. Firestore: codes/{code} (whose code it is),
/// friends/{a_b} (one document per pair) and gifts/{id} (a number on its way).
@MainActor
final class Friends: ObservableObject {
    static let shared = Friends()

    /// A line for the player, in both languages.
    struct Line: Equatable {
        let he: String
        let en: String
        var good = false
    }

    @Published private(set) var code: String?
    @Published private(set) var list: [Friend] = []
    /// Numbers waiting for this player's answer.
    @Published private(set) var inbox: [Gift] = []
    /// A friend accepted a number: shown for a moment.
    @Published var news: Line?
    @Published private(set) var adding = false
    /// Players asking to be friends, waiting for this player's answer.
    @Published private(set) var requests: [BoardRow] = []
    /// Players this one asked, still without an answer.
    @Published private(set) var asked: Set<String> = []
    private var asking: [String] = []
    private var askingRows: [String: BoardRow] = [:]
    private static let ignoredKey = "ignoredRequests"

    /// An invite link that was opened, waiting for the player's yes.
    struct Invite: Equatable {
        let code: String
        let name: String
    }
    @Published private(set) var invite: Invite?
    private static let inviteKey = "pendingInvite"

    /// Never shown to players: only keeps one account from reading too much of the database.
    private static let cap = 100

    private struct Pair { let id: String; let other: String; let removedBy: String }
    private var pairs: [Pair] = []
    private var rows: [String: BoardRow] = [:]
    private weak var store: GameStore?
    private var uid: String?
    /// Test lab: pretend friends, so sending and long lists can be tried with one phone.
    private var labFriends: [Friend] = []
    private static func isLab(_ id: String) -> Bool { id.hasPrefix("lab") }

    #if canImport(FirebaseAuth)
    private var listeners: [ListenerRegistration] = []
    private var rowListeners: [ListenerRegistration] = []
    private var db: Firestore { Firestore.firestore() }
    #endif

    // MARK: Coming and going

    /// Starts once the account's game is settled (CloudSave.ready).
    func start(_ store: GameStore, uid: String?) {
        self.store = store
        guard let uid, uid != self.uid else { return }
        stop()
        self.uid = uid
        #if canImport(FirebaseAuth)
        listeners = [
            db.collection("friends").whereField("members", arrayContains: uid)
                .addSnapshotListener { [weak self] snap, _ in
                    Task { @MainActor in
                        guard let self, let snap, self.uid == uid else { return }
                        self.pairs = snap.documents.compactMap { doc in
                            let members = doc.data()["members"] as? [String] ?? []
                            guard let other = members.first(where: { $0 != uid }) else { return nil }
                            return Pair(id: doc.documentID, other: other, removedBy: doc.data()["removedBy"] as? String ?? "")
                        }
                        self.watchRows()
                    }
                },
            db.collection("gifts").whereField("to", isEqualTo: uid)
                .addSnapshotListener { [weak self] snap, _ in
                    Task { @MainActor in
                        guard let self, let snap, self.uid == uid else { return }
                        self.receive(snap.documents.compactMap(Friends.gift).filter { $0.status == "sent" })
                    }
                },
            db.collection("gifts").whereField("from", isEqualTo: uid)
                .addSnapshotListener { [weak self] snap, _ in
                    Task { @MainActor in
                        guard let self, let snap, self.uid == uid else { return }
                        self.settle(snap.documents.compactMap(Friends.gift).filter { $0.status != "sent" })
                    }
                },
            db.collection("requests").whereField("to", isEqualTo: uid)
                .addSnapshotListener { [weak self] snap, _ in
                    Task { @MainActor in
                        guard let self, let snap, self.uid == uid else { return }
                        self.asking = snap.documents.compactMap { $0.data()["from"] as? String }
                        self.showRequests()
                        await self.nameRequests()
                    }
                },
            db.collection("requests").whereField("from", isEqualTo: uid)
                .addSnapshotListener { [weak self] snap, _ in
                    Task { @MainActor in
                        guard let self, let snap, self.uid == uid else { return }
                        self.asked = Set(snap.documents.compactMap { $0.data()["to"] as? String })
                    }
                }
        ]
        Task { await findCode(uid) }
        Task { await readInvite() }
        #endif
    }

    func stop() {
        #if canImport(FirebaseAuth)
        (listeners + rowListeners).forEach { $0.remove() }
        listeners = []
        rowListeners = []
        #endif
        uid = nil
        code = nil
        pairs = []
        rows = [:]
        labFriends = []
        list = []
        requests = []
        asked = []
        asking = []
        askingRows = [:]
        inbox = []
        invite = nil
    }

    #if canImport(FirebaseAuth)
    nonisolated private static func gift(_ doc: QueryDocumentSnapshot) -> Gift? {
        let d = doc.data()
        guard let from = d["from"] as? String, let to = d["to"] as? String,
              let number = d["number"] as? Int, let status = d["status"] as? String else { return nil }
        return Gift(id: doc.documentID, from: from, to: to, number: number,
                    make: d["make"] as? String ?? "", model: d["model"] as? String ?? "",
                    color: d["color"] as? String ?? "",
                    year: (d["year"] as? Int).flatMap { $0 > 0 ? $0 : nil }, status: status)
    }

    /// Follows the friends' board rows live, so a number that was just found is no longer offered.
    private func watchRows() {
        rowListeners.forEach { $0.remove() }
        rowListeners = []
        let ids = pairs.filter { $0.removedBy.isEmpty }.map(\.other).prefix(Friends.cap)
        rows = rows.filter { ids.contains($0.key) }
        rebuild()
        // Firestore takes at most 30 ids in one query.
        for start in stride(from: 0, to: ids.count, by: 30) {
            let chunk = Array(ids.dropFirst(start).prefix(30))
            rowListeners.append(db.collection("players").whereField(FieldPath.documentID(), in: chunk)
                .addSnapshotListener { [weak self] snap, _ in
                    Task { @MainActor in
                        guard let self, let snap, self.uid != nil else { return }
                        for doc in snap.documents { self.rows[doc.documentID] = Online.row(doc) }
                        self.rebuild()
                    }
                })
        }
    }

    // MARK: The code

    /// Look-alike characters are left out, so a code can be read out loud.
    private static let letters = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")

    private func findCode(_ uid: String) async {
        do {
            let mine = try await db.collection("codes").whereField("uid", isEqualTo: uid).limit(to: 1).getDocuments()
            guard self.uid == uid else { return }
            if let old = mine.documents.first { code = old.documentID; return }
            // An existing code can't be taken over (the rules refuse it), so just try another.
            for _ in 0..<4 {
                let new = String((0..<6).map { _ in Friends.letters.randomElement() ?? "A" })
                if (try? await db.collection("codes").document(new).setData(["uid": uid])) != nil {
                    if self.uid == uid { code = new }
                    return
                }
            }
        } catch {}
    }
    #endif

    private func rebuild() {
        list = pairs.filter { $0.removedBy.isEmpty }
            .map { Friend(id: $0.other, pair: $0.id, row: rows[$0.other]) }
            .sorted { $0.name < $1.name }
        store?.noteFriends(list.count)
        list += labFriends
        showRequests()
    }

    // MARK: Friend requests

    enum Relation { case me, friend, asked, asking, none }

    func relation(to player: String) -> Relation {
        if player == uid { return .me }
        if list.contains(where: { $0.id == player }) { return .friend }
        if asking.contains(player) { return .asking }
        return asked.contains(player) ? .asked : .none
    }

    /// A declined request stays hidden on this phone; the other side only sees that it is waiting.
    private func showRequests() {
        let ignored = Set(UserDefaults.standard.stringArray(forKey: Friends.ignoredKey) ?? [])
        requests = asking.filter { id in !ignored.contains(id) && !list.contains { $0.id == id } }
            .compactMap { askingRows[$0] }
    }

    private func nameRequests() async {
        #if canImport(FirebaseAuth)
        for id in asking.prefix(Friends.cap) where askingRows[id] == nil {
            if let doc = try? await db.collection("players").document(id).getDocument(), doc.exists {
                askingRows[id] = Online.row(doc)
            }
        }
        showRequests()
        #endif
    }

    private static let failed = Line(he: "זה לא הצליח. בדקו את החיבור ונסו שוב.", en: "That didn't work. Check your connection and try again.")

    /// Asks another player from the board to be friends. They have to accept.
    func ask(_ player: String) async -> Line {
        let sent = Line(he: "הבקשה נשלחה", en: "Request sent", good: true)
        if Friends.isLab(player) { asked.insert(player); return sent }
        guard let uid else { return Line(he: "צריך להתחבר קודם", en: "Sign in first") }
        if asking.contains(player) { return await acceptRequest(player) }
        #if canImport(FirebaseAuth)
        do {
            if let known = pairs.first(where: { $0.other == player }) {
                guard known.removedBy == uid else { return Line(he: "אי אפשר להוסיף את השחקן הזה.", en: "This player can't be added.") }
                // This player ended the friendship: the old pair is dropped, and the other one is asked again.
                try await db.collection("friends").document(known.id).delete()
            }
            try await db.collection("requests").document("\(uid)_\(player)").setData([
                "from": uid, "to": player, "at": FieldValue.serverTimestamp()
            ])
            return sent
        } catch { return Friends.failed }
        #else
        return Friends.failed
        #endif
    }

    func acceptRequest(_ player: String) async -> Line {
        let done = Line(he: "נוסף לחברים!", en: "Added to your friends!", good: true)
        if Friends.isLab(player) {
            asking.removeAll { $0 == player }
            if let row = askingRows[player] { labFriends.append(Friend(id: player, pair: "", row: row)) }
            rebuild()
            return done
        }
        guard let uid else { return Friends.failed }
        #if canImport(FirebaseAuth)
        do {
            if let known = pairs.first(where: { $0.other == player }) {
                if !known.removedBy.isEmpty { try await db.collection("friends").document(known.id).updateData(["removedBy": ""]) }
            } else {
                guard pairs.count < Friends.cap else { return Line(he: "רשימת החברים מלאה.", en: "Your friends list is full.") }
                let members = [uid, player].sorted()
                try await db.collection("friends").document(members.joined(separator: "_")).setData([
                    "members": members, "by": uid, "code": "", "removedBy": "", "at": FieldValue.serverTimestamp()
                ])
            }
            try? await db.collection("requests").document("\(player)_\(uid)").delete()
            return done
        } catch { return Friends.failed }
        #else
        return Friends.failed
        #endif
    }

    func ignoreRequest(_ player: String) {
        var ignored = Set(UserDefaults.standard.stringArray(forKey: Friends.ignoredKey) ?? [])
        ignored.insert(player)
        UserDefaults.standard.set(Array(ignored), forKey: Friends.ignoredKey)
        showRequests()
    }

    // MARK: Invite links

    /// The page behind the link opens the app, or shows the code to copy.
    static func inviteLink(_ code: String) -> String {
        #if DEBUG
        return "https://talshva.github.io/triplate/invite/?c=\(code)&dev=1"
        #else
        return "https://talshva.github.io/triplate/invite/?c=\(code)"
        #endif
    }

    static func inviteText(_ code: String, _ t: Wording) -> String {
        t("בואו נצוד לוחיות ביחד ב-TriPlate! לחצו כדי להוסיף אותי:\n\(inviteLink(code))",
          "Let's hunt plates together in TriPlate! Tap to add me:\n\(inviteLink(code))")
    }

    /// Finds the code in whatever was pasted: the code alone, the link, or the whole message.
    static func code(in text: String) -> String? {
        let upper = text.uppercased()
        if let inLink = upper.range(of: "[?&]C=[A-Z0-9]{6}", options: .regularExpression) {
            return String(upper[inLink].suffix(6))
        }
        return upper.range(of: "(?<![A-Z0-9])[A-HJKMNP-Z2-9]{6}(?![A-Z0-9])", options: .regularExpression).map { String(upper[$0]) }
    }

    /// The app was opened from an invite. Kept until the player is signed in and playing.
    func open(_ url: URL) {
        guard url.host == "friend", let code = Friends.code(in: url.lastPathComponent) else { return }
        UserDefaults.standard.set(code, forKey: Friends.inviteKey)
        if uid != nil {
            Task { await readInvite() }
        } else if !Online.shared.signedIn {
            news = Line(he: "כדי להוסיף חבר צריך להתחבר, בהגדרות", en: "To add a friend, sign in from Settings")
        }
    }

    private func readInvite() async {
        #if canImport(FirebaseAuth)
        guard let uid, let code = UserDefaults.standard.string(forKey: Friends.inviteKey) else { return }
        do {
            let owner = try await db.collection("codes").document(code).getDocument(source: .server).data()?["uid"] as? String
            var name = ""
            if let owner, owner != uid {
                name = try await db.collection("players").document(owner).getDocument(source: .server).data()?["nickname"] as? String ?? ""
            }
            guard self.uid == uid else { return }
            UserDefaults.standard.removeObject(forKey: Friends.inviteKey)
            if owner == nil {
                news = Line(he: "ההזמנה הזו כבר לא בתוקף.", en: "This invite is no longer valid.")
            } else if owner == uid {
                news = Line(he: "זו ההזמנה שלכם. שלחו אותה לחבר.", en: "This is your own invite. Send it to a friend.")
            } else {
                news = nil
                invite = Invite(code: code, name: name)
            }
        } catch {}  // no connection: the invite is kept for the next time
        #endif
    }

    func answerInvite(_ yes: Bool) {
        guard let invite else { return }
        self.invite = nil
        guard yes else { return }
        Task { @MainActor in news = await add(invite.code) }
    }

    // MARK: Adding and removing

    /// Makes a friend from their code. Both sides see each other at once: giving the code is the consent.
    func add(_ typed: String) async -> Line {
        guard let uid else { return Line(he: "אין חיבור כרגע. נסו שוב.", en: "No connection right now. Try again.") }
        guard let wanted = Friends.code(in: typed) else { return Line(he: "קוד חבר הוא 6 תווים.", en: "A friend code has 6 characters.") }
        guard wanted != code else { return Line(he: "זה הקוד שלכם. שלחו אותו לחבר.", en: "That's your own code. Send it to a friend.") }
        #if canImport(FirebaseAuth)
        adding = true
        defer { adding = false }
        do {
            let doc = try await db.collection("codes").document(wanted).getDocument(source: .server)
            guard let other = doc.data()?["uid"] as? String else {
                return Line(he: "לא מצאנו את הקוד הזה.", en: "We couldn't find that code.")
            }
            let done = Line(he: "נוסף לחברים!", en: "Added to your friends!", good: true)
            if let known = pairs.first(where: { $0.other == other }) {
                if known.removedBy.isEmpty { return Line(he: "אתם כבר חברים.", en: "You're already friends.") }
                guard known.removedBy == uid else { return Line(he: "אי אפשר להוסיף את השחקן הזה.", en: "This player can't be added.") }
                try await db.collection("friends").document(known.id).updateData(["removedBy": ""])
                return done
            }
            guard pairs.count < Friends.cap else {
                return Line(he: "רשימת החברים מלאה.", en: "Your friends list is full.")
            }
            let members = [uid, other].sorted()
            try await db.collection("friends").document(members.joined(separator: "_")).setData([
                "members": members, "by": uid, "code": wanted, "removedBy": "", "at": FieldValue.serverTimestamp()
            ])
            return done
        } catch {
            return Line(he: "ההוספה נכשלה. בדקו את החיבור ונסו שוב.", en: "Couldn't add. Check your connection and try again.")
        }
        #else
        return Line(he: "לא זמין", en: "Not available")
        #endif
    }

    /// The friendship ends for both; only the player who removed can bring it back.
    func remove(_ friend: Friend) {
        if Friends.isLab(friend.id) { labFriends.removeAll { $0.id == friend.id }; rebuild(); return }
        #if canImport(FirebaseAuth)
        guard let uid else { return }
        db.collection("friends").document(friend.pair).updateData(["removedBy": uid])
        #endif
    }

    // MARK: Sending

    /// Friends who need one of these numbers, except those already sent one that is still waiting.
    func wanting(_ numbers: [String]) -> [(friend: Friend, number: Int)] {
        let waiting = store?.outbox ?? []
        return list.compactMap { friend in
            guard let number = friend.needs.first(where: { need in
                numbers.contains(GameStore.label(need)) && !waiting.contains { $0.to == friend.id && $0.number == need }
            }) else { return nil }
            return (friend, number)
        }
    }

    /// Friends who were already sent one of these numbers and haven't answered yet.
    func alreadySent(_ numbers: [String]) -> [Friend] {
        let waiting = store?.outbox ?? []
        return list.filter { friend in waiting.contains { $0.to == friend.id && numbers.contains(GameStore.label($0.number)) } }
    }

    /// Why a number a friend needs can't be sent right now, so the player isn't left wondering.
    func whyNot(_ read: PlateRead) -> Line? {
        guard let store else { return nil }
        for friend in list {
            guard let number = friend.needs.first(where: { read.allNumbers.contains(GameStore.label($0)) }) else { continue }
            let label = GameStore.label(number)
            if store.outbox.contains(where: { $0.to == friend.id && $0.number == number }) {
                return Line(he: "\(label) כבר נשלח ל\(friend.name.afterPrefix) ומחכה לאישור", en: "\(label) was already sent to \(friend.name) and is waiting")
            }
            if !store.canSend(read) {
// No name: several friends may need it, and picking the first of them only confused.
                return Line(he: "הרכב הזה כבר נשלח לחבר. כל רכב נשלח לחבר אחד בלבד.", en: "This car was already sent to a friend. Each car goes to one friend only.")
            }
        }
        return nil
    }

    func send(_ number: Int, from read: PlateRead, car: CarInfo, to friend: Friend) {
        guard let store, let uid else { return }
        #if canImport(FirebaseAuth)
        let place = db.collection("gifts").document()
        guard store.send(number, car: read, to: friend.id, id: place.documentID) else { return }
        if Friends.isLab(friend.id) {
            let gift = Gift(id: place.documentID, from: uid, to: friend.id, number: number, make: "", model: "", color: "", year: nil, status: "accepted")
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                self.settle([gift])
            }
            return
        }
        place.setData([
            "from": uid, "to": friend.id, "pair": friend.pair, "number": number,
            "make": String(car.make.prefix(60)), "model": String(car.model.prefix(60)),
            "color": String(car.color.prefix(40)), "year": car.year ?? 0,
            "status": "sent", "at": FieldValue.serverTimestamp()
        ]) { [weak self] error in
            guard error != nil else { return }
            // Refused (no longer friends): the car is free again.
            Task { @MainActor in self?.store?.settle(place.documentID, accepted: false) }
        }
        #endif
    }

    /// Friends answered: pay for accepted numbers, free the cars of declined ones. Several answers
    /// may be waiting when the app opens, so they are told in one line.
    private func settle(_ gifts: [Gift]) {
        guard let store else { return }
        var paid: [(gift: Gift, points: Int)] = []
        for gift in gifts {
            if let points = store.settle(gift.id, accepted: gift.status == "accepted") { paid.append((gift, points)) }
            #if canImport(FirebaseAuth)
            if !Friends.isLab(gift.to) { db.collection("gifts").document(gift.id).delete() }
            #endif
        }
        let total = paid.reduce(0) { $0 + $1.points }
        // Cars that had already counted for the sender pay nothing.
        let he = total > 0 ? "\n\(total.plus) נק׳" : "", en = total > 0 ? "\n+\(total) pts" : ""
        if paid.count > 1 {
            news = Line(he: "חברים קיבלו \(paid.count) מספרים ששלחתם\(he)",
                        en: "Friends accepted \(paid.count) numbers you sent\(en)", good: true)
        } else if let gift = paid.first?.gift {
            let name = list.first { $0.id == gift.to }?.name ?? ""
            let number = GameStore.label(gift.number)
            news = Line(he: "המספר \(number) התקבל אצל \u{2068}\(name)\u{2069}\(he)", en: "\(name) accepted \(number)\(en)", good: true)
        }
    }

    // MARK: Receiving

    private func receive(_ gifts: [Gift]) {
        guard let store else { return }
        var waiting: [Gift] = inbox.filter { Friends.isLab($0.from) }
        for gift in gifts {
            // Found it alone in the meantime: nothing to ask, and the sender gets the car back.
            if store.needs(gift.number) { waiting.append(gift) } else { answer(gift, "declined") }
        }
        inbox = waiting
    }

    func name(of gift: Gift) -> String { list.first { $0.id == gift.from }?.name ?? "" }

    func accept(_ gift: Gift) {
        let name = name(of: gift)
        inbox.removeAll { $0.id == gift.id }
        guard let store else { return }
        answer(gift, store.receive(gift.number, from: name, car: gift.car) ? "accepted" : "declined")
        recheck()
        // Another gift jumps out right away; only the last one ends with its card. A full lap always celebrates.
        if !inbox.isEmpty, let id = store.celebration, store.card(id)?.lap == nil { store.celebration = nil }
    }

    func decline(_ gift: Gift) {
        inbox.removeAll { $0.id == gift.id }
        answer(gift, "declined")
    }

    /// After any progress, a waiting number may no longer be needed.
    func recheck() {
        guard let store else { return }
        for gift in inbox where !store.needs(gift.number) { decline(gift) }
    }

    private func answer(_ gift: Gift, _ status: String) {
        #if canImport(FirebaseAuth)
        if !Friends.isLab(gift.from) { db.collection("gifts").document(gift.id).updateData(["status": status]) }
        #endif
    }

    // MARK: Account deletion

    func deleteAll(of uid: String) async throws {
        #if canImport(FirebaseAuth)
        var found = try await db.collection("codes").whereField("uid", isEqualTo: uid).getDocuments().documents
        found += try await db.collection("gifts").whereField("from", isEqualTo: uid).getDocuments().documents
        found += try await db.collection("gifts").whereField("to", isEqualTo: uid).getDocuments().documents
        found += try await db.collection("requests").whereField("from", isEqualTo: uid).getDocuments().documents
        found += try await db.collection("requests").whereField("to", isEqualTo: uid).getDocuments().documents
        found += try await db.collection("friends").whereField("members", arrayContains: uid).getDocuments().documents
            // A pair the other player ended stays, or the block would be lifted.
            .filter { ["", uid].contains($0.data()["removedBy"] as? String ?? "") }
        for doc in found { try await doc.reference.delete() }
        #endif
    }

    // MARK: Test lab

    /// A pretend friend hunting `number`; anything sent to them is accepted after a few seconds.
    func labAddFriend(needs number: Int) {
        labFriends.removeAll { $0.id == "lab" }
        labFriends.append(Friend(id: "lab", pair: "", row: BoardRow(id: "lab", nickname: "דנה (בדיקה)", car: "truck",
                                                                    target: number, laps: 0, tiers: [:])))
        rebuild()
    }

    /// Forty pretend friends, a third of them after 345, and two friend requests.
    func labCrowd() {
        labFriends = LabCrowd.players(40).enumerated().map { i, row in
            Friend(id: row.id, pair: "", row: i % 3 != 0 ? row
                   : BoardRow(id: row.id, nickname: row.nickname, car: row.car, target: 345, laps: 0, tiers: row.tiers,
                              points: row.points, finds: row.finds, streak: row.streak, badges: row.badges, gear: row.gear))
        }
        for row in LabCrowd.players(52).suffix(2) {
            asking.append(row.id)
            askingRows[row.id] = row
        }
        rebuild()
        news = Line(he: "נוספו 40 חברי בדיקה. 12-345-90 מציג את בחירת החבר", en: "40 test friends added. 12-345-90 shows the picker", good: true)
    }

    /// Adds the pretend friend and says what to do next, or why it can't work.
    func labStart() {
        guard uid != nil else {
            news = Online.shared.signedIn
                ? Line(he: "החשבון עוד לא סונכרן. בדקו את הגיבוי בהגדרות.", en: "The account isn't synced yet. Check the backup in Settings.")
                : Line(he: "צריך להתחבר קודם", en: "Sign in first")
            return
        }
        labAddFriend(needs: 345)
        news = Line(he: "נוסף חבר בדיקה. הקלידו 12-345-90 מתחת למצלמה", en: "Test friend added. Type 12-345-90 under the camera", good: true)
    }

    #if DEBUG
    /// Automatic tests, which can't sign in.
    func testGifts(_ store: GameStore) {
        self.store = store
        store.useSkip()
        labGift(0)
        labGift(1)
    }
    #endif

    /// A pretend friend sends the number being hunted.
    func labGift(_ number: Int? = nil) {
        guard let store else { return }
        labAddFriend(needs: 345)
        inbox.append(Gift(id: UUID().uuidString, from: "lab", to: uid ?? "", number: number ?? store.target,
                          make: DevLab.fakeCar.make, model: DevLab.fakeCar.model, color: DevLab.fakeCar.color,
                          year: DevLab.fakeCar.year, status: "sent"))
    }
}
