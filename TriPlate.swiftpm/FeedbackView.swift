import AuthenticationServices
import PhotosUI
import SwiftUI

/// What a message to the developer is about, with the questions that fit it.
enum FeedbackKind: String, CaseIterable, Identifiable {
    case bug, improve, feature, complaint
    var id: String { rawValue }

    var icon: String {
        switch self {
        case .bug: return "ladybug.fill"
        case .improve: return "wrench.and.screwdriver.fill"
        case .feature: return "lightbulb.fill"
        case .complaint: return "exclamationmark.bubble.fill"
        }
    }

    func title(_ t: Wording) -> String {
        switch self {
        case .bug: return t("תקלה", "Bug")
        case .improve: return t("שיפור", "Improvement")
        case .feature: return t("רעיון חדש", "New idea")
        case .complaint: return t("תלונה", "Complaint")
        }
    }

    func question(_ t: Wording) -> String {
        switch self {
        case .bug: return t("מה קרה?", "What happened?")
        case .improve: return t("מה כדאי לשפר?", "What should be better?")
        case .feature: return t("מה הייתם רוצים שיהיה במשחק?", "What would you like the game to have?")
        case .complaint: return t("מה הפריע לכם?", "What bothered you?")
        }
    }

    func followUp(_ t: Wording) -> String {
        switch self {
        case .bug: return t("מה עשיתם רגע לפני?", "What were you doing just before?")
        case .improve: return t("איך הייתם עושים את זה?", "How would you do it?")
        case .feature: return t("למה זה יעזור לכם?", "Why would it help you?")
        case .complaint: return t("מה היה עוזר?", "What would help?")
        }
    }
}

/// A short form to the developer: pick a kind, answer one question, and a second one if you like.
struct FeedbackView: View {
    @ObservedObject private var online = Online.shared
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lang") private var lang = "he"
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("nickname") private var nickname = ""
    @State private var kind = FeedbackKind.bug
    @State private var text = ""
    @State private var more = ""
    @State private var picked: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var sending = false
    @State private var result: Online.Sent?

    private static let limit = 1000

