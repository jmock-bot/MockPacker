import Foundation
import MockPackerContracts
import Testing
@testable import MockPackerShell

struct AppConfigurationTests {
    private func configuration(_ changes: [String: String?] = [:]) throws(AppConfiguration.Problem) -> AppConfiguration {
        var info: [String: Any] = [
            "MPEnvironment": "staging", "MPURLScheme": "MockPacker-Dev",
            "MPSupabaseHost": "abcdefghijklmnopqrst.supabase.co", "MPSupabasePublishableKey": "sb_publishable_test",
        ]
        for (key, value) in changes { info[key] = value }
        return try AppConfiguration(info: info)
    }

    @Test func readsStaging() throws {
        let c = try configuration()
        #expect(c.backend == .staging(url: URL(string: "https://abcdefghijklmnopqrst.supabase.co")!, publishableKey: "sb_publishable_test"))
        #expect(c.urlScheme == "mockpacker-dev")
    }

    @Test func previewNeedsNoServer() throws {
        #expect(try configuration(["MPEnvironment": "preview", "MPSupabaseHost": "", "MPSupabasePublishableKey": ""]).backend == .preview)
    }

    @Test(arguments: ["ffvipaaexshkqqsmhvxf.supabase.co", "FFVIPAAEXSHKQQSMHVXF.supabase.co"])
    func refusesProduction(host: String) {
        #expect(throws: AppConfiguration.Problem.productionNotAllowed) { try configuration(["MPSupabaseHost": host]) }
    }

    private func local(_ host: String, key: String = "sb_publishable_test", allowed: Bool = true) throws(AppConfiguration.Problem) -> AppConfiguration {
        try AppConfiguration(info: [
            "MPEnvironment": "local", "MPURLScheme": "mockpacker-dev", "MPSupabaseHost": host, "MPSupabasePublishableKey": key,
        ], allowsLocalServer: allowed)
    }

    @Test(arguments: ["127.0.0.1:54321", "localhost:54321", "Js-MacBook.local:54321"])
    func readsLocalServers(host: String) throws {
        #expect(try local(host).backend == .local(url: URL(string: "http://\(host.lowercased())")!, publishableKey: "sb_publishable_test"))
    }

    @Test(arguments: ["ffvipaaexshkqqsmhvxf.supabase.co", "example.com", "evil.example/x.local", "a.local.example.com", "me@x.local", "10.0.0.5:54321"])
    func localNeverMeansTheInternet(host: String) {
        #expect(throws: AppConfiguration.Problem.invalidHost) { try local(host) }
    }

    @Test func localIsOnlyForDebugBuilds() {
        #expect(throws: AppConfiguration.Problem.localNotAllowed) { try local("127.0.0.1:54321", allowed: false) }
        #expect(throws: AppConfiguration.Problem.notAPublishableKey) { try local("127.0.0.1:54321", key: "sb_secret_x") }
    }

    @Test func refusesBadValues() {
        #expect(throws: AppConfiguration.Problem.notAPublishableKey) { try configuration(["MPSupabasePublishableKey": "sb_secret_x"]) }
        #expect(throws: AppConfiguration.Problem.invalidHost) { try configuration(["MPSupabaseHost": "evil.example/x.supabase.co"]) }
        #expect(throws: AppConfiguration.Problem.missing("MPSupabaseHost")) { try configuration(["MPSupabaseHost": ""]) }
        #expect(throws: AppConfiguration.Problem.unknownEnvironment("production")) { try configuration(["MPEnvironment": "production"]) }
    }
}

struct DeepLinkTests {
    static let code = "0123456789abcdef0123456789abcdef"

    @Test(arguments: [
        "https://mockpacker.com/join/\(code)", "https://MockPacker.netlify.app/join/\(code)/",
        "mockpacker-dev://join/\(code)", "https://mockpacker.com/join/0123456789abcdef01",
    ])
    func opensInvitations(text: String) throws {
        guard case .invite = DeepLink(try #require(URL(string: text)), scheme: "mockpacker-dev") else {
            Issue.record("Not recognized"); return
        }
    }

    @Test(arguments: [
        "http://mockpacker.com/join/\(code)", "https://evil.example/join/\(code)", "https://mockpacker.com.evil.example/join/\(code)",
        "https://user@mockpacker.com/join/\(code)", "https://mockpacker.com:8443/join/\(code)", "https://mockpacker.com/join/short",
        "https://mockpacker.com/join/\(code)/extra", "https://mockpacker.com/trips", "https://mockpacker.com/auth/callback?code=x",
        "other-app://join/\(code)", "mockpacker-dev://auth/other", "mockpacker-dev://callback/auth", "javascript:alert(1)",
    ])
    func ignoresEverythingElse(text: String) throws {
        #expect(DeepLink(try #require(URL(string: text)), scheme: "mockpacker-dev") == nil)
    }

    @Test func opensSignInLinks() throws {
        let callback = try #require(URL(string: "mockpacker-dev://auth/callback?code=abc"))
        let reset = try #require(URL(string: "mockpacker-dev://auth/reset?code=abc"))
        #expect(DeepLink(callback, scheme: "mockpacker-dev") == .signIn(callback))
        #expect(DeepLink(reset, scheme: "mockpacker-dev") == .passwordReset(reset))
    }

    @Test func neverPrintsInviteCodes() throws {
        let link = DeepLink.invite(try InviteCode(Self.code))
        for text in ["\(link)", String(reflecting: link)] { #expect(!text.contains(Self.code)) }
    }
}
