import Foundation
import MockPackerCollaborationUI
import MockPackerContracts
import SwiftUI

// Each sheet keeps its screen's model in `@State`, so a refresh behind it can't reset a form.

struct NewTripSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model: TripCreationModel

    init(services: CollaborationServices) {
        let model = TripCreationModel(trips: services.trips)
        // The date pickers show today until someone changes them, so the draft must match.
        model.draft.startDate = .now
        model.draft.endDate = .now
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack {
            TripCreationView(model: model)
                // Back and Continue share a row. With the default style, a tap on one presses both.
                .buttonStyle(.borderless)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if model.created == nil {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { dismiss() }.disabled(model.isWorking)
                        }
                    }
                }
        }
        .interactiveDismissDisabled()
    }
}

struct ImportChatSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model: ChatImportModel

    init(services: CollaborationServices) {
        _model = State(initialValue: ChatImportModel(services: services))
    }

    var body: some View {
        NavigationStack {
            ChatImportView(model: model)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if !isCreated {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { dismiss() }.disabled(model.isWorking)
                        }
                    }
                }
        }
        .interactiveDismissDisabled()
    }

    private var isCreated: Bool {
        if case .created = model.phase { true } else { false }
    }
}

struct JoinTripSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model: RedeemInviteModel

    init(services: CollaborationServices, code: MockPackerContracts.InviteCode) {
        let model = RedeemInviteModel(invites: services.invites)
        model.receive(code: code.value, isSignedIn: true)
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack {
            RedeemInviteView(model: model)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: isJoined ? .confirmationAction : .cancellationAction) {
                        Button(isJoined ? "Open trip" : "Not now") { dismiss() }
                            .accessibilityIdentifier(isJoined ? "invite.open" : "invite.cancel")
                            .disabled(model.isWorking)
                    }
                }
        }
        .interactiveDismissDisabled(model.isWorking)
    }

    private var isJoined: Bool {
        if case .joined = model.phase { true } else { false }
    }
}
