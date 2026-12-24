// swift-tools-version: 6.1
import PackageDescription

let package = Package(
  name: "MockPackerData", platforms: [.iOS(.v17), .macOS(.v14)],
  products: [.library(name: "MockPackerData", targets: ["MockPackerData"])],
  dependencies: [
    .package(path: "../MockPackerContracts"), .package(path: "../MockPackerCore"),
    .package(url: "https://github.com/apple/swift-crypto.git", from: "4.5.2"),
    .package(url: "https://github.com/supabase/supabase-swift.git", exact: "2.56.0"),
  ],
  targets: [
    .systemLibrary(name: "CSQLite", providers: [.apt(["libsqlite3-dev"])]),
    .target(
      name: "MockPackerData",
      dependencies: [
        "CSQLite", "MockPackerContracts", "MockPackerCore",
        .product(name: "Crypto", package: "swift-crypto"),
        .product(name: "Supabase", package: "supabase-swift"),
      ]),
    .testTarget(
      name: "MockPackerDataTests",
      dependencies: ["MockPackerData", "MockPackerContracts", "MockPackerCore"]),
  ])
