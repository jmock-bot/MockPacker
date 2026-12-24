import Foundation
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
        let link = DeepLink.invite(try #require(InviteCode(Self.code)))
        var dumped = ""
        dump(link, to: &dumped)
        for text in ["\(link)", String(reflecting: link), dumped] { #expect(!text.contains(Self.code)) }
    }
}
