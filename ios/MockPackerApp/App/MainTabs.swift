import MockPackerContracts
import MockPackerShell
import SwiftUI

struct MainTabs: View {
    @Environment(AppModel.self) private var model
    let user: SignedInUser

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.selectedTab) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                TabScreen(tab: tab, user: user)
                    .tabItem { Label(tab.title, systemImage: tab.symbol) }
                    .tag(tab)
            }
        }
        .alert("You have a trip invitation", isPresented: hasInvite) {
            // Replace with the join screen from MockPackerCollaborationUI (issue #19).
            Button("OK") { model.dismissInvite() }
        } message: {
            Text("Joining a trip isn’t available in the app yet. Open the invitation link in your browser to join.")
        }
    }

    private var hasInvite: Binding<Bool> {
        Binding { model.pendingInvite != nil } set: { if !$0 { model.dismissInvite() } }
    }
}

private struct TabScreen: View {
    let tab: AppTab
    let user: SignedInUser
    @State private var showsAccount = false

    var body: some View {
        NavigationStack {
            FeatureScreen(tab: tab)
                .navigationTitle(tab.title)
                .toolbar {
                    if tab == .home {
                        Button("Account", systemImage: "person.crop.circle") { showsAccount = true }
                    }
                }
        }
        .sheet(isPresented: $showsAccount) { AccountView(user: user) }
    }
}

/// Where each feature package plugs in. Replace one case at a time with the
/// package's entry view, for example `case .packing: PackingScreen(service: …)`.
private struct FeatureScreen: View {
    let tab: AppTab

    var body: some View {
        switch tab {
        case .home, .trips, .packing, .days: // MockPackerTripUI, issue #18
            comingSoon
        case .group: // MockPackerCollaborationUI, issue #19
            comingSoon
        }
    }

    private var comingSoon: some View {
        ContentUnavailableView(
            "\(tab.title) isn’t ready yet", systemImage: tab.symbol,
            description: Text("Use the MockPacker website for now.").foregroundColor(.primary.opacity(0.7))
        )
    }
}

private extension AppTab {
    var title: String {
        switch self {
        case .home: "Home"
        case .trips: "Trips"
        case .packing: "Packing"
        case .days: "Days"
        case .group: "Group"
        }
    }

    var symbol: String {
        switch self {
        case .home: "house"
        case .trips: "suitcase"
        case .packing: "checklist"
        case .days: "calendar"
        case .group: "person.2"
        }
    }
}
