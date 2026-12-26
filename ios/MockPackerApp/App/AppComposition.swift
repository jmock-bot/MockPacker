import Foundation
import MockPackerContracts
import MockPackerData
import MockPackerShell

/// Creates the services and hands them to the app. This is the only place that
/// chooses implementations: feature packages receive theirs through protocols.
@MainActor
struct AppComposition {
    enum Problem: Error {
        case configuration(AppConfiguration.Problem)
        case server

        var explanation: String {
            switch self {
            case .configuration(let problem): "Check Config/Local.xcconfig: \(problem)"
            case .server: "Check the server settings in Config/Local.xcconfig."
            }
        }
    }

    let model: AppModel
    let backend: (SignedInUser) -> TripBackend
    let notice: String

    static func start() -> Result<AppComposition, Problem> {
        #if DEBUG
        let allowsLocalServer = true
        #else
        let allowsLocalServer = false
        #endif
        let configuration: AppConfiguration
        do {
            configuration = try AppConfiguration(info: Bundle.main.infoDictionary ?? [:], allowsLocalServer: allowsLocalServer)
        } catch {
            return .failure(.configuration(error))
        }
        // Never fall back to the preview client: it would look like a working sign-in.
        do {
            switch configuration.backend {
            case .preview:
                let model = AppModel(auth: PreviewAuthClient(), urlScheme: configuration.urlScheme)
                return .success(AppComposition(
                    model: model, backend: TripBackend.sample, notice: "Preview build. Not connected to real accounts."
                ))
            case .staging(let url, let key):
                return .success(try live(Environment(project: url, netlify: nil, publishableKey: key), configuration))
            case .local(let url, let key):
                return .success(try live(Environment(local: url, publishableKey: key), configuration))
            }
        } catch {
            return .failure(.server)
        }
    }

    private static func live(_ environment: Environment, _ configuration: AppConfiguration) throws -> AppComposition {
        guard let callback = URL(string: "\(configuration.urlScheme)://auth/callback") else { throw Problem.server }
        let session = NativeSession(environment: environment, callback: callback)
        // Apple and Google need the owner's provider accounts, so their buttons stay hidden.
        let auth = NativeAuth(session: session) { _, _ in throw RepositoryError.missingCapability }
        return AppComposition(
            model: AppModel(auth: auth, urlScheme: configuration.urlScheme, identityProviders: []),
            backend: { user in
                let services = LiveTripServices(userID: user.id, session: session)
                let receipts = URL.applicationSupportDirectory.appending(path: "TripRequests", directoryHint: .isDirectory)
                return TripBackend(
                    services: { try await services.services(for: $0) },
                    creation: TripCreation(userID: user.id, directory: receipts, server: services)
                )
            },
            notice: "Test server. Your MockPacker website account and trips aren’t here."
        )
    }
}
