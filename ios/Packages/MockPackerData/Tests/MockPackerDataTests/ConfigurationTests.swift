import XCTest

@testable import MockPackerData

final class ConfigurationTests: XCTestCase {
  func testConfiguration() throws {
    let good = URL(string: "https://staging.invalid")!
    for bad in ["http://test.invalid", "https://test.invalid/path", "https://name@test.invalid"] {
      XCTAssertThrowsError(
        try Environment(
          project: good, netlify: URL(string: bad)!, publishableKey: "sb_publishable_fixture"))
    }
    XCTAssertThrowsError(
      try Environment(project: good, netlify: good, publishableKey: "not_publishable"))
  }
}
