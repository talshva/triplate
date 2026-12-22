import SwiftUI
import AuthenticationServices
import CryptoKit
#if canImport(FirebaseAuth)
import FirebaseCore
@preconcurrency import FirebaseAuth
@preconcurrency import FirebaseFirestore
#endif

/// One row of the online board.
struct BoardRow: Identifiable, Equatable {
    let id: String
    let nickname: String
    let car: String
    let target: Int
    let laps: Int
    let tiers: [String: Int]
}

/// The opt-in online board: Sign in with Apple, then the player's progress (lap medals, the number
/// being hunted, rare plates per tier) is published to Firestore under players/{uid}.
/// Built only in the Xcode project (it has Firebase); the old Playground package compiles without it.
@MainActor
final class Online: ObservableObject {
    static let shared = Online()

    @Published private(set) var uid: String?
    @Published private(set) var board: [BoardRow] = []
    @Published var problem: String?
    @Published private(set) var busy = false

    var available: Bool {
        #if canImport(FirebaseAuth)
        return FirebaseApp.app() != nil
        #else
        return false
        #endif
    }
    var signedIn: Bool { uid != nil }

    /// The nonce for the Apple request; Firebase checks its hash inside Apple's token.
    private var nonce = ""
    #if canImport(FirebaseAuth)
    private var listener: ListenerRegistration?
    private var authHandle: AuthStateDidChangeListenerHandle?
    #endif

    /// The Dev app talks to the triplate-dev project, the real app to triplate-307f6.
    static func configure() {
        #if canImport(FirebaseAuth)
        #if DEBUG
        let name = "GoogleService-Info-Dev"
        #else
        let name = "GoogleService-Info-Prod"
        #endif
        guard FirebaseApp.app() == nil,
              let path = Bundle.main.path(forResource: name, ofType: "plist"),
              let options = FirebaseOptions(contentsOfFile: path) else { return }
        FirebaseApp.configure(options: options)
        shared.start()
        #endif
    }

    private func start() {
        #if canImport(FirebaseAuth)
        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in self?.uid = user?.uid }
        }
        listen()
        #endif
    }

    // MARK: Sign in with Apple

    func prepare(_ request: ASAuthorizationAppleIDRequest) {
        nonce = Online.randomNonce()
        request.requestedScopes = []
        request.nonce = Online.sha256(nonce)
    }

    func finish(_ result: Result<ASAuthorization, Error>, then publish: @escaping () -> Void) {
        #if canImport(FirebaseAuth)
        switch result {
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code != .canceled { problem = error.localizedDescription }
        case .success(let auth):
            guard let apple = auth.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = apple.identityToken,
                  let token = String(data: tokenData, encoding: .utf8) else {
                problem = "Apple sign-in returned no token"
                return
            }
            let credential = OAuthProvider.appleCredential(withIDToken: token, rawNonce: nonce, fullName: nil)
            busy = true
            Auth.auth().signIn(with: credential) { [weak self] result, error in
                Task { @MainActor in
                    self?.busy = false
                    if let error { self?.problem = error.localizedDescription; return }
                    self?.uid = result?.user.uid
                    publish()
                }
            }
        }
        #endif
    }

    // MARK: Publishing

    /// Writes the player's row. The rank sorts the board: lap medals first, then the number hunted.
    func publish(nickname: String, car: String, target: Int, laps: Int, tiers: [String: Int]) {
        #if canImport(FirebaseAuth)
        guard let uid else { return }
        let name = String(nickname.trimmingCharacters(in: .whitespaces).prefix(24))
        guard !name.isEmpty else { return }
        let t = min(max(target, 0), 1000), l = min(max(laps, 0), 100)
        Firestore.firestore().collection("players").document(uid).setData([
            "nickname": name,
            "car": String(car.prefix(20)),
            "target": t,
            "laps": l,
            "rank": l * 1000 + t,
            "tiers": tiers,
            "updatedAt": FieldValue.serverTimestamp()
        ]) { [weak self] error in
            if let error { Task { @MainActor in self?.problem = error.localizedDescription } }
        }
        #endif
    }

    /// The top 100, live.
    private func listen() {
        #if canImport(FirebaseAuth)
        listener?.remove()
        listener = Firestore.firestore().collection("players")
            .order(by: "rank", descending: true)
            .limit(to: 100)
            .addSnapshotListener { [weak self] snap, error in
                Task { @MainActor in
                    if let error { self?.problem = error.localizedDescription; return }
                    self?.board = (snap?.documents ?? []).map { doc in
                        let d = doc.data()
                        return BoardRow(id: doc.documentID,
                                        nickname: d["nickname"] as? String ?? "",
                                        car: d["car"] as? String ?? "truck",
                                        target: d["target"] as? Int ?? 0,
                                        laps: d["laps"] as? Int ?? 0,
                                        tiers: d["tiers"] as? [String: Int] ?? [:])
                    }
                }
            }
        #endif
    }

    /// Leaving the board removes the row and the account (Apple requires an in-app way to delete it).
    func leave() {
        #if canImport(FirebaseAuth)
        guard let uid = Auth.auth().currentUser?.uid else { return }
        busy = true
        Firestore.firestore().collection("players").document(uid).delete { [weak self] _ in
            Auth.auth().currentUser?.delete { error in
                Task { @MainActor in
                    self?.busy = false
                    if error != nil { try? Auth.auth().signOut() }
                    self?.uid = nil
                }
            }
        }
        #endif
    }

    // MARK: Helpers

    private static func randomNonce(length: Int = 32) -> String {
        let chars = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var out = ""
        while out.count < length {
            var byte: UInt8 = 0
            if SecRandomCopyBytes(kSecRandomDefault, 1, &byte) == errSecSuccess, Int(byte) < chars.count * 4 {
                out.append(chars[Int(byte) % chars.count])
            }
        }
        return out
    }

    private static func sha256(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

/// Tier counts as stored online.
extension RareTierCounts {
    static func online(_ cards: [CarCard]) -> [String: Int] {
        let c = counts(cards)
        return ["legendary": c[.legendary] ?? 0, "veryRare": c[.veryRare] ?? 0,
                "rare": c[.rare] ?? 0, "uncommon": c[.uncommon] ?? 0]
    }
}
