import AVFoundation
import CoreMotion
import SwiftUI

/// Asks for everything the game needs in one place, before it starts. iOS shows its own question
/// for each permission, so one tap here brings them up one after the other.
struct PermissionsView: View {
    let done: () -> Void
    @EnvironmentObject private var drive: DriveMonitor
    @AppStorage("lang") private var lang = "he"
    @State private var asking = false

    private static var motionUndecided: Bool {
        CMMotionActivityManager.isActivityAvailable() && CMMotionActivityManager.authorizationStatus() == .notDetermined
    }

    /// Only when iOS hasn't asked yet; an answer already given is never asked again.
    static var needed: Bool {
        AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined || motionUndecided
    }

    var body: some View {
        let t = Wording(he: lang == "he")
        return VStack(spacing: 20) {
            HStack {
                Spacer()
                LanguageButton()
            }
            Spacer()
            Text(t("שתי הרשאות ומתחילים", "Two permissions and we start"))
                .font(.largeTitle.weight(.heavy))
                .foregroundColor(Theme.chalk)
                .multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 18) {
                item("camera.fill", t("מצלמה", "Camera"),
                     t("כדי לקרוא לוחיות. בלי מצלמה אי אפשר לשחק.", "To read plates. The game can't work without it."))
                item("car.fill", t("תנועה", "Motion"),
                     t("כדי לכבות את המצלמה בזמן נהיגה. בלי מיקום.", "To switch the camera off while driving. No location."))
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel)
            .overlay(Rectangle().stroke(Theme.line, lineWidth: 1))
            Spacer()
            Button(action: ask) {
                Text(t("המשך", "Continue"))
                    .font(.title3.weight(.bold))
                    .foregroundColor(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Theme.plate)
            }
            .disabled(asking)
        }
        .padding(24)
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

    private func ask() {
        asking = true
        Task { @MainActor in
            _ = await AVCaptureDevice.requestAccess(for: .video)
            if PermissionsView.motionUndecided { await drive.askPermission() }
            drive.start()
            done()
        }
    }
}
