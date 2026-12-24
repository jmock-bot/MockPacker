import SwiftUI

@main
struct MockPackerApp: App {
    @State private var store = TripStore()

    var body: some Scene {
        WindowGroup {
            TabView {
                HomeView()
                    .tabItem { Label("Home", systemImage: "house") }
                PackingView()
                    .tabItem { Label("Packing", systemImage: "checklist") }
                DaysView()
                    .tabItem { Label("Days", systemImage: "calendar") }
            }
            .environment(store)
        }
    }
}
