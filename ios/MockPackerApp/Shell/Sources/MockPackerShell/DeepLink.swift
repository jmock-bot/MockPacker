import Foundation

/// A trip invitation code. It works like a password until it is used, so printing
/// or logging one never shows its value.
public struct InviteCode: Hashable, Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public let value: String

    /// Accepts the codes the database creates: lowercase hex, 18 or 32 characters.
    public init?(_ text: String) {
        guard text.wholeMatch(of: /[0-9a-f]{18}|[0-9a-f]{32}/) != nil else { return nil }
        value = text
    }

    public var description: String { "InviteCode(hidden)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: []) }
}

/// The only links the app acts on. Anything else is ignored.
public enum DeepLink: Equatable, Sendable {
    /// `https://<website>/join/<code>` or `<scheme>://join/<code>`
    case invite(InviteCode)
    /// `<scheme>://auth/callback`, from a confirmation or sign-in email
    case signIn(URL)
    /// `<scheme>://auth/reset`, from a password reset email
    case passwordReset(URL)

    static let websiteHosts: Set<String> = ["mockpacker.com", "www.mockpacker.com", "mockpacker.netlify.app"]

    public init?(_ url: URL, scheme appScheme: String) {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              parts.user == nil, parts.password == nil, parts.port == nil,
              let scheme = parts.scheme?.lowercased(), let host = parts.host?.lowercased()
        else { return nil }
        let path = parts.path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)

        if scheme == "https", Self.websiteHosts.contains(host), path.count == 2, path[0] == "join",
           let code = InviteCode(path[1]) {
            self = .invite(code)
        } else if scheme == appScheme, host == "join", path.count == 1, let code = InviteCode(path[0]) {
            self = .invite(code)
        } else if scheme == appScheme, host == "auth", path == ["callback"] {
            self = .signIn(url)
        } else if scheme == appScheme, host == "auth", path == ["reset"] {
            self = .passwordReset(url)
        } else {
            return nil
        }
    }
}
