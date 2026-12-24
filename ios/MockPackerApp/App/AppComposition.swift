import Foundation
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
            case .noLiveServices: "MockPackerData has no live services yet. Set MP_ENVIRONMENT to preview."
            }
        }
    }

    let model: AppModel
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
            return .success(AppComposition(model: model, isPreview: true))
        case .staging:
            // Connect the MockPackerData services here (issue #22). Never fall back to
            // the preview client: it would look like a working sign-in.
            return .failure(.noLiveServices)
        }
    }
}
