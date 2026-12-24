// swift-tools-version: 6.0
import PackageDescription

// Owner: Muse, issue #19 (MP-IOS-008).
//
// No package dependencies yet: MockPackerContracts (#14) and
// MockPackerUIStyle (#18) do not exist on ios/integration at the 53d9028
// baseline, and this package must not create another owner's directory.
// The service protocols in Services.swift are the provisional contract
// surface; when #14 lands they move to MockPackerContracts and this
// manifest gains the Contracts/Core/UIStyle dependencies the ADR allows.
// macOS is listed only so the Foundation-level models and tests can run
// without a simulator; the product target is iOS 17+.
let package = Package(
    name: "MockPackerCollaborationUI",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "MockPackerCollaborationUI", targets: ["MockPackerCollaborationUI"])],
    targets: [
        .target(name: "MockPackerCollaborationUI"),
        .testTarget(
            name: "MockPackerCollaborationUITests",
            dependencies: ["MockPackerCollaborationUI"]
        ),
    ]
)
