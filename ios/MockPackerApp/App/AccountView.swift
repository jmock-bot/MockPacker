import MockPackerContracts
import MockPackerShell
import SwiftUI

struct AccountView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let user: SignedInUser

    var body: some View {
        NavigationStack {
            Form {
                LabeledContent("Signed in as", value: user.email ?? "No email address")
                Button("Sign out", role: .destructive) { Task { await model.signOut() } }
                    .disabled(model.isWorking)
            }
            .navigationTitle("Account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .presentationDetents([.medium, .large])
    }
}
