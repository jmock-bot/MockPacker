import Foundation
import MockPackerContracts
import Supabase
import XCTest

@testable import MockPackerData

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

private final class MemoryStorage: AuthLocalStorage, @unchecked Sendable {
  private let lock = NSLock()
  private var values = [String: Data]()
  func store(key: String, value: Data) { lock.withLock { values[key] = value } }
  func retrieve(key: String) -> Data? { lock.withLock { values[key] } }
  func remove(key: String) { lock.withLock { values[key] = nil } }
}
private final class LocalSDK: URLProtocol, @unchecked Sendable {
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func stopLoading() {}
  override func startLoading() {
    let url = request.url!
    let status: Int
    let body: String
    switch url.path {
    case "/auth/v1/token":
      status = 200
      body =
        #"{"access_token":"test-only","token_type":"bearer","expires_in":3600,"expires_at":2100000000,"refresh_token":"test-only","user":{"id":"11111111-1111-4111-8111-111111111111","aud":"authenticated","email":"a@example.invalid","created_at":"2026-01-01T00:00:00Z","updated_at":"2026-01-01T00:00:00Z","app_metadata":{},"user_metadata":{}}}"#
    case "/auth/v1/logout":
      status = 204
      body = ""
    default:
      status = 403
      body = "{}"
    }
    client?.urlProtocol(
      self,
      didReceive: HTTPURLResponse(
        url: url, statusCode: status, httpVersion: nil,
        headerFields: ["Content-Type": "application/json"])!, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Data(body.utf8))
    client?.urlProtocolDidFinishLoading(self)
  }
}
@MainActor final class SDKTests: XCTestCase {
  static func fixtureSession() throws -> NativeSession {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [LocalSDK.self]
    let storage = MemoryStorage()
    let env = try MockPackerData.Environment(
      project: URL(string: "https://mp-test-fixture.supabase.co")!,
      netlify: URL(string: "https://staging.mockpacker.com")!, publishableKey: "sb_publishable_fixture")
    return NativeSession(
      environment: env, callback: URL(string: "mockpacker://auth/callback")!, storage: storage,
      transport: URLSession(configuration: config))
  }
  func testSDKSignInRestoreProviderCancellationAndLogout() async throws {
    let session = try Self.fixtureSession()
    let auth = NativeAuth(session: session) { _, _ in throw CancellationError() }
    do {
      _ = try await auth.signIn(with: .google)
      XCTFail()
    } catch is CancellationError {}
    let user = try await auth.signIn(email: "a@example.invalid", password: "fixture")
    let restored = try await auth.restoreSession()
    XCTAssertEqual(user, restored)
    let gateway = await auth.data()
    let scope = try await gateway.activate()
    XCTAssertEqual(scope.user, user.id)
    try await auth.signOut()
    let after = try await auth.restoreSession()
    XCTAssertNil(after)
    do {
      _ = try await gateway.validate(scope)
      XCTFail()
    } catch ServiceError.staleScope {}
  }

  func testCancelledLoginAfterSessionInstallClearsLocalSession() async throws {
    actor Gate {
      private var started = false
      private var released = false
      private var startWaiter: CheckedContinuation<Void, Never>?
      private var releaseWaiter: CheckedContinuation<Void, Never>?
      func markStarted() {
        started = true
        startWaiter?.resume()
        startWaiter = nil
      }
      func waitUntilStarted() async {
        if started { return }
        await withCheckedContinuation { startWaiter = $0 }
      }
      func waitUntilReleased() async {
        if released { return }
        await withCheckedContinuation { releaseWaiter = $0 }
      }
      func release() {
        released = true
        releaseWaiter?.resume()
        releaseWaiter = nil
      }
    }
    let session = try Self.fixtureSession()
    let gate = Gate()
    let auth = NativeAuth(session: session) { _, s in
      // Commit a valid SDK session, then suspend until cancelled.
      let id = try await s.signIn(email: "a@example.invalid", password: "fixture")
      await gate.markStarted()
      await gate.waitUntilReleased()
      return id
    }
    let task = Task { try await auth.signIn(with: .apple) }
    await gate.waitUntilStarted()
    task.cancel()
    await gate.release()
    do {
      _ = try await task.value
      XCTFail("expected cancellation")
    } catch is CancellationError {}
    let restored = try await auth.restoreSession()
    XCTAssertNil(restored)
  }
}
