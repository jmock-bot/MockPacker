import Foundation
import MockPackerContracts
import MockPackerShell

/// Creates the services and hands them to the app. This is the only place that
/// chooses implementations: feature packages receive theirs through protocols.
@MainActor
struct AppComposition {
    enum Problem: Error {
        case configuration(AppConfiguration.Problem)
        case noLiveServices

        var explanation: String {
            switch self {
            case .configuration(let problem): "Check Config/Local.xcconfig: \(problem)"
            case .noLiveServices: "This build has no server to connect to yet. Set MP_ENVIRONMENT to preview."
            }
        }
    }

    let model: AppModel
    let backend: (SignedInUser) -> TripBackend
    let isPreview: Bool

    static func start() -> Result<AppComposition, Problem> {
        let configuration: AppConfiguration
        do {
            configuration = try AppConfiguration(info: Bundle.main.infoDictionary ?? [:])
        } catch {
            return .failure(.configuration(error))
        }
        switch configuration.backend {
        case .preview:
            let model = AppModel(auth: PreviewAuthClient(), urlScheme: configuration.urlScheme)
            return .success(AppComposition(model: model, backend: TripBackend.sample, isPreview: true))
        case .staging:
            // Connect NativeAuth and NativeRepositories from MockPackerData here once there
            // is a server to test against. Never fall back to the preview client: it would
            // look like a working sign-in.
            return .failure(.noLiveServices)
        }
    }
}
