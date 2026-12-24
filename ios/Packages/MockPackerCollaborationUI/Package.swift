// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MockPackerCollaborationUI",
    platforms: [.iOS(.v17)],
    products: [.library(name: "MockPackerCollaborationUI", targets: ["MockPackerCollaborationUI"])],
    dependencies: [
        .package(path: "../MockPackerContracts"),
        .package(path: "../MockPackerUIStyle"),
    ],
    targets: [
        .target(name: "MockPackerCollaborationUI", dependencies: ["MockPackerContracts", "MockPackerUIStyle"]),
    ]
)
