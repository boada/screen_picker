// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "ScreenPicker",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "ScreenPicker",
            targets: ["ScreenPicker"]
        ),
        .library(
            name: "ScreenPickerCore",
            targets: ["ScreenPickerCore"]
        )
    ],
    targets: [
        .target(
            name: "ScreenPickerCore"
        ),
        .executableTarget(
            name: "ScreenPicker",
            dependencies: ["ScreenPickerCore"]
        ),
        .testTarget(
            name: "ScreenPickerCoreTests",
            dependencies: ["ScreenPickerCore"]
        )
    ]
)
