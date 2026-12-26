import Foundation

/// Which backend this build talks to. Values come from Info.plist, which Xcode
/// fills in from `Config/*.xcconfig`.
public struct AppConfiguration: Equatable, Sendable {
    public enum Backend: Equatable, Sendable {
        /// No server. Accounts and trips are samples.
        case preview
        case staging(url: URL, publishableKey: String)
        /// A throwaway Supabase on the developer's own computer.
        case local(url: URL, publishableKey: String)
    }

    public enum Problem: Error, Equatable {
        case missing(String)
        case unknownEnvironment(String)
        case invalidHost
        case notAPublishableKey
        case productionNotAllowed
        case localNotAllowed
    }

    public let backend: Backend
    /// The custom URL scheme that brings people back from sign-in emails.
    public let urlScheme: String

    /// The live website's Supabase project. Allowing it takes the owner's approval
    /// and a reviewed change here; a setting alone must never be enough.
    static let productionHost = "ffvipaaexshkqqsmhvxf.supabase.co"

    /// - Parameter allowsLocalServer: Only for debug builds, because a local server has no encryption.
    public init(info: [String: Any], allowsLocalServer: Bool = false) throws(Problem) {
        func value(_ key: String) throws(Problem) -> String {
            guard let text = info[key] as? String, !text.isEmpty else { throw .missing(key) }
            return text
        }

        urlScheme = try value("MPURLScheme").lowercased()
        switch try value("MPEnvironment") {
        case "preview":
            backend = .preview
        case "staging":
            let host = try value("MPSupabaseHost").lowercased()
            let key = try value("MPSupabasePublishableKey")
            guard host != Self.productionHost else { throw .productionNotAllowed }
            guard host.wholeMatch(of: /[a-z0-9-]+\.supabase\.co/) != nil, let url = URL(string: "https://\(host)")
            else { throw .invalidHost }
            guard key.hasPrefix("sb_publishable_") else { throw .notAPublishableKey }
            backend = .staging(url: url, publishableKey: key)
        case "local":
            guard allowsLocalServer else { throw .localNotAllowed }
            let host = try value("MPSupabaseHost").lowercased()
            let key = try value("MPSupabasePublishableKey")
            guard host.wholeMatch(of: /(127\.0\.0\.1|localhost|[a-z0-9-]+\.local)(:[0-9]{1,5})?/) != nil,
                  let url = URL(string: "http://\(host)")
            else { throw .invalidHost }
            guard key.hasPrefix("sb_publishable_") else { throw .notAPublishableKey }
            backend = .local(url: url, publishableKey: key)
        case let other:
            throw .unknownEnvironment(other)
        }
    }
}
