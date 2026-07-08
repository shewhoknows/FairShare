// swift-tools-version: 5.9

// This package exists so the platform-independent core (Domain + Data) can
// be built and tested WITHOUT Xcode — on Linux CI or with a bare Swift
// toolchain: `swift test`. The iOS app itself is built from
// BillBandit.xcodeproj, which compiles the same files as part of the app
// target. CloudKit/Keychain code is fenced with `#if canImport(...)` so this
// package compiles everywhere.

import PackageDescription

let package = Package(
    name: "BillBanditCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "BillBanditCore", targets: ["BillBanditCore"]),
    ],
    targets: [
        .target(
            name: "BillBanditCore",
            path: "BillBandit",
            sources: ["Domain", "Data"]
        ),
        .testTarget(
            name: "BillBanditCoreTests",
            dependencies: ["BillBanditCore"],
            path: "BillBanditTests"
        ),
    ]
)
