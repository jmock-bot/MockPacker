// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MockPackerTripUI",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "MockPackerTripUI",
            targets: ["MockPackerTripUI"]
        ),
    ],
    dependencies: [
        .package(path: "../MockPackerCore"),
        .package(path: "../MockPackerUIStyle"),
    ],
    targets: [
        .target(
            name: "MockPackerTripUI",
            dependencies: [
                .product(name: "MockPackerCore", package: "MockPackerCore"),
                .product(name: "MockPackerUIStyle", package: "MockPackerUIStyle"),
            ],
            path: "Sources/MockPackerTripUI"
        ),
        .testTarget(name: "MockPackerTripUITests", dependencies: ["MockPackerTripUI"]),
    ]
)
