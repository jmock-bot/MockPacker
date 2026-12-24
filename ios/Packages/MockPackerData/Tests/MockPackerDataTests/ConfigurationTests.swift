import XCTest

@testable import MockPackerData

final class ConfigurationTests: XCTestCase {
  func testConfiguration() throws {
    let good = URL(string: "https://mp-test-fixture.supabase.co")!
    XCTAssertThrowsError(
      try Environment(
        project: URL(string: "https://ffvipaaexshkqqsmhvxf.supabase.co")!, netlify: good,
        publishableKey: "sb_publishable_fixture"))
    XCTAssertThrowsError(
      try Environment(
        project: good, netlify: URL(string: "https://mockpacker.com")!,
        publishableKey: "sb_publishable_fixture"))
    let site = URL(string: "https://site.invalid")!
    XCTAssertNoThrow(
      try Environment(project: good, netlify: site, publishableKey: "sb_publishable_fixture"))
    XCTAssertThrowsError(
      try Environment(
        project: URL(string: "https://other.supabase.co")!, netlify: site,
        publishableKey: "sb_publishable_fixture"))
    for bad in [
      "https://arbitrary.invalid", "http://test.invalid", "https://test.invalid/path",
      "https://name@test.invalid",
    ] {
      XCTAssertThrowsError(
        try Environment(
          project: good, netlify: URL(string: bad)!, publishableKey: "sb_publishable_fixture"))
    }
    XCTAssertThrowsError(
      try Environment(project: good, netlify: good, publishableKey: "not_publishable"))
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
