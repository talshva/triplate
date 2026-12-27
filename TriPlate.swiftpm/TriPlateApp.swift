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
        #if DEBUG
        TestStart.prepare()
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

#if DEBUG
/// Automatic tests start the app in a known state. Never part of the real app.
enum TestStart {
    static func prepare() {
        let env = ProcessInfo.processInfo.environment
        guard let mode = env["TRIPLATE_TEST"] else { return }
        let defaults = UserDefaults.standard
        if let id = Bundle.main.bundleIdentifier { defaults.removePersistentDomain(forName: id) }
        defaults.set(env["TRIPLATE_LANG"] ?? "en", forKey: "lang")
        guard ["playing", "rare", "gift", "gear", "hundred", "offline"].contains(mode) else { return }
        for key in ["welcomeDone", "termsAccepted", "introSeen", "devMode"] { defaults.set(true, forKey: key) }
        defaults.set("Tester", forKey: "nickname")
        // Every made-up plate is answered as a real car, without the network.
        DevLab.shared.registry = mode == "rare" ? .foundRare : mode == "hundred" ? .foundOld : mode == "offline" ? .offline : .found
    }
}
#endif
