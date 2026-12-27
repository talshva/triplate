import SwiftUI

/// Between 099 and 100, once: the easy start is over. A step up, not a punishment: confetti, and the
/// pairs fade out before the player's eyes.
struct HundredView: View {
    let done: () -> Void
    @EnvironmentObject private var store: GameStore
    @AppStorage("lang") private var lang = "he"
    @AppStorage(GameStore.classicKey) private var classicOnly = false
    @State private var shown = false
    @State private var pair = 1.0

    var body: some View {
        let t = Wording(he: lang == "he")
        return ZStack {
            Color.black.opacity(0.88).ignoresSafeArea()
            ConfettiView(count: 180).ignoresSafeArea().allowsHitTesting(false)
            VStack(spacing: 22) {
                Text(t("המאה הראשונה מאחוריכם!", "The first hundred is done!"))
                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                    .foregroundColor(Theme.plate)
                    .scaleEffect(shown ? 1 : 0.5)
                if classicOnly {
                    Text(t("והכול בשלוש ספרות. ככה ממשיכים.", "And all with three digits. Keep going just like that."))
                        .font(.headline)
                        .foregroundColor(.white)
                } else {
                    VStack(spacing: 10) {
                        PlateView(read: PlateRead(digits: "1234567"), size: 32, highlight: true, pair: pair)
                        PlateView(read: PlateRead(digits: "12345801"), size: 32, highlight: true, pair: pair)
                    }
                    Text(t("עכשיו עולים רמה: רק שלוש ספרות נחשבות. זוג כבר לא.",
                           "Now it steps up: only three digits count. A pair no longer does."))
                        .font(.headline)
                        .foregroundColor(.white)
                    if store.skipped.contains(where: { $0 < 100 }) {
                        Text(t("המספרים עד 099 שדילגתם עליהם עדיין נחשבים גם כזוג.",
                               "Numbers up to 099 that you skipped still count as a pair too."))
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.75))
                    }
                }
                Button(action: done) {
                    Text(t("קדימה, ל-\(store.targetLabel)", "On to \(store.targetLabel)"))
                        .font(.headline)
                        .foregroundColor(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Theme.plate)
                }
                .buttonStyle(.plain)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(28)
            .opacity(shown ? 1 : 0)
        }
        .contentShape(Rectangle())
        .onTapGesture {}
        .onAppear {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.spring(response: 0.55, dampingFraction: 0.6)) { shown = true }
            withAnimation(.easeInOut(duration: 1.1).delay(1.3)) { pair = 0 }
        }
    }
}
