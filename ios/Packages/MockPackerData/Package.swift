// swift-tools-version: 6.1
import PackageDescription

let package = Package(
  name: "MockPackerData", platforms: [.iOS(.v17), .macOS(.v14)],
  products: [.library(name: "MockPackerData", targets: ["MockPackerData"])],
  dependencies: [.package(url: "https://github.com/supabase/supabase-swift.git", exact: "2.56.0")],
  targets: [
    .systemLibrary(name: "CSQLite", providers: [.apt(["libsqlite3-dev"])]),
    .target(
      name: "MockPackerData",
      dependencies: ["CSQLite", .product(name: "Supabase", package: "supabase-swift")]),
    .testTarget(name: "MockPackerDataTests", dependencies: ["MockPackerData"]),
  ])
