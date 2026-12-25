import MockPackerContracts
import MockPackerShell
import MockPackerUIStyle
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    let backend: (SignedInUser) -> TripBackend
    let isPreview: Bool

    var body: some View {
        Group {
            switch model.session {
            case .restoring:
                ProgressView("Opening MockPacker")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .mpCanvasBackground()
            case .restoreFailed(let message):
                ContentUnavailableView {
                    Label("Couldn’t open your account", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(message)
                } actions: {
                    Button("Try again") { Task { await model.restoreSession() } }
                        .buttonStyle(.borderedProminent)
                }
            case .signedOut:
                SignInView()
            case .choosingPassword:
                NewPasswordView()
            case .signedIn(let user):
                // A different account starts with fresh screens.
                MainTabs(user: user, backend: backend(user)).id(user.id)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if isPreview {
                Text("Preview build. Not connected to real accounts.")
                    .font(.footnote)
                    .foregroundStyle(MPColors.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(8)
                    .background(MPColors.surface)
            }
        }
    }
}
