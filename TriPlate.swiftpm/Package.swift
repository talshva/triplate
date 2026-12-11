// swift-tools-version: 5.8

// TriPlate test app. Open this folder (TriPlate.swiftpm) in Xcode, pick your iPhone and press Run.

import PackageDescription
import AppleProductTypes

let package = Package(
    name: "TriPlate",
    platforms: [
        .iOS("16.0")
    ],
    products: [
        .iOSApplication(
            name: "TriPlate",
            targets: ["AppModule"],
            bundleIdentifier: "com.talshva.triplate",
            displayVersion: "0.1",
            bundleVersion: "1",
            appIcon: .placeholder(icon: .car),
            accentColor: .presetColor(.yellow),
            supportedDeviceFamilies: [
                .phone
            ],
            supportedInterfaceOrientations: [
                .portrait
            ],
            capabilities: [
                .camera(purposeString: "TriPlate reads licence plates with the camera. Photos are not saved or uploaded.")
            ]
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: "."
        )
    ]
)
