import MockPackerCollaborationUI
import MockPackerContracts
import MockPackerShell
import MockPackerTripUI
import MockPackerUIStyle
import SwiftUI

/// The signed-in app. It owns the tabs and sheets; the feature packages own the screens.
struct MainTabs: View {
    private enum Sheet: Identifiable {
        case account, newTrip, importChat
        case join(MockPackerContracts.InviteCode)

        var id: String {
            switch self {
            case .account: "account"
            case .newTrip: "new-trip"
            case .importChat: "import-chat"
            case .join: "join"
            }
        }
    }

    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var trips: TripSession
    @State private var sheet: Sheet?
    @State private var unavailableScreen: String?
    private let user: SignedInUser

    init(user: SignedInUser, backend: TripBackend) {
        self.user = user
        _trips = State(initialValue: TripSession(user: user, backend: backend))
    }

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.selectedTab) {
            NavigationStack {
                TripHomeView(store: trips.store, onNavigate: open)
                    .modifier(TripTabChrome(title: AppTab.home.title, showsAccount: true) { sheet = .account })
            }
            .tabItem { Label(AppTab.home.title, systemImage: AppTab.home.symbol) }
            .tag(AppTab.home)

            NavigationStack {
                TripsListView(store: trips.store, onNavigate: open)
                    .modifier(TripTabChrome(title: AppTab.trips.title))
            }
            .tabItem { Label(AppTab.trips.title, systemImage: AppTab.trips.symbol) }
            .tag(AppTab.trips)

            NavigationStack {
                PackingListView(store: trips.store, onNavigate: open)
                    .modifier(TripTabChrome(title: AppTab.packing.title))
            }
            .tabItem { Label(AppTab.packing.title, systemImage: AppTab.packing.symbol) }
            .tag(AppTab.packing)

            NavigationStack {
                ContentUnavailableView(
                    "Days isn’t ready yet", systemImage: AppTab.days.symbol,
                    description: Text("Use the MockPacker website for now.").foregroundColor(.primary.opacity(0.7))
                )
                .modifier(TripTabChrome(title: AppTab.days.title))
            }
            .tabItem { Label(AppTab.days.title, systemImage: AppTab.days.symbol) }
            .tag(AppTab.days)

            NavigationStack {
                group
                    .modifier(TripTabChrome(title: AppTab.group.title))
            }
            .tabItem { Label(AppTab.group.title, systemImage: AppTab.group.symbol) }
            .tag(AppTab.group)
        }
        .toolbarBackground(.visible, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear
                .frame(height: 36)
                .accessibilityHidden(true)
                .allowsHitTesting(false)
        }
        .task { await trips.store.loadTrips() }
        .onChange(of: scenePhase) { old, phase in
            if phase == .active, old != .active { Task { await trips.store.loadTrips() } }
        }
        // The Group tab opens its own sheets, so a trip made there opens on the next tab change.
        .onChange(of: model.selectedTab) { Task { await trips.openNewTrip() } }
        .onChange(of: model.pendingInvite, initial: true) { showInvite() }
        .sheet(item: $sheet, onDismiss: sheetClosed) { content(of: $0) }
        .alert(
            "\(unavailableScreen ?? "This") isn’t ready yet",
            isPresented: Binding { unavailableScreen != nil } set: { if !$0 { unavailableScreen = nil } }
        ) {
            Button("OK") {}
        } message: {
            Text("Use the MockPacker website for now.")
        }
    }

    // MARK: Tabs

    @ViewBuilder
    private var group: some View {
        switch trips.store.detailPhase {
        case .loaded(let snapshot?):
            CollaborationGroupView(
                services: trips.collaboration, tripID: snapshot.trip.id, tripName: snapshot.trip.name,
                myRole: .init(rawValue: snapshot.currentUserRole.rawValue) ?? .viewer, currentUserID: user.id.uuidString
            )
            .id(snapshot.trip.id)
        case .loaded(nil):
            ContentUnavailableView {
                Label("No trip yet", systemImage: "person.2")
            } description: {
                Text("Plan a trip or join one to see its group.").foregroundColor(.primary.opacity(0.7))
            } actions: {
                Button("Plan a trip") { sheet = .newTrip }.buttonStyle(.borderedProminent)
            }
        case .loading:
            ProgressView("Loading your group")
        case .failed(let message):
            ContentUnavailableView {
                Label("Couldn’t load your group", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message).foregroundColor(.primary.opacity(0.7))
            } actions: {
                Button("Try again") { Task { await trips.store.loadTrips() } }.buttonStyle(.borderedProminent)
            }
        }
    }

    private func open(_ destination: TripRouteDestination) {
        switch destination {
        case .home: model.selectedTab = .home
        case .trips: model.selectedTab = .trips
        case .packing: model.selectedTab = .packing
        case .days, .dayDetail: model.selectedTab = .days
        case .group: model.selectedTab = .group
        case .newTrip: sheet = .newTrip
        case .importFromChat: sheet = .importChat
        case .bag: unavailableScreen = "Bag"
        case .shipments: unavailableScreen = "Shipments"
        }
    }

    // MARK: Sheets

    @ViewBuilder
    private func content(of sheet: Sheet) -> some View {
        switch sheet {
        case .account: AccountView(user: user)
        case .newTrip: NewTripSheet(services: trips.collaboration)
        case .importChat: ImportChatSheet(services: trips.collaboration)
        case .join(let code): JoinTripSheet(services: trips.collaboration, code: code)
        }
    }

    /// Waits while another sheet is open, so an invitation can't discard a half-filled form.
    private func showInvite() {
        guard sheet == nil, let code = model.pendingInvite else { return }
        sheet = .join(code)
        model.dismissInvite()
    }

    private func sheetClosed() {
        showInvite()
        Task {
            if await trips.openNewTrip() { model.selectedTab = .home }
        }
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

private struct TripTabChrome: ViewModifier {
    let title: String
    var showsAccount = false
    var openAccount: () -> Void = {}

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(MPColors.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if showsAccount {
                    Button("Account", systemImage: "person.crop.circle", action: openAccount)
                }
            }
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(MPColors.canvasBase, for: .navigationBar)
    }
}
