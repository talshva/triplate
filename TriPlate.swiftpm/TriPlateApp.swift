import SwiftUI

@main
struct TriPlateApp: App {
    @StateObject private var store = GameStore()
    @StateObject private var drive = DriveMonitor()

    init() { Online.configure() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(drive)
                .onAppear { drive.start() }
        }
    }
}
