// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MockPackerCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "MockPackerCore", targets: ["MockPackerCore"])],
    targets: [
        .target(name: "MockPackerCore"),
        .testTarget(name: "MockPackerCoreTests", dependencies: ["MockPackerCore"]),
    ]
)
