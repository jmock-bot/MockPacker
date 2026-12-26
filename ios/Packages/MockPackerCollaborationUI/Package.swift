// swift-tools-version: 6.0
import PackageDescription

// Owner: Muse, issue #19 (MP-IOS-008).
//
// macOS is listed so the Foundation-level models, parser, and tests can run
// cleanly on both macOS and Linux; the product target is iOS 17+.
let package = Package(
    name: "MockPackerCollaborationUI",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "MockPackerCollaborationUI", targets: ["MockPackerCollaborationUI"])],
    dependencies: [
        .package(path: "../MockPackerCore"),
        .package(path: "../MockPackerUIStyle"),
    ],
    targets: [
        .target(
            name: "MockPackerCollaborationUI",
            dependencies: [
                .product(name: "MockPackerCore", package: "MockPackerCore"),
                .product(name: "MockPackerUIStyle", package: "MockPackerUIStyle"),
            ]
        ),
        .testTarget(
            name: "MockPackerCollaborationUITests",
            dependencies: [
                "MockPackerCollaborationUI",
                .product(name: "MockPackerCore", package: "MockPackerCore"),
            ]
        ),
    ]
)