    private var ready: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !sending }

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            Theme.asphalt.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text(t("משוב", "Feedback"))
                            .font(.system(size: 26, weight: .heavy, design: .rounded))
                            .foregroundColor(Theme.chalk)
                        Spacer()
                        Button(t("סגירה", "Close")) { dismiss() }
                            .font(.headline)
                            .foregroundColor(Theme.plate)
                    }
                    if result == .sent || result == .later {
                        thanks(t)
                    } else {
                        form(t)
                    }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .environment(\.layoutDirection, lang == "he" ? .rightToLeft : .leftToRight)
        .preferredColorScheme(appearanceScheme(appearance))
        // A swipe down doesn't throw away what was written.
        .interactiveDismissDisabled(result == nil && (!(text + more).isEmpty || photo != nil))
        .onChange(of: picked) { item in load(item) }
    }

    @ViewBuilder
    private func form(_ t: Wording) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(FeedbackKind.allCases) { item in kindButton(item, t) }
        }
        field(kind.question(t), $text, lines: 4)
        field(kind.followUp(t) + t(" (לא חובה)", " (optional)"), $more, lines: 2)
        photoRow(t)

        if online.signedIn {
            Button { send(t) } label: {
                Text(sending ? t("שולח…", "Sending…") : t("שליחה", "Send"))
                    .font(.headline)
                    .foregroundColor(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Theme.plate.opacity(ready ? 1 : 0.4))
            }
            .buttonStyle(.plain)
            .disabled(!ready)
            if result == .failed {
                Text(t("ההודעה לא נשלחה. נסו שוב.", "The message wasn't sent. Try again."))
                    .font(.subheadline)
                    .foregroundColor(.red)
            }
        } else {
            Text(t("כדי לשלוח צריך להתחבר.", "Sign in to send."))
                .font(.subheadline)
                .foregroundColor(Theme.chalk)
            SignInWithAppleButton(.continue) { online.prepare($0) } onCompletion: { answer in
                online.finish(answer) {}
            }
            .signInWithAppleButtonStyle(.white)
            .frame(height: 46)
            .disabled(online.busy)
        }
        Text(t("נשלחים גם הכינוי, גרסת האפליקציה, דגם הטלפון וגרסת iOS.", "Your nickname, the app version, phone model and iOS version are sent too."))
            .font(.caption)
            .foregroundColor(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// One picture, usually a screenshot. Apple's picker needs no access to the photo library.
    private func photoRow(_ t: Wording) -> some View {
        HStack(spacing: 12) {
            PhotosPicker(selection: $picked, matching: .images) {
                Label(photo == nil ? t("צירוף תמונה", "Attach an image") : t("החלפת התמונה", "Change the image"), systemImage: "photo")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(Theme.chalk)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(Theme.panel)
                    .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
            }
            Spacer(minLength: 0)
            if let photo {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 64, height: 64)
                    .clipped()
                    .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
                Button {
                    self.photo = nil
                    picked = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(Theme.muted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t("הסרת התמונה", "Remove the image"))
            }
        }
    }

    private func load(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task { @MainActor in
            guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data),
                  item == picked else { return }
            photo = FeedbackView.shrink(image)
        }
    }

    /// Redrawn smaller, which also drops the picture's location and camera details.
    private static func shrink(_ image: UIImage) -> UIImage {
        let scale = min(1, 1280 / max(image.size.width, image.size.height, 1))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    }

    /// As a data: address, so it opens in a browser when copied from the Firebase console.
    /// A Firestore document holds up to 1 MB, so a heavy picture gets a lower quality.
    private static func encoded(_ image: UIImage) -> String? {
        for quality in [0.6, 0.4, 0.2] {
            if let jpeg = image.jpegData(compressionQuality: quality), jpeg.count <= 600_000 {
                return "data:image/jpeg;base64," + jpeg.base64EncodedString()
            }
        }
        return nil
    }

    private func thanks(_ t: Wording) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 54))
                .foregroundColor(Theme.go)
            Text(t("תודה!", "Thank you!"))
                .font(.title2.weight(.heavy))
                .foregroundColor(Theme.chalk)
            Text(result == .later
                 ? t("אין כרגע חיבור. ההודעה תישלח כשיהיה אינטרנט.", "No connection right now. The message will go out when you're online.")
                 : t("ההודעה נשלחה.", "Your message was sent."))
                .font(.body)
                .foregroundColor(Theme.chalk.opacity(0.85))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    private func kindButton(_ item: FeedbackKind, _ t: Wording) -> some View {
        let on = item == kind
        return Button { kind = item } label: {
            Label(item.title(t), systemImage: item.icon)
                .font(.subheadline.weight(.bold))
                .foregroundColor(on ? Theme.ink : Theme.chalk)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(on ? Theme.plate : Theme.panel)
                .overlay(Rectangle().stroke(Theme.line, lineWidth: on ? 0 : 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func field(_ title: String, _ value: Binding<String>, lines: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundColor(Theme.chalk)
            TextField("", text: value, axis: .vertical)
                .lineLimit(lines...10)
                .foregroundColor(Theme.chalk)
                .padding(12)
                .background(Theme.panel)
                .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
                .accessibilityLabel(title)
                .onChange(of: value.wrappedValue) { new in
                    if new.count > FeedbackView.limit { value.wrappedValue = String(new.prefix(FeedbackView.limit)) }
                }
        }
    }

    private func send(_ t: Wording) {
        sending = true
        result = nil
        Task { @MainActor in
            result = await online.sendFeedback(kind: kind.rawValue,
                                               text: text.trimmingCharacters(in: .whitespacesAndNewlines),
                                               more: more.trimmingCharacters(in: .whitespacesAndNewlines),
                                               nickname: nickname, lang: lang,
                                               photo: photo.flatMap(FeedbackView.encoded))
            sending = false
            if result != .failed { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        }
    }
}
