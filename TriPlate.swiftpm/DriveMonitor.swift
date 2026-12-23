import CoreMotion
import Foundation

/// Notices when the phone is in a moving car, using the phone's motion activity
/// (no location). The camera is locked while driving unless the player confirms
/// they are a passenger; that answer holds until the car trip ends.
final class DriveMonitor: ObservableObject {
    @Published private(set) var inCar = false
    @Published var passenger = false

    /// TEMP (testing): pretend to be in a car. Remove before release.
    @Published var simulate = false {
        didSet { update() }
    }

    private let manager = CMMotionActivityManager()
    private var sensedCar = false

    var locked: Bool { inCar && !passenger }

    /// A tiny query: it makes iOS ask for the permission, and answers once the player has.
    func askPermission() async {
        await withCheckedContinuation { (answered: CheckedContinuation<Void, Never>) in
            manager.queryActivityStarting(from: Date(), to: Date(), to: .main) { _, _ in answered.resume() }
        }
    }

    /// Does nothing until the permission question was answered on the permissions screen.
    func start() {
        guard CMMotionActivityManager.isActivityAvailable(),
              CMMotionActivityManager.authorizationStatus() != .notDetermined else { return }
        manager.startActivityUpdates(to: .main) { [weak self] activity in
            guard let self = self, let activity = activity else { return }
            // Ignore low-confidence guesses; a stationary car at a light still counts as in a car.
            if activity.confidence != .low {
                self.sensedCar = activity.automotive
                self.update()
            }
        }
    }

    func stop() {
        manager.stopActivityUpdates()
    }

    private func update() {
        let now = sensedCar || simulate
        if inCar && !now {
            // The trip is over: ask again next time.
            passenger = false
        }
        inCar = now
    }
}
