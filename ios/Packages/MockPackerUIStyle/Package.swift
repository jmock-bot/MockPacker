// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MockPackerUIStyle",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "MockPackerUIStyle",
            targets: ["MockPackerUIStyle"]
        ),
    ],
    targets: [
        .target(
            name: "MockPackerUIStyle",
            path: "Sources/MockPackerUIStyle"
        ),
    ]
)
