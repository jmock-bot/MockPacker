import XCTest

@testable import MockPackerData

final class ConfigurationTests: XCTestCase {
  func testConfiguration() throws {
    let good = URL(string: "https://mp-test-fixture.supabase.co")!
    let stagingSite = URL(string: "https://staging.mockpacker.com")!
    XCTAssertNoThrow(
      try Environment(
        project: good, netlify: stagingSite, publishableKey: "sb_publishable_fixture"))
    XCTAssertThrowsError(
      try Environment(
        project: URL(string: "https://ffvipaaexshkqqsmhvxf.supabase.co")!, netlify: stagingSite,
        publishableKey: "sb_publishable_fixture"))
    XCTAssertThrowsError(
      try Environment(
        project: good, netlify: URL(string: "https://mockpacker.com")!,
        publishableKey: "sb_publishable_fixture"))
    XCTAssertThrowsError(
      try Environment(
        project: good, netlify: URL(string: "https://attacker.example")!,
        publishableKey: "sb_publishable_fixture"))
    for bad in ["http://staging.mockpacker.com", "https://staging.mockpacker.com/path", "https://name@staging.mockpacker.com"] {
      XCTAssertThrowsError(
        try Environment(
          project: good, netlify: URL(string: bad)!, publishableKey: "sb_publishable_fixture"))
    }
    XCTAssertThrowsError(
      try Environment(project: good, netlify: stagingSite, publishableKey: "not_publishable"))
  }
  func testOnlyExpectedCallbacks() throws {
    let callback = URL(string: "mockpacker://auth/callback")!
    let reset = URL(string: "mockpacker://auth/reset")!
    for valid in [callback, reset] {
      XCTAssertEqual(
        try NativeSession.callbackCode(
          valid.appending(queryItems: [.init(name: "code", value: "sample")]), callback: callback,
          reset: reset), "sample")
    }
    for bad in [
      "other://auth/callback?code=a", "mockpacker://auth/wrong?code=a", "mockpacker://auth/reset",
      "mockpacker://auth/reset?code=a&code=b", "mockpacker://auth/reset#code=a",
    ] {
      XCTAssertThrowsError(
        try NativeSession.callbackCode(URL(string: bad)!, callback: callback, reset: reset))
    }
  }
}
