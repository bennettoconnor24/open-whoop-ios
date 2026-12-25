// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "OpenWhoopCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "OpenWhoopCore",
            targets: ["OpenWhoopCore"]
        )
    ],
    targets: [
        .target(
            name: "OpenWhoopCore",
            path: "Sources/OpenWhoopCore"
        ),
        .testTarget(
            name: "OpenWhoopCoreTests",
            dependencies: ["OpenWhoopCore"],
            path: "Tests/OpenWhoopCoreTests"
        )
    ]
)
