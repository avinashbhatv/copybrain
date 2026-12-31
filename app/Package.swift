// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CopyBrain",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "CopyBrain", targets: ["CopyBrain"]),
    ],
    dependencies: [
        .package(url: "https://github.com/stephencelis/SQLite.swift.git", from: "0.15.0"),
    ],
    targets: [
        .executableTarget(
            name: "CopyBrain",
            dependencies: [
                .product(name: "SQLite", package: "SQLite.swift"),
            ],
            path: "CopyBrain",
            exclude: ["Info.plist", "CopyBrain.entitlements"],
            resources: [
                .copy("Resources/AppIcon.icns"),
            ]
        ),
        .testTarget(
            name: "CopyBrainTests",
            dependencies: ["CopyBrain"],
            path: "CopyBrainTests"
        ),
    ]
)
