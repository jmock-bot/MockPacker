// swift-tools-version: 6.0
import PackageDescription

/// App logic with no UI: configuration, session, links and navigation state.
/// Separate from the app target so that `swift test` runs it on Linux too.
let package = Package(
    name: "MockPackerShell",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "MockPackerShell", targets: ["MockPackerShell"])],
    dependencies: [.package(path: "../../Packages/MockPackerContracts")],
    targets: [
        .target(name: "MockPackerShell", dependencies: ["MockPackerContracts"]),
        .testTarget(name: "MockPackerShellTests", dependencies: ["MockPackerShell"]),
    ]
)
