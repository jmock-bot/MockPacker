// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "MockPackerContracts",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "MockPackerContracts", targets: ["MockPackerContracts"])],
    targets: [
        .target(name: "MockPackerContracts"),
        .testTarget(name: "MockPackerContractsTests", dependencies: ["MockPackerContracts"], resources: [.process("Fixtures")]),
    ]
)
