import SwiftUI

@main
struct TriPlateApp: App {
    @StateObject private var store = GameStore()
    @StateObject private var drive = DriveMonitor()

    init() {
        #if !DEBUG
        // The testing tools belong to TriPlate Dev only, even if they were once switched on here.
        UserDefaults.standard.set(false, forKey: "devMode")
        #endif
        Online.configure()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(drive)
                .onAppear { drive.start() }
        }
    }
}
