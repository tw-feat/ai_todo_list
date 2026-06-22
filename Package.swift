// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "AIToDoRPG",
    platforms: [
        .macOS(.v13),
        .iOS(.v17)
    ],
    products: [
        .library(name: "TodoRPGCore", targets: ["TodoRPGCore"])
    ],
    targets: [
        .target(name: "TodoRPGCore"),
        .testTarget(
            name: "TodoRPGCoreTests",
            dependencies: ["TodoRPGCore"]
        )
    ]
)
