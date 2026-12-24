import MockPackerShell
import SwiftUI

@main
struct MockPackerApp: App {
    @Environment(\.scenePhase) private var scenePhase
    private let startup = AppComposition.start()

    var body: some Scene {
        WindowGroup {
            switch startup {
            case .success(let composition):
                RootView(backend: composition.backend, isPreview: composition.isPreview)
                    .environment(composition.model)
                    .task { await composition.model.restoreSession() }
                    .onOpenURL { url in Task { await composition.model.open(url) } }
                    .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                        guard let url = activity.webpageURL else { return }
                        Task { await composition.model.open(url) }
                    }
                    .onChange(of: scenePhase) { _, phase in
                        guard phase == .active else { return }
                        Task { await composition.model.refreshSession() }
                    }
            case .failure(let problem):
                ContentUnavailableView(
                    "This build isn’t set up", systemImage: "wrench.and.screwdriver", description: Text(problem.explanation)
                )
            }
        }
    }
}
