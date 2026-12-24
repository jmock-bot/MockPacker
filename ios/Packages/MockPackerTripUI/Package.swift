// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MockPackerTripUI",
    platforms: [.iOS(.v17)],
    products: [.library(name: "MockPackerTripUI", targets: ["MockPackerTripUI"])],
    dependencies: [
        .package(path: "../MockPackerContracts"),
        .package(path: "../MockPackerUIStyle"),
    ],
    targets: [
        .target(name: "MockPackerTripUI", dependencies: ["MockPackerContracts", "MockPackerUIStyle"]),
    ]
)
