// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MockPackerData",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "MockPackerData", targets: ["MockPackerData"])],
    dependencies: [
        .package(path: "../MockPackerContracts"),
    ],
    targets: [
        .target(name: "MockPackerData", dependencies: ["MockPackerContracts"]),
    ]
)
